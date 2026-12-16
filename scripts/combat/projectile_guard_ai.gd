extends "res://scripts/combat/dash_punch_ai.gd"
## Optional timed guard for ordinary Naruto's blockable move 8. No current enemy reads.
var projectile_mode := "off"
var pulse_until := -1
var used_shot := -1
var last_pulse_tick := -1
var last_delay_tick := -1
var predicted_triggers := 0
var new_edges := 0
var guard_ticks := 0
var delayed_stock_guards := 0
var late_checks := 0
var last_late_tick := -1
var first_choice: Dictionary = {}
var suppressed_new_attack_ticks := 0
var last_suppressed_tick := -1


func _fighter_snapshot(p: Fighter) -> Dictionary:
	var s := super._fighter_snapshot(p)
	s["projectile_face"] = p.face
	s["projectile_ground"] = p.grounded
	return s


func think(d) -> Dictionary:
	var normal := super.think(d)
	return schedule_guard(d,normal)


func schedule_guard(d, normal: Dictionary) -> Dictionary:
	if projectile_mode == "off" or _queue.is_empty() or not d.platforms.is_empty() \
			or not d.pending_result.is_empty() or not d.cinematic.is_empty():
		return normal
	var own: Fighter = d.players[seat]
	var now := int(d.tick)
	if own.kind != 0 or own.spirit or not own.grounded or own.dash>0 or own.command!=0 or own.ttl!=0:
		pulse_until = -1
		return normal
	if now < pulse_until:
		if own.state in [Fighter.State.FREE,Fighter.State.GUARD,Fighter.State.BLOCK] and not _protect(normal):
			_count_tick(now,d.freeze==0)
			_count_replaced_attack(now,d.freeze==0,normal)
			return {"guard":true}
		pulse_until = -1
	if d.freeze != 0 or own.state != Fighter.State.FREE or _protect(normal):
		return normal
	var source: Dictionary = _queue[0]
	var enemy: Dictionary = source.opponent
	var delay := now-int(source.tick)
	if delay!=_reaction_frames() or int(enemy.kind)!=2 or int(enemy.state)!=Fighter.State.ATTACK or int(enemy.move)!=8 \
			or bool(enemy.contact) or not bool(enemy.projectile_ground):
		return normal
	var spec: Dictionary = enemy.current
	if bool(spec.get("pierce",false)):
		return normal
	var face := int(enemy.projectile_face)
	if face*(own.x-int(enemy.x)) <= 0:
		return normal
	var shot := int(source.tick)-int(enemy.age)+1
	if shot == used_shot:
		return normal
	var eta := time_to_impact(source, Vector2i(own.x,own.y), now)
	if eta < 0:
		if last_late_tick!=now:
			last_late_tick=now
			late_checks+=1
		return normal
	if projectile_mode in ["retime","retime-shadow"] and bool(normal.get("guard",false)) \
			and eta >= 5 and eta <= 9 and not bool(d.guard_held[seat]):
		# We do not force a previously held guard open. When the original is first
		# about to press too early, wait while still safely outside the modeled box.
		if last_delay_tick!=now:
			last_delay_tick=now
			delayed_stock_guards+=1
			_bookmark(now,source,eta,"retime")
		if projectile_mode=="retime":
			return {}
		return normal
	if eta < 1 or eta > 3 or bool(d.guard_held[seat]):
		return normal
	used_shot=shot
	predicted_triggers+=1
	_bookmark(now,source,eta,"pulse")
	if projectile_mode in ["shadow","retime-shadow"]:
		return normal
	pulse_until=now+6
	new_edges+=1
	_count_tick(now,true)
	_count_replaced_attack(now,true,normal)
	return {"guard":true}


# Integer rectangle projection; actual hit still needs the engine pixel test.
# A current overlap is marked too late rather than assumed to have been blockable.
func time_to_impact(source: Dictionary, own_position: Vector2i, now: int) -> int:
	var enemy: Dictionary = source.opponent
	var spec: Dictionary = enemy.current
	var age := int(enemy.age)+now-int(source.tick)
	var start := int(spec.start)
	var end := start+int(spec.active)
	var hurt := Rect2i(own_position.x-17,own_position.y-56,34,56)
	var overlaps_now := false
	for step in range(0,10):
		var sample_age := age+step
		if sample_age<start or sample_age>=end:
			continue
		var x := int(enemy.x)+int(enemy.projectile_face)*(24+(sample_age-start)*16)
		if Rect2i(x-17,int(enemy.y)-47,35,20).intersects(hurt):
			if step>0:
				return step
			overlaps_now = true
	return -1 if overlaps_now else 99


func _bookmark(now: int, source: Dictionary, eta: int, tag: String) -> void:
	if first_choice.is_empty():
		first_choice = {"tick":now,"observed_tick":int(source.tick),"eta":eta,"tag":tag}


func _protect(input: Dictionary) -> bool:
	for k in ["skill","ranged","jump","burst"]:
		if bool(input.get(k,false)):
			return true
	return false


func _count_tick(now: int, active: bool) -> void:
	if active and last_pulse_tick!=now:
		last_pulse_tick=now
		guard_ticks+=1


func _count_replaced_attack(now: int, active: bool, normal: Dictionary) -> void:
	if active and bool(normal.get("attack",false)) and last_suppressed_tick!=now:
		last_suppressed_tick=now
		suppressed_new_attack_ticks+=1
