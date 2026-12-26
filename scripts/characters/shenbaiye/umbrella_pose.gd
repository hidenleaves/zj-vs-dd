extends RefCounted
## Visual offsets in the unmirrored, feet-relative space of one fighter.
## The hub, shaft, hanging tassel and sweep share a single hand socket.
const SIZE := [
	Vector2(64,39), Vector2(64,26), Vector2(64,16),
	Vector2(52,34), Vector2(35,35), Vector2(20,35),
	Vector2(63,23), Vector2(61,34), Vector2(56,56),
]
const SPIN := [12,13,14,14,13,12,8,7,6,6,7,8]
const OPEN := [11,10,9,7,6]
const CLOSE := [6,7,9,10,11,17]
const SWEEP := [8,12,13,7,8,6]
# Full shaft from handle bead to ferrule. Slide the palm up this rigid
# shaft for short cuts; leave the case and the sword at their seated length.
const ROD := 46.8
const CARRY_GRIP := 7.8
const CLOSE_GRIP := 13.
const ORBIT_RADIUS := Vector2(24.,11.)
const CARRIED := -2.052
const RETURN_ANGLE := -.42
const RELEASE_ANGLE := 1.42
const CUT := [1.61,1.14,1.67,1.59,1.47,1.68]
const TURN := [1.,-1.,1.,1.,-1.,1.]
var cell:=6
var tilt:float
var distance:float
var size:Vector2
var hand:Vector2
var slide:=CARRY_GRIP
var heel:Vector2
var _fold_grip:=CARRY_GRIP
var center:Vector2
var hub:Vector2
var rear:bool
var airborne:=false
var orbit_weight:=0.
var in_air:=0.
var movement:=0
var recovery:=0
var active:=false
var last_angle:=0.
var last_width:=0.
var last_center:=Vector2.ZERO
var tassel:=0.
var _swing:=0.
var _previous_pin:=Vector2.ZERO
var _pin_velocity:=Vector2.ZERO
var _windup:=RETURN_ANGLE
var _was_flying:=false
var _throw_center:=Vector2.ZERO
var _throw_angle:=RELEASE_ANGLE
var _first_throw:=true

func _shape(index:int,rad:float)->void:
	cell=index
	tilt=rad
	size=(Vector2(13,34) if index==17 else SIZE[index-6])
	rear=rad<0.

