# Intro to QuantumSavory, part 2: the Register API
#
# - create registers and address their slots;
# - initialize states and apply gates;
# - measure observables and perform projective measurements;
# - attach background noise and advance simulation time;
# - choose numerical representations;
# - finish with simple quantum circuits.

using QuantumSavory

##
# 1. Registers and slots

# A Register is a collection of physical quantum storage slots.
# Register(3) means three qubit slots using the default representation.

reg = Register(3)

reg[1]
reg[2:3]

# Slots start empty.
isassigned(reg[1])
isassigned(reg[2])

##
# Registers can also describe heterogeneous hardware explicitly.

qubit_register = Register([Qubit(), Qubit(), Qubit()])
hybrid_register = Register([Qubit(), Qumode(), Qubit()])


##
# 2. initialize!

# initialize!(slot, state) stores a quantum state in a register slot.
# Symbolic states are lowered to the register's chosen representation.

initialize!(reg[1], Z₁)
initialize!(reg[2], X₁)

initialize!(hybrid_register[2], FockState(1))

isassigned(reg[1])
isassigned(reg[2])

# expectation value of the observable
observable(reg[1], Z)
observable(reg[2], X)

##
# initialize! can also initialize multiple slots with an entangled state.

bell_register = Register(2)
bell = (Z₁ ⊗ Z₁ + Z₂ ⊗ Z₂) / sqrt(2)

initialize!(bell_register[1:2], bell)

observable(bell_register[1:2], Z ⊗ Z)
observable(bell_register[1:2], X ⊗ X)

##
# If no state is supplied, initialize! uses the default state for the slot type
# and representation.

default_register = Register(1)
initialize!(default_register[1])

# note: unidiomatic syntax
default_register.staterefs[1].state[]

##
# 3. apply!

# apply!(slot, gate) applies a symbolic operation to the state in that slot.

gate_register = Register(2)
initialize!(gate_register[1:2], Z₁ ⊗ Z₁)

apply!(gate_register[1], H)
observable(gate_register[1], X)

apply!(gate_register[1:2], CNOT)
observable(gate_register[1:2], Z ⊗ Z)
observable(gate_register[1:2], X ⊗ X)

reg = Register([Qubit(), Qubit()], [QuantumOpticsRepr(), CliffordRepr()])
initialize!(reg[1:2], Z₁ ⊗ Z₁)

# Attention!
# initialize!(reg[1:2], bell_Φ⁺)


##
# The same operation can be written with tuple syntax, useful for slots that
# come from different registers.

alice = Register(1)
bob = Register(1)

initialize!(alice[1], Z₁)
initialize!(bob[1], Z₁)

apply!(alice[1], H)
apply!((alice[1], bob[1]), CNOT)

observable((alice[1], bob[1]), Z ⊗ Z)
observable((alice[1], bob[1]), X ⊗ X)

##
# 4. Measurements

# observable is a non-destructive expectation-value query.

measurement_register = Register(2)
initialize!(measurement_register[1:2], bell)

observable(measurement_register[1:2], Z ⊗ Z)
observable(measurement_register[1:2], X ⊗ X)

isassigned(measurement_register[1])
isassigned(measurement_register[2])

##
# project_traceout! is a destructive projective measurement.
# It returns the index of the selected basis vector and removes that slot from
# the tracked quantum state.

meas_register = Register(2)
initialize!(meas_register[1:2], bell)

x_result = project_traceout!(meas_register[1], X)
x_result

isassigned(meas_register[1])
isassigned(meas_register[2])

# After measuring one half of the Bell pair in the X basis, the other half has
# collapsed to the matching X eigenstate.
observable(meas_register[2], X)

##
# Passing an explicit basis is equivalent for simple qubit measurements.

single = Register(1)
initialize!(single[1], Z₂)

z_result = project_traceout!(single[1], [Z₁, Z₂])
z_result
isassigned(single[1])

##
# 5. Background noise and time

# Backgrounds are declared on register slots. QuantumSavory advances them when
# an operation, observable, or measurement asks for a later time.

noisy = Register([Qubit(), Qubit()], [T1Decay(0.5), nothing])

initialize!(noisy[1], Z₂; time = 0.0)

excited_population_t0 = observable(noisy[1], SProjector(Z₂); time = 0.0)
excited_population_t1 = observable(noisy[1], SProjector(Z₂); time = 1.0)

excited_population_t0
excited_population_t1

##
# The second slot has no background, so the same time query leaves it unchanged.

initialize!(noisy[2], Z₂; time = 0.0)

observable(noisy[2], SProjector(Z₂); time = 0.0)
observable(noisy[2], SProjector(Z₂); time = 1.0)

##
# 6. Choosing a representation

# By default, qubits use QuantumOpticsRepr(), a general dense-state backend.

dense_reg = Register(1)
initialize!(dense_reg[1], X₁)
typeof(dense_reg.staterefs[1].state[])

##
# CliffordRepr()

clifford_reg = Register(1, CliffordRepr())
initialize!(clifford_reg[1], X₁)

typeof(clifford_reg.staterefs[1].state[])
observable(clifford_reg[1], X)


##
# Interacting slots must use compatible representations.
# For a two-qubit gate, choose a common representation for both slots.

clifford_pair = Register(2, CliffordRepr())
initialize!(clifford_pair[1:2], StabilizerState("XX ZZ"))

observable(clifford_pair[1:2], Z ⊗ Z)
observable(clifford_pair[1:2], X ⊗ X)

apply!(clifford_pair[1], Z)
observable(clifford_pair[1:2], X ⊗ X)

##
# 7. Circuits

# A circuit is just an organized sequence of register operations.
# First, write the Bell-preparation circuit by hand.

function prepare_bell_pair!(left::RegRef, right::RegRef)
    initialize!(left, Z₁)
    initialize!(right, Z₁)
    apply!(left, H)
    apply!((left, right), CNOT)
    return nothing
end

manual_a = Register(1)
manual_b = Register(1)

prepare_bell_pair!(manual_a[1], manual_b[1])

observable((manual_a[1], manual_b[1]), Z ⊗ Z)
observable((manual_a[1], manual_b[1]), X ⊗ X)

##
# CircuitZoo provides reusable circuits. Superdense coding is a compact example:
# Alice and Bob share a Bell pair, Alice encodes two classical bits into her
# qubit, and Bob decodes by acting on both qubits.

using QuantumSavory.CircuitZoo: SDEncode, SDDecode

regA = Register(1)
regB = Register(1)

prepare_bell_pair!(regA[1], regB[1])

message = (1, 0)
SDEncode()(regA[1], message)
decoded_message = SDDecode()(regA[1], regB[1])

typeof(SDEncode())

message == decoded_message


