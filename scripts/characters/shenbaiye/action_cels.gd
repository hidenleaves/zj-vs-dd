extends RefCounted
## Visual timeline. Every socket is in pixels relative to the heel, facing right.
## The combat sampler keeps using its original timing and first 64 cells.
const Rules=preload("res://scripts/characters/shenbaiye/rules.gd")
const GRIPS:=[
	Vector2(8,-42),Vector2(10,-40),Vector2(15,-48),Vector2(20,-41),
	Vector2(19,-35),Vector2(8,-39),Vector2(16,-59),Vector2(8,-42),
	Vector2(9,-28),Vector2(8,-32),Vector2(5,-33),Vector2(24,-40),
	Vector2(14,-36),Vector2(12,-46),Vector2(18,-42),Vector2(8,-41),
	Vector2(12,-30),Vector2(8,-29),Vector2(18,-37),Vector2(8,-30),
	Vector2(12,-24),Vector2(14,-42),Vector2(18,-58),Vector2(3,-43),
	Vector2(22,-33),Vector2(-6,-24),Vector2(12,-26),Vector2(15,-35),
	Vector2(1,-59),Vector2(0,-56),Vector2(12,-19),Vector2(12,-18),
	Vector2(10,-34),Vector2(10,-34),Vector2(9,-35),Vector2(11,-34),
	Vector2(14,-25),Vector2(13,-36),Vector2(11,-32),Vector2(13,-28),
	Vector2(10,-34),Vector2(11,-34),Vector2(9,-35),Vector2(11,-33),
	Vector2(13,-25),Vector2(14,-36),Vector2(10,-33),Vector2(13,-27),
	Vector2(6,-37),Vector2(9,-44),Vector2(9,-40),Vector2(16,-37),
	Vector2(-6,-29),Vector2(-14,-21),Vector2(8,-18),Vector2(-1,-26),
	Vector2(6,-36),Vector2(9,-43),Vector2(9,-37),Vector2(17,-36),
	Vector2(-7,-29),Vector2(-15,-20),Vector2(8,-18),Vector2(0,-26),
	# White and red rests, strides, opening cuts, closing cuts, dance.
	Vector2(3,-37),Vector2(3,-39),Vector2(3,-39),Vector2(2,-39),
	Vector2(3,-39),Vector2(4,-39),Vector2(4,-37),Vector2(3,-37),
	Vector2(-6,-24),Vector2(-6,-26),Vector2(-4,-32),Vector2(-1,-36),
	Vector2(0,-37),Vector2(-5,-31),Vector2(-8,-24),Vector2(-7,-23),
	Vector2(8,-35),Vector2(11,-33),Vector2(12,-37),Vector2(11,-37),
	Vector2(9,-36),Vector2(12,-33),Vector2(14,-37),Vector2(11,-37),
	Vector2(13,-27),Vector2(12,-27),Vector2(15,-30),Vector2(14,-27),
	Vector2(15,-26),Vector2(13,-27),Vector2(15,-32),Vector2(18,-28),
	Vector2(9,-36),Vector2(10,-36),Vector2(21,-39),Vector2(16,-37),
	Vector2(7,-32),Vector2(13,-35),Vector2(16,-61),Vector2(15,-32),
	Vector2(11,-28),Vector2(13,-18),Vector2(27,-11),Vector2(12,-29),
	Vector2(9,-29),Vector2(-3,-24),Vector2(25,-28),Vector2(9,-32),
	Vector2(10,-26),Vector2(16,-32),Vector2(22,-34),Vector2(18,-34),
	Vector2(10,-25),Vector2(8,-38),Vector2(10,-61),Vector2(2,-62),
	Vector2(6,-35),Vector2(-14,-44),Vector2(21,-37),Vector2(10,-26),
	Vector2(13,-30),Vector2(19,-23),Vector2(27,-14),Vector2(14,-31),
	Vector2(6,-35),Vector2(17,-40),Vector2(18,-39),Vector2(6,-50),
	Vector2(8,-32),Vector2(6,-37),Vector2(17,-39),Vector2(19,-31),
	Vector2(9,-24),Vector2(8,-35),Vector2(9,-62),Vector2(11,-59),
	Vector2(10,-59),Vector2(14,-24),Vector2(6,-7),Vector2(-5,-19),
	Vector2(6,-39),Vector2(17,-56),Vector2(18,-39),Vector2(10,-57),
	Vector2(18,-41),Vector2(10,-45),Vector2(15,-44),Vector2(12,-42),
	Vector2(8,-29),Vector2(19,-30),Vector2(20,-45),Vector2(12,-55),
	Vector2(-11,-61),Vector2(25,-30),Vector2(15,-27),Vector2(11,-24),
	# Facing the opponent while retreating, then yielding under impact.
	Vector2(-11,-39),Vector2(-8,-37),Vector2(-11,-39),Vector2(-11,-38),
	Vector2(-10,-39),Vector2(-8,-37),Vector2(-11,-39),Vector2(-11,-38),
	Vector2(19,-33),Vector2(21,-32),Vector2(22,-35),Vector2(18,-33),
	Vector2(22,-32),Vector2(20,-32),Vector2(22,-36),Vector2(20,-33),
	Vector2(-2,-40),Vector2(2,-34),Vector2(7,-23),Vector2(5,-14),
	Vector2(6,-16),Vector2(6,-22),Vector2(-2,-41),Vector2(3,-34),
	Vector2(8,-23),Vector2(7,-15),Vector2(6,-17),Vector2(9,-25)
]
const DASH := [[96,100,4,4,100,103,96],[104,108,52,45,108,111,104]]
const BACK_DASH := [[225,226,230,230,229,228,225],[233,234,238,238,237,236,233]]
const JUMP := [[100,101,7,102,6,97,103],[108,109,55,110,54,105,111]]
const STAGGER := [[10,116,10,117,72],[58,124,58,125,84]]
# Pose cues are measured relative to the first active tick. Accelerate into
# contact and linger after it. A short string recovers before the next load.
const DAY := [
	[-6,160,-4,161,-2,67,0,162,2,163,4,68,6,164,9,65,13,128],
	[-6,164,-4,165,-2,66,0,166,2,70,3,66,4,167,6,68,8,164,12,128],
	[-7,68,-5,168,-2,169,0,170,3,169,5,171,8,76,11,172,14,65,17,128],
	[-8,172,-6,73,-4,173,-2,74,-1,165,0,174,3,75,4,163,5,175,8,72,11,192,14,128],
	[-9,192,-6,165,-4,193,-2,75,0,194,3,195,5,77,8,76,12,196,16,128],
	[-10,196,-8,64,-6,197,-3,66,-1,67,0,198,3,199,6,76,9,65,12,208,16,128]
]
const NIGHT := [
	[-4,176,-2,177,0,178,2,179,4,180,6,81,9,136],
	[-4,180,-2,181,-1,218,0,182,2,183,4,87,6,184,9,136],
	# Stay low from the linked windup into the pommel strike. The next cut
	# opens the elbow from this lunge instead of popping back to a tall guard.
	[-4,184,0,185,2,82,4,186,6,187,8,188,11,136],
	[-4,188,-2,189,0,190,2,189,4,191,6,200,9,136],
	[-5,200,-3,201,-2,218,-1,219,0,202,3,203,5,204,8,87,11,136],
	[-6,87,-5,204,-3,218,-2,178,-1,205,0,206,3,207,5,95,8,84,11,216,15,136]
]
# Release at 209. A broad turn, a lifted knee and a faster second turn
# follow the orbit, then the palm lowers to catch the handle at 208.
const FLOWER := [1,160,3,65,5,66,8,209,13,16,15,210,19,211,23,212,27,213,
	31,214,35,22,38,18,41,70,44,209,47,210,50,211,53,212,56,213,59,214,
	62,215,65,77,68,78,71,76,74,208]
