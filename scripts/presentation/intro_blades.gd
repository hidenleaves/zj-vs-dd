extends RefCounted
## Stage props only. Their anchors are measured on the arrival drawings, not
## borrowed from the character's idle, attack, guard or ultimate animations.
const Spear=preload("res://scripts/presentation/intro_spear.gd")
const Ink=preload("res://scripts/presentation/intro_ink.gd")
const Gear=preload("res://scripts/presentation/equipped_weapons.gd")
const Paint=preload("res://scripts/presentation/fx/painted.gd")
const GILT=preload("res://assets/vfx/painted/gilt.png")
# Original body paintings, 176 x 144 with the same sole as the live atlas.
# Cel numbers are independent of the authoritative opening/relay clock.
const GREET_Q:=[0,28,3,29,7,16,11,17,15,18,19,0,23,1,27,2,30,20,33,21,36,22,39,23,42,22,44,21,46,20,48,2,50,3,57,4,64,5,69,6,79,5,83,4,87,3,90,7,93,19,96,2,99,8,102,1,105,0,108,18,111,17,114,16,117,32,120,33,123,34,126,31,128,30,130,28]
const GREET_X:=[0,31,4,32,8,33,11,34,14,35,17,16,20,0,23,17,26,1,29,18,32,20,35,19,38,21,41,22,44,23,49,24,52,25,55,26,58,5,61,6,64,27,67,7,70,11,73,12,76,8,79,9,86,10,92,9,97,8,101,12,104,11,107,15,110,27,113,16,116,28,119,29,122,30,126,31]
const RECOGNIZE:=[0,28,6,29,10,16,15,17,22,18,27,0,34,1,39,2,44,8,49,20,54,21,59,22,65,24,73,25,80,26]
const PRESS:=[0,28,5,16,12,17,18,18,23,0,29,1,34,2,37,20,42,21,47,22,51,24,57,25,64,26]
const LOWER:=[0,27,9,26,14,25,19,24,23,22,27,21,31,20,35,2,39,1,43,0,47,18,51,17,55,16,60,32,64,31,68,28]
const WARN:=[0,31,10,30,15,29,20,28,24,16,30,11,34,12,38,13,44,14,55,13,63,14,79,13,87,12,93,11,101,7,114,6]
const SMILE:=[0,31,10,32,18,33,23,34,27,35,31,16,37,12,43,8,48,9,57,10,66,9,74,8,79,12,84,11,90,7,96,27,100,6,107,5,112,26,118,17,123,1,128,18]
const RETURN_X:=[0,18,7,1,14,17,21,26,28,5,35,6,42,27,49,7,55,11,62,15,69,16,76,28,82,29,88,30,95,31]
const STAND_X:=[0,6,7,7,14,11,20,12,26,8,34,12,41,11,53,16,61,28,68,29,76,30,81,31]
const GUARD_X:=[0,31,7,32,13,33,22,34,28,35,37,16,43,27,50,11,65,12,76,11,82,27,89,16,96,30,101,31]
const VICTORY_Q:=[0,28,24,16,32,17,38,18,44,0,50,1,55,2,60,20,65,21,71,22,76,24,84,25,94,24,101,22,109,21,116,20,122,2,129,1,135,0,141,18,148,17,154,16,161,32,170,33,177,34,185,31,193,29,202,28]
const VICTORY_X:=[0,31,24,32,29,33,34,34,40,35,45,16,50,12,55,8,60,9,73,10,81,9,88,8,94,12,101,11,109,7,115,6,122,26,128,17,135,1,141,18,148,20,155,21,161,22,170,23,182,24,192,23,201,22]
const FAN:=[
	[102,53,-23,.49],[88,74,38,.11],[97,86,85,.11],[98,88,100,.10],
	[103,75,52,.12],[104,65,-10,.37],[104,57,-26,.56],[102,54,-46,.72],
	[99,49,-139,.86],[95,41,-179,.98],[95,42,-183,1.],[100,53,-55,.77],
	[98,52,-68,.88],[110,50,-11,.14],[119,46,-8,.10],[101,53,-52,.76],
	[97,50,-55,.78],[93,65,2,.28],[84,79,57,.1],[67,81,122,.1],
	[79,79,87,.1],[80,76,125,.1],[81,76,144,.1],[85,76,156,.1],
	[78,78,136,.1],[90,75,63,.1],[97,65,13,.24],[101,54,-36,.7],
	[107,55,-49,.68],[106,55,-54,.73],[105,56,-58,.75],[103,55,-56,.8],
	[101,56,-59,.75],[100,57,-63,.74],[101,57,-69,.71],[102,56,-68,.72]
]

static func _key(keys:Array,t:int)->int:
	for i in range(keys.size()-2,-1,-2):
		if keys[i]<=t:return keys[i+1]
	return keys[1]