func sample(p,m,grip:Vector2)->void:
	hand=grip
	airborne=m.orbit
	orbit_weight=0.
	var moving:bool=p.state==p.State.FREE and p.grounded and p.moving
	movement=mini(6,movement+1) if moving else 0
	var rise:bool=p.state==p.State.FREE and not p.grounded
	if rise:
		in_air=1.
	elif in_air>0.:
		in_air=maxf(0.,in_air-.2)
	if p.state==p.State.DASH:recovery=5
	elif recovery>0:recovery-=1
	var shifting:bool=m.transition>=0 and m.frame in m.TURN
	if shifting:
		var f:int=mini(8,m.transition)
		if f==0 or not active:_windup=last_angle if active else RETURN_ANGLE
		# A guard starts much farther forward than idle. Spend all nine
		# drawings folding the ribs over the shaft before it becomes the case.
		var fold:float=(f+1.)/9.
		# Ease into the belt as the hand itself drops on the ninth cel.
		fold+=.058*smoothstep(3.,7.,f)*(1.-smoothstep(7.,8.,f))
		var start:float=RETURN_ANGLE if p.umbrella.phase==m.Rules.Phase.RETURNING else _windup
		_shape(CLOSE[clampi((f-1)*5/7,0,5)],lerpf(start,CARRIED,fold))
	elif p.state==p.State.ATTACK:
		_attack(p,m)
	elif p.state==p.State.DASH:
		var index:int=clampi(6-p.dash,0,6)
		_shape([9,10,11,17,17,11,10][index],-1.02-.39*sin(index*PI/7.))
	elif p.state==p.State.GUARD:
		_shape(7 if m.actions.state_age<2 else 8 if m.actions.state_age<4 else 12,1.67)
	elif p.state==p.State.BLOCK:
		var force:=smoothstep(0.,6.,p.lock)
		_shape(8 if p.lock>=4 else 12,1.69+.18*force)
	elif m.frame>=240:
		# Fold across the body as the hand drops. Keep the tip parallel
		# to the floor at rest, including a knockdown from the air.
		_shape(17,lerpf(-1.22,-1.52,smoothstep(0.,12.,m.actions.fall_age)))
	elif p.state==p.State.DOWN:
		_shape(17,-1.45)
	elif p.state==p.State.RISE:
		_shape(10 if p.lock<5 else 11,-.98-.04*p.lock)
	elif p.state in [p.State.STUN,p.State.KO]:
		_shape(17 if p.state==p.State.KO else 11 if p.lock>5 else 10,-1.2+.22*cos(p.lock*.24))
	elif rise:
		var lift:=smoothstep(-10.,4.,p.vy)
		_shape(OPEN[roundi(lift*4.)],lerpf(-.97,-.23,lift))
	elif recovery:
		_shape(9 if recovery>2 else 7,-.42-.15*recovery)
	elif moving:
		var wind:=smoothstep(.0,5.,movement)
		var step:=float(m.actions.run_age)*TAU/20.
		if m.actions.backwards:
			_shape(7,lerpf(-.54,-.44,wind)+.058*sin(step))
		else:
			_shape(7 if movement<3 else 9,lerpf(-.5,-1.04,wind)+.095*sin(step))
	else:
		_shape(6,-.42+in_air*.19+.035*sin(m.time*.10)-.24*m.actions.gesture)
	# Limit angular travel rather than interpolating the world position of
	# the umbrella, so a changing wrist never loses contact with the shaft.
	if active and not airborne and not shifting and p.state!=p.State.DOWN:
		var delta_to_hub:=last_center-hand
		var previous:=last_angle
		if delta_to_hub.length()>8.:
			previous+=clampf(angle_difference(last_angle,delta_to_hub.angle()+PI*.5),-.19,.19)
		var speed:=.31
		if rise and in_air>0.:speed=.20
		elif p.state==p.State.ATTACK:speed=.46
		elif p.state==p.State.GUARD:speed=.38
		elif p.state==p.State.BLOCK:speed=.51
		tilt=move_toward(previous,tilt,speed)
		size.x=move_toward(last_width,size.x,13.)
		if absf(previous-tilt)>.23 and cell in [6,12] and tilt<1.32:
			cell=7
			size.y=SIZE[1].y
	_grip_position(p,m,shifting)
	distance=ROD-slide-size.y*.5
	# A fully closed canopy passes in front of the sleeve and becomes
	# the case in the very next drawing. On return the same path unwinds.
	rear=tilt<-.12 and not (shifting and m.transition>=5)
	# During the reset before the last thrusts the folded canopy
	# passes behind the hair. Bring it forward only after the wind-up.
	if p.state==p.State.ATTACK and p.move in [7,10] and p.age<p.moves[p.move].start-2 and tilt<.82:
		rear=true
	# Stop the lower painted edge at the floor. Limit the wrist angle,
	# never move the hand or its combat sprite to repair a clipped rim.
	if not airborne:
		_limit_floor(float(p.support_y-p.y))
	center=hand+Vector2.UP.rotated(tilt)*distance
	if airborne:
		_flight(p)
	else:
		_first_throw=true
	heel=hand+Vector2.DOWN.rotated(tilt)*slide
	# The pole is hidden by the silk except in an underside view.
	var inside:=cell==12 or cell==13
	var offset:=(-.24 if cell==12 else -.06) if inside else .26
	hub=center+Vector2.UP.rotated(tilt)*size.y*offset
	_pendulum(p)
	last_angle=wrapf(tilt,-PI,PI)
	last_center=center
	last_width=size.x
	active=true
	_was_flying=airborne