const SHADOW := [[178,179,181],[218,182,85],[186,180,188],[190,189,191],
	[217,218,85],[178,179,218],[202,204,218],[205,206,207]]
const FINISH := [-13,216,-10,80,-7,184,-5,181,-3,218,-1,217,0,221,3,190,5,189,8,187,11,191,14,222,20,223,26,136]
const MOON := [-10,216,-7,184,-5,181,-3,219,-1,218,0,217,3,179,6,187,9,222,14,223,19,136]

static func _cel(cues:Array,t:int)->int:
	for i in range(cues.size()-2,-1,-2):
		if t>=cues[i]:return cues[i+1]
	return cues[1]

# Only the idle clock drives the hand gesture and its butterfly.
var rest:=0
var brake:=0
var previous_x:=0
var backwards:=false
var reversing:=false
var gesture:=0.
var last_state:=-1
var state_age:=0
var run_age:=0
var settle:=0
var last_ground:=true
var previous_lock:=0
var lowering_guard:=false
var fall_age:=-1

func sample(p,m,base:int)->int:
	var red:=int(m.night)
	var braced:bool=last_state==p.State.BLOCK
	var changed:bool=p.state!=last_state or (p.lock>previous_lock and p.state in [p.State.STUN,p.State.BLOCK])
	if changed:lowering_guard=p.state==p.State.FREE and last_state in [p.State.GUARD,p.State.BLOCK]
	state_age=0 if changed else state_age+1
	if p.grounded and not last_ground:settle=5
	elif p.state==p.State.FREE and last_state==p.State.DASH:settle=3
	elif settle>0:settle-=1
	last_ground=p.grounded
	last_state=p.state
	previous_lock=p.lock
	var stepping:bool=p.moving and p.grounded and p.state==p.State.FREE
	if (stepping or p.state==p.State.DASH) and p.x!=previous_x:
		var away:bool=(p.x-previous_x)*p.face<0
		if away!=backwards:
			reversing=run_age>0
			run_age=0
		backwards=away
	if not stepping:reversing=false
	if stepping:
		brake=0
	elif run_age>3 and p.grounded and p.state==p.State.FREE:
		brake=5
	else:brake=maxi(brake-1,0)
	previous_x=p.x
	run_age=run_age+1 if stepping else 0
	var resting:bool=not stepping and p.grounded and p.state==p.State.FREE and not settle and not brake
	rest=(rest+1)%156 if resting else 0
	gesture=smoothstep(43.,74.,rest)*(1.-smoothstep(90.,124.,rest))
	# A launched fighter only starts folding towards the floor after landing.
	# Carry the motion across stun/KO into DOWN, without advancing the clock.
	var knocked:bool=p.state==p.State.STUN and p.fallen and not p.ko_held
	var falling:bool=p.grounded and (p.state==p.State.DOWN or
			(p.state==p.State.KO and state_age>=6) or (knocked and p.lock<=12))
	fall_age=mini(fall_age+1,14) if falling else -1
	if m.transition>=0:return base
	if falling:
		return 240+red*6+_cel([0,0,4,1,7,2,10,4,13,3],fall_age)
	match p.state:
		p.State.ATTACK:return _attack(p,m,base)
		p.State.DASH:return (BACK_DASH if backwards else DASH)[red][clampi(6-p.dash,0,6)]
		p.State.FREE:
			if not p.grounded:
				var step:=0 if p.vy< -11 else 1 if p.vy< -7 else 2 if p.vy< -3 else 3 if p.vy<=2 else 4 if p.vy<=6 else 5 if p.vy<11 else 6
				return JUMP[red][step]
			# The rearward step carries the fist at the shoulder. Keep that
			# grip through the brake and backward dash instead of reaching out.
			if backwards and (brake>0 or (settle>0 and run_age>0)):
				return (222 if maxi(brake,settle)>2 else 216) if red else (130 if maxi(brake,settle)>2 else 129)
			if settle>0:return (103 if settle>2 else 96)+red*8
			if brake>0:return (191 if brake>2 else 216) if red else (171 if brake>2 else 160)
			if run_age:
				if red and reversing and run_age==1:return 191
				if red and backwards and run_age==2:return 191
				if run_age==1 or (backwards and run_age==2):return 216 if red else 129
				if run_age==2:return 188 if red else 161
				var k:=((run_age-3)*8/(16 if red else 20))%8
				return (224 if backwards else 144)+red*8+k
			if red and lowering_guard and state_age<4:return 139 if state_age<2 else 138
			var phase:=_cel([0,0,33,1,51,2,62,3,79,4,94,5,106,6,118,7,140,0],rest)
			return 128+red*8+phase
		p.State.GUARD:
			# Recovering from a block already ends on 122. Only lift the blade
			# from rest on a fresh guard, never replay that pickup under pressure.
			if red and state_age==0 and not braced:return 138
			if state_age<3:return 114+red*8
			return base
		p.State.BLOCK:
			if state_age<2:return base
			return (115 if p.lock>2 else 114)+red*8
		p.State.STUN:
			if knocked and p.grounded:return base if state_age<3 else 116+red*8
			if not p.grounded or p.fallen:return base if state_age<3 else 117+red*8
			return STAGGER[red][mini(state_age/3,4)]
		p.State.KO:
			if state_age<3 or p.grounded:return 116+red*8
			if state_age<7:return 117+red*8
		p.State.RISE:
			if p.lock>=3:return 240+red*6+(4 if p.lock>=8 else 2 if p.lock>=6 else 5)
			return 119+red*8
	return base

