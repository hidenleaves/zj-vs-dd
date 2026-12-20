extends "res://scripts/combat/ai_controller.gd"
## Experimental ZJ controller, used only by the explicit flag or the benchmark.
var mode := "off"
var prior_snapshot: Dictionary = {}
var current_attempt: Dictionary = {}
var all_attempts: Array[Dictionary] = []
var collect_attempts := true
var first_decision: Dictionary = {}
var plans := 0
var follow_marks := 0
var plan_spacing := ""
var marked_tick := -1
var combo_mode := "off"
var combo_tally: Dictionary = {}
var combo_stage := 0
var combo_proof: Dictionary = {}
var combo_scheduled_stage := -1
var combo_origin := -1

func _fighter_snapshot(p: Fighter) -> Dictionary:
	var q := super._fighter_snapshot(p)
	q["dash_probe_ground"] = p.grounded
	q["dash_probe_remaining"] = p.dash
	q["dash_probe_dir"] = p.direction
	return q

func _learn(snapshot: Dictionary) -> void:
	prior_snapshot = snapshot
	super._learn(snapshot)

func think(d) -> Dictionary:
	var normal := super.think(d)
	if d.freeze != 0 or not d.cinematic.is_empty() or not d.pending_result.is_empty() or not d.platforms.is_empty():
		return normal
	var own: Fighter = d.players[seat]
	var now := int(d.tick)
	if own.kind != 0 or own.spirit or not own.grounded:
		return normal
	if combo_mode in ["fast","delayed"]:
		normal = _confirm_combo_input(d, own, normal)
	if not current_attempt.is_empty() and int(current_attempt.get("start", -1)) > 0:
		var remaining := own.dash
		var is_tail := remaining == 0 or (mode == "plan-buffer" and remaining == 1)
		if own.state == Fighter.State.DASH and is_tail and own.command == 0 and own.ttl == 0 \
				and not bool(current_attempt.get("queued",false)) and not _protected(normal):
			var snap := _aim(now, remaining+4)
			if not snap.is_empty() and int(snap.side) == own.direction:
				var end_x := clampi(own.x + remaining * own.direction * 10,32,own.right_wall)
				var gap := own.direction * (int(snap.x)-end_x)
				if gap >= 38 and gap <= 65 and bool(snap.open) and marked_tick != now:
					marked_tick = now
					follow_marks += 1
					if first_decision.is_empty():
						first_decision = {"tick":now,"tag":"follow","gap":gap,"remaining":remaining}
					if mode in ["follow","plan","plan-buffer"]:
						current_attempt.queued = true
						current_attempt.queue_tick = now
						current_attempt.queue_gap = gap
						current_attempt.queue_remaining = remaining
						return {"attack":true}
	if own.state != Fighter.State.FREE or own.dash != 0 or own.cooldown > 1 or own.command != 0 or own.ttl != 0:
		return normal
	var axis := signi(int(normal.get("axis",0)))
	var natural := bool(normal.get("burst",false)) and axis != 0 and not _protected(normal)
	var planned := false
	if not natural and axis != 0 and not _protected(normal) and mode in ["shadow","plan","plan-buffer"]:
		var snap := _aim(now, 11)
		if not snap.is_empty() and axis == int(snap.side) and bool(snap.open):
			var end_x := clampi(own.x + axis*70,32,own.right_wall)
			var gap := axis * (int(snap.x)-end_x)
			if absi(end_x-own.x) == 70 and gap >= 43 and gap <= 63:
				plans += 1
				if first_decision.is_empty():
					first_decision = {"tick":now,"tag":"plan","gap":gap,"remaining":0}
				if mode in ["plan","plan-buffer"]:
					planned = true
	if natural or planned:
		if not current_attempt.is_empty():
			_close("superseded")
		current_attempt = {"intent": now, "start": -1, "dir": axis, "x": own.x,
			"planned": planned, "queued": false, "punch_start": -1, "first_active": -1,
			"hit": false, "blocked": false, "damage_received": 0, "damage_before_punch": 0, "damage_before_first_active": 0}
		if planned:
			return {"axis":axis,"burst":true}
	return normal

func _aim(now: int, ahead: int) -> Dictionary:
	if _queue.is_empty():
		return {}
	var s: Dictionary = _queue[0]
	var delay := now - int(s.tick)
	var o: Dictionary = s.opponent
	if delay != _reaction_frames() or not bool(o.dash_probe_ground) or int(o.y) != int(s.self.y):
		return {}
	var move_dx := 0
	var state := int(o.state)
	var age_delay := delay+ahead
	if state == Fighter.State.DASH:
		move_dx = int(o.dash_probe_dir)*10*mini(age_delay,int(o.dash_probe_remaining))
	elif state == Fighter.State.FREE and not prior_snapshot.is_empty():
		var vx := int(o.x)-int(prior_snapshot.opponent.x)
		if absi(vx) <= 3:
			move_dx = clampi(vx*age_delay,-18,18)
	var open := state == Fighter.State.FREE or state == Fighter.State.DASH
	if state == Fighter.State.STUN and bool(o.dash_probe_ground):
		open = true
	return {"x":clampi(int(o.x)+move_dx,32,int(s.get("right_wall",608))), "side":signi(int(s.gap)), "open":open}

func _protected(normal: Dictionary) -> bool:
	for k in ["attack","guard","jump","skill","ranged"]:
		if bool(normal.get(k,false)):
			return true
	return false

