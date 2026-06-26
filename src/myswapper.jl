# Intro to QuantumSavory, final part: a custom swapper protocol
#
# This tutorial puts the previous pieces together:
# - symbolic Bell states and stabilizer representations;
# - Register and RegisterNet;
# - tags, queries, and message buffers;
# - classical message delays;
# - discrete-event processes;
# - a small reusable protocol object.
#
# The example follows the MySwapperProt tutorial in the QuantumSavory docs.

using QuantumSavory
using Graphs

using QuantumSavory.CircuitZoo: LocalEntanglementSwap
using QuantumSavory.ProtocolZoo:
    AbstractProtocol,
    EntanglementCounterpart,
    combine_entanglement_ids,
    fresh_entanglement_id

# ConcurrentSim and ResumableFunctions are loaded by QuantumSavory. The aliases
# below let this script use their macros without adding new project dependencies.
const ResumableFunctions = QuantumSavory.ResumableFunctions
const ConcurrentSim = QuantumSavory.ConcurrentSim

import .ResumableFunctions: @resumable, @yield
import .ConcurrentSim: Process, Simulation, run
import QuantumSavory: @process

##
# 1. Initial network state

# Three-node repeater chain:
#   node 1 = Alice
#   node 2 = Bob, the swapper
#   node 3 = Charlie
#
# Bob has one qubit entangled with Alice and one qubit entangled with Charlie.

function build_initial_chain()
    registers = [Register(2), Register(2), Register(2)]
    net = RegisterNet(path_graph(3), registers; classical_delay = 0.1)
    sim = get_time_tracker(net)

    initialize!((net[1][1], net[2][1]), StabilizerState("ZZ XX"))
    initialize!((net[2][2], net[3][1]), StabilizerState("ZZ XX"))

    alice_bob_pair_id = fresh_entanglement_id()
    bob_charlie_pair_id = fresh_entanglement_id()

    tag!(net[1][1], EntanglementCounterpart, 2, 1, alice_bob_pair_id)
    tag!(net[2][1], EntanglementCounterpart, 1, 1, alice_bob_pair_id)
    tag!(net[2][2], EntanglementCounterpart, 3, 1, bob_charlie_pair_id)
    tag!(net[3][1], EntanglementCounterpart, 2, 2, bob_charlie_pair_id)

    return sim, net
end

sim, net = build_initial_chain()

query(net[1], EntanglementCounterpart, 2, W, W)
query(net[2], EntanglementCounterpart, 1, W, W)
query(net[2], EntanglementCounterpart, 3, W, W)
query(net[3], EntanglementCounterpart, 2, W, W)

observable((net[1][1], net[2][1]), Z ⊗ Z)
observable((net[2][2], net[3][1]), X ⊗ X)

##
# 2. The custom protocol object

struct MySwapperProt <: AbstractProtocol
    sim::Simulation
    net::RegisterNet
    node::Int
    alice::Int
    charlie::Int
end

##
# 3. The swapper process

