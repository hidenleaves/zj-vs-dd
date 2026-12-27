extends "res://scripts/characters/base_rules.gd"
## All clocks here use playable ticks. The HUD percentage is derived from
## integer tenths of a point and never authorizes a move.
enum Phase { BAILU, AWAKENING, YELAN, RETURNING }
const POINT := 10
const CAP := 20 * POINT
const FLOWER_COST := 10 * POINT
const FINISH_DAMAGE := 20
const CUT_Y := -31
const CUT_HEIGHT := 16
const CROSS_GAP := 42
const HIT_GAIN := 6
const BLOCKED_GAIN := 4
const RECEIVE_GAIN := 5
const PARRY_GAIN := 3 * POINT
const NIGHT_TICKS := 720
const SHIFT_TICKS := 28
# Visual boundaries in the same cel sequence played forward or in reverse.
const NIGHT_CEL := 16
const RETURN_CEL := SHIFT_TICKS - NIGHT_CEL
# Handle meets the case here. Seven slow ticks later the robe turns red.
const DRAW_CUE := 9
const CHAIN := [1, 2, 3, 7, 10, 11]
const DAY_DAMAGE := [2, 1, 2, 1, 2, 2, 3]
const NIGHT_DAMAGE := [4, 4, 2, 5, 6, 8, 6]
const FLOWER := [1, 2, 1, 1, 1, 1, 3]
const SHADOW := [5, 3, 3, 3, 3, 3, 3, 7]
const FIRST_WINDOW := 3

static func configure(data: Dictionary) -> void:
	_profile(data, false)


static func _profile(data: Dictionary, night: bool, width:=640) -> void:
	var starts := [4,4,4,4,5,6] if night else [6,6,7,8,9,10]
	var gaps := [8,9,10,8,12] if night else [12,14,22,24,28]
	var stun := [14,15,17,16,22,23] if night else [16,18,14,12,14,18]
	var reach := [61,68,72,70,70,78] if night else [60,64,69,71,75,82]
	var push := [0,0,0,0,0,54] if night else [0,0,6,4,5,66]
	var damage := NIGHT_DAMAGE if night else DAY_DAMAGE
	for i in CHAIN.size():
		var last := i == CHAIN.size()-1
		var at: int = 0 if last else starts[i]+gaps[i]+1-starts[i+1]
		data[CHAIN[i]] = {start=starts[i], active=3, end=at+8 if not last else 28,
			damage=damage[i], stun=stun[i], push=push[i], reach=reach[i],
			link=0 if last else CHAIN[i+1], link_start=at, link_end=at+4, pause=4 if last else 2}
	data[6]={start=5,active=6,end=21,damage=damage[6],stun=16,push=18,reach=58,link=0,pause=3}
	if night:
		data[3].merge({hits=2,interval=4,active=7},true)
		data[10].launch=-6
		data[11].knockdown=true
		data[4]={start=6,active=45,end=64,damage=5,stun=12,push=61,reach=94,hits=8,interval=6,link=0,pause=3}
	else:
		data[4]={start=8,active=57,end=85,damage=1,stun=15,push=105,reach=62,hits=7,interval=9,link=0,pause=3}
	# Always expose metadata for controls and AI. Only Yelan may start these.
	data[5]={start=13,active=4,end=43,damage=FINISH_DAMAGE,stun=28,push=48,reach=width,link=0,pause=8,knockdown=true,cinematic=true}
	data[8]={start=10,active=23,end=39,damage=8,stun=16,push=9,reach=286,link=0,pause=4,cooldown=55}


static func reset(p) -> void:
	p.umbrella = {phase=Phase.BAILU,units=0,ticks=0,shift=0,walk=0,target_x=0,target_y=0,base_y=0,finish_damage=0,cut_hit=false}
	p.energy = 0


const BREAK_COST := 10*POINT

static func breaks_available(p) -> int:
	if p.umbrella.phase not in [Phase.BAILU,Phase.YELAN]:return 0
	return int(p.umbrella.units/BREAK_COST)


static func spend_break(p) -> void:
	# The night timer is independent. Ordinary moves still cost no points.
	_set_units(p,p.umbrella.units-BREAK_COST)


static func _set_units(p, value: int) -> void:
	p.umbrella.units = clampi(value,0,CAP)
	p.energy = p.umbrella.units * 100 / CAP


static func inherit_intent(p, previous:Dictionary) -> void:
	_set_units(p, int(previous.units) if previous.phase==Phase.BAILU else 0)


# One award per resolved contact, even when guard chip also costs life.
static func gain(p, amount:int) -> void:
	if p.umbrella.phase==Phase.BAILU and p.health>0:
		_set_units(p,p.umbrella.units+amount)


