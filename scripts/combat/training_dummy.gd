extends "res://scripts/combat/fighter.gd"
## Local practice only. Keep the selected fighter's hurtbox, recoil and recovery.
const REFILL_TICKS := 45
var chain_hits := 0
var chain_damage := 0
var last_damage := 0
var best_damage := 0
var idle_ticks := 0

func _enter_ko() -> void:
	# receive() has already applied hitstun and launch. Preserve both.
	health = 1

func receive(spec: Dictionary, side: int, blocked: bool, perfect_block := false) -> void:
	if state in [State.KO,State.DOWN,State.RISE]:
		return
	if state != State.STUN:
		chain_hits = 0
		chain_damage = 0
	idle_ticks = 0
	last_damage = int(spec.damage)
	chain_damage += last_damage
	chain_hits += 1
	best_damage = maxi(best_damage,chain_damage)
	super.receive(spec,side,blocked,perfect_block)

func advance(_input: Dictionary, toward: int, platforms: Array = []) -> void:
	super.advance({},toward,platforms)
	if health < 100 and state == State.FREE and grounded:
		idle_ticks += 1
		if idle_ticks >= REFILL_TICKS:
			health = 100
			idle_ticks = 0
