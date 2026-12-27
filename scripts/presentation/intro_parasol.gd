extends RefCounted
## Shen Baiye's greeting. Each wrist is measured on the 176 x 144 arrival sheet.
## The canopy follows the closed hand. The other hand is free for the butterfly.
const Canopy=preload("res://scripts/characters/shenbaiye/umbrella_pose.gd")
const CUTS:=[0,7,14,21,27,32,37,43,52,68,77,85,95,105,115,123]
const GRIP:=[
	Vector2(99,62),Vector2(101,62),Vector2(98,63),Vector2(100,65),
	Vector2(101,59),Vector2(106,56),Vector2(107,55),Vector2(98,60),
	Vector2(99,59),Vector2(97,59),Vector2(96,62),Vector2(97,69),
	Vector2(100,74),Vector2(99,65),Vector2(100,62),Vector2(100,62)
]
const PALM:=Vector2(17.,-42.5)


static func cel(t:int)->int:
	return maxi(0,CUTS.bsearch(t,false)-1)


static func _counterturn(t:int,frame:int)->float:
	# The hand crosses the shoulder in one drawing. Carry the rotation
	# through that wrist shift so the ferrule keeps sweeping at a steady pace.
	var step_at:int=CUTS[frame]
	return smoothstep(step_at-5.,step_at+4.,t)-float(t>=step_at)


static func _tilt(t:int,clock:int)->float:
	# Turn over the far shoulder, clear the open palm, then follow the bow.
	var angle:=-.42+.035*sin(clock*.10)
	angle-=.48*smoothstep(1.,20.,t)
	angle+=1.58*smoothstep(20.,36.,t)
	angle-=1.54*smoothstep(36.,58.,t)
	angle+=.08*_counterturn(t,4)+.09*_counterturn(t,5)-.10*_counterturn(t,7)
	angle-=.27*smoothstep(60.,74.,t)
	angle+=.90*smoothstep(75.,99.,t)
	angle-=.31*smoothstep(99.,117.,t)
	return angle+.12*smoothstep(117.,130.,t)


static func _parasol(c:Node2D,pose,feet:Vector2,t:int,frame:int,behind:bool,quiet:bool)->void:
	var turn:=_tilt(t,pose.time)
	var axis:=Vector2.UP.rotated(turn)
	var grip:Vector2=(GRIP[frame]-Vector2(88,132))*.5
	# _stamp scales from the live rig's pivot. Undo that scale just for our
	# wrist so neither render pass needs to mutate the motion or its canopy.
	var pivot:Vector2=pose._weapon_origin
	var hand:Vector2=pivot+(pose._world(feet,grip)-pivot)/pose.DRAW_SCALE
	var slide:=Canopy.CARRY_GRIP
	if behind:
		var size:Vector2=Canopy.SIZE[0]
		size.y-=10.*(smoothstep(17.,33.,t)-smoothstep(36.,54.,t))
		var distance:=Canopy.ROD-slide-.5*size.y
		var hub:Vector2=pose._world(hand,axis*distance)
		pose._stamp(c,pose.weapons,15,hand,turn,Vector2(2.1,distance+size.y*.26),Vector2(.5,1.))
		pose._stamp(c,pose.weapons,6,hub,turn,size,Vector2(.5,.5))
		return
	# Leave the fingers above the shaft. Only the bead is rigidly attached.
	var heel:Vector2=pose._world(hand,-axis*slide)
	var knot:Vector2=pose._world(heel,-axis*4.8)
	var swing:=0. if quiet else .78*(_tilt(t-6,pose.time-6)-turn)
	pose._stamp(c,pose.weapons,15,heel,turn,Vector2(2.1,slide-1.),Vector2(.5,1.))
	pose._stamp(c,pose.weapons,16,heel,turn,Vector2(4.2,16),Vector2(.5,.1),1.,1.,.40)
	pose._stamp(c,pose.weapons,16,knot,swing,Vector2(4.2,16),Vector2(.5,.4),1.,.60)


static func _flight(t:int,phase:float)->Vector2:
	var home:=Vector2(-30.+6.*cos(phase*.71),-31.-11.*sin(phase))*.90+Vector2(4.,0.)
	# Fly over the moving canopy, fold the wings on the palm, follow the
	# raised fingertips and arc back over the hair as she bows. Ease only
	# the stationary ends so the wing never stalls above the moving rim.
	if t<32:
		var u:=t/32.
		return home.bezier_interpolate(Vector2(-46,-45),Vector2(-33,-83),Vector2(1,-83),u*u*(2.-u))
	if t<45:
		return Vector2(1,-83).bezier_interpolate(Vector2(15,-83),Vector2(37,-77),Vector2(39,-58),(t-32)/13.)
	if t<60:
		var u:=(t-45)/15.
		return Vector2(39,-58).bezier_interpolate(Vector2(41,-41),Vector2(26,-42.5),PALM,u+u*u*(1.-u))
	if t<65:return PALM
	if t<72:return PALM.lerp(Vector2(14,-50),smoothstep(64.,71.,t))
	if t<90:
		var u:=(t-72)/18.
		return Vector2(14,-50).bezier_interpolate(Vector2(11,-46),Vector2(23,-38),Vector2(31,-44),u*u*(2.-u))
	if t<107:
		return Vector2(31,-44).bezier_interpolate(Vector2(38,-51),Vector2(30,-76),Vector2(4,-76),(t-90)/17.)
	var u:=clampf((t-107)/23.,0.,1.)
	return Vector2(4,-76).bezier_interpolate(Vector2(-31,-76),Vector2(-42,-46),home,u+u*u*(1.-u))


static func draw(canvas:Node2D,p,pose,t:int,frame:int,behind:bool,quiet:bool)->void:
	var feet:=Vector2(p.x,280.+p.y)
	if not canvas.get("debug_suppress_weapons"):
		_parasol(canvas,pose,feet,t,frame,behind,quiet)
	if behind or canvas.get("debug_suppress_combat_fx"):return
	var phase:float=pose.time*.046
	var at:Vector2=pose._world(feet,_flight(t,phase))
	var landed:=smoothstep(54.,60.,t)-smoothstep(64.,70.,t)
	var width:=lerpf(11.+(1.5 if quiet else 4.)*cos(phase*5.),8.5,landed)
	var alpha:=.92
	if quiet:alpha*=smoothstep(4.,20.,t)-smoothstep(111.,128.,t)
	canvas.draw_texture_rect_region(pose.blossom,Rect2(at-Vector2(width*.5,6.),Vector2(width,12)),Rect2(0,256,256,256),Color(1.,1.,1.,alpha))
