extends "res://scripts/combat/boxer_block_recovery_ai.gd"
## Opt-in only: fast perception, deliberately slower neutral choices, focused inputs.
var pressure_enabled := false
var pressure_reaction_frames := 1
var ultimate_policy: StringName = &"legacy"
var pressure_decision_min := 1
var pressure_decision_max := 2
var blocked_at := -999
var retreat_deadline := -1
var retreat_walk_until := -1
var reentry_until := -1
var last_wakeup := -1
var last_skill_key := -1
var last_tactic_tick := -1
var neutral_tick := -1
var last_ultimate_result: Dictionary = {}
var pressure_start_inputs:Dictionary = {}
var pressure_live_hits:Dictionary = {}


func _reaction_frames() -> int:
	return pressure_reaction_frames if pressure_enabled else super._reaction_frames()


func profile() -> Dictionary:
	var baseline := super.profile()
	if not pressure_enabled:
		return baseline
	var active := baseline.duplicate()
	active["aggression"] = 1.0
	active["decision_min"] = pressure_decision_min
	active["decision_max"] = pressure_decision_max
	active["reaction"] = pressure_reaction_frames
	return active


func _decision_interval(snapshot: Dictionary) -> int:
	if not pressure_enabled:
		return super._decision_interval(snapshot)
	return rng.randi_range(maxi(1,pressure_decision_min),maxi(pressure_decision_min,pressure_decision_max))


func _choose_action(snapshot: Dictionary, now_tick: int) -> StringName:
	if pressure_enabled:
		neutral_tick = now_tick
	return super._choose_action(snapshot,now_tick)


func _chain_input(snapshot: Dictionary) -> Dictionary:
	if pressure_enabled and int(snapshot.opponent.state) in [Fighter.State.DOWN,Fighter.State.RISE,Fighter.State.KO]:
		return {}
	return super._chain_input(snapshot)


func think(d) -> Dictionary:
	var before_reply := int(extra.get("recovery_jab",0))+int(extra.get("recovery_step",0))+int(extra.get("boxer_dash_jab",0))
	var raw := super.think(d)
	if not pressure_enabled and ultimate_policy==&"legacy":
		return raw
	if d==null or d.result!="" or d.pending_result!="" or not d.cinematic.is_empty() or _queue.is_empty():
		return raw
	var own: Fighter=d.players[seat]
	if own.kind!=1 or own.spirit or not d.platforms.is_empty():
		return raw
	var now:=int(d.tick)
	var snap:Dictionary=_queue[0]
	if now-int(snap.tick)!=_reaction_frames():
		return raw
	var target:Dictionary=snap.opponent
	var invulnerable := int(target.state) in [Fighter.State.DOWN,Fighter.State.RISE,Fighter.State.KO]
	if pressure_enabled and invulnerable and (bool(raw.get("attack",false)) or bool(raw.get("skill",false)) or bool(raw.get("ultimate",false))):
		raw={}
	if ultimate_policy==&"off" and bool(raw.get("ultimate",false)):
		raw={}
	if ultimate_policy==&"reward":
		if d.freeze!=0 or invulnerable:
			if bool(raw.get("ultimate",false)):
				raw={}
		else:
			raw=_ultimate(raw,own,snap,now)
	if not pressure_enabled or d.freeze!=0 or own.command!=0 or own.ttl!=0 or not own.grounded or 			own.dash>0 or own.state not in [Fighter.State.FREE,Fighter.State.GUARD]:
		return raw
	if int(extra.get("recovery_jab",0))+int(extra.get("recovery_step",0))+int(extra.get("boxer_dash_jab",0))!=before_reply:
		return raw
	var dir:=signi(int(target.x)-own.x)
	var gap:=absi(int(target.x)-own.x)
	if dir==0 or not bool(target.dash_probe_ground) or int(target.y)!=own.y:
		return raw
	if bool(raw.get("ultimate",false)) or bool(raw.get("skill",false)) or bool(raw.get("ranged",false)):
		return raw
	if now<=retreat_deadline and now>blocked_at:
		if bool(raw.get("guard",false)):
			return raw
		retreat_deadline=-1
		reentry_until=now+40
		_count_extra("pressure_block_retreats")
		pressure_start_inputs["retreat"]={"tick":now,"x":own.x,"dir":-dir}
		if own.cooldown<=1 and (own.x-32 if dir>0 else own.right_wall-own.x)>=48:
			_count_extra("pressure_backdashes")
			return {"axis":-dir,"burst":true}
		retreat_walk_until=now+3
	if now<retreat_walk_until and not bool(raw.get("guard",false)):
		return {"axis":-dir}
	if int(target.state) in [Fighter.State.DOWN,Fighter.State.RISE,Fighter.State.KO]:
		if int(target.state)==Fighter.State.KO:
			return {}
		var wake:=int(snap.tick)+maxi(1,int(target.lock))
		var remain:=wake-now
		if int(target.state)==Fighter.State.RISE and remain>=2 and remain<=int(own.moves[1].start) and gap>=38 and gap<=75 and wake!=last_wakeup and now!=last_tactic_tick:
			last_wakeup=wake
			last_tactic_tick=now
			_count_extra("pressure_wakeup_attacks")
			pressure_start_inputs["wakeup"]={"tick":now,"move":1}
			return {"attack":true}
		# Stay in striking distance, without feeding the command buffer during
		# an invulnerable down/rise period or blindly bursting across the target.
		return {"axis":dir} if gap>70 else {}
	if now<=reentry_until and now!=last_tactic_tick and not bool(raw.get("guard",false)):
		var enemy_age:=_project_age(snap,now)
		var in_recovery:=int(target.state)==Fighter.State.ATTACK and 			enemy_age>=int(target.current.get("start",1))+int(target.current.get("active",1))
		var release:=int(target.current.get("end",0))+1
		if int(target.current.get("link",0))>0:
			release=mini(release,int(target.current.get("link_start",release)))
		var remaining:=release-enemy_age
		var key:=int(snap.tick)-int(target.age)+1
		if in_recovery and own.energy>=50 and gap>=50 and gap<=96 and 				remaining>int(own.moves[4].start) and key!=last_skill_key:
			last_skill_key=key
			last_tactic_tick=now
			reentry_until=-1
			_count_extra("pressure_recovery_skills")
			pressure_start_inputs["skill"]={"tick":now,"move":4}
			return {"skill":true}
		if own.cooldown<=1 and gap>=116 and gap<=144 and 				(int(target.state)==Fighter.State.FREE or (in_recovery and remaining>=9)):
			reentry_until=-1
			last_tactic_tick=now
			_count_extra("pressure_reentries")
			pressure_start_inputs["reentry"]={"tick":now,"x":own.x,"dir":dir}
			return {"axis":dir,"burst":true}
	return raw