func record(d, hp_before: int) -> void:
	if d.matrix_pre.size()!=2:
		return
	var pre: Dictionary = d.matrix_pre[seat]
	if combo_mode != "off" and current_attempt.is_empty():
		_record_combo(d, pre)
	if current_attempt.is_empty():
		return
	var start_tick := int(current_attempt.start)
	if start_tick < 0:
		if int(pre.state)==Fighter.State.DASH:
			current_attempt.start = d.tick
			start_tick = d.tick
		elif d.tick > int(current_attempt.intent):
			_close("no_dash")
			return
	var dmg := hp_before - int(d.players[seat].health)
	current_attempt.damage_received += dmg
	var entering_active: bool = int(current_attempt.punch_start) > 0 and int(pre.state) == Fighter.State.ATTACK \
		and int(pre.move) == 1 and pre.strike.has_area()
	if int(current_attempt.first_active) < 0 and not entering_active:
		current_attempt.damage_before_first_active += dmg
	if combo_mode != "off":
		_record_combo(d, pre)
	if int(current_attempt.punch_start) < 0:
		if int(pre.state)==Fighter.State.ATTACK and int(pre.move)==1 and int(pre.age)==1 and d.tick-start_tick<=9:
			current_attempt.punch_start = d.tick
		else:
			current_attempt.damage_before_punch += dmg
	if int(current_attempt.punch_start) >= 0:
		var same_punch := int(pre.state)==Fighter.State.ATTACK and int(pre.move)==1
		if same_punch:
			var box: Rect2i = pre.strike
			if box.has_area() and int(current_attempt.first_active) < 0:
				current_attempt.first_active = d.tick
			for e: Dictionary in d.impacts:
				if int(e.source)==seat and int(e.move)==1:
					current_attempt.hit = bool(current_attempt.hit) or not bool(e.blocked)
					current_attempt.blocked = bool(current_attempt.blocked) or bool(e.blocked)
		if not same_punch or d.players[seat].state!=Fighter.State.ATTACK:
			_close("closed")
	elif d.tick-start_tick>9:
		_close("no_punch")

func _close(reason: String) -> void:
	if current_attempt.is_empty():
		return
	current_attempt["reason"] = reason
	if collect_attempts:
		all_attempts.append(current_attempt)
	current_attempt = {}


# Special handoff for a punch that actually came from our experimental dash.
# Feedback is the result of our own impact, not a current enemy movement sample.
func _confirm_combo_input(d, own: Fighter, proposed: Dictionary) -> Dictionary:
	if combo_stage not in [1, 2] or own.state != Fighter.State.ATTACK or own.move != combo_stage:
		return proposed
	# Do not stomp a pending skill/guard or any already latched command.
	for key in ["skill","guard","jump","burst","ranged"]:
		if bool(proposed.get(key,false)):
			return proposed
	var spec: Dictionary = own.moves[combo_stage]
	var link := int(spec.get("link",0))
	var first := int(spec.get("link_start",int(spec.start)+int(spec.active)))
	var last := int(spec.get("link_end",int(spec.start)+7))
	var age := own.age+1
	if link != combo_stage+1:
		return proposed
	# For this one experimental attack, do not allow speculative press buffering.
	var out := proposed.duplicate()
	out.erase("attack")
	if own.command != 0 or own.ttl != 0:
		return out
	if combo_proof.is_empty() or combo_scheduled_stage == combo_stage or age < first or age > last:
		return out
	var now := int(d.tick)
	if combo_mode == "delayed" and now - int(combo_proof.tick) < 6:
		return out
	var can_hit_tick := now + int(own.moves[link].start)
	# The opponent can defend on the exact tick its stun reaches zero.
	if can_hit_tick >= int(combo_proof.tick) + int(combo_proof.stun):
		_count_combo("too_late")
		combo_scheduled_stage = combo_stage
		return out
	out.attack = true
	combo_scheduled_stage = combo_stage
	_count_combo("queued_"+str(link))
	return out


func _record_combo(d, pre: Dictionary) -> void:
	var own: Fighter = d.players[seat]
	var m := int(pre.move)
	var attacking := int(pre.state) == Fighter.State.ATTACK
	var starting := attacking and int(pre.age) == 1
	if starting and m == 1:
		_clear_combo()
		if not current_attempt.is_empty() and bool(current_attempt.get("queued",false)):
			var dash_start := int(current_attempt.get("start",-1))
			if dash_start > 0 and d.tick-dash_start <= 9:
				combo_stage = 1
				combo_origin = d.tick
				_count_combo("dash_punches")
	elif combo_stage > 0 and starting and m == combo_stage+1:
		combo_stage = m
		combo_proof = {}
		combo_scheduled_stage = -1
		_count_combo("started_"+str(m))
	elif combo_stage > 0 and (not attacking or m != combo_stage):
		_clear_combo()
	if combo_stage == 0:
		return
	var trade := false
	for e in d.impacts:
		if int(e.source) != seat and not bool(e.get("echo",false)):
			trade = true
			break
	for e in d.impacts:
		if int(e.source) != seat or int(e.move) != combo_stage or bool(e.get("echo",false)):
			continue
		if bool(e.blocked):
			_count_combo("blocked_"+str(combo_stage))
			continue
		var damage := int(e.get("matrix_damage",0))
		if damage <= 0:
			continue
		_count_combo("landed_"+str(combo_stage))
		if combo_stage == 3:
			_count_combo("complete")
		elif int(e.get("matrix_stun",0)) > 0 and not trade and own.state == Fighter.State.ATTACK:
			combo_proof = {"tick":d.tick,"stun":int(e.matrix_stun)}
			_count_combo("confirmed_stun_"+str(combo_stage))
		else:
			_count_combo("no_clean_stun_"+str(combo_stage))
	if own.state != Fighter.State.ATTACK:
		_clear_combo()


func _count_combo(key: String) -> void:
	combo_tally[key] = int(combo_tally.get(key,0))+1


func _clear_combo() -> void:
	combo_stage = 0
	combo_proof = {}
	combo_scheduled_stage = -1
	combo_origin = -1