static func _meet(a,t:int)->int:
	var fan:bool=a.id=="xuanyi"
	if a.relay_pair:
		var at:=maxi(0,t-44) if a.answer else t
		var release:=72 if a.answer else 76
		if at<release:
			var phase:=roundi(at*1.82)
			if fan:return _key(SMILE if a.answer else WARN,phase)
			return _key(PRESS if a.answer else RECOGNIZE,phase) if phase<90 else 27
		var u:=roundi((at-release)*(3.28 if a.answer else 1.55))
		if fan:return _key(RETURN_X if a.answer else STAND_X,u)
		return _key(LOWER,u)
	if a.echo=="sword":
		if fan:return _key(RETURN_X if a.answer else STAND_X,t)
		var push:=40 if a.answer else 17
		if t<push:return 26
		return _key(LOWER,t-push)
	if fan:return _key(SMILE if a.answer else WARN,t)
	return _key(PRESS if a.answer else RECOGNIZE,t)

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
			elif art.echo=="tea":art.frame=_key(GUARD_X,t)
			else:art.frame=_key(GREET_X if art.id=="xuanyi" else GREET_Q,t)

static func _fan(a,pose)->Dictionary:
	var k:int=a.frame
	var mark:Array=FAN[k]
	var width:=float(mark[3])
	var angle:=float(mark[2])
	var returning:bool=a.echo=="sword" or a.relay_pair and a.age>=(116 if a.answer else 76)
	if a.echo=="curtain":
		if a.age>=91:width=minf(width,clampf(1.-float(a.age-91)/14.,.09,1.))
	elif a.duel_pair and not returning:
		var local:int=maxi(0,a.age-44) if a.answer and a.relay_pair else a.age
		var beat:=roundi(local*1.82) if a.relay_pair else local
		var snap:=77 if a.answer else 19
		width=minf(width,clampf(1.-float(beat-snap)/11.,.10,1.))
		if not a.answer and k in [11,12]:angle=-22.
		if a.answer and beat>82 and k==8:angle=-128.
	elif not a.duel_pair and a.echo.is_empty() and a.age<40:
		width=minf(width,clampf(1.-float(a.age-12)/17.,.11,1.))
	if k==31 and pose and a.echo!="curtain":
		var phase:=TAU*float(int(pose.time)%46)/46.
		var turn:=cos(phase+.12*(1.-cos(phase)))
		angle=-66.+10.*turn
		width=.74+.06*turn
	var veil:=k in [8,9,10]
	var state:="closed" if width<.22 else "half" if width<.56 else "open"
	return {"hand":[mark[0],mark[1]],"angle":angle,"fan":state,
		"fan_width":.31 if veil else clampf(width*1.47,.45,.96) if state=="half" else width if state=="open" else 1.}

static func _sword(a)->Dictionary:
	var i:int=a.frame
	var y:=51.
	var x:=73.
	if i>=28:y+=[0.,1.,1.,1.,-1.,-1.,-1.,0.][i-28]
	elif i in [21,22,23,24,25,26,27]:
		x=70.
		y=52. if i<26 else 53. if i==26 else 55.
	elif i<16:x=71.
	var angle:=-64.
	var sleeve:=[[80,48],[90,49],[88,65],[79,74],[75,86],[62,90],[70,66]]
	if i<28:sleeve=[[75,46],[85,48],[84,61],[76,70],[71,83],[59,85],[62,66]]
	if i in [21,22,23,24,25,26,27]:sleeve=[[75,47],[81,49],[76,60],[71,71],[61,76],[58,55],[65,48]]
	var desc:={"hand":[90,80],"back":[x,y],"angle":116.,"sheath_angle":angle,"near_arm":sleeve,"visual_sword":"sheathed"}
	if i in [24,25,26,27]:
		var n:=i-24
		var amount:float=[.035,.13,.23,.28][n]
		var wrist:=Vector2(x,y)+Vector2.RIGHT.rotated(deg_to_rad(angle))*(8.+roundf(amount*34.))*1.132
		desc.hand=[wrist.x,wrist.y]
		desc.exposed=amount
		desc.visual_sword="drawn"
	return desc

static func draw(c:Node2D,p,pose,art,behind:bool,quiet:bool)->void:
	if c.debug_suppress_weapons:return
	var i:int=art.frame
	if art.id=="yanqiu":
		Ink.draw(c,p,pose,art.age,i,behind,quiet)
	elif art.id in ["qingya","xuanyi"] and not behind:
		var base:=Vector2(p.x,280.+p.y)
		art.current=_sword(art) if art.id=="qingya" else _fan(art,pose)
		Gear.draw_front(c,p,art,base,0.,float(p.face),.5,Color.WHITE,false,true)
		if not quiet and art.id=="qingya" and i in [25,26] and art.echo.is_empty() and art.age<86:
			var mouth=art.current.back
			var at:=base+Vector2((mouth[0]-88.)*p.face,mouth[1]-132.)*.5
			c.draw_set_transform(at,deg_to_rad(-64.)*p.face,Vector2(p.face,1.))
			c.draw_texture_rect_region(GILT,Rect2(-7,-11,19,22),Paint.cell(GILT,Vector2i(3,2),0),Color(.68,.92,1.,.73))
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