func _attack(p,m,base:int)->int:
	var t:int=p.age
	var spec:Dictionary=p.moves[p.move]
	var d:int=t-spec.start
	if p.move==6:
		if m.night:
			return 87 if d< -3 else 92 if d< -1 else 93 if d<0 else 85 if d<2 else 29 if d<5 else 94 if d<8 else 110 if d<12 else 111
		return 101 if d< -2 else 7 if d<0 else 22 if d<4 else 102 if d<8 else 97 if d<12 else 103
	if p.move==4:
		if t>=spec.end-9:
			if not p.confirmed and t<spec.end-6:
				# A blocked opener never releases the umbrella or enters
				# the last diving strike. Draw back from the opening pose.
				return (179 if t<56 else 187) if m.night else (66 if t<78 else 65)
			if not m.night:return 208 if t<80 else 160 if t<83 else 128
			return 84 if t<58 else 216 if t<61 else 136
		if not m.night:return _cel(FLOWER,t)
		if d<0:return 216 if d< -3 else 177
		var phase:=mini(d,47)
		if phase==41:return 178
		return SHADOW[phase/6][phase%6/2]
	if p.move==5:return _cel(FINISH,d)
	if p.move==8:return _cel(MOON,d)
	var i:=Rules.CHAIN.find(p.move)
	if i<0:return base
	if not m.night and d>=8 and p.command!=1 and i in [2,3,4]:
		return 160 if d<12 else 128
	return _cel((NIGHT if m.night else DAY)[i],d)
