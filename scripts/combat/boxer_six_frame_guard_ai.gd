extends "res://scripts/combat/boxer_pressure_ai.gd"
## Optional button-timing experiment. The age-1 cast is observable, the button is not.
## A buffered command may predate the cast; the fixture reports button-to-effect separately.
var six_frame_guard_enabled := false
var six_frame_guard_stats: Dictionary = {}
var six_frame_guard_shot: Dictionary = {}
var _six_submitted := -1
var _six_recorded := -1
var _six_stamped_early := -1


func think(d) -> Dictionary:
	var raw := super.think(d)
	if not six_frame_guard_enabled or not pressure_enabled or d == null or d.result != "" \
			or d.pending_result != "" or not d.cinematic.is_empty() or not d.platforms.is_empty() \
			or d.freeze != 0 or _queue.is_empty():
		return raw
	var own: Fighter = d.players[seat]
	if own.kind != 1 or own.spirit:
		return raw
	var now := int(d.tick)
	var input_tick := now + 1
	var snap: Dictionary = _queue[0]
	if now-int(snap.tick) != 1:
		return raw
	var enemy: Dictionary = snap.opponent
	var ordinary := int(enemy.kind) == 2 and not bool(enemy.get("spirit", false)) \
			and int(enemy.state) == Fighter.State.ATTACK and int(enemy.move) == 8 \
			and not bool(enemy.current.get("pierce", false))
	if not ordinary:
		_six_cancel_pending(&"source_ended")
		return raw
	var shot := int(snap.tick)-int(enemy.age)+1
	var deadline := shot+6
	if int(six_frame_guard_shot.get("start",-1)) != shot:
		six_frame_guard_shot = {"start":shot, "deadline":deadline, "seen":input_tick, "status":&"pending"}
		_six_count(&"recognized")
		if input_tick > deadline:
			_six_finish(&"late_observation")
		else:
			_six_count(&"planned")
	if six_frame_guard_shot.has("contact") or bool(enemy.contact):
		return raw
	var status: StringName = six_frame_guard_shot.status
	if status not in [&"pending", &"exact_input", &"exact_effect"]:
		return raw
	var contact := _six_projected_contact(enemy, own, shot, input_tick)
	six_frame_guard_shot["projected_contact"] = contact
	var protected := _protected_input(raw) or bool(raw.get("burst",false)) \
			or bool(raw.get("jump",false)) or bool(raw.get("ranged",false))
	var can_guard := own.grounded and own.dash == 0 and own.command == 0 and own.ttl == 0 \
			and (own.state in [Fighter.State.FREE,Fighter.State.GUARD] or \
			(own.state == Fighter.State.BLOCK and own.lock == 1 and not own.fallen))
	if input_tick < deadline:
		# Only postpone a new stock guard while this recognized shot is a future
		# threat. Existing guard, an independent commitment, and all other inputs stand.
		if contact >= deadline and can_guard and not protected and bool(raw.get("guard",false)) \
				and own.state == Fighter.State.FREE and not bool(d.guard_held[seat]):
			if _six_stamped_early != input_tick:
				_six_stamped_early = input_tick
				_six_count(&"suppressed_early_guard")
			return {}
		return raw
	if input_tick == deadline and status == &"pending":
		if contact < 0:
			_six_finish(&"outside_trajectory")
		elif own.state == Fighter.State.GUARD or bool(d.guard_held[seat]):
			_six_finish(&"already_guarding")
		elif not can_guard:
			_six_finish(&"locked")
		elif protected:
			_six_finish(&"preempted")
		else:
			_six_submitted = input_tick
			six_frame_guard_shot["issued"] = input_tick
			_six_finish(&"exact_input")
			return {"guard":true}
		return raw
	if input_tick > deadline and status in [&"exact_input", &"exact_effect"]:
		# Only maintain this already-started defense while geometry still allows
		# contact. Never reopen guard/restart the perfect window, never hold past age 30.
		if contact >= input_tick and input_tick <= shot+29 and can_guard and not protected \
				and own.state == Fighter.State.GUARD and bool(d.guard_held[seat]):
			_six_count(&"held")
			return {"guard":true}
		return raw
	if input_tick > deadline:
		_six_finish(&"missed_deadline")
	return raw


func _six_projected_contact(enemy: Dictionary, own: Fighter, shot: int, first: int) -> int:
	var facing := int(enemy.projectile_face)
	if not bool(enemy.projectile_ground) or not own.grounded or own.y != int(enemy.y) \
			or (own.x-int(enemy.x))*facing <= 0:
		return -1
	var start := int(enemy.current.start)
	var active := int(enemy.current.active)
	var hurt := Rect2i(own.x-17,own.y-56,34,56)
	for age in range(maxi(start,first-shot+1), start+active):
		var x := int(enemy.x)+facing*(24+(age-start)*16)
		if Rect2i(x-17,int(enemy.y)-47,35,20).intersects(hurt):
			return shot+age-1
	return -1


func record(d, hp_before: int) -> void:
	super.record(d,hp_before)
	if not six_frame_guard_enabled or six_frame_guard_shot.is_empty() or int(d.tick) == _six_recorded:
		return
	_six_recorded = int(d.tick)
	var own: Fighter = d.players[seat]
	var direct: Dictionary = {}
	for event: Dictionary in d.impacts:
		if int(event.source) == 1-seat and bool(event.get("shuriken",false)) and not bool(event.get("echo",false)):
			direct = event
			break
	if _six_submitted == int(d.tick):
		var active := own.state == Fighter.State.GUARD or bool(direct.get("blocked",false))
		if d.matrix_pre.size() == 2:
			active = int(d.matrix_pre[seat].state) == Fighter.State.GUARD
		if active and bool(d.guard_held[seat]):
			six_frame_guard_shot["effect"] = int(d.tick)
			_six_finish(&"exact_effect")
		else:
			_six_finish(&"input_no_effect")
		_six_submitted = -1
	if not direct.is_empty() and not six_frame_guard_shot.has("contact") and \
			int(d.tick) >= int(six_frame_guard_shot.start)+6 and int(d.tick) <= int(six_frame_guard_shot.start)+29:
		six_frame_guard_shot["contact"] = int(d.tick)
		if bool(direct.get("blocked",false)):
			_six_count(&"impact_blocked")
			if bool(direct.get("perfect",false)):
				_six_count(&"impact_perfect")
		else:
			_six_count(&"impact_hit")
			if int(d.tick) < int(six_frame_guard_shot.deadline):
				_six_count(&"early_impact")


func _six_cancel_pending(status: StringName) -> void:
	if six_frame_guard_shot.get("status") == &"pending":
		_six_finish(status)


func _six_finish(status: StringName) -> void:
	six_frame_guard_shot["status"] = status
	_six_count(status)


func _six_count(key: StringName) -> void:
	six_frame_guard_stats[key] = int(six_frame_guard_stats.get(key,0))+1
