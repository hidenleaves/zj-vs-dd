extends "res://scripts/combat/projectile_guard_ai.gd"
## Perfect block feedback starts a two-stage experiment. All positions and enemy
## attack clocks consumed here are from the existing delayed observation queue.
var route_mode := "off" # off, shadow, strict, roomy
var route_accept_ordinary := false
var idle_dash_mode := "off"
var route_phase := 0
var source_start := -1
var guard_tick := -1
var first_command := -1
var first_x := 0
var first_dir := 0
var second_command := -1
var second_queue_seen := false
var route_tallies: Dictionary = {}
var route_anchor: Dictionary = {}


func think(d) -> Dictionary:
	if route_mode == "off":
		return super.think(d)
	# No speculative attack on the first leg. After the second starts, reuse the
	# existing dash-tail punch and confirmed combo path without drawing extra RNG.
	mode = "follow" if route_phase==4 else (idle_dash_mode if route_phase==0 else "off")
	var normal := super.think(d)
	if d.freeze != 0 or not d.pending_result.is_empty() or not d.cinematic.is_empty() or _queue.is_empty():
		return normal
	var own: Fighter = d.players[seat]
	var now := int(d.tick)
	if route_phase==2:
		# During the first native dash only suppress a NEW normal punch. Do not
		# erase any command already in the engine or suppress a skill/guard.
		if normal.get("attack",false) and not normal.get("skill",false):
			normal = normal.duplicate()
			normal.erase("attack")
		return normal
	if route_phase==4:
		return normal
	if route_phase not in [1,3]:
		return normal
	var can_begin := own.state==Fighter.State.FREE or (own.state==Fighter.State.BLOCK and own.lock==1 and not own.fallen)
	if route_phase==1 and now-guard_tick>11:
		_count_route("no_first_window")
		route_phase=0
		return normal
	if route_phase==3 and now-first_command>92:
		_count_route("second_expired")
		route_phase=0
		return normal
	if not can_begin or own.dash!=0 or not own.grounded or own.kind!=0 or own.spirit \
			or own.command!=0 or own.ttl!=0 or own.cooldown>1 or _route_reserved(normal):
		return normal
	var snap: Dictionary = _queue[0]
	var foe: Dictionary = snap.opponent
	if now-int(snap.tick)!=_reaction_frames() or int(foe.kind)!=2 or int(foe.y)!=own.y \
			or not bool(foe.dash_probe_ground):
		return normal
	if route_phase==1:
		var proof := first_lane(snap,own.x,now,source_start,route_mode=="roomy")
		if proof.is_empty():
			return normal
		if route_anchor.is_empty():
			route_anchor = {"tick":now,"source_tick":source_start,"gap":proof.gap,"remain":proof.remain}
		_count_route("first_ready")
		if route_mode=="shadow":
			route_phase=0
			return normal
		first_dir = int(proof.dir)
		first_x = own.x
		first_command = now
		route_phase=2
		_close("first_route_just_moves")
		return {"axis":first_dir,"burst":true}
	var aimed := _aim(now,11)
	if aimed.is_empty() or not bool(aimed.open):
		return normal
	var direction := signi(int(aimed.x)-own.x)
	if direction==0 or direction!=int(aimed.side):
		return normal
	var before_gap := direction*(int(aimed.x)-own.x)
	var end_x := clampi(own.x+70*direction,32,own.right_wall)
	var remaining := direction*(int(aimed.x)-end_x)
	if before_gap<=65:
		# Already in ordinary punch range; let stock take the opportunity.
		_count_route("ordinary_range")
		route_phase=0
		return normal
	if absi(end_x-own.x)!=70 or remaining<42 or remaining>61:
		# During this route, when the next forward dash would overshoot or stop
		# short, keep the old forward walk rather than spend another cooldown.
		if bool(normal.get("burst",false)) and signi(int(normal.get("axis",0)))==direction:
			_count_route("held_second_outside_range")
			return {"axis":direction}
		return normal
	_count_route("second_ready")
	route_phase=4
	second_command=now
	second_queue_seen=false
	_close("second_route_dash")
	current_attempt={"intent":now,"start":-1,"dir":direction,"x":own.x,"planned":true,
		"queued":false,"punch_start":-1,"first_active":-1,"hit":false,"blocked":false,
		"damage_received":0,"damage_before_punch":0,"damage_before_first_active":0}
	return {"axis":direction,"burst":true}


