extends "res://scripts/combat/projectile_counterdash_ai.gd"
## Optional ordinary/perfect block recovery punish and projectile jump.
## Only impact feedback from our own block; all enemy clock/position data is delayed.
var block_reply := false
var jump_projectile := false
var reply_epoch: Dictionary = {}
var extra: Dictionary = {}
var reply_walk_paid := 0
var reply_attack_tick := -1
var reply_attack_start := -1
var jump_shot := -1
var jump_input_tick := -1
var jewel_origin: Dictionary = {}


func think(d) -> Dictionary:
	route_accept_ordinary = block_reply
	var raw := super.think(d)
	if (not block_reply and not jump_projectile) or d.freeze!=0 or not d.cinematic.is_empty() \
			or not d.pending_result.is_empty() or not d.platforms.is_empty() or _queue.is_empty():
		return raw
	var own: Fighter = d.players[seat]
	if not own.grounded or not _recovery_role(own) or own.dash>0 or own.command!=0 or own.ttl!=0:
		return raw
	var now := int(d.tick)
	var can_move := own.state==Fighter.State.FREE or (own.state==Fighter.State.BLOCK and own.lock==1 and not own.fallen)
	if not can_move:
		return raw
	if block_reply and route_phase not in [2,4]:
		var reply := _check_reply(d,own,raw)
		if not reply.is_empty():
			if bool(reply.get("attack",false)):
				_count_extra("recovery_jab")
				reply_attack_tick=now
				reply_attack_start=-1
				reply_epoch={}
			else:
				_count_extra("recovery_step")
				reply_walk_paid+=1
				if bool(reply.get("step_only",false)):
					reply_epoch={}
				reply.erase("step_only")
			_stamp(now,"reply")
			return reply
	if jump_projectile and own.state==Fighter.State.FREE and not _protected_input(raw) \
			and not bool(raw.get("attack",false)) and not bool(raw.get("guard",false)) and not bool(raw.get("burst",false)) \
			and route_phase not in [1,2,4]:
		var look := _queue[0]
		var sky := jump_window(look, Vector2i(own.x,own.y), now)
		if not sky.is_empty() and int(sky.shot)!=jump_shot:
			jump_shot=int(sky.shot)
			jump_input_tick=now
			_count_extra("jump_attempt")
			_stamp(now,"jump")
			return {"jump":true}
	return raw


func _recovery_role(own: Fighter) -> bool:
	return own.kind==0 and not own.spirit


func _protected_input(raw: Dictionary) -> bool:
	for k in ["skill","jump","ranged","burst"]:
		if bool(raw.get(k,false)):
			return true
	return false


func _check_reply(d, own: Fighter, raw: Dictionary) -> Dictionary:
	if reply_epoch.is_empty() or _protected_input(raw):
		return {}
	var now := int(d.tick)
	if now-int(reply_epoch.tick)>17:
		reply_epoch={}
		return {}
	var snap: Dictionary = _queue[0]
	var e: Dictionary = snap.opponent
	if int(e.kind)!=2 or int(e.state)!=Fighter.State.ATTACK or int(e.move)!=int(reply_epoch.move) \
			or now-int(snap.tick)!=_reaction_frames() or not bool(e.dash_probe_ground) or int(e.y)!=own.y:
		return {}
	var observed_start := int(snap.tick)-int(e.age)+1
	if int(reply_epoch.start)<0:
		# A point-blank block may happen before the delayed queue even shows the
		# action. Bind only a later delayed sample consistent with that actual hit.
		var at_block := int(reply_epoch.tick)-observed_start+1
		if at_block<int(e.current.start) or at_block>=int(e.current.start)+int(e.current.active):
			return {}
		reply_epoch.start=observed_start
	if observed_start!=int(reply_epoch.start):
		return {}
	var predicted_own_x := own.x
	if own.state==Fighter.State.BLOCK:
		predicted_own_x=clampi(own.x+clampi(own.recoil,-6,6),32,own.right_wall)
	return reply_window(snap, predicted_own_x, now, int(own.moves[1].start), reply_walk_paid)


