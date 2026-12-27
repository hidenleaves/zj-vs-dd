extends RefCounted
## Bailu alone enters a fresh round. The rear shoulder leads the turn,
## the wrist and canopy follow, then the free palm receives the butterfly.
const Canopy=preload("res://scripts/characters/shenbaiye/umbrella_pose.gd")
const CUTS:=[0,5,10,14,18,21,24,27,30,33,36,39,42,45,48,51,54,57,61,
	66,72,79,86,90,95,98,101,105,110,116,120,125]
const CELS:=[0,16,17,18,19,35,36,37,38,39,40,41,42,43,44,45,22,23,24,
	25,26,27,28,29,24,23,47,30,31,33,32,15]
# Per drawing, in source pixels. During the full turn the fist is on
# the far side. Its fingers and the dangling bead both pass behind her.
const GRIP:=[
	Vector2(99,62),Vector2(101,62),Vector2(98,63),Vector2(100,65),
	Vector2(101,59),Vector2(106,56),Vector2(107,55),Vector2(98,60),
	Vector2(99,59),Vector2(97,59),Vector2(96,62),Vector2(97,69),
	Vector2(100,74),Vector2(99,65),Vector2(100,62),Vector2(100,62),
	Vector2(102,66),Vector2(102,66),Vector2(104,63),Vector2(106,62),
	Vector2(104,63),Vector2(104,63),Vector2(101,66),Vector2(101,65),
	Vector2(99,65),Vector2(99,65),Vector2(96,68),Vector2(97,68),
	Vector2(96,68),Vector2(97,64),Vector2(98,65),Vector2(100,65),
	Vector2(103,66),Vector2(103,65),Vector2(104,64),Vector2(103,65),
	Vector2(102,63),Vector2(101,61),Vector2(101,60),Vector2(101,60),
	Vector2(101,60),Vector2(102,62),Vector2(104,64),Vector2(104,65),
	Vector2(102,66),Vector2(102,65),Vector2(102,66),Vector2(101,66)
]
const PALM:=Vector2(17.,-41.5)


static func cel(t:int)->int:
	return CELS[maxi(0,CUTS.bsearch(t,false)-1)]


static func _tilt(t:int,clock:int)->float:
	# One restrained back-and-return sweep. She reverses her shoulders
	# at 33; the canopy's inertia carries the rim for another five ticks.
	var angle:=Canopy.RETURN_ANGLE
	angle-=.38*smoothstep(7.,38.,t)
	angle+=.50*smoothstep(38.,68.,t)
	angle-=.12*smoothstep(68.,116.,t)
	var breath:=1.-smoothstep(0.,9.,t)+smoothstep(119.,131.,t)
	return angle+.035*sin(clock*.10)*breath


static func _wrist(t:int,frame:int)->Vector2:
	# Interpolate inside the fist, keeping the painted hand as a hard
	# constraint. This also keeps the tassel from snapping at cel changes.
	var n:=maxi(0,CUTS.bsearch(t,false)-1)
	var point:Vector2=GRIP[frame]
	if n>0 and t==CUTS[n]:
		point=point.lerp(GRIP[CELS[n-1]],.33)
	elif n+1<CUTS.size() and t==CUTS[n+1]-1:
		point=point.lerp(GRIP[CELS[n+1]],.33)
	return (point-Vector2(88,132))*.5