static func on_contact(p, blocked:bool) -> void:
	# Works can consume a strike on the puppet alone. Only a fighter's
	# contact (including perfect guard) permits the sword to cross.
	if p.move==5:p.umbrella.cut_hit=true
	gain(p, BLOCKED_GAIN if blocked else HIT_GAIN)


static func on_defense(p, perfect:bool) -> void:
	gain(p, PARRY_GAIN if perfect else RECEIVE_GAIN)


static func amount_text(units:int) -> String:
	var fraction:=units%POINT
	return str(units/POINT)+("."+str(fraction) if fraction else "")


static func changing(p) -> bool:
	var u: Dictionary = p.umbrella
	match u.phase:
		Phase.BAILU: return u.units>=CAP
		Phase.YELAN: return u.ticks<=0
	return true


static func tick(p) -> void:
	var u: Dictionary = p.umbrella
	if u.phase==Phase.YELAN:
		u.ticks=maxi(0,u.ticks-1)
	elif u.phase==Phase.AWAKENING or u.phase==Phase.RETURNING:
		u.shift+=1
		if u.shift==SHIFT_TICKS:
			var night: bool = u.phase==Phase.AWAKENING
			u.phase=Phase.YELAN if night else Phase.BAILU
			u.ticks=NIGHT_TICKS if night else 0
			u.shift=0
			u.walk=0
			u.finish_damage=0
			u.cut_hit=false
			p.rush_cooldown=0
			_set_units(p,CAP if night else 0)
			_profile(p.moves,night,p.right_wall+32)


# A held guard cannot defer a full gauge. Wait through hitstun and the last
# action already in progress. The shift grants frontal guard, never parry.
static func hold_shift(p) -> bool:
	if p.health<=0 or not p.grounded or not changing(p):return false
	var u: Dictionary = p.umbrella
	if u.phase in [Phase.BAILU,Phase.YELAN]:
		if u.phase==Phase.YELAN:
			_set_units(p,0)
			u.ticks=0
			u.phase=Phase.RETURNING
		else:
			u.phase=Phase.AWAKENING
		u.shift=0
	p.state=p.State.GUARD
	p.guard_window=0
	p.command=0
	p.ttl=0
	p.clear_parry()
	p.confirmed=false
	p.contact=false
	p.moving=false
	return true


static func can_start(p, id: int) -> bool:
	if changing(p) or not p.moves.has(id):return false
	var u: Dictionary = p.umbrella
	if u.phase==Phase.BAILU:
		return id not in [5,8] and (id!=4 or u.units>=FLOWER_COST)
	match id:
		5:return u.finish_damage==0
		8:return p.rush_cooldown==0
	return true


static func on_begin(p,id:int,_connected:bool) -> void:
	var u: Dictionary = p.umbrella
	if u.phase==Phase.BAILU:
		if id==4:_set_units(p,u.units-FLOWER_COST)
		return
	# One draw per night, even on a miss. Only the playable clock ends Yelan.
	if id==5:u.finish_damage=FINISH_DAMAGE
	if id==8:p.rush_cooldown=p.moves[8].cooldown
	if id==11:
		p.grounded=false
		p.vy=-4


# An early follow-up press commits the backstep before the next cut.
# The approach is a short weight transfer, never a chase after a retreating foe.
const STEP_BACK := {
	7:  {gap=84, limit=38, keep=12},
	10: {gap=92, limit=18, keep=4},
	11: {gap=99, limit=18, keep=2},
}
const STEP_IN := [2,3,2]
const STEP_END := [1,3,4,3,1]

static func _umbrella_step(p, spec:Dictionary) -> void:
	var u:Dictionary=p.umbrella
	if p.age==spec.start or (p.age==2 and not STEP_BACK.has(p.move)):
		u.erase("step_origin")
	if p.move==11 and p.confirmed:
		var finish:int=p.age-spec.start-spec.active
		if finish>=0 and finish<STEP_END.size():
			p.x=clampi(p.x-p.face*STEP_END[finish],32,p.right_wall)
		return
	var id:int=p.move
	var shifted:int=(u.get("step_origin",p.x)-p.x)*p.face
	if p.age>=spec.start:
		if not p.confirmed or p.command!=1 or not STEP_BACK.has(spec.link):return
		id=spec.link
		var earliest:int=spec.link_start-6 if id==7 else spec.start+spec.active+1
		if p.age<earliest:return
	elif not STEP_BACK.has(id):
		return
	elif p.age>=spec.start-STEP_IN.size():
		# At tip range the previous hit already pushed the target away.
		# Give back only our own step, never move ahead of the launch point.
		var remaining:int=(p.aim_x-p.x)*p.face-(STEP_BACK[id].gap-7)
		var release:=mini(shifted,maxi(remaining,shifted-STEP_BACK[id].keep))
		var forward:=clampi(release,0,STEP_IN[p.age-spec.start+STEP_IN.size()])
		p.x=clampi(p.x+p.face*forward,32,p.right_wall)
		return
	# A late input starts from rest too. Cap travel even if the foe walks in.
	var step:Dictionary=STEP_BACK[id]
	var room:=mini(step.gap-(p.aim_x-p.x)*p.face,step.limit-shifted)
	if room<=0:return
	if not u.has("step_origin"):u.step_origin=p.x
	var by:=mini(clampi(shifted+2,2,7),(room+1)/2)
	p.x=clampi(p.x-by*p.face,32,p.right_wall)


