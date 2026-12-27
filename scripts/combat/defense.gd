extends RefCounted
## Shared by direct play, replays, room clients and the authority.
## No timers, real time, UI flags or device state enter this rule.
const COST := 50
const RADIUS := 96
const PROTECT := 18
const STAGGER := 7
const SHOVE := 36
const TURN_DELAY := 6

static func charges(p) -> int:
	if p.kind==7:
		return p.Moves.RULES.shenbaiye.breaks_available(p)
	return int(p.energy / COST)


static func eligible(d,i:int) -> bool:
	if not d.standard_rules or d.result!="" or d.pending_result!="" or d.finisher_left>0:return false
	if d.relay and d.relay.ready>0:return false
	var p=d.players[i]
	var a=d.players[1-i]
	if p.health<=0 or a.health<=0 or p.ko_held or a.ko_held:return false
	if p.state!=p.State.STUN or (p.lock<=0 and not p.fallen) or p.break_left>0:return false
	if p.break_stagger or charges(p)<1:return false
	return not (a.state==a.State.ATTACK and a.move==5 and a.confirmed and a.hits>0)


static func sample(d,i:int,input:Dictionary) -> void:
	var p=d.players[i]
	var down:=bool(input.get("burst",false))
	if down and not p.break_held and eligible(d,i):p.break_requested=true
	p.break_held=down


static func _release(d,i:int) -> void:
	var p=d.players[i]
	var enemy=d.players[1-i]
	if p.kind==7:p.Moves.RULES.shenbaiye.spend_break(p)
	else:p.energy-=COST
	p.clear_parry()
	p.command=0
	p.ttl=0
	p.guard_window=0
	p.lock=0
	p.recoil=0
	p.dash=0
	p.vy=0
	p.fallen=false
	p.juggled=false
	p.moving=false
	p.confirmed=false
	p.state=p.State.FREE
	p.control_history.clear()
	if p.works:p.works.order=0
	if enemy.works:enemy.works.spider.bound_until=0
	# An interrupted tether may not latch on again if a later hit causes stun.
	if enemy.state==enemy.State.ATTACK and enemy.move==4 and (enemy.kind==4 or enemy.kind==7):
		enemy.confirmed=false
		enemy.wave_parried=true
	p.break_at=d.tick
	p.break_origin=Vector2i(p.x,p.y)
	p.break_left=PROTECT


static func _repel(p,q) -> bool:
	if q.state in [q.State.DOWN,q.State.RISE,q.State.KO] or q.ko_held:return false
	if Vector2i(q.x-p.x,q.y-p.y).length_squared()>RADIUS*RADIUS:return false
	var sign_x:=1 if q.x>p.x or (q.x==p.x and p.face>0) else -1
	# Projectiles carried by a cast continue to advance. Do not turn a
	# defensive action into a dispel or rewind a fan, wave or companion.
	if q.state==q.State.ATTACK and q.age>=q.moves[q.move].start and (
			q.move==8 or (q.kind==5 and q.move==4) or (q.spirit and q.move==3)):
		q.x=clampi(q.x+sign_x*SHOVE,32,q.right_wall)
		return false
	q.interrupt_basic()
	q.dash=0
	q.lock=STAGGER+1 # advance() consumes tick zero below.
	q.break_stagger=true
	q.recoil=SHOVE*sign_x
	q.recoil_speed=6
	if q.works:q.works.order=0
	return true


static func commit(d,inputs:Array) -> void:
	var mask:=0
	for i in 2:
		var p=d.players[i]
		if p.break_requested and eligible(d,i):mask|=1<<i
		p.break_requested=false
		p.break_left=maxi(0,p.break_left-1)
	if mask==0:return
	# If two attacks trade, resolve both releases from the same snapshot.
	for i in 2:
		if mask & (1<<i):
			_release(d,i)
			inputs[i]={guard=false,guard_pressed=false}
	if mask==3:return
	var seat:=0 if mask==1 else 1
	if _repel(d.players[seat],d.players[1-seat]):
		inputs[1-seat]={guard=false,guard_pressed=false}


static func after_motion(p,q,input:Dictionary,old_face:int,was_guarded:bool) -> void:
	if p.state==p.State.ATTACK:p.break_left=0
	if p.state!=p.State.STUN:p.break_stagger=false
	if not input.guard or not p.grounded or p.state not in [p.State.GUARD,p.State.BLOCK]:
		p.guard_behind=0
		return
	if p.kind==7 and p.Moves.RULES.shenbaiye.changing(p):return
	var toward:int=old_face if q.x==p.x else (1 if q.x>p.x else -1)
	if input.guard_pressed or not was_guarded:
		p.guard_behind=0
		if p.face!=toward:
			p.face=toward
			if input.guard_pressed:p.guard_window=p.perfect_guard_frames()
		return
	# Recovery from BLOCK may have visited FREE this tick. Preserve the old
	# direction until six complete crossed ticks have actually elapsed.
	if old_face==toward:
		p.face=old_face
		p.guard_behind=0
	elif p.guard_behind<TURN_DELAY:
		p.face=old_face
		p.guard_behind+=1
	else:
		p.face=toward
		p.guard_window=0
		p.guard_behind=0
		p.clear_parry()