func _ultimate(raw: Dictionary, own: Fighter, snap: Dictionary, now: int) -> Dictionary:
	var intended:=bool(raw.get("ultimate",false))
	if ultimate_policy==&"off":
		return {} if intended else raw
	if ultimate_policy!=&"reward":
		return raw
	var eligible:=intended or (neutral_tick==now and own.energy==100 and 		not bool(raw.get("attack",false)) and not bool(raw.get("guard",false)) and not _protected_input(raw))
	if not eligible:
		return raw
	var rule=load("res://scripts/combat/boxer_ultimate_policy.gd")
	if rule==null:
		return {} if intended else raw
	var local:Dictionary={"kind":own.kind,"state":own.state,"energy":own.energy,"grounded":own.grounded,
		"x":own.x,"y":own.y,"face":own.face,"command":own.command,"ttl":own.ttl}
	last_ultimate_result=rule.decide(local,snap,now,_reaction_frames())
	if bool(last_ultimate_result.get("allow",false)):
		return {"skill":true,"ultimate":true}
	return {} if intended else raw


func record(d, hp_before: int) -> void:
	super.record(d,hp_before)
	if not pressure_enabled or d.matrix_pre.size()!=2:
		return
	var own: Fighter=d.players[seat]
	if own.kind!=1 or own.spirit:
		return
	var pre: Dictionary=d.matrix_pre[seat]
	for key: String in pressure_start_inputs.keys():
		var mark: Dictionary=pressure_start_inputs[key]
		if d.tick<=int(mark.tick):
			continue
		pressure_start_inputs.erase(key)
		if key in ["retreat","reentry"]:
			if (own.x-int(mark.x))*int(mark.dir)>0:
				_count_extra("pressure_"+key+"_moved")
			continue
		if int(pre.state)==Fighter.State.ATTACK and int(pre.move)==int(mark.move) and int(pre.age)==1:
			_count_extra("pressure_"+key+"_started")
			pressure_live_hits[key]={"tick":d.tick,"move":int(mark.move)}
	for key: String in pressure_live_hits.keys():
		var live: Dictionary=pressure_live_hits[key]
		if d.tick-int(live.tick)>24:
			pressure_live_hits.erase(key)
			continue
		if int(pre.state)!=Fighter.State.ATTACK or int(pre.move) not in ([4,9] if key=="skill" else [1]):
			pressure_live_hits.erase(key)
	for event: Dictionary in d.impacts:
		if int(event.source)==seat and not bool(event.get("echo",false)):
			for key: String in pressure_live_hits.keys():
				var live:Dictionary=pressure_live_hits[key]
				var attack_id:=int(event.move)
				if attack_id==int(live.move) or (key=="skill" and attack_id==9):
					_count_extra("pressure_"+key+("_blocked" if bool(event.blocked) else "_hit"))
					_count_extra("pressure_"+key+"_damage",int(event.get("matrix_damage",0)))
		if int(event.source)==seat and bool(event.blocked) and not bool(event.get("echo",false)) and d.tick!=blocked_at:
			blocked_at=d.tick
			retreat_deadline=d.tick+30
			retreat_walk_until=-1