static func _parasol(c:Node2D,pose,feet:Vector2,t:int,frame:int,behind:bool,quiet:bool)->void:
	var turn:=_tilt(t,pose.time)
	var axis:=Vector2.UP.rotated(turn)
	var grip:Vector2=_wrist(t,frame)
	# _stamp scales from the live rig's pivot. Undo that scale just for our
	# wrist so neither render pass needs to mutate the motion or its canopy.
	var pivot:Vector2=pose._weapon_origin
	var hand:Vector2=pivot+(pose._world(feet,grip)-pivot)/pose.DRAW_SCALE
	var slide:=Canopy.CARRY_GRIP
	# Behind the shoulder, the silhouette hides both sleeve and lower
	# handle. Keep the far hand in the same drawing pass throughout.
	var far:=frame>=35 and frame<=41
	if behind:
		var size:Vector2=Canopy.SIZE[0]
		size.y-=6.*(smoothstep(12.,37.,t)-smoothstep(38.,59.,t))
		var distance:=Canopy.ROD-slide-.5*size.y
		var hub:Vector2=pose._world(hand,axis*distance)
		pose._stamp(c,pose.weapons,15,hand,turn,Vector2(2.1,distance+size.y*.26),Vector2(.5,1.))
		pose._stamp(c,pose.weapons,6,hub,turn,size,Vector2(.5,.5))
	if behind!=far:return

	# Leave the fingers above the shaft. Only the bead is rigidly attached.
	var heel:Vector2=pose._world(hand,-axis*slide)
	var knot:Vector2=pose._world(heel,-axis*4.8)
	var swing:=0. if quiet else .78*(_tilt(t-6,pose.time-6)-turn)
	pose._stamp(c,pose.weapons,15,heel,turn,Vector2(2.1,slide-1.),Vector2(.5,1.))
	pose._stamp(c,pose.weapons,16,heel,turn,Vector2(4.2,16),Vector2(.5,.1),1.,1.,.40)
	pose._stamp(c,pose.weapons,16,knot,swing,Vector2(4.2,16),Vector2(.5,.4),1.,.60)


static func _flight(t:int,phase:float)->Vector2:
	var home:=Vector2(-30.+6.*cos(phase*.71),-31.-11.*sin(phase))*.90+Vector2(4.,0.)
	if t<32:
		var u:=t/32.
		return home.bezier_interpolate(Vector2(-46,-45),Vector2(-33,-83),Vector2(1,-83),u*u*(2.-u))
	if t<45:
		return Vector2(1,-83).bezier_interpolate(Vector2(15,-83),Vector2(37,-77),Vector2(39,-58),(t-32)/13.)
	if t<61:
		var u:=(t-45)/16.
		return Vector2(39,-58).bezier_interpolate(Vector2(41,-41),Vector2(26,-42.5),PALM,u+u*u*(1.-u))
	# Settle on the palm, follow the wrist down as her eyes close, and
	# lift with the fingertips. Flight resumes only after eye contact.
	if t<72:
		return PALM.lerp(Vector2(16.5,-39.5),smoothstep(64.,67.,t)).lerp(Vector2(16,-34.),smoothstep(70.,73.,t))
	if t<79:
		return Vector2(16.5,-39.5).lerp(Vector2(16,-34.),smoothstep(70.,73.,t)).lerp(Vector2(17.5,-38.),smoothstep(77.,80.,t))
	if t<90:
		return Vector2(16,-34.).lerp(Vector2(17.5,-38.),smoothstep(77.,80.,t)).lerp(Vector2(16,-40.),smoothstep(84.,87.,t))
	if t<109:
		var u:=(t-90)/19.
		return Vector2(16,-40).bezier_interpolate(Vector2(34,-59),Vector2(36,-81),Vector2(4,-76),u)
	var u:=clampf((t-109)/21.,0.,1.)
	return Vector2(4,-76).bezier_interpolate(Vector2(-31,-76),Vector2(-42,-46),home,u+u*u*(1.-u))



static func draw(canvas:Node2D,p,pose,t:int,frame:int,behind:bool,quiet:bool)->void:
	var feet:=Vector2(p.x,280.+p.y)
	if not canvas.get("debug_suppress_weapons"):
		_parasol(canvas,pose,feet,t,frame,behind,quiet)
	if behind or canvas.get("debug_suppress_combat_fx"):return
	var phase:float=pose.time*.046
	var at:Vector2=pose._world(feet,_flight(t,phase))
	var landed:=smoothstep(54.,61.,t)-smoothstep(88.,95.,t)
	var width:=lerpf(11.+(1.5 if quiet else 4.)*cos(phase*5.),8.5,landed)
	var alpha:=.92
	if quiet:alpha*=smoothstep(4.,20.,t)-smoothstep(111.,128.,t)
	canvas.draw_texture_rect_region(pose.blossom,Rect2(at-Vector2(width*.5,6.),Vector2(width,12)),Rect2(0,256,256,256),Color(1.,1.,1.,alpha))
