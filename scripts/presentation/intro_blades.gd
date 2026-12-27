extends RefCounted
## Stage props only. Their anchors are measured on the arrival drawings, not
## borrowed from the character's idle, attack, guard or ultimate animations.
const Spear=preload("res://scripts/presentation/intro_spear.gd")
const Ink=preload("res://scripts/presentation/intro_ink.gd")
const Gear=preload("res://scripts/presentation/equipped_weapons.gd")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
const GILT=preload("res://assets/vfx/painted/gilt.png")
const FAN_MARKS:=[
	[102, 58, -53, 98],
	[103, 61, -39, 84],
	[102, 67, -17, 59],
	[100, 73, 11, 32],
	[94, 79, 34, 12],
	[86, 82, 59, 8],
	[77, 82, 87, 8],
	[69, 81, 106, 8],
	[62, 78, 131, 8],
	[56, 75, 149, 8],
	[53, 71, 164, 8],
	[54, 69, 178, 8],
	[57, 71, 181, 8],
	[63, 75, 160, 8],
	[70, 79, 138, 8],
	[78, 79, 105, 8],
	[87, 76, 67, 8],
	[96, 72, 19, 12],
	[103, 66, -19, 18],
	[107, 59, -43, 35],
	[108, 53, -63, 53],
	[106, 48, -85, 75],
	[102, 47, -98, 92],
	[99, 48, -105, 100],
	[98, 49, -107, 100],
	[98, 50, -108, 100],
	[99, 51, -100, 100],
	[100, 52, -93, 100],
	[102, 54, -77, 100],
	[103, 56, -62, 100],
	[103, 58, -49, 99],
	[102, 59, -46, 97],
	[101, 57, -57, 73],
	[100, 56, -65, 33],
	[99, 57, -67, 8],
	[101, 59, -49, 8],
	[105, 57, -32, 8],
	[110, 56, -20, 8],
	[115, 54, -12, 8],
	[119, 52, -5, 8],
	[122, 51, 0, 8],
	[121, 52, 1, 8],
	[120, 53, 2, 8],
	[119, 54, 3, 8],
	[100, 51, -91, 81],
	[101, 53, -79, 38],
	[102, 55, -62, 8],
	[102, 59, -35, 8],
	[101, 63, -14, 8],
	[100, 66, -8, 8],
	[98, 68, -4, 8],
	[97, 69, 0, 8],
]
const SWORD_MARKS:=[
	[90, 81, 86, 69, -62, 0],
	[91, 79, 84, 68, -63, 0],
	[91, 77, 81, 67, -64, 0],
	[90, 75, 78, 66, -65, 0],
	[90, 73, 75, 64, -66, 0],
	[89, 71, 73, 63, -66, 0],
	[89, 69, 71, 62, -66, 0],
	[90, 67, 71, 62, -66, 0],
	[92, 65, 71, 62, -65, 0],
	[94, 63, 71, 62, -64, 0],
	[96, 61, 71, 62, -63, 0],
	[98, 59, 71, 62, -62, 0],
	[100, 56, 72, 62, -61, 0],
	[102, 53, 72, 62, -60, 0],
	[103, 50, 73, 62, -59, 0],
	[104, 48, 73, 62, -59, 0],
	[104, 46, 73, 62, -58, 0],
	[105, 45, 73, 62, -58, 0],
	[106, 45, 73, 62, -58, 0],
	[107, 46, 73, 62, -59, 0],
	[109, 47, 74, 62, -59, 0],
	[111, 48, 74, 62, -60, 0],
	[115, 49, 74, 62, -62, 0],
	[119, 50, 74, 62, -63, 0],
	[121, 50, 74, 62, -64, 0],
	[121, 51, 74, 62, -65, 0],
	[118, 52, 73, 63, -65, 0],
	[113, 55, 73, 64, -66, 0],
	[107, 60, 74, 64, -66, 0],
	[101, 66, 75, 65, -66, 0],
	[95, 71, 77, 66, -65, 0],
	[91, 76, 79, 67, -65, 0],
	[92, 67, 71, 62, -63, 0],
	[93, 63, 71, 62, -63, 0],
	[90, 58, 69, 62, -64, 0],
	[86, 54, 66, 62, -66, 0],
	[81, 50, 64, 62, -67, 0],
	[76, 48, 61, 62, -68, 0],
	[73, 47, 61, 62, -68, 0],
	[71, 46, 61, 62, -68, 0],
	[71, 45, 62, 62, -68, 1],
	[72, 44, 63, 63, -68, 3],
	[73, 42, 64, 63, -68, 5],
	[75, 41, 65, 64, -68, 7],
	[77, 40, 67, 65, -68, 10],
	[78, 39, 68, 65, -68, 11],
	[79, 40, 69, 65, -68, 12],
	[78, 41, 68, 65, -68, 11],
	[78, 42, 67, 65, -68, 10],
	[79, 43, 68, 64, -67, 8],
	[79, 45, 69, 64, -66, 6],
	[80, 45, 70, 63, -64, 4],
]
# All cell numbers here are in the body page, with prop transforms measured
# on that very drawing. No interpolated grip between two stopped shoulders.
const PACE_X:=[0,5,9,13,17,21,24,27,30,33,36,39,43,47,50,53,56,59,62,65,68,71,74,78,85,94,99,104,110,116,122,127]
const PACE_Q:=[0,4,8,12,16,20,24,28,32,35,38,41,44,47,50,53,56,60,67,73,77,80,83,86,89,93,98,102,106,111,117,124]
# A caught greeting leads into the draw, never the ordinary salute.
const CHECK:=[0,0,5,1,9,2,13,3,17,4,21,5,25,6,29,7,33,8,39,32,45,33,49,34,52,35,55,36,58,37,62,38,66,39,73,40,77,41,80,42,84,43]
const WARN:=[0,0,6,1,11,0,15,32,20,33,23,34,31,35,36,36,40,37,44,38,48,39,52,40,64,41,74,40,82,42,89,43,95,42,103,39,108,38,113,37,119,36,124,35,128,34]
const SMILE:=[0,0,6,1,10,0,19,30,24,29,29,28,34,27,39,26,47,25,58,24,72,25,81,26,86,44,89,45,91,46,96,47,102,48,109,49,116,50,123,51]
const PRESS:=[0,0,4,1,8,2,12,4,15,5,18,7,21,8,24,32,27,33,30,34,33,35,36,36,39,37,42,38,45,39,53,40,57,41,60,42,64,43,69,44,73,45,78,46,86,47]
const GUARD:=[0,0,5,30,9,29,14,28,19,27,23,26,27,25,31,24,39,25,57,26,67,27,73,28,80,29,86,30,91,31,96,30,102,29,108,30,114,31]
const SHEATHE:=[0,43,9,44,15,45,20,46,28,47,44,48,51,49,57,50,61,51,65,41,70,40,74,39,79,38,83,37,87,36,91,35,95,34,99,33,103,32,108,5,112,4,116,3,119,2]
const TURN:=[0,51,9,50,16,49,23,48,32,47,40,46,48,34,65,33,70,32,76,0,83,30,92,29,100,30,110,31]
const DISMISS:=[0,34,16,35,24,36,30,37,34,38,39,39,43,40,52,41,59,42,64,39,70,38,74,37,78,36,81,35,85,34,88,33,91,32,95,0,102,30,110,31]
const CHALLENGE:=[0,42,19,41,36,40,57,41,63,42,68,43,72,44,76,45,80,46,86,47,91,48,94,49,97,50,100,51,103,41,106,40,108,39,110,38,112,37,114,36,116,35,118,33]
const RELEASE:=[0,47,4,48,7,49,10,50,14,51,17,40,20,38,23,36,26,34,29,32,32,4,37,2,43,0]
const REOPEN:=[0,51,3,50,6,49,10,48,14,47,19,46,24,34,29,33,33,32,36,0,41,30]


