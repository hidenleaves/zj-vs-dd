extends RefCounted
const ATLAS=preload("res://assets/characters/yanchi/spear.png")
const FX=preload("res://assets/characters/yanchi/frost.png")
var origin:=Vector2.ZERO
var cast_x:=0
var landing_age:=-1
var frame:=0
var time:=0
var facing:=1
var sprite:=AtlasTexture.new()
static var reverse:Texture2D

func advance(p)->void:
	time+=1
	if p.state!=p.State.ATTACK or p.age<=1:
		cast_x=p.x
		landing_age=-1
	elif landing_age<0 and p.grounded and ((p.move==4 and p.age>=18) or (p.move==5 and p.confirmed and p.age>=61)):
		landing_age=p.age
	facing=p.face
	match p.state:
		p.State.ATTACK:frame=attack(p)
		p.State.DASH:frame=45 if p.dash>4 else 47
		p.State.GUARD:frame=51
		p.State.BLOCK:frame=52
		p.State.STUN:frame=53 if p.grounded else 54
		p.State.KO:frame=54
		p.State.DOWN:frame=55
		p.State.RISE:frame=56
		_:
			if not p.grounded:frame=49 if p.vy<0 else 50
			elif p.moving:frame=57+(time/3)%6
			else:frame=[0,11,12,11][time/18%4]
	if facing<0 and reverse==null:
		var image:=ATLAS.get_image()
		image.flip_x()
		reverse=ImageTexture.create_from_image(image)
	sprite.atlas=ATLAS if facing>0 else reverse
	sprite.region=Rect2((frame%8 if facing>0 else 7-frame%8)*144,frame/8*96,144,96)

func texture()->AtlasTexture:
	return sprite

func attack(p)->int:
	var t:int=p.age
	match p.move:
		1:return 1 if t<4 else 2 if t<10 else 0
		2:return [3,36,37,4,5,5,38][mini(6,t/2)]
		3:return 6 if t<5 else 7 if t<8 else 8 if t<15 else 0
		7:return 39 if t<4 else 40 if t<7 else 41 if t<17 else 11
		6:return 49 if t<4 else 22 if t<10 else 50
		4:return [18,19,20,21,22,23,56,11][mini(7,t/4)]
		8:
			if p.spear_counter:return 15 if t<6 else 16 if t<13 else 17 if t<23 else 11
			return 12 if t<7 else 13 if t<14 else 14 if t<21 else 11
		5:
			if t<13:return 24
			if t<25:return 25 if t<19 else 26
			if t<39:return 27 if t<28 else 28 if t<35 else 29
			if t<55:return [30,42,43,44][(t-39)/4]
			if t<69:return 33 if t<60 else 34 if t<66 else 35
	return 0

# Drawn in facing-local coordinates. Keep the opaque art on a separate pass
# from the silhouettes so a near-side fighter never hides the other's hands.
const CUTS := [Rect2(0,0,640,155),Rect2(0,169,640,124),Rect2(0,304,640,165),Rect2(0,483,640,157)]
const DETAILS := [Rect2(1,67,246,111),Rect2(262,10,248,222),Rect2(7,269,244,224),Rect2(265,269,239,213)]
static var accents:Texture2D

func brush(c:CanvasItem, id:int, center:Vector2, size:Vector2, opacity:float, angle:=0.0)->void:
	if opacity<=0.01:return
	if id>=4 and not accents:accents=load("res://assets/characters/yanchi/swallow.png")
	c.draw_set_transform(origin+Vector2(facing*center.x,center.y),angle*facing,Vector2(facing,1))
	c.draw_texture_rect_region(FX if id<4 else accents,Rect2(-size*.5,size),CUTS[id] if id<4 else DETAILS[id-4],Color(1,1,1,opacity))

func pulse(t:int, first:int, peak:int, end:int)->float:
	return smoothstep(first,peak,t)*(1.0-smoothstep(peak,end,t))

