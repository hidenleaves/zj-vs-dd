extends RefCounted
## All directions are measured clockwise from up, before facing is applied.
## Shaft axis points from heel to tip. The folded scabbard extends from mouth
## to ferrule in the opposite direction. No resources or timing are written.
const LENGTH := 58.
const PIVOT := .79
const BLADE := LENGTH*PIVOT
const GUARD := LENGTH*(PIVOT-.60)
const Canopy=preload("res://scripts/characters/shenbaiye/umbrella_pose.gd")
const MOUTH := .16
const SEATED := GUARD+1.05
# The closed umbrella is this very scabbard. Match both endpoints on
# the switch frame, including the guard's clearance from the lip.
const SCABBARD := (Canopy.ROD-SEATED)/(1.-MOUTH)
var _swing:=0.
var _case_speed:=0.
var _carry:=0.
var _old_hip:=Vector2.ZERO
var _last_bash:=false
var _run_depth:=0.
var _settling:=0
# Waist seam on each travel drawing. The mouth sits on the belt; only
# the far end of the case trails the change in weight.
const FRONT_HIP := [Vector2(-2,-24),Vector2(-3,-24),Vector2(-2,-27),Vector2(-1,-25),
	Vector2(-2,-24),Vector2(-3,-25),Vector2(-2,-28),Vector2(-1,-25)]
const BACK_HIP := [Vector2(-5,-26),Vector2(-5,-25),Vector2(-4,-28),Vector2(-6,-26),
	Vector2(-6,-25),Vector2(-5,-25),Vector2(-4,-29),Vector2(-5,-27)]
# Lead-in, last preparation, contact, follow-through, link. Each cut has
# its own plane. The scabbard hits on 3, the sword four ticks later.
const CUTS := {
	1:[1.94,1.03,1.51,2.12,1.92],
	2:[1.92,1.92,1.41,.66,.35],
	7:[1.78,1.51,1.57,1.72,2.06],
	10:[2.06,1.96,1.41,.48,.19],
	11:[.19,.48,1.58,2.40,2.16],
	6:[1.75,.68,1.85,2.30,1.93],
	8:[1.87,.81,1.57,1.95,1.82],
	5:[1.94,1.08,1.51,1.61,1.82],
}
const BEATS := [1.54,1.36,1.69,1.53,1.28,1.58,1.28,1.83]
const ROLLS := [1.76,.55,2.22,1.88,.56,1.94,.42,2.34]
var direction:=1.98
var mouth:=Vector2(0,-29)
var sheath_angle:=1.03
var sheath_span:=SCABBARD
var sheathed:=false
var cross:=0.
var punch:=0.
var previous_hand:=Vector2.ZERO
var initialized:=false
var exposed:=1.
var projection:=1.
var shift_front:=false

func _cut(p)->float:
	var t:int=p.age
	var d:int=t-p.moves[p.move].start
	if p.move==3:
		if d<0:return lerpf(.47,.16,smoothstep(1.,4.,t))
		if d<=4:return [.16,.62,.88,1.18,1.56][d]
		return lerpf(1.55,1.82,smoothstep(5.,10.,d))
	if p.move==4:
		if d<0:return lerpf(1.92,1.02,smoothstep(1.,5.,t))
		if d>=45:return lerpf(2.34,1.98,smoothstep(46.,57.,d))
		var beat:int=d/6
		var phase:int=d%6
		if phase<=3:return lerpf(BEATS[beat],ROLLS[beat],smoothstep(0.,3.,phase))
		return lerpf(ROLLS[beat],BEATS[beat+1],smoothstep(3.,6.,phase))
	var key:Array=CUTS[p.move]
	if d< -2:return lerpf(key[0],key[1],smoothstep(1.,maxf(2.,p.moves[p.move].start-2.),t))
	if d<=0:return lerpf(key[1],key[2],smoothstep(-2.,0.,d))
	if d<=3:return lerpf(key[2],key[3],smoothstep(0.,3.,d))
	var release:=lerpf(key[3],key[4],smoothstep(3.,6.,d))
	return lerpf(release,1.98,smoothstep(7.,15.,d))