static func _key(keys:Array,t:int)->int:
	for i in range(keys.size()-2,-1,-2):
		if keys[i]<=t:return keys[i+1]
	return keys[1]


static func _meet(art,t:int)->int:
	var fan:bool=art.id=="xuanyi"
	if art.relay_pair:
		# Brief retort in a single shared 150-frame shot.
		if art.answer:
			var at:=maxi(0,t-44)
			if at>=73:return _key(REOPEN if fan else RELEASE,roundi((at-73)*1.42))
			return _key(SMILE if fan else PRESS,roundi(at*(1.72 if fan else 1.12)))
		if t<75:return _key(WARN if fan else CHECK,roundi(t*(1.74 if fan else 1.14)))
		if fan:return _key([0,34,6,33,13,32,21,0,29,30,40,29,51,30,62,31],t-75)
		return _key(SHEATHE,roundi((t-75)*1.62))
	if art.echo=="sword":
		if art.answer:return _key(TURN if fan else CHALLENGE,t)
		return _key(DISMISS if fan else SHEATHE,t)
	if not fan and art.answer:
		# Thumb cracks the guard in response. Save the full step for the two-shot.
		return _key(PRESS,mini(60,t))
	return _key((SMILE if art.answer else WARN) if fan else CHECK,t)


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
		"xuanyi","qingya":
			if art.duel_pair:art.frame=_meet(art,t)
			elif art.echo=="tea":art.frame=_key(GUARD,t)
			else:art.frame=(PACE_X if art.id=="xuanyi" else PACE_Q).bsearch(t,false)-1