func effects(c,p,feet:Vector2,behind:bool,low:bool)->void:
	if p.state!=p.State.ATTACK:return
	origin=feet
	var t:int=p.age
	var strength:=.62 if low else 1.
	var u:=float(t)
	if p.move==8 and p.spear_counter:
		if behind and t<15:
			var dx:float=(cast_x-p.x)*facing
			c.draw_set_transform(feet,0,Vector2(facing,1))
			c.draw_texture_rect_region(ATLAS,Rect2(dx-72,-89,144,96),Rect2(1008,96,144,96),Color(.62,.9,1,.44*pulse(t,0,5,14)*strength))
			if not low:brush(c,4,Vector2(dx-3,-32-u),Vector2(54,24),pulse(t,3,8,15),-.22)
		elif not behind:
			brush(c,1,Vector2(38,-31),Vector2(74,15),pulse(t,11,14,21)*strength)
	elif p.move==8:
		if behind:
			var k:=smoothstep(8.,14.,u)
			var mouth:=lerpf(36.,124.,k)
			var span:=lerpf(54.,134.,k)
			brush(c,0,Vector2(mouth-.5*span,-24+2*cos(.7*u)),Vector2(span,24+18*k),strength*smoothstep(7.,13.,u)*(1.-smoothstep(18.,24.,u)))
		elif not low:
			brush(c,1,Vector2(54,-23),Vector2(94,13),.66*pulse(t,11,14,19))
			brush(c,7,Vector2(112,-24),Vector2(44,40),.8*pulse(t,14,18,24))
	elif p.move==4:
		if behind and not low:
			brush(c,4,Vector2(-12,-19),Vector2(70,32),pulse(t,1,6,12),-1.06)
		if not p.grounded and t>=13 and not behind:
			brush(c,1,Vector2(3,-35),Vector2(98,20),pulse(t,12,18,24)*strength,.97)
	elif p.move==5:
		if behind:
			brush(c,6,Vector2(34,-33),Vector2(67,72),strength*pulse(t,9,14,20),-.28)
			if p.confirmed:
				brush(c,1,Vector2(-12,-19),Vector2(192,28),strength*pulse(t,24,29,38),-.04)
				var spin:=pulse(t,36,45,57)
				brush(c,5,Vector2(14,-29),Vector2(112,100),spin*strength,(u-38)*.31 if not low else 0.)
				brush(c,6,Vector2(34,-19),Vector2(106,92),strength*pulse(t,56,61,68),1.84)
		elif p.confirmed and not low:
			brush(c,6,Vector2(33,-31),Vector2(100,77),pulse(t,26,30,36),.53)
			brush(c,3,Vector2(13,-29),Vector2(91,29),.75*pulse(t,40,45,52),(u-45)*.31)
			brush(c,7,Vector2(39,-21),Vector2(67,58),pulse(t,59,62,68))
	elif not behind:
		match p.move:
			1,7:
				var reach:=int(p.moves[p.move].reach)
				var start:=int(p.moves[p.move].start)
				brush(c,1,Vector2(reach*.61,-29),Vector2(reach*.86,12 if p.move==1 else 19),strength*pulse(t,start-2,start+1,start+7))
			2:brush(c,3,Vector2(25,-25),Vector2(84,28),strength*pulse(t,3,7,13),-.09)
			3:brush(c,6,Vector2(34,-25),Vector2(55,51),strength*pulse(t,3,7,13),.08)
			6:brush(c,1,Vector2(13,-23),Vector2(73,13),strength*pulse(t,2,5,11),.85)
	if landing_age>=0 and p.move in [4,5]:
		var age:=t-landing_age
		var at:=38. if p.move==5 else 31.
		if behind:
			var h:=lerpf(24.,48. if p.move==5 else 36.,smoothstep(-1.,3.,age))
			brush(c,2,Vector2(at,-.4*h),Vector2(135 if p.move==5 else 110,h),strength*(1.-smoothstep(4.,12.,age)))
		elif not low:
			brush(c,7,Vector2(at,-12.-age*2),Vector2(60+age*7,32+age*3),.82*pulse(age,-1,3,12))
	c.draw_set_transform(Vector2.ZERO)


func impact(c:CanvasItem,event:Dictionary,age:int,low:bool)->void:
	if age>=11:return
	var prior:=facing
	var prior_origin:=origin
	facing=int(event.side)
	origin=event.spear_at
	var finisher:bool=event.move==5 and event.strike_index==4
	var weight:=1.4 if finisher else 1.13 if event.move in [4,7,8] else 0.88
	var direction:float={2:.62,3:-.28,4:1.74,6:1.46}.get(event.move,.33)
	if event.move==5:direction=[-.25,.56,-.62,1.87][clampi(event.strike_index-1,0,3)]
	var peak:=weight*(1.-smoothstep(1.,7.,age))
	if age<7:
		brush(c,6,Vector2.ZERO,Vector2(28,26)*peak,(.68 if low else 1.),direction)
	if not low:
		var k:=smoothstep(0.,10.,age)
		brush(c,7,Vector2(6*k,-4*k),Vector2(24+32*k,21+22*k)*weight,.88*(1.-k),direction*.23)
	c.draw_set_transform(Vector2.ZERO)
	facing=prior
	origin=prior_origin