func _grip_position(p,m,shifting:bool)->void:
	var front:=CARRY_GRIP
	if shifting:
		if m.transition==0:_fold_grip=slide
		var start:=CARRY_GRIP if p.umbrella.phase==m.Rules.Phase.RETURNING else _fold_grip
		slide=start*(1.-smoothstep(0.,8.,m.transition))
	else:
		if p.state==p.State.ATTACK:
			var d:int=p.age-p.moves[p.move].start
			match p.move:
				1,2,3:front=lerpf(CLOSE_GRIP,CARRY_GRIP,smoothstep(4.,10.,d))
				6:front=10.
				7,10,11:
					# The backstep gives her room to feed the handle through
					# her palm before extending the next strike.
					front=lerpf(2. if p.move==7 else 0.,CARRY_GRIP,smoothstep(4.,11.,d))
		elif p.state in [p.State.GUARD,p.State.BLOCK]:
			front=10.
		slide=move_toward(slide,front,2.)
	# Foreshorten the ribs, leaving the finger grip outside the hem.
	size.y=minf(size.y,ROD-slide-4.)

func _limit_floor(floor_y:float)->void:
	# Project both outside corners onto the floor normal. Change the
	# wrist angle, never telescope the pole or drag the hand from the cel.
	var room:=floor_y-hand.y-1.5
	var edge:=size.x*.5
	var radius:=distance+size.y*.5 if room>=edge else distance-size.y*.5
	var max_tilt:=PI*.5-atan2(edge,radius)+asin(clampf(room/Vector2(radius,edge).length(),-1.,1.))
	tilt=clampf(tilt,-max_tilt,max_tilt)

func _pendulum(p)->void:
	# Integrate only on logical ticks. The knot is rigid, but its silk
	# responds to acceleration, gravity and drag. Coordinates face right.
	var tail:=12. if airborne else 16.
	var pin:=heel+Vector2.DOWN.rotated(tilt)*tail*.30
	var v:=pin-_previous_pin
	var a:=v-_pin_velocity
	if active and not _was_flying and not airborne:
		a.x+=clampf(float((p.x-_last_x)*p.face)-_last_vx,-5.,5.)
	if not active:
		_swing=0.
		tassel=0.
		v=Vector2.ZERO
	else:
		var torque:float=clampf(a.x*cos(tassel)+a.y*sin(tassel),-10.,10.)*.016
		_swing=clampf(.81*_swing-.14*sin(tassel)+torque,-.34,.34)
		tassel=clampf(tassel+_swing,-1.52,1.52)
	var clearance:float=float(p.support_y-p.y)-pin.y-1.8
	var minimum:=acos(clampf(clearance/(tail*.6),0.,1.))
	if absf(tassel)<minimum:
		tassel=minimum*(-1. if tilt<0. else 1.)
		_swing=0.
	_previous_pin=pin
	_pin_velocity=v
	_last_vx=clampf(float((p.x-_last_x)*p.face),-10.,10.) if active else 0.
	_last_x=p.x

var _last_x:=0
var _last_vx:=0.