static func _fan(c,p,art,quiet:bool)->void:
	var mark:Array=FAN_MARKS[art.frame]
	var hand:=Vector2(mark[0],mark[1])
	var width:=float(mark[3])*.01
	var angle:=float(mark[2])
	# Tilt the leaf away from the eyes as it covers his smile.
	var veil:=1.-smoothstep(49.,56.,hand.y)
	angle=lerpf(angle,-171.,veil)
	var state:="closed" if width<.23 else "half" if width<.56 else "open"
	var axis:=Vector2(p.face,1)
	var at:Vector2=Vector2(p.x,280.+p.y)+(hand-art.PIVOT)*.5*axis
	var depth:=clampf(width*1.63,.51,.98) if state=="half" else maxf(.42,width) if state=="open" else 1.
	c.draw_set_transform(at,deg_to_rad(angle)*p.face,Vector2((.46-.085*veil)*p.face,.46*depth*(1.-veil*.69)))
	c.draw_texture(Gear._cell("xuanyi",state),-Gear._pivot("xuanyi",state))
	if not quiet and not art.duel_pair and art.echo.is_empty() and art.age in range(66,80):
		var u:=float(art.age-66)/14.
		var size:=Vector2(26.+15.*u,32.+18.*u)
		Paint.stamp(c,GILT,Vector2i(3,2),5,Rect2(Vector2(30,-3)-size*.5,size),sin(PI*u)*.54)
	c.draw_set_transform(at,0.,axis)
	c.draw_texture_rect_region(art.sheet,Rect2(-1.5,-1.5,3,3),Rect2(art.region().position+hand-Vector2(3,3),Vector2(6,6)))


static func _sword(c:Node2D,p,art,quiet:bool)->void:
	var i:int=art.frame
	var mark:Array=SWORD_MARKS[i]
	var axis:=Vector2(p.face,1.)
	var grip:=Vector2(mark[0],mark[1])
	var anchor:=Vector2(mark[2],mark[3])
	var angle:=deg_to_rad(float(mark[4]))
	var amount:=float(mark[5])
	var line:=Vector2.RIGHT.rotated(angle)
	var feet:=Vector2(p.x,280.+p.y)
	# The mouth stays under the supporting palm as the blade slides free.
	if amount>0.:
		anchor=grip-line*(16.+amount)
	var at:Vector2=feet+(anchor-art.PIVOT)*.5*axis
	var steel:=Color(1.18,1.13,1.09)
	c.draw_set_transform(at,angle*p.face,Vector2(.805*p.face,.63))
	if amount<=0.:
		c.draw_texture(Gear._cell("qingya","sheathed"),-Gear._pivot("qingya","sheathed"),steel)
	else:
		var scabbard:=Gear._cell("qingya","scabbard")
		c.draw_texture(scabbard,-Gear._pivot("qingya","scabbard"),steel)
		# The drawn item points forward. Reverse it, show just hilt plus
		# exposed steel and cut the blade exactly at the throat.
		var draw:=16.+amount
		c.draw_set_transform(at,angle*p.face,Vector2(-.805*p.face,.63))
		var tip:=7.+draw/1.61
		c.draw_texture_rect_region(Gear._cell("qingya","drawn"),Rect2(-tip,-32,tip,64),Rect2(0,0,tip,64),steel)
		if not quiet and amount>=7.:
			var strength:=smoothstep(6.,10.,amount)*(1.-smoothstep(10.,12.,amount))
			c.draw_texture_rect_region(GILT,Rect2(-13,-19,21,38),Paint.cell(GILT,Vector2i(3,2),0),Color(.68,.92,1.,strength*.97))
	# Let the sleeve, fingers and fist cover the sheath in front of the chest.
	c.draw_set_transform_matrix(art.transform(p))
	var catch:=Vector2(mark[2]+2,mark[3]+2)
	for h in [catch,grip]:
		c.draw_texture_rect_region(art.sheet,Rect2((h-art.PIVOT)*.5-Vector2(2,2),Vector2(4,4)),
				Rect2(art.region().position+h-Vector2(4,4),Vector2(8,8)))


static func draw(c:Node2D,p,pose,art,behind:bool,quiet:bool)->void:
	if c.debug_suppress_weapons:return
	var i:int=art.frame
	match art.id:
		"yanqiu":Ink.draw(c,p,pose,art.age,i,behind,quiet)
		"xuanyi":
			if behind==(i>=8 and i<15):_fan(c,p,art,quiet)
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
