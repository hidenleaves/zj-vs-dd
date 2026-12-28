extends RefCounted
# Playback cues belong only to the optional HD presentation.
# Mirror the boot closest to the floor, accounting for one 3-unit stride.
const FLIP:=[10,9,7,7,7,6,5,4,2,1,0,21,20,7,7,7,6,5,4,2,1,0]
# Distinct push, flight and catch drawings for the hard pivot onto a rear toe.
# New input can always interrupt, including another change of direction.
const TOE:=[167,20,21,168,22,78,23,76]
static func run_id(slot:int)->int:
	if slot==167:return 19
	if slot==168:return 21
	return [24,21,23][slot-76] if slot in [76,77,78] else slot
const START:=[34,35,36]
const NEAR:=[38,39,51,52,53,43,44]
const FAR:=[47,48,49,50,51,52,53,43,44]
const TURN:=[54,56,57,58,64,-65,60,61,62,63]
var frame:=-1
var settle:=-1
var face:=1
var queue:Array=[]
var walking:=false
var phase:=0
# Independent reaction display state, sampled only on committed gameplay steps.
var response:=-1
var ward:=-1
var previous:=-1
var last_lock:=0
var span:=0
var guard_level:=0
var collapse:=-1
var loft:=-1
var contact_age:=-1
var lift_speed:=0
const BUCKLE:=[183,184,184,185,185,186,186,187,188,188,189,190,191,191,192,192,193,194]
const ROLL:=[195,196,197,198,199,201,202,203,204,205]
const STRAIN:=[176,177,177,177,178,178,179,179,179]
const THUNDER:=[222,222,221,223,225,225,224,224,226,226,226,226,224,224,225,223,220,219]
# Sentinel attachment is visual-only; the independent ape keeps its own clock.
var latch:=0
var guard_beats:=0
var ward_foot:=Vector2.ZERO
var ward_dir:=1
const ARMOR:=[-1,311,312,313,314,315,316,317,318]
const DISMISS:=[-1,322,321,320,319,316,317,318,318]
func _armor(p,holding:bool)->void:
	if holding or p.works.lightning>0:
		ward_foot=Vector2(p.x-p.face*32,p.y)
		ward_dir=p.face
		latch=mini(8,latch+1)
		guard_beats+=1
		ward=ARMOR[latch]
		if latch==8 and guard_beats>8:
			ward=323+((guard_beats-9)/3)%8
			if p.state==p.State.BLOCK:ward=325+mini(span,2)
		if p.works.lightning>0:
			latch=8
			ward=THUNDER[clampi(18-p.works.lightning,0,17)]
		return
	guard_beats=0
	latch=maxi(0,latch-1)
	ward=DISMISS[latch]
func _react(p)->void:
	response=-1
	ward=-1
	if p.kind!=8 or not Engine.has_meta(&"hd_action_sheets") or p.has_meta(&"intro_art"):
		previous=-1
		latch=0
		guard_beats=0
		collapse=-1
		loft=-1
		contact_age=-1
		guard_level=0
		return
	var last:=previous
	previous=p.state
	var hit_again:bool=p.state in [p.State.STUN,p.State.BLOCK] and p.lock>last_lock
	last_lock=p.lock
	span=span+1 if last==previous and not hit_again else 0
	var bracing:bool=p.state in [p.State.GUARD,p.State.BLOCK]
	_armor(p,bracing)
	var falling:bool=p.state in [p.State.DOWN,p.State.KO] or (p.state==p.State.STUN and p.fallen)
	if not falling:
		collapse=-1
		loft=-1
		contact_age=-1
	if p.state==p.State.GUARD:
		guard_level=mini(4,guard_level+1)
		response=[171,172,173,174,175][guard_level]
		if span>=5:response=331+((span-5)/3)%8
		return
	if p.state==p.State.BLOCK:
		guard_level=4
		response=STRAIN[mini(span,8)]
		return
	if guard_level>0 and p.state==p.State.FREE and p.grounded and not p.moving and not p.works.repairing():
		guard_level-=1
		response=[0,182,181,180][guard_level]
		return
	guard_level=0
	if p.state==p.State.RISE:
		response=ROLL[clampi(10-p.lock,0,9)]
		return
	if not falling:
		if p.state==p.State.STUN:
			if p.lock<=4 and not p.ko_held:response=clampi(235-p.lock,231,234)
			else:response=227+mini(span,3)
		return
	if not p.grounded:
		# Rise to the apex on an overbalanced body. Open the legs only on descent.
		if loft<0 or contact_age>=0:
			lift_speed=maxi(1,-p.vy)
			loft=0
			contact_age=-1
		else:loft+=1
		var phase:=mini(loft,clampi(roundi((p.vy+lift_speed)*5./lift_speed),0,9))
		response=207+phase
		return
	if loft>=0:
		contact_age+=1
		response=[217,218,194][mini(contact_age,2)]
		return
	if p.state==p.State.DOWN and collapse<0:collapse=BUCKLE.size()-1
	collapse=mini(BUCKLE.size()-1,collapse+1)
	response=BUCKLE[collapse]