func sample(p,m,hand:Vector2)->void:
	var floor_y:float=maxf(0.,p.support_y-p.y)
	var guarding:bool=p.state in [p.State.GUARD,p.State.BLOCK]
	var thrust:bool=p.state==p.State.ATTACK and p.move==3
	var down:bool=p.state==p.State.DOWN
	var target:float=m.angle
	var last_reach:=GUARD+(BLADE-GUARD)*projection
	exposed=1.
	projection=1.
	sheathed=false
	shift_front=false
	var stride:bool=p.state==p.State.FREE and p.grounded and p.moving
	var braking:bool=p.state==p.State.FREE and p.grounded and m.actions.brake>0
	var retreat:bool=m.actions.backwards
	var stride_phase:float=(m.actions.run_age-3)*PI/4.
	if stride or braking:_settling=3
	elif p.state!=p.State.FREE or not p.grounded:_settling=0
	else:_settling=maxi(0,_settling-1)
	if not stride and not braking:_run_depth=0.
	if m.transition>=9 and m.frame in m.TURN:
		_draw_blade(m.transition,hand)
		previous_hand=hand
		initialized=true
		return
	if p.state==p.State.ATTACK:
		target=_cut(p)
	elif guarding:
		target=.71 if p.state==p.State.GUARD else .57+.18*smoothstep(0.,6.,p.lock)
	elif m.frame>=240:
		target=1.57
	elif p.state in [p.State.STUN,p.State.KO]:
		target=1.98-.36*sin(m.actions.state_age*.28)
	elif stride or braking:
		# The sword is carried slightly outside the running leg. Its tip
		# clears the ground going forward and guards the shoulder going back.
		# Steer the tip, not the angle: compensate for wrist travel on landing.
		var depth:=.11 if retreat else .19
		_run_depth=move_toward(_run_depth,depth if stride else 0.,.04)
		projection=1.-_run_depth
		var tip_y:=(-53. if retreat else -17.)+1.7*cos(stride_phase-.6)
		var reach:=GUARD+(BLADE-GUARD)*projection
		var carry_angle:=acos(clampf((hand.y-tip_y)/reach,-1.,1.))
		target=lerpf(target,carry_angle,float(m.actions.brake)/6.) if braking else carry_angle
	elif p.state==p.State.FREE and p.grounded:
		target-=.75*m.actions.gesture
	# A swinging sword carries momentum. Resolve the new wrist position
	# around the old tip, then allow the forearm to lead the cut.
	if initialized and not down:
		var last_tip:=previous_hand+Vector2.UP.rotated(direction)*(last_reach if _settling else BLADE)
		var correction:=angle_difference(direction,(last_tip-hand).angle()+PI*.5)
		var strike:bool=p.state==p.State.ATTACK
		var wrist:=clampf(correction,-.32,.32)
		var commanded:=target-direction
		if strike:
			# The cutting plane must be reached on contact. Reaction to
			# the wrist is strongest between strikes and for the heavy drop.
			var phase:int=p.age-p.moves[p.move].start
			var contact:bool=phase==0 or (thrust and phase==4) or (p.move==4 and phase>0 and phase%6==0)
			var wanted:=clampf(commanded,-.53,.53)
			var inertial:=.45*_swing+.55*wanted+.48*wrist
			var step:=lerpf(inertial,wanted,.92 if contact else .49)
			if thrust and phase>=1 and phase<=4:step=wanted
			if p.move==6 and phase==-1:step=1.43-direction
			if p.move==11 and phase in [-3,-2,-1,0]:
				# Start the drop while the knee is still up. The blade meets
				# the floor plane as the last palm drawing lands, not after.
				step=clampf([.43,.72,1.16,1.59][phase+3]-direction,-.5,.55)
			_swing=clampf(step,-.57,.57)
		else:
			if _settling>0:
				# A restrained turn when changing direction. The wrist absorbs
				# the two-frame stride cels without bouncing the point twice.
				_swing=clampf(.23*_swing+.52*commanded+.43*wrist,-.153,.153)
			else:
				var rate:=.42 if guarding else .29
				_swing=clampf(.42*_swing+.43*commanded+.39*wrist,-rate,rate)
		# Bound endpoint travel as well as angular velocity. An abrupt
		# change of wrist position can otherwise add a second full sweep.
		var radius:=hand.distance_to(last_tip)
		var allowance:=acos(clampf((radius*radius+BLADE*BLADE-30.*30.)/(2.*maxf(radius,1.)*BLADE),-1.,1.))
		_swing=clampf(_swing,correction-allowance,correction+allowance)
		if _settling>0:
			# Enter and exit the high guard over several ticks. A newly
			# raised wrist must not add another step to the tip in one frame.
			var reach:=GUARD+(BLADE-GUARD)*projection
			var tip_y:=hand.y-cos(direction+_swing)*reach
			var bounded:=clampf(tip_y,last_tip.y-7.,last_tip.y+7.)
			_swing=acos(clampf((hand.y-bounded)/reach,-1.,1.))-direction
		direction=clampf(direction+_swing,.0,2.64)
	else:
		direction=target
		_swing=0.
	previous_hand=hand
	initialized=true
	var room:=maxf(0.,floor_y-hand.y-2.5)
	direction=maxf(direction,acos(clampf(room/(LENGTH-BLADE),0.,1.)))
	var limit:=PI*.5+asin(minf(1.,room/BLADE))
	if direction>limit:
		direction=limit
		_swing=minf(0.,_swing)
	if down:direction=1.57
	# The sheath transfers from the rear hip to the other hand for a
	# crossed guard or the first half of cut three, then travels back.
	cross=move_toward(cross,1. if guarding else 0.,.25)
	# Strike on step four, linger on the knuckles, pull back on ten.
	# Transfer at a bounded rate instead of flipping its weight in one frame.
	var extend:=0.
	if thrust:extend=clampf(p.age/4.,0.,1.)*(1.-clampf((p.age-5.)/5.,0.,1.))
	punch=move_toward(punch,extend,.25)
	var carry:=maxf(punch,cross)
	var hip:=_belt(m.frame)
	var rest:=1.03
	if down:rest=1.55
	elif p.state==p.State.DASH:rest=1.42
	elif not p.grounded:rest=1.13-.012*p.vy
	elif p.state==p.State.ATTACK:rest=1.13+.1*sin(.34*p.age)
	elif stride:rest=(1.08 if retreat else 1.29)+.034*sin(stride_phase-.85)
	var bash:=thrust or (_last_bash and not guarding and carry>0.)
	var socket:=Vector2(12.+2.*punch,-37.) if bash else hand+Vector2(-4,-7)
	mouth=hip.lerp(socket,carry)
	if carry>0. or _carry>0.:
		# Rotate through depth around the forearm. Only the projection
		# shortens as the end passes behind her, never the actual case.
		var aim:float=lerpf(1.04,-1.43 if bash else -.96,carry)
		sheath_angle=move_toward(sheath_angle,aim,.66)
		_case_speed=0.
	else:
		var hip_lift:=clampf((hip.y-_old_hip.y)*.017,-.09,.09)
		_case_speed=clampf(_case_speed*.52+.31*(rest-sheath_angle)+hip_lift,-.18,.18)
		sheath_angle+=_case_speed
	var turn:=sin(PI*carry)
	sheath_span=SCABBARD*sqrt(1.-.60*turn*turn)
	var clearance:=maxf(0.,floor_y-mouth.y-3.5)
	if carry==0.:
		var min_angle:=acos(minf(1.,clearance/(SCABBARD*(1.-MOUTH))))
		if sheath_angle<min_angle:
			sheath_angle=min_angle
			_case_speed=maxf(_case_speed,0.)
	elif cos(sheath_angle)>.02:
		sheath_span=minf(sheath_span,clearance/((1.-MOUTH)*cos(sheath_angle)))
	shift_front=carry>=.42
	_carry=carry
	_old_hip=hip
	_last_bash=bash

