extends SceneTree

const Queue = preload("res://scripts/net/input_queue.gd")
const Protocol = preload("res://scripts/net/protocol.gd")

func _initialize() -> void:
	var q := Queue.new()
	assert(Protocol.INPUT_BITS == 10 and Protocol.INPUT_MASK == 1023)
	assert(not Protocol.valid(-1) and not Protocol.valid(1024))
	assert(Protocol.pack_input({drop=true}) == 513)
	assert(not Protocol.valid(513 | 256) and not Protocol.valid(515))
	for bits in Protocol.INPUT_MASK+1:
		if not Protocol.valid(bits): continue
		q.sample(Protocol.unpack_input(bits))
		assert(q.take() == bits)
		var peer: int = bits ^ 512
		var both := Protocol.unpack_pair(Protocol.pack_pair(bits,peer))
		assert(Protocol.pack_input(both[0]) == bits and Protocol.pack_input(both[1]) == peer)
	q.sample({drop=true,axis=1})
	q.sample({guard=true})
	assert(q.take()==514 and q.take()==33 and q.take()==33)
	q.reset()
	q.sample({guard=true})
	q.sample({ranged=true})
	q.sample({attack=true})
	q.sample({guard=true, ranged=true})
	q.sample({axis=-1})
	assert(q.take() == 129)
	assert(q.take() == 17)
	assert(q.take() == 161)
	assert(q.take() == 0)
	q.attack_edge = true
	q.sample({attack=true})
	q.sample({})
	assert(q.take() == 17 and q.take() == 1)
	for i in 20: q.sample({attack=true})
	assert(q.pending.size() == Queue.LIMIT)
	q.attack_edge = true
	q.reset()
	q.sample({})
	assert(q.take() == 1 and q.pending.is_empty())
	print("ONLINE_PARITY_OK")
	quit()
