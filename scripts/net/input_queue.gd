extends RefCounted

const Protocol = preload("res://scripts/net/protocol.gd")
const LIMIT := 6
const HELD := 3 | 32 # Direction and guard are levels, not commands.
var pending: Array[int] = []
var levels := 1
var attack_edge := false

func reset() -> void:
	pending.clear()
	levels = 1
	attack_edge = false

func sample(intent: Dictionary) -> void:
	var bits := Protocol.pack_input(intent)
	if attack_edge:
		bits |= 16
		attack_edge = false
	levels = bits & HELD
	if bits & ~HELD:
		# Preserve modifiers on the original action, never across actions.
		if pending.size() >= LIMIT:
			pending.pop_front()
		pending.append(bits)

func take() -> int:
	if pending.is_empty():
		return levels
	return pending.pop_front()