# Only delays and map bounds: successful guard never means enemy STUN.
func first_lane(snap: Dictionary, own_x: int, now: int, expected_start: int, roomy: bool) -> Dictionary:
	var e: Dictionary = snap.opponent
	if int(e.state)!=Fighter.State.ATTACK or int(e.move)!=8 or int(snap.tick)-int(e.age)+1!=expected_start:
		return {}
	var current_age := int(e.age)+now-int(snap.tick)
	var remaining := int(e.current.end)+1-current_age
	var signed_gap := int(e.x)-own_x
	var direction := signi(signed_gap)
	var endpoint := clampi(own_x+70*direction,32,int(snap.get("right_wall",608)))
	var end_gap := direction*(int(e.x)-endpoint)
	if direction==0 or absi(endpoint-own_x)!=70:
		return {}
	if roomy:
		if remaining<2 or end_gap<96:
			return {}
	elif remaining<8 or end_gap<66:
		return {}
	return {"dir":direction,"gap":absi(signed_gap),"remain":remaining,"end_gap":end_gap}


func record(d, hp_before: int) -> void:
	var queued_before := bool(current_attempt.get("queued",false))
	super.record(d,hp_before)
	if route_mode=="off" or d.matrix_pre.size()!=2:
		return
	var own: Fighter = d.players[seat]
	var hp_lost := hp_before-int(own.health)
	if route_phase==2:
		if hp_lost>0:
			_count_route("first_damage",hp_lost)
		if own.state in [Fighter.State.STUN,Fighter.State.KO,Fighter.State.DOWN]:
			_count_route("first_interrupted")
			route_phase=0
		elif d.tick-first_command==1:
			if int(d.matrix_pre[seat].state)==Fighter.State.DASH:
				_count_route("first_started")
			else:
				_count_route("first_not_started")
				route_phase=0
		elif d.tick-first_command>=7 and own.dash==0:
			_count_route("first_completed")
			_count_route("first_px",absi(own.x-first_x))
			route_phase=3
	elif route_phase==4:
		if not second_queue_seen and (queued_before or bool(current_attempt.get("queued",false))):
			second_queue_seen=true
			_count_route("second_punch_queued")
		var pre: Dictionary = d.matrix_pre[seat]
		if int(pre.state)==Fighter.State.ATTACK and int(pre.move)==1 and int(pre.age)==1:
			_count_route("second_punch_started")
			route_phase=0
		elif d.tick-second_command>9 or own.state in [Fighter.State.STUN,Fighter.State.KO,Fighter.State.DOWN]:
			_count_route("second_failed")
			route_phase=0
	if route_phase in [2,3,4] or _queue.is_empty():
		return
	for impact: Dictionary in d.impacts:
		if int(impact.source)==seat or int(impact.move)!=8 or not bool(impact.blocked) \
				or (not bool(impact.get("perfect",false)) and not route_accept_ordinary):
			continue
		_count_route("perfect_hits" if bool(impact.get("perfect",false)) else "ordinary_hits")
		var snap: Dictionary = _queue[0]
		var e: Dictionary = snap.opponent
		if int(e.kind)!=2 or int(e.move)!=8 or int(e.state)!=Fighter.State.ATTACK or absi(own.x-int(e.x))<136:
			continue
		_count_route("far_perfect" if bool(impact.get("perfect",false)) else "far_ordinary")
		route_phase=1
		guard_tick=d.tick
		source_start=int(snap.tick)-int(e.age)+1
		break


func _route_reserved(normal: Dictionary) -> bool:
	for key in ["attack","skill","ranged","jump"]:
		if bool(normal.get(key,false)):
			return true
	return false


func _count_route(key: String, n := 1) -> void:
	route_tallies[key]=int(route_tallies.get(key,0))+n