func _attack(p,m)->void:
	var t:int=p.age
	var spec:Dictionary=p.moves[p.move]
	var d:int=t-spec.start
	if p.move==4:
		if t>=spec.end-9:
			var opening:float=RETURN_ANGLE if p.confirmed else RELEASE_ANGLE
			var back:=smoothstep(76.,83.,t)
			_shape(6 if p.confirmed else 9 if t<80 else 7 if t<82 else 6,lerpf(opening,RETURN_ANGLE,back))
		else:
			_shape(9 if t<4 else 7 if t<8 else 12,m.angle)
		return
	if p.move==6:
		_shape(10 if d< -2 else 8 if d<1 else 12 if d<6 else 9,lerpf(.56,2.1,smoothstep(-4.,2.,d))-.98*smoothstep(6.,16.,d))
		return
	var i:int=m.Rules.CHAIN.find(p.move)
	if i<0:
		_shape(6,-.42)
		return
	# Fold into the retreat. Open across the actual contact, then roll
	# the ribs past the camera before drawing back for the next stroke.
	var sweep:float=CUT[i]+TURN[i]*clampf(d*.12,-.32,.36)
	var load_angle:float=[.38,2.04,.70,-.12,.05,.19][i]
	var drive:=smoothstep(-6.,.0,d)
	var recover:=smoothstep(3.,minf(13.,spec.end-spec.start),d)
	var rad:=lerpf(lerpf(load_angle,sweep,drive),-.42,recover)
	var form:int=SWEEP[i]
	if d< -3:form=10 if i<3 else 11
	elif d< -1:form=9
	elif d== -1:form=7
	elif d>=3 and d<=5:form=12 if i%2==0 else 7
	elif d>5:form=10 if recover<.8 else 9 if p.command==1 else 6
	# Fourth stab keeps the ribs furled, fifth rolls across the edge,
	# sixth unfurls completely on contact to push away.
	if i==2 and d>=-4 and d<=6:
		# A fully open umbrella cannot sweep at ankle height. Fold before
		# the knee drops, lead with the cap and fan the ribs on the way up.
		form=10 if d< -2 or d>=5 else 11 if d< -1 or d>=3 else 17
		rad=lerpf(1.58,1.13,smoothstep(1.,6.,d))
	elif i==3 and d>=-3 and d<=3:
		form=11 if d<0 else 10
	elif i==4 and d>=-3 and d<0:form=9 if d< -1 else 7
	elif i==5 and d>=-3 and d<=0:form=[10,9,7,6][d+3]
	_shape(form,rad)

func _flight(p)->void:
	var t:int=p.age
	if _first_throw:
		_throw_center=last_center if active else Vector2(17,-56)+Vector2.UP.rotated(RELEASE_ANGLE)*(ROD-CARRY_GRIP-SIZE[6].y*.5)
		_throw_angle=last_angle if active else RELEASE_ANGLE
		_first_throw=false
	var a:=TAU*(t-17)/18.
	var release:=smoothstep(11.,18.,t)
	var retrieve:=smoothstep(62.,76.6,t)
	var weight:=release*(1.-retrieve)
	orbit_weight=weight
	var index:int=SPIN[((t-12)/2)%SPIN.size()]
	if t>=72:index=7 if t<75 else 6
	# Build spin to throw speed and brake before the hand receives the
	# grip. Pitch toward the viewer only while circling the opponent.
	var u:=clampf((t-11)/66.,0.,1.)
	var spin:=lerpf(_throw_angle,3.*TAU+RETURN_ANGLE,u-.50*sin(TAU*u)/TAU-.18*sin(2.*TAU*u)/TAU)
	_shape(index,spin)
	var depth:float=(.5-.5*cos((t-5.)*TAU/24.))*weight
	var projection:=1.-.36*depth
	slide=CARRY_GRIP*projection
	size.y=minf(size.y,ROD-CARRY_GRIP-4.)
	distance=(ROD-CARRY_GRIP)*projection-size.y*.5
	var target:=Vector2((p.umbrella.target_x-p.x)*p.face,p.umbrella.target_y-p.y-36)
	# Keep the last arc high enough to return over the wrist; take
	# some height out of the top of the loop above an airborne target.
	var rise:=smoothstep(0.,44.,p.umbrella.base_y-p.umbrella.target_y)
	var pos:=target+Vector2(sin(a),cos(a))*ORBIT_RADIUS+Vector2.DOWN*rise*10.
	var to:=Vector2(6,-39)+Vector2.UP.rotated(RETURN_ANGLE)*(ROD-CARRY_GRIP-minf(SIZE[0].y,ROD-CARRY_GRIP-4.)*.5)
	center=_throw_center.lerp(to,retrieve).lerp(pos,weight)
	center.y-=sin(PI*retrieve)*13.+sin(PI*release)*5.
	var floor_y:float=minf(p.support_y-p.y,p.umbrella.base_y-p.y)
	var rim:=.5*(absf(size.x*sin(spin))+absf(size.y*cos(spin)))
	var handle:=(distance+slide)*cos(spin)+12. if cell!=14 else 0.
	center.y=minf(center.y,floor_y-maxf(rim,handle)-1.)
	hand=center+Vector2.DOWN.rotated(spin)*distance
	rear=cos(a)<0. if t<72 else true