static func _cross(p) -> void:
	# Never teleport beyond a wall. A cornered opponent stays in front.
	var to: int = p.aim_x+p.face*42
	if to<32 or to>p.right_wall:return
	p.x=to
	p.face=-p.face


static func on_attack(p,spec:Dictionary) -> void:
	if p.move==4 and p.age==spec.start+FIRST_WINDOW and not p.confirmed:
		p.age=spec.end-9
		return
	if p.umbrella.phase==Phase.BAILU:
		_umbrella_step(p,spec)
		return
	if (p.move==1 or p.move==4) and p.age<=spec.start:
		var advance_by:=clampi((p.aim_x-p.x)*p.face-43,0,9 if p.move==4 else 5)
		p.x=clampi(p.x+advance_by*p.face,32,p.right_wall)
	elif p.move==7 and p.age==spec.start-1:
		var distance:int=(p.aim_x-p.x)*p.face
		if distance>0 and distance<=spec.reach and absi(p.aim_y-p.y)<42:
			_cross(p)


static func combo_hit(p, spec: Dictionary) -> Dictionary:
	var hit := spec.duplicate()
	if p.move==3:
		hit.damage=2 if p.hits==1 else 3
		return hit
	var night:bool=p.umbrella.phase==Phase.YELAN
	hit.damage=(SHADOW if night else FLOWER)[p.hits-1]
	if p.hits<spec.hits:
		hit.push=0
		hit.pause=2
	else:
		hit.pause=6
		hit.stun=23
		hit.knockdown=true
	return hit


# Resolve guard from the incoming side. Cross only once, after hit stop,
# using the defender's live position (including this tick's recoil).
static func _night_cut(p,b) -> void:
	if not p.contact:
		if p.age>=p.moves[5].start and p.x!=b.x:
			p.face=signi(b.x-p.x)
		return
	if not p.umbrella.cut_hit or p.age!=p.last_hit+1:return
	p.x=clampi(b.x+p.face*CROSS_GAP,32,p.right_wall)
	# At a wall, exchange the corner with the target instead of stacking bodies.
	if (p.x-b.x)*p.face<40:
		b.x=p.x-p.face*40


static func choreograph(p,b) -> void:
	if p.move==5:
		_night_cut(p,b)
		return
	if p.move!=4:return
	var u:Dictionary=p.umbrella
	u.target_x=b.x
	u.target_y=b.y
	if not p.confirmed or p.hits>=int(p.moves[4].hits):return
	var since:int=p.age-p.last_hit
	# Armor, pre-existing air protection and a missed follow-up all release
	# the capture; never keep steering a victim past the next valid contact.
	if b.state!=b.State.STUN or (p.hits==1 and b.juggled) or since>p.moves[4].interval:
		p.confirmed=false
		p.age=p.moves[4].end-9
		return
	if p.hits==1:u.base_y=b.y
	if u.phase==Phase.BAILU and p.hits>=2:
		var t:int=(p.hits-2)*p.moves[4].interval+since
		# An integer arc from the second contact to the seventh. The release
		# hands gravity and contact protection back to Fighter immediately.
		b.y=u.base_y-t*(48-t)*62/576
		b.vy=7 if t>=45 else 0
		b.grounded=false
		b.fallen=false
		b.juggled=false
		u.target_y=b.y
	elif u.phase==Phase.YELAN and since==3:
		_cross(p)


static func strike(p,spec:Dictionary) -> Rect2i:
	if p.move==5:
		return Rect2i(0,p.y+CUT_Y-CUT_HEIGHT/2,p.right_wall+32,CUT_HEIGHT)
	if p.move==8:
		return Rect2i(p.x+p.face*(30+(p.age-spec.start)*11)-14,p.y-51,28,42)
	if p.move==4:
		if p.hits==0 and p.age>=spec.start+FIRST_WINDOW:return Rect2i()
		if p.hits>0:
			if not p.confirmed or p.age-p.last_hit not in [0,spec.interval]:return Rect2i()
			return Rect2i(p.umbrella.target_x-20,p.umbrella.target_y-53,40,48)
	if p.move==11 and p.umbrella.phase==Phase.YELAN:
		return Rect2i(p.x if p.face>0 else p.x-spec.reach,p.y-60,spec.reach,84)
	return default_strike(p,spec)
