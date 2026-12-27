extends RefCounted
## Stage props only. Their anchors are measured on the arrival drawings, not
## borrowed from the character's idle, attack, guard or ultimate animations.
const Spear=preload("res://scripts/presentation/intro_spear.gd")
const Ink=preload("res://scripts/presentation/intro_ink.gd")
const Gear=preload("res://scripts/presentation/equipped_weapons.gd")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
const GILT=preload("res://assets/vfx/painted/gilt.png")
const FAN:=[0,7,14,21,27,33,42,49,57,68,76,84,93,103,113,123]
const SALUTE:=[0,8,16,24,31,36,43,51,58,68,74,85,94,105,114,124]
# Fans turn edge-on during the bow. For the sword oath, expose the
# marked ribs and let the swordsman answer with the two-finger seal.
const TEA:=[0,0, 6,1, 10,2, 16,12, 25,13, 32,14, 39,15]
const SCAR:=[0,15, 5,14, 10,9, 16,8, 21,9, 26,10, 33,11, 39,10, 43,14, 47,15]
const OATH:=[0,0, 5,1, 11,2, 15,6, 20,7, 26,8, 30,9, 34,10, 40,13, 45,14, 48,15]
const HAND:=[
	Vector2(102,58),Vector2(102,65),Vector2(103,75),Vector2(93,92),
	Vector2(59,84),Vector2(51,72),Vector2(112,35),Vector2(95,40),
	Vector2(94,43),Vector2(98,51),Vector2(110,47),Vector2(121,50),
	Vector2(95,62),Vector2(96,58),Vector2(102,54),Vector2(102,58)]
const BACK:=[
	Vector2(69,66),Vector2(70,68),Vector2(69,68),Vector2(72,69),
	Vector2(68,65),Vector2(69,66),Vector2(70,67),Vector2(72,66),
	Vector2(72,66),Vector2(72,67),Vector2(70,67),Vector2(71,69),
	Vector2(72,72),Vector2(70,70),Vector2(69,67),Vector2(69,66)]
# The blade is carried outside the long coat, inside the near sleeve.
# Only these drawings swing that sleeve across the sheath. Coordinates
# select the painted fabric, including its original transparent edge.
const SLEEVE:={
	0:[Vector2(83,48),Vector2(90,56),Vector2(76,82),Vector2(58,87),Vector2(57,70),Vector2(71,53)],
	4:[Vector2(81,48),Vector2(87,55),Vector2(87,88),Vector2(75,92),Vector2(66,73),Vector2(70,58)],
	5:[Vector2(76,49),Vector2(87,57),Vector2(82,75),Vector2(61,88),Vector2(44,82),Vector2(65,58)],
}
const TILT:=[-64,-61,-61,-62,-67,-66,-65,-65,-65,-66,-68,-58,-49,-57,-62,-64]


static func _key(keys:Array,t:int)->int:
	for i in range(keys.size()-2,-1,-2):
		if keys[i]<=t:return keys[i+1]
	return 0


static func apply(art,p,pose)->void:
	var t:int=art.age
	match art.id:
		"yanchi":
			if pose.has_meta(&"lance_entry"):
				pose.get_meta(&"lance_entry").sample(p,pose,t,art)
		"yanqiu":
			var delta:=Ink.offset(t)
			p.x=art.home.x+int(delta.x)*p.face
			p.y=art.home.y+int(delta.y)
			p.grounded=delta.y==0.
			art.frame=Ink.cel(t)
		"xuanyi":
			if art.echo=="tea":art.frame=_key(TEA,t)
			elif art.echo=="sword":art.frame=_key(SCAR,t)
			else:art.frame=FAN.bsearch(t,false)-1
		"qingya":
			art.frame=_key(OATH,t) if art.echo=="sword" else SALUTE.bsearch(t,false)-1