func reply_window(snap: Dictionary, own_x: int, now: int, jab_start: int, steps_paid: int) -> Dictionary:
	var e: Dictionary = snap.opponent
	var spec: Dictionary = e.current
	var m := int(e.move)
	var age := int(e.age)+now-int(snap.tick)
	if m not in [1,2,3,8]:
		return {}
	if m!=8 and age < int(spec.start)+int(spec.active):
		return {}
	var release := int(spec.end)+1
	if int(spec.get("link",0))>0:
		release=mini(release,int(spec.get("link_start",release)))
	var remain := release-age
	var signed_gap := int(e.x)-own_x
	var dir := signi(signed_gap)
	var gap := absi(signed_gap)
	if gap>=37 and gap<=62 and jab_start<remain:
		return {"attack":true}
	if gap>62 and gap<=68 and steps_paid<2:
		var need := ceili(float(gap-62)/3.0)
		if need+steps_paid<=2 and jab_start+need<remain:
			return {"axis":dir}
		if steps_paid==0 and remain>1:
			return {"axis":dir,"step_only":true}
	return {}


func jump_window(snap: Dictionary, mine: Vector2i, now: int) -> Dictionary:
	var e: Dictionary = snap.opponent
	var spec: Dictionary = e.current
	if now-int(snap.tick)!=_reaction_frames() or int(e.kind)!=2 or int(e.state)!=Fighter.State.ATTACK or int(e.move)!=8 \
			or not bool(e.projectile_ground) or bool(e.contact) or bool(spec.get("pierce",false)):
		return {}
	var face := int(e.projectile_face)
	var gap := face*(mine.x-int(e.x))
	if gap<112 or gap>265:
		return {}
	var age := int(e.age)+now-int(snap.tick)
	var start := int(spec.start)
	var stop := start+int(spec.active)
	var first := -1
	for dt in range(0,14):
		var a := age+dt
		if a<start or a>=stop:
			continue
		var center := int(e.x)+face*(24+(a-start)*16)
		if center-17>=mine.x+17 or center+18<=mine.x-17:
			continue
		if first<0:first=dt
		# Native ordinary jump: -14, then +1 vertical velocity per logical step.
		var bottom := mine.y-14*dt+floori(float(dt*(dt-1))/2.0)
		if bottom > int(e.y)-47:
			return {}
	if first < 4 or first>8:
		return {}
	return {"shot":int(snap.tick)-int(e.age)+1,"eta":first}


func record(d, hp_before: int) -> void:
	super.record(d,hp_before)
	if (not block_reply and not jump_projectile) or d.matrix_pre.size()!=2:
		return
	var pre: Dictionary=d.matrix_pre[seat]
	if jump_input_tick==d.tick-1 and not bool(pre.grounded):
		_count_extra("jump_started")
	if reply_attack_tick>0 and reply_attack_start<0 and d.tick<=reply_attack_tick+1 \
			and int(pre.state)==Fighter.State.ATTACK and int(pre.move)==1 and int(pre.age)==1:
		reply_attack_start=d.tick
		_count_extra("reply_started")
	for hit: Dictionary in d.impacts:
		if int(hit.source)==seat:
			if reply_attack_start>0 and d.tick-reply_attack_start<=5 and int(hit.move)==1:
				_count_extra("reply_blocked" if bool(hit.blocked) else "reply_hit")
				_count_extra("reply_damage",int(hit.get("matrix_damage",0)))
			continue
		if not bool(hit.blocked) or bool(hit.get("echo",false)) or int(hit.move) not in [1,2,3,8]:
			continue
		_count_extra("blocked_perfect" if bool(hit.perfect) else "blocked_normal")
		if not block_reply or _queue.is_empty():
			continue
		reply_epoch={"move":int(hit.move),"start":-1,"tick":d.tick}
		reply_walk_paid=0


func _stamp(tick: int, tag: String) -> void:
	if jewel_origin.is_empty():
		jewel_origin={"tick":tick,"tag":tag}


func _count_extra(key: String, n := 1) -> void:
	extra[key]=int(extra.get(key,0))+n