@resumable function (prot::MySwapperProt)()
    (; sim, net, node, alice, charlie) = prot
    bob_register = net[node]
    bob_mailbox = messagebuffer(net, node)

    # Bob waits until somebody asks for a swap.
    @yield querydelete_wait!(bob_mailbox, :swap_request)

    # Bob looks for one local qubit entangled with Alice and one with Charlie.
    alice_side = query(
        bob_register,
        EntanglementCounterpart,
        alice,
        W,
        W;
        locked = false,
        assigned = true,
    )
    charlie_side = query(
        bob_register,
        EntanglementCounterpart,
        charlie,
        W,
        W;
        locked = false,
        assigned = true,
    )

    @assert !isnothing(alice_side) "Bob has no local slot tagged as entangled with Alice."
    @assert !isnothing(charlie_side) "Bob has no local slot tagged as entangled with Charlie."

    q_alice = alice_side.slot
    q_charlie = charlie_side.slot

    # Query results are snapshots. After yielding for locks, re-check them.
    @yield lock(q_alice) & lock(q_charlie)

    current_alice_side = query(q_alice, alice_side.tag; assigned = true)
    current_charlie_side = query(q_charlie, charlie_side.tag; assigned = true)

    if isnothing(current_alice_side) || isnothing(current_charlie_side)
        unlock(q_alice)
        unlock(q_charlie)
        return nothing
    end

    untag!(q_alice, current_alice_side.id)
    untag!(q_charlie, current_charlie_side.id)

    # Bob performs the local Bell measurement. The measured local qubits are
    # traced out by the circuit.
    xmeas, zmeas = LocalEntanglementSwap()(q_alice, q_charlie)
    new_pair_id = combine_entanglement_ids(alice_side.tag[4], charlie_side.tag[4])

    # Alice and Charlie need classical updates so their local metadata and
    # Pauli frames match the new Alice-Charlie Bell pair.
    put!(
        channel(net, node => alice),
        Tag(:swap_update_z, q_alice.idx, charlie_side.tag[2], charlie_side.tag[3], Int(xmeas), new_pair_id),
    )
    put!(
        channel(net, node => charlie),
        Tag(:swap_update_x, q_charlie.idx, alice_side.tag[2], alice_side.tag[3], Int(zmeas), new_pair_id),
    )

    unlock(q_alice)
    unlock(q_charlie)

    return (xmeas, zmeas)
end

##
# 4. Endpoint update processes

@resumable function endpoint_update(sim, net, node, old_neighbor, update_tag)
    mailbox = messagebuffer(net, node)
    msg = @yield querydelete_wait!(mailbox, update_tag, W, W, W, W, W)

    old_neighbor_slot = msg.tag[2]
    new_remote_node = msg.tag[3]
    new_remote_slot = msg.tag[4]
    correction = msg.tag[5]
    new_pair_id = msg.tag[6]

    old_tag = querydelete!(
        net[node],
        EntanglementCounterpart,
        old_neighbor,
        old_neighbor_slot,
        W,
    )
    @assert !isnothing(old_tag) "Endpoint $(node) did not have the expected old entanglement tag."

    if correction == 2
        if update_tag == :swap_update_z
            apply!(old_tag.slot, Z)
        elseif update_tag == :swap_update_x
            apply!(old_tag.slot, X)
        end
    end

    tag!(old_tag.slot, EntanglementCounterpart, new_remote_node, new_remote_slot, new_pair_id)
    return old_tag.slot.idx
end

##
# 5. Run the protocol

sim, net = build_initial_chain()

@process MySwapperProt(sim, net, 2, 1, 3)()
@process endpoint_update(sim, net, 1, 2, :swap_update_z)
@process endpoint_update(sim, net, 3, 2, :swap_update_x)

# Alice publishes a classical request into Bob's incoming channel.
put!(channel(net, 1 => 2), Tag(:swap_request))

run(sim, 1.0)

##
# 6. Inspect the result

alice_final = query(net[1], EntanglementCounterpart, 3, W, W)
charlie_final = query(net[3], EntanglementCounterpart, 1, W, W)

alice_final
charlie_final

# Bob's local measured qubits were consumed by LocalEntanglementSwap.
isassigned(net[2][1])
isassigned(net[2][2])

# Alice and Charlie now share the Bell pair.
observable((net[1][1], net[3][1]), Z ⊗ Z)
observable((net[1][1], net[3][1]), X ⊗ X)

@assert !isnothing(alice_final)
@assert !isnothing(charlie_final)
@assert alice_final.tag[2] == 3
@assert charlie_final.tag[2] == 1
@assert !isassigned(net[2][1])
@assert !isassigned(net[2][2])
@assert observable((net[1][1], net[3][1]), Z ⊗ Z) ≈ 1
@assert observable((net[1][1], net[3][1]), X ⊗ X) ≈ 1

##
# What this example demonstrates:
#
# - The quantum state lives in register slots.
# - Classical facts about resources live in tags.
# - Requests and updates travel through message buffers.
# - A protocol can wait for a message, query matching resources, lock them,
#   perform a circuit, and publish new facts.
# - ProtocolZoo automates this pattern, but the pieces are visible here.