static func _fan(c,p,art,quiet:bool)->void:
	var i:int=art.frame
	var t:int=art.age
	var width:float
	var turn:float
	if art.echo=="tea":
		width=1.-.91*(smoothstep(2.,14.,t)-smoothstep(26.,40.,t))
		turn=-51.+96.*(smoothstep(3.,17.,t)-smoothstep(23.,40.,t))
	elif art.echo=="sword":
		width=1.-.64*(smoothstep(1.,13.,t)-smoothstep(19.,29.,t))
		turn=-51.-22.*smoothstep(0.,14.,t)+73.*smoothstep(16.,34.,t)-51.*smoothstep(34.,49.,t)
	else:
		width=1.-.92*(smoothstep(2.,19.,t)-smoothstep(48.,61.,t))
		width-=.88*(smoothstep(79.,94.,t)-smoothstep(103.,122.,t))
		# Drop the wrist, carry it behind the sleeve, flip the ribs open,
		# present to the opponent and incline with the closed fan at heart.
		turn=-53.+99.*smoothstep(0.,18.,t)+123.*smoothstep(16.,34.,t)
		turn+=151.*smoothstep(34.,49.,t)-8.*smoothstep(50.,62.,t)
		turn+=56.*smoothstep(65.,85.,t)-60.*smoothstep(90.,121.,t)
	var state:="closed" if width<.23 else "half" if width<.56 else "open"
	var axis:=Vector2(p.face,1)
	var grip:Vector2=(HAND[i]-art.PIVOT)*.5
	var at:Vector2=Vector2(p.x,280.+p.y)+grip*axis
	var depth:=clampf(width*1.63,.51,.98) if state=="half" else maxf(.42,width) if state=="open" else 1.
	c.draw_set_transform(at,deg_to_rad(turn)*p.face,Vector2(.46*p.face,.46*depth))
	c.draw_texture(Gear._cell("xuanyi",state),-Gear._pivot("xuanyi",state))
	if not quiet and state=="open" and art.echo!="tea":
		var u:=float(t-(23 if art.echo=="sword" else 57))/16.
		if u>=0. and u<1.:
			var size:=Vector2(31.+24.*u,48.+28.*u)
			var center:=Vector2(29.+10.*u,-3.)
			var alpha:=smoothstep(0.,.22,u)*(1.-smoothstep(.26,1.,u))
			Paint.stamp(c,GILT,Vector2i(3,2),5,Rect2(center-size*.5,size),alpha*.86)
	# Restore only the knuckles on top of the real pivot.
	c.draw_set_transform(at,0.,axis)
	c.draw_texture_rect_region(art.sheet,Rect2(-1.5,-1.5,3,3),Rect2(art.region().position+HAND[i]-Vector2(3,3),Vector2(6,6)))


static func _sword(c:Node2D,p,art,quiet:bool)->void:
	var i:int=art.frame
	var axis:=Vector2(p.face,1.)
	var at:Vector2=Vector2(p.x,280.+p.y)+(BACK[i]+Vector2(1,-5)-art.PIVOT)*.5*axis
	c.draw_set_transform(at,deg_to_rad(TILT[i])*p.face,Vector2(.805*p.face,.63))
	c.draw_texture(Gear._cell("qingya","sheathed"),-Gear._pivot("qingya","sheathed"),Color(1.18,1.13,1.09))
	if art.echo=="sword" and not quiet:
		var pulse:=smoothstep(19.,29.,art.age)-smoothstep(30.,39.,art.age)
		if pulse>0.:Paint.stamp(c,GILT,Vector2i(3,2),0,Rect2(-6,-12,12,24),pulse*.85)
	if not SLEEVE.has(i):return
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for pixel in SLEEVE[i]:
		points.append((pixel-art.PIVOT)*.5)
		uv.append((art.region().position+pixel)/art.sheet.get_size())
	c.draw_set_transform_matrix(art.transform(p))
	c.draw_colored_polygon(points,Color.WHITE,uv,art.sheet)


static func draw(c:Node2D,p,pose,art,behind:bool,quiet:bool)->void:
	if c.debug_suppress_weapons:return
	var i:int=art.frame
	match art.id:
		"yanqiu":
			Ink.draw(c,p,pose,art.age,i,behind,quiet)
		"xuanyi":
			if behind==(i in [4,5]):_fan(c,p,art,quiet)
		"qingya":
			if not behind:_sword(c,p,art,quiet)
	c.draw_set_transform(Vector2.ZERO)


static func settle(id:String, pose, ticks_left:int) -> void:
	# Finish the idle cycle at the first live drawing. Only the copy changes.
	# The spear keeps its uninterrupted six-cel clock throughout the entrance.
	if id == "yanchi" or pose.clip != &"idle" or ticks_left < 1:
		return
	var period:int
	match id:
		"xuanyi": period = pose._art.FAN_PERIOD
		"qingya": period = pose.clips.idle.size() * 8
		"yanqiu": period = pose.INK.get_frame_count(pose.animation) * int(pose.INK.get_frame_duration(pose.animation, 0))
		_: return
	# advance() has already added one tick. Approach the nearest equivalent
	# phase, so a nearly settled fan never has to rush through a full wave.
	var previous:int = pose.time - 1
	var target := 0 if id == "yanqiu" else 1
	var distance := wrapi(target - previous, -period / 2, period / 2)
	pose.time = posmod(previous + roundi(float(distance) / ticks_left), period)
	if id == "yanqiu":
		pose.frame = pose.sample_frame(pose.animation, pose.time)
	else:
		pose.set_preview(&"idle", pose.time / 8)
