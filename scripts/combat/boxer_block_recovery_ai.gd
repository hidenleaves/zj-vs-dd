extends "res://scripts/combat/block_recovery_ai.gd"
## Boxing jab: 5-frame startup, 57px strike, at most four 4px startup steps.
## A 6px geometric margin avoids treating the 90px rectangle ceiling as a hit.
var boxer_dash_intent: Dictionary = {}
var boxer_dash_live: Dictionary = {}

func _protected_input(raw: Dictionary) -> bool:
	return bool(raw.get("ultimate",false)) or super._protected_input(raw)

func _recovery_role(own: Fighter) -> bool:
	return own.kind==1 and not own.spirit

func reply_window(snap: Dictionary, own_x: int, now: int, jab_start: int, steps_paid: int) -> Dictionary:
	boxer_dash_intent={}
	var e: Dictionary=snap.opponent
	var spec: Dictionary=e.current
	var m:=int(e.move)
	var age:=int(e.age)+now-int(snap.tick)
	if m not in [1,2,3,8] or (m!=8 and age<int(spec.start)+int(spec.active)):
		return {}
	var release:=int(spec.end)+1
	if int(spec.get("link",0))>0:
		release=mini(release,int(spec.get("link_start",release)))
	var remain:=release-age
	var delta:=int(e.x)-own_x
	var dir:=signi(delta)
	var gap:=absi(delta)
	var max_gap:=57+17+4*(jab_start-1)-6
	if gap>=37 and gap<=max_gap and jab_start<remain:
		return {"attack":true}
	if gap>max_gap and gap<=max_gap+3 and steps_paid==0 and jab_start+1<remain:
		return {"axis":dir}
	# A normal dash needs seven logical movement frames. Catch the first legal jab
	# on the eighth; its contact comes seven plus jab_start from now.
	var end_x:=clampi(own_x+dir*70,32,int(snap.get("right_wall",608)))
	var after:=dir*(int(e.x)-end_x)
	if steps_paid==0 and gap>max_gap+3 and absi(end_x-own_x)==70 and after>=43 and after<=max_gap-2 and 7+jab_start<remain:
		boxer_dash_intent={"tick":now,"source":int(snap.tick)-int(e.age)+1,"move":m,"dir":dir}
		return {"axis":dir,"burst":true}
	return {}

func _check_reply(d, own: Fighter, raw: Dictionary) -> Dictionary:
	boxer_dash_intent={}
	var candidate:=super._check_reply(d,own,raw)
	if bool(candidate.get("burst",false)) and own.cooldown>1:
		boxer_dash_intent={}
		return {}
	return candidate

func think(d) -> Dictionary:
	boxer_dash_intent={}
	var raw:=super.think(d)
	if not boxer_dash_intent.is_empty() and bool(raw.get("burst",false)):
		boxer_dash_live=boxer_dash_intent.duplicate()
		reply_epoch={}
		_count_extra("boxer_recovery_dash")
		return raw
	if boxer_dash_live.is_empty() or d.freeze!=0:
		return raw
	var own: Fighter=d.players[seat]
	var now:=int(d.tick)
	if d.result!="" or d.pending_result!="" or not d.cinematic.is_empty() or 			now-int(boxer_dash_live.tick)>7 or not own.grounded or own.state!=Fighter.State.DASH:
		boxer_dash_live={}
		return raw
	if own.dash!=0:
		return raw
	var previous:=boxer_dash_live
	boxer_dash_live={}
	if _queue.is_empty() or own.command!=0 or own.ttl!=0 or _protected_input(raw) or bool(raw.get("guard",false)):
		return raw
	var s:=_queue[0]
	var e: Dictionary=s.opponent
	if now-int(s.tick)!=_reaction_frames() or int(e.kind)!=2 or int(e.state)!=Fighter.State.ATTACK or 			int(e.move)!=int(previous.move) or int(s.tick)-int(e.age)+1!=int(previous.source) or 			not bool(e.dash_probe_ground) or int(e.y)!=own.y or (int(e.x)-own.x)*int(previous.dir)<=0:
		return raw
	var reply:=reply_window(s,own.x,now,int(own.moves[1].start),2)
	if not bool(reply.get("attack",false)):
		return raw
	reply_attack_tick=now
	reply_attack_start=-1
	_count_extra("boxer_dash_jab")
	return {"attack":true}
