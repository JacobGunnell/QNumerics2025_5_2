# Intro to QuantumSavory, part 4: tags and queries
#
# - create structured tags;
# - attach tags to register slots with tag!;
# - find metadata with query and queryall;
# - consume metadata with querydelete!;
# - put tag-shaped messages in a MessageBuffer.
#
# This tutorial is intentionally synchronous: no processes, no waiting, and no
# resumable functions. Those are the next layer.

using QuantumSavory
import QuantumSavory: Tag

##
# 1. Tags are small structured classical facts

Tag(:ready)
Tag(:ready, 2)
Tag(:entangled_with, 7, 1)

# The first field is usually the "kind" of fact. Later fields carry data.

ready_tag = Tag(:ready, 2)
ready_tag[1]
ready_tag[2]

struct EntangledTag
    remote_node::Int
    remote_slot::Int
end
Tag(tag::EntangledTag) = Tag(EntangledTag, tag.remote_node, tag.remote_slot)

Tag(EntangledTag(7, 1))

##
# 2. tag! publishes metadata on a register slot

reg = Register(4)

initialize!(reg[1], Z₁)
initialize!(reg[2], X₁)

id1 = tag!(reg[1], :ready, 10)
id2 = tag!(reg[2], :ready, 20)
id3 = tag!(reg[2], :reserved, 20)

id4 = tag!(reg[3], EntangledTag(7, 1))

##
# Tags do not change the quantum state. They are classical metadata about slots.

observable(reg[1], Z)
observable(reg[2], X)

##
# 3. query finds one matching tag

query(reg, :ready, 10)
query(reg, :ready, 20)
query(reg, :missing, 10)

##
# You can query one slot instead of the whole register.

query(reg[1], :ready, 10)
query(reg[1], :ready, 20)
query(reg[2], :ready, 20)

##
# 4. Wildcards and predicates

# W and ❓ are the same wildcard object. Use W if you prefer ASCII.

query(reg, :ready, W)
query(reg, :ready, ❓)

# Predicate functions can match fields too.

query(reg, :ready, >(15))
query(reg, :ready, <(15))

##
# query can also filter by slot state.

query(reg, :ready, W; assigned = true)
query(reg, :ready, W; assigned = false)

##
# 5. queryall returns every match

queryall(reg, :ready, W)
queryall(reg, :reserved, W)
queryall(reg, :missing, W)

# By default, results are returned newest first. Use filo=false for oldest first.

queryall(reg, :ready, W; filo = false)

##
# 6. querydelete! consumes one matching tag

querydelete!(reg, :ready, 20)
query(reg, :ready, 20)

# Consuming a tag removes only the metadata, not the quantum state.

isassigned(reg[2])
observable(reg[2], X)

##
# untag! removes a specific tag id when you already have the id.

untag!(reg[1], id1)
query(reg, :ready, 10)

##
# 7. Message buffers use the same tag/query idea

# Register-slot tags describe resources. MessageBuffer entries describe
# classical messages waiting to be consumed.

net = RegisterNet([Register(1)])
mb = messagebuffer(net, 1)

put!(mb, Tag(:swap_request, 2, 3))
put!(mb, :purify_request, 5)

query(mb, :swap_request, W, W)
query(mb, :purify_request, W)

##
# For messages, querydelete! is usually the useful form: the consumer handles a
# message once and removes it from the buffer.

querydelete!(mb, :swap_request, W, W)
query(mb, :swap_request, W, W)

querydelete!(mb, :purify_request, W)
query(mb, :purify_request, W)

##
# Publisher/consumer mental model:
#
# - A publisher creates a fact with tag! on a slot, or put! in a message buffer.
# - A consumer asks for facts with query or queryall.
# - A consumer that takes responsibility for a fact uses querydelete!.
#
