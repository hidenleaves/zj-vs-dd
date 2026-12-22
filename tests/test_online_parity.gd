extends SceneTree

const Queue = preload("res://scripts/net/input_queue.gd")
const Protocol = preload("res://scripts/net/protocol.gd")

func _initialize() -> void:
	var q := Queue.new()
	for bits in 512:
		if not Protocol.valid(bits): continue
		q.sample(Protocol.unpack_input(bits))
		assert(q.take() == bits)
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