func _belt(frame:int)->Vector2:
	if frame>=240:
		return [Vector2(-6,-26),Vector2(-6,-22),Vector2(-6,-16),Vector2(-8,-9),Vector2(-7,-13),Vector2(-4,-16)][(frame-240)%6]
	if frame>=232:return BACK_HIP[frame-232]
	if frame>=224:return Vector2(-6,-25)
	if frame>=152 and frame<=159:return FRONT_HIP[frame-152]
	match frame:
		206,207,190:return Vector2(-1,-18)
		189,217,221:return Vector2(-2,-23)
		176,177,178,179,180,186,187,188,191,200:return Vector2(-1,-25)
		60:return Vector2(3,-7)
		59,61,95,125,126:return Vector2(-2,-17)
		45,84,89,94,108,111,127,27,29:return Vector2(-3,-21)
		24,26,81,82,88,90,104,105,106,107,109,110:return Vector2(0,-25)
		58,124:return Vector2(-4,-27)
	return Vector2(0,-29)

# Sample the same mechanical path in reverse when the night ends.
# Until the tip clears the case, the blade is clipped exactly at its mouth.
func _draw_blade(t:int,hand:Vector2)->void:
	cross=0.
	punch=0.
	_swing=0.
	_case_speed=0.
	_carry=0.
	_last_bash=false
	_old_hip=Vector2(0,-29)
	# While the right hand draws, the other pulls the scabbard towards
	# the back hip. Keep the hidden blade collinear all the way to exit.
	var pull:=smoothstep(13.,22.,t)
	var depth:=lerpf(SEATED,33.,pull)
	sheath_angle=lerpf(PI+Canopy.CARRIED,1.24,pull)
	sheath_span=SCABBARD
	mouth=hand+Vector2.DOWN.rotated(sheath_angle)*depth
	direction=sheath_angle-PI
	sheathed=t<=22
	shift_front=t<=22
	if t<22:
		exposed=depth/BLADE
		return
	# The blade clears at 22 in a slightly foreshortened view. Swing
	# through the near plane with the point below the chin. Delay the
	# release of the scabbard so it cannot follow the turning wrist.
	const LENGTHS:=[33.,34.,36.65,39.9,43.,BLADE]
	const TURN:=[1.24-PI,-2.48,-2.995,2.826,2.31,1.98]
	var idx:=clampi(t-22,0,5)
	if idx>0:
		var release:=smoothstep(22.,27.,t)
		var exit_mouth:=Vector2(17.575,-37.925)+Vector2.DOWN.rotated(1.24)*LENGTHS[0]
		mouth=exit_mouth.lerp(_old_hip,release)
		sheath_angle=lerpf(1.24,1.03,release)
	direction=TURN[idx]
	projection=(float(LENGTHS[idx])-GUARD)/(BLADE-GUARD)
	exposed=1.
