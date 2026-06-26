# Intro to QuantumSavory, part 3: RegisterNet

# - build a network out of registers;
# - choose the graph topology;
# - access nodes and slots through the network;
# - set classical delays on links.

using QuantumSavory
using Graphs

##
# 1. Default construction: a chain topology

registers = [Register(2), Register(3), Register(2)]
chain_net = RegisterNet(registers)

chain_net
nv(chain_net)             # number of nodes
ne(chain_net)             # number of undirected edges
collect(edges(chain_net))
collect(neighbors(chain_net, 2))
collect(vertices(chain_net))

##
# Nodes are registers, and net[node, slot] is a register slot.

chain_net[1]              # first node's Register
chain_net[2, 3]           # node 2, slot 3

initialize!(chain_net[1, 1], Z₁)
initialize!(chain_net[2, 1], X₁)

observable(chain_net[1, 1], Z)
observable(chain_net[2, 1], X)

##
# 2. Explicit topology

# RegisterNet(graph, registers) lets Graphs.jl define the topology.
# The number of graph vertices must match the number of registers.

path = path_graph(4)
path_net = RegisterNet(path, [Register(1) for _ in 1:4])

path_net
collect(edges(path_net))
collect(neighbors(path_net, 2))
collect(vertices(path_net))

##
# A star topology: node 1 is the hub.

star = star_graph(4)
star_net = RegisterNet(star, [Register(1) for _ in 1:4])

star_net
collect(edges(star_net))
collect(neighbors(star_net, 1))
collect(neighbors(star_net, 3))

##
# A 2x2 grid topology.

grid_graph = grid([2, 2])
grid_net = RegisterNet(grid_graph, [Register(1) for _ in 1:4])

grid_net
collect(edges(grid_net))
collect(neighbors(grid_net, 1))

##
# 3. Classical channels and message buffers

# Each graph edge creates two directed classical channels, one in each direction.
# channel(net, src => dst) is for sending.
# messagebuffer(net, dst) collects incoming messages at the destination node.

delay_net = RegisterNet(
    path_graph(3),
    [Register(1), Register(1), Register(1)];
    classical_delay = 0.5,
)

channel(delay_net, 1 => 2)
messagebuffer(delay_net, 2)