# Air: physical vertical speed drives the arc; kick hands over to the weight-bearing
# version on the first *actual* support, including short drop-throughs and ledges.
const JUMP:=[235,236,237,237,238,238,239,239,239,240,240,240,241,241,241,242,242,243,244,244,244,244,245,245,245,245,246,246]
const KICK:=[247,248,297,249,250,251,251,252,252,252,253,254,255,256,256,257,257,258,258]
const STAND:=[275,276,277,278,278,279,279,279,279,279,278,280,281,282]
const DESCEND:=[259,260,291,292,293,262,264,265,266,267,268,269,270,0]
const SPRINT:=[300,301,271,272,273,274,284]
var touching:=-1
var aloft:=false
var stepped_off:=false
var sprinting:=false
var old_dir:=1
func _sky(p)->bool:
	if p.kind!=8 or not Engine.has_meta(&"hd_action_sheets") or p.has_meta(&"intro_art"):
		touching=-1
		aloft=false
		sprinting=false
		return false
	if p.state==p.State.DASH:
		sprinting=true
		old_dir=p.visual_facing
		aloft=not p.grounded
		touching=-1
		response=SPRINT[clampi(6-p.dash,0,6)]
		if aloft and p.dash<=1:response=244 if p.dash==1 else 245
		return true
	var kick:bool=p.state==p.State.ATTACK and p.move==6
	if p.state!=p.State.FREE and not kick:
		sprinting=false
		aloft=false
		touching=-1
		return false
	if not p.grounded:
		if not aloft:stepped_off=p.vy>=0
		aloft=true
		old_dir=p.visual_facing
		sprinting=false
		touching=-1
		response=JUMP[clampi(p.vy+13,0,JUMP.size()-1)]
		if stepped_off:response=245 if p.vy<5 else 246
		if kick:
			var k:=clampi(p.age-1,0,KICK.size()-1)
			response=KICK[k]
			if k>14 and p.vy<7:response=256
			if k>=17 and p.vy>=7:response=258
		return true
	if sprinting:
		sprinting=false
		if not p.moving and p.state==p.State.FREE and not p.works.repairing():
			face=old_dir
			queue.assign([299,286,287])
			if face!=p.visual_facing:queue.append_array(TURN)
		return false
	if kick and p.age<=14:
		response=STAND[p.age-1]
		touching=1
		aloft=false
		return true
	if aloft:
		touching=0
		aloft=false
	elif kick and touching<0:touching=1
	if p.moving or p.works.repairing():
		touching=-1
		return false
	if touching>=0:
		response=DESCEND[touching]
		touching+=1
		if touching>=DESCEND.size():touching=-1
		return true
	return false
# The brass palm becomes the visual origin of the third blow. Capture a
# world point at plant, then unweight the hand when the lead foot returns.
var palm_x:=0.
var planted:=false
var short_rail:=false
func _support(p)->void:
	if p.kind!=8 or not Engine.has_meta(&"hd_action_sheets") or p.has_meta(&"intro_art") or p.state!=p.State.ATTACK:
		planted=false
		short_rail=false
		return
	if p.move!=3 or p.age<3 or p.age>22:
		planted=false
	elif not planted:
		palm_x=p.x+p.face*clampi((p.aim_x-p.x)*p.face-40,0,4)
		planted=true
	if p.move!=7 or p.age<8:short_rail=false
	elif p.age<=13:short_rail=short_rail or (p.aim_x-p.x)*p.face<=48

func sample(p)->void:
	_support(p)
	_react(p)
	var flying:=_sky(p)
	if flying:
		frame=-1
		settle=-1
		walking=false
		queue.clear()
		return
	if not Engine.has_meta(&"hd_action_sheets") or p.kind!=8 or p.state!=p.State.FREE or not p.grounded or p.works.repairing() or p.has_meta(&"intro_art"):
		frame=-1
		settle=-1
		walking=false
		queue.clear()
		return
	if p.moving:
		settle=-1
		if not walking:
			queue=START.duplicate()
			phase=2
		elif face!=p.visual_facing and run_id(frame)>=12 and run_id(frame)<34:
			queue.clear()
			phase=FLIP[run_id(frame)-12]
			if phase==7:
				queue=TOE.duplicate()
				phase=12
		face=p.visual_facing
		walking=true
		if queue.is_empty():
			frame=12+phase
			phase=(phase+1)%22
		else:frame=queue.pop_front()
		return
	if walking:
		queue.clear()
		var t:=run_id(frame)-12
		if t in [22,23,24]:
			for j in range(frame-1,33,-1):queue.append(j)
		else:
			if t in [16,17,18,19]:
				if t<19:queue.append(68)
				queue.append_array([69,70,71,53,43,44])
			elif t in [5,6,7,8]:
				if t<8:queue.append(72)
				queue.append_array([73,48,49,74,75,43,44])
			elif t in [9,10,11,12,13,14,15]:
				if t==9:queue.append(22)
				if t<11:queue.append(23)
				if t<12:queue.append(46)
				queue.append_array(FAR)
			else:
				if t==20:queue.append(33)
				if t>=20:queue.append(12)
				if t==0 or t>=20:queue.append(13)
				if t in [2,3,4]:queue.append(37)
				queue.append_array(NEAR)
		if face!=p.visual_facing:queue.append_array(TURN)
		walking=false
	if queue.is_empty():
		if frame>=0:settle=48
		elif settle>=0:settle=(settle+1)%52
		face=p.visual_facing
		frame=-1
	else:frame=queue.pop_front()