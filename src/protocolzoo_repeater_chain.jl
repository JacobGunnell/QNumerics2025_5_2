# ProtocolZoo repeater-chain

using QuantumSavory
using QuantumSavory.ProtocolZoo:
    EntanglerProt,
    SwapperProt,
    EntanglementTracker,
    EntanglementConsumer

using Graphs
using GLMakie
using Random

const ConcurrentSim = QuantumSavory.ConcurrentSim
import .ConcurrentSim: Process, run, now
import QuantumSavory: @process

GLMakie.activate!(inline = false)

function setup_protocolzoo_repeater_chain(;
    n_nodes = 5,
    regsize = 2,
    classical_delay = 0.02,
    success_prob = 0.20,
    attempt_time = 0.05,
    seed = 11,
)
    Random.seed!(seed)

    graph = grid([n_nodes])
    registers = [Register(regsize) for _ in 1:n_nodes]
    net = RegisterNet(graph, registers; classical_delay)
    sim = get_time_tracker(net)

    for (; src, dst) in edges(net)
        entangler = EntanglerProt(
            sim,
            net,
            src,
            dst;
            rounds = -1,
            success_prob,
            attempt_time,
            chooseslotA = 2,
            chooseslotB = 1
        )
        @process entangler()
    end

    for node in 2:(n_nodes - 1)
        swapper = SwapperProt(
            sim,
            net,
            node;
            nodeL = <(node),
            nodeH = >(node),
            rounds = -1,
        )
        @process swapper()
    end

    for node in vertices(net)
        tracker = EntanglementTracker(sim, net, node)
        @process tracker()
    end

    consumer = EntanglementConsumer(sim, net, 1, n_nodes)
    @process consumer()

    return (; sim, net, consumer)
end

function record_protocolzoo_repeater_chain!(;
    output_path = joinpath(@__DIR__, "..", "protocolzoo_repeater_chain.mp4"),
    stop_time = 10.0,
    step = 0.03,
    framerate = 20,
    kwargs...,
)
    (; sim, net, consumer) = setup_protocolzoo_repeater_chain(; kwargs...)

    fig = Figure(size = (800, 500))
    _, ax, _, obs = registernetplot_axis(fig[1, 1], net; interactions = false)
    ax.title = "ProtocolZoo repeater chain"

    step_ts = range(0, stop_time; step)

    record(fig, output_path, step_ts; framerate, visible = true) do t
        run(sim, t)
        ax.title = "ProtocolZoo repeater chain, t = $(round(t; digits = 1)), consumed = $(length(consumer._log))"
        notify(obs)
    end

    @info "Animation saved" output_path pairs_consumed=length(consumer._log) final_time=round(now(sim); digits=2)

    return (; sim, net, consumer, output_path)
end

record_protocolzoo_repeater_chain!()

