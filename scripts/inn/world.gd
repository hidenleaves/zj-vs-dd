extends RefCounted
## Coordinates are in 640 x 360 design pixels. No combat state is shared.
const Duel=preload("res://scripts/combat/duel.gd")
const Weapons=preload("res://scripts/presentation/equipped_weapons.gd")
const Ink=preload("res://scripts/presentation/fx/ink.gd")
const ROBOT=preload("res://assets/arena/robot.webp")
const FOX=preload("res://assets/characters/xuanling/combo/fox.png")
const CAST={boxer=1,bell=6,fan=4,sword=5,girl=3,shade=3,guard=5,trial=0}
var cache:Dictionary={}
var actors:Dictionary={}
var current:=""
func tex(id:String)->Texture2D:
	if not cache.has(id):
		cache[id]=load("res://assets/inn/world/"+id+".png")
	return cache[id]

func person(c,id:String,k:int,x:float,y:float,face:int,moving:bool,air:bool,t:float):
	var tick:=int(t*60)
	if not actors.has(id) or actors[id].hero!=k:
		var unit:=Duel.Fighter.new(160)
		unit.select(0 if k==6 else k,k==6)
		actors[id]={unit=unit,pose=Duel.motion_for(unit),tick=tick-1,hero=k}
	var data=actors[id]
	var p=data.unit
	var m=data.pose
	p.x=roundi(x)
	p.y=roundi(y-280)
	p.direction=face
	p.face=face
	p.visual_facing=face
	p.moving=moving
	p.grounded=not air
	var feet:=Vector2(p.x,p.y+280)
	c.draw_set_transform(feet,0,Vector2(1,.22))
	c.draw_circle(Vector2.ZERO,21,Color("140f24aa"))
	c.draw_set_transform(Vector2.ZERO)
	if m==null:
		var frame:=Duel.Pixels.robot_frame(p,tick)
		c.draw_set_transform(feet,0,Vector2(face,1))
		c.draw_texture_rect_region(ROBOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64))
	else:
		for j in clampi(tick-data.tick,0,4):m.advance(p)
		data.tick=tick
		var tint:=Color("382549") if id in ["shade","guard","trial"] else Color.WHITE
		if m.get("is_atlas_motion"):
			m=m.drawing_pose(p)
			var f:=float(m.facing_scale(int(m.facing)))
			feet+=m.visual_offset
			Weapons.draw_behind(c,p,m,feet,0,f,m.pose_scale,tint)
			c.draw_set_transform(feet,0,Vector2(f,1)*m.pose_scale)
			c.draw_texture(m.texture(),-m.anchor,tint)
			c.draw_set_transform(Vector2.ZERO)
			Weapons.draw_front(c,p,m,feet,0,f,m.pose_scale,tint)
		else:
			var pivot:=Vector2(m.pivot()) if k==3 else Vector2(120,96) if k==2 and m.using_sheet else Vector2(40,58)
			c.draw_texture(m.texture(),feet-pivot,tint)
			if k==3:Ink.brush(c,p,m,feet)
		if id in ["shade","guard","trial"]:
			c.draw_line(feet+Vector2(face*3,-44),feet+Vector2(face*11,-46),Color("ff494e"),2)
	c.draw_set_transform(Vector2.ZERO)

func paint(c:CanvasItem,room:String,cam:float,t:float,objects:Array,platforms:Array,actor:Dictionary,flags:Dictionary):
	if current!=room:
		cache.clear()
		actors.clear()
		current=room
	cam=roundf(cam)
	c.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw_texture(tex(room+"_sky"),Vector2(-roundf(cam*.5),0))
	var forest:=room in ["grove","path"]
	var night:=room in ["roof","dream"]
	if forest:
		var fall:=roundf(526-cam*.5)
		for j in 50:
			var x:=fall+j+int(sin(j*.22)*3)
			var y:=134+fposmod(t*127+j*43,83)
			c.draw_line(Vector2(x,123),Vector2(x,218),Color("bffaff65"))
			c.draw_line(Vector2(x,y),Vector2(x,y+10),Color("e0ffffaa"))
			c.draw_line(Vector2(x-12,218+sin(t*9+j)*3),Vector2(x+12,217),Color("a4e4f554"))
	if forest or room=="town":
		for j in 64:
			var x:=fposmod(j*139+t*13-cam*.5,680)-28
			c.draw_line(Vector2(x,215+j%36),Vector2(x+14,215+j%36),Color("aaf3ff70"))
	c.draw_texture(tex(room),Vector2(-cam,0))
	scenery(c,room,cam,t)
	if not forest and room!="vault" and not night:
		for i in 8:
			var x:=24+i*165-cam
			if x< -66 or x>706:continue
			var h:=97+int(sin(i*7.1)*28)
			c.draw_line(Vector2(x,0),Vector2(x,h),Color("2a1525"),2)
			c.draw_set_transform(Vector2(x,h),sin(t*1.8+i)*.13)
			c.draw_texture(tex("lamp"),Vector2(-24,-7))
			c.draw_texture(tex("halo"),Vector2(-72,-51),Color(1,1,1,.83+.16*sin(i+t*4)))
			c.draw_set_transform(Vector2.ZERO)
	for a in platforms:
		walkway(c,room,a[0]-cam,a[2],a[1]-a[0],t)
	for o in objects:
		var x:float=o.x-cam
		if x< -70 or x>710: continue
		if o.type=="npc" and not CAST.has(o.id):
			villager(c,o.id,t+o.x,Vector2(x,o.y))
		elif o.type=="npc" and CAST.has(o.id):
			if o.id in ["guard","shade","trial"] and flags.get(o.id,false):continue
			person(c,o.id,CAST[o.id],x,o.y,1 if actor.get("x",0)>o.x else -1,false,false,t)
		else:
			c.draw_set_transform(Vector2(x,o.y))
			var active:=flags.has(o.id)
			if o.id in ["wind","water","chime","vault"]:
				active=flags.has("seal") or o.id in flags.get("sequence",[])
			prop(c,o,t,active)
			c.draw_set_transform(Vector2.ZERO)
	if actor.has("hero"):
		person(c,"hero",actor.hero,actor.x-cam,actor.y,actor.face,actor.moving,actor.air,t)
	for j in 43:
		var x:=fposmod(j*167.4-cam*1.17+t*8+sin(j+t)*6,680)-20
		var y:=fposmod(j*47+t*(19 if forest else -9),350)
		var tint:=Color("beed88" if forest else "ff6258" if night else "ffc47a",.45+.4*sin(j+t*2))
		c.draw_line(Vector2(x,y),Vector2(x+(4 if forest else 1),y+sin(t*4+j)*3),tint,2)
	if forest:
		for j in 18:
			var x:=fposmod(j*73-cam*1.26,740)-50
			for k in 11:
				var v:=Vector2(x,360)
				var u:=Vector2((k-5)*10+sin(t+j)*5,-29-23*sin(k*.33+j))
				c.draw_colored_polygon(PackedVector2Array([v,v+u*.6+Vector2(-5,0),v+u,v+u*.6+Vector2(5,0)]),Color("101b30"))

func prop(c,o,t:float,done:bool):
	var gold:=Color("ffcf7b")
	var ink:=Color("25152d")
	var wood:=Color("804339")
	if o.id in ["tracks","scar"]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(-35,0),Vector2(-29,-27),Vector2(4,-39),Vector2(27,-33),Vector2(34,0)]),Color("26324a"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(-29,-27),Vector2(4,-39),Vector2(27,-33),Vector2(9,-25)]),Color("57746e"))
		for i in (3 if o.id=="tracks" else 1):
			var start:=Vector2(3+i*7,-33+i)
			var end:=start+Vector2(-22,26)
			c.draw_line(start,end,ink,4)
			c.draw_line(start,end,Color("ff9773" if o.id=="tracks" else "92d5ed"),1)
		if not done:c.draw_texture(tex("halo"),Vector2(-72,-93),Color(1,1,1,.34+.12*sin(t*4)))
		return
	match o.type:
		"echo":
			if done:return
			c.draw_texture(tex("halo"),Vector2(-72,-88),Color(1,.5,.4,.8))
			for i in 2:
				c.draw_arc(Vector2(0,-17),8+i*3,t+i,t+i+4.8,17,Color("ff5557"),2)
			c.draw_line(Vector2(-11,-13),Vector2(-32,-2),gold,1)
			c.draw_circle(Vector2(0,-17),3,gold)
			return
		"fox":
			var i:=int(t*8)%15
			c.draw_texture_rect_region(FOX,Rect2(-22,-39+sin(t*3)*2,44,40),Rect2(i%5*80+26,i/5*64+35,23,22))
			c.draw_texture(tex("halo"),Vector2(-72,-91),Color(.3,.9,1,.52))
		"bed":
			if o.id=="bed":
				c.draw_rect(Rect2(-44,-73,88,72),ink)
				c.draw_rect(Rect2(-36,-22,72,13),Color("ae7770"))
				c.draw_rect(Rect2(-32,-28,21,7),gold)
				for x in [-44,31]:
					c.draw_rect(Rect2(x,-67,14,63),Color("9e2836"))
					c.draw_rect(Rect2(x,-34,14,3),gold)
			else:
				for j in 4:c.draw_rect(Rect2(-21+j*4,-8-j*7,42-j*8,8),Color("53677d"))
				c.draw_circle(Vector2(0,-36),7,Color("9ffce5"))
		"door":
			c.draw_rect(Rect2(-25,-80,50,80),Color("1c1128df"))
			for x in [-28,22]:
				c.draw_rect(Rect2(x,-85,7,85),wood)
				c.draw_rect(Rect2(x,-82,2,75),gold)
			for j in 3:c.draw_rect(Rect2(-36+j*3,-90+j*4,72-j*6,4),Color("513140"))
			if o.id=="vault" and not done:
				for i in 6:
					c.draw_rect(Rect2(-24+i*8,-78,7,78),Color("45506a"))
				for i in 3:c.draw_circle(Vector2(-14+i*14,-40),5,ink)
				return
			var s:=-1 if o.id=="prev" else 1
			for j in [1,-1]:c.draw_line(Vector2(-5*s,-40+j*8),Vector2(5*s,-40),gold,2)
			return
		"box":
			c.draw_rect(Rect2(-17,-17,34,17),ink)
			c.draw_rect(Rect2(-15,-15,30,12),wood)
			c.draw_rect(Rect2(-17,-31 if done else -22,34,7),wood)
			for x in [-13,10]:c.draw_rect(Rect2(x,-21,3,19),gold)
			c.draw_rect(Rect2(-3,-18,6,6),gold)
		"sign":
			c.draw_rect(Rect2(-4,-44,8,44),wood)
			c.draw_rect(Rect2(-21,-56,42,35),ink)
			c.draw_rect(Rect2(-17,-53,34,27),Color("e3bb86"))
			for j in 5:c.draw_rect(Rect2(-11+j*5,-49,2,11+(j*7)%10),wood)
			c.draw_rect(Rect2(7,-34,5,5),Color("bd2632"))
		"stone":
			if o.id=="bridge":
				c.draw_circle(Vector2(0,21),4,Color("bf2f34"))
				for i in 4:c.draw_circle(Vector2(i*3-5,16+absi(2-i)),1,Color("fe6b5d"))
				if not done:
					c.draw_texture(tex("halo"),Vector2(-72,-51),Color(1,1,1,.67+.22*sin(t*4)))
					c.draw_arc(Vector2(0,22),9+2*sin(t*4),0,TAU,18,gold,1)
				return
			for j in 4:c.draw_rect(Rect2(-20+j*3,-8-j*4,40-j*6,8),Color("4c516a"))
			c.draw_rect(Rect2(-14,-49,28,35),Color("535977"))
			c.draw_circle(Vector2(0,-49),14,Color("797e8b"))
			c.draw_rect(Rect2(-9,-53,18,33),Color("283247"))
			if o.id in ["wind","water","chime","statue"]:
				var shine:=Color("83ffff") if done else gold
				for side in [1,-1]:
					c.draw_line(Vector2(8*side,-51),Vector2(18*side,-24),Color("5e6783"),7)
					c.draw_line(Vector2(9*side,-48),Vector2(16*side,-28),Color("9299a2"),2)
					c.draw_line(Vector2(9*side,-48),Vector2(3*side,-46),shine,2)
				c.draw_circle(Vector2(0,-61),5,Color("93999c"))
				c.draw_circle(Vector2(0,-31),9,Color("383b58"))
				if done:c.draw_arc(Vector2(0,-31),12+sin(t*3),0,TAU,24,shine)
				match o.id:
					"water":
						for i in 3:c.draw_line(Vector2(-6,-35+i*4),Vector2(6,-36+i*4),shine,2)
					"chime":
						c.draw_arc(Vector2(0,-30),5,PI,TAU,12,shine,2)
						c.draw_line(Vector2(-7,-29),Vector2(7,-29),shine,2)
						c.draw_circle(Vector2(0,-26),2,shine)
					_:c.draw_arc(Vector2(0,-31),5,-PI,2,16,shine,2)
			else:
				for j in 4:c.draw_line(Vector2(-5,-48+j*7),Vector2(5,-46+j*6),gold,2)
		"gear":
			for i in 3:c.draw_arc(Vector2(0,-30),10+i*6,0,TAU,28,gold,2)
			for i in 8:
				var u:=Vector2.from_angle(t+i*PI/4)
				c.draw_line(Vector2(0,-30)+u*15,Vector2(0,-30)+u*26,Color("67cfe0"),4)
		"loot":
			if done:return
			if o.id=="kite":
				for s in [-1,1]:
					c.draw_colored_polygon(PackedVector2Array([Vector2(0,-36),Vector2(15*s,-22),Vector2(0,-12)]),gold if s==1 else Color("de4158"))
					c.draw_line(Vector2(0,-12),Vector2(s*7,0),gold,2)
				return
			for j in [-1,1]:c.draw_line(Vector2.ZERO,Vector2(j*10,-16),Color("88dd73"),5)
			c.draw_circle(Vector2(0,-18),5,gold)
	if not done:
		c.draw_texture(tex("halo"),Vector2(-72,-102),Color(1,1,1,.4+.22*sin(t*4)))
		var pos:=Vector2(0,-66+sin(t*4)*3)
		c.draw_line(pos-Vector2(0,4),pos+Vector2(0,4),gold)
		c.draw_line(pos-Vector2(3,0),pos+Vector2(3,0),gold)

func scenery(c,room:String,cam:float,t:float):
	if room=="dream":return
	c.draw_texture(tex(room+"_detail"),Vector2(-cam,0))
	if room=="town" and cam>185:
		bridge(c,1030-cam,t)
	if room=="vault":
		for i in 5:
			var pivot:=Vector2(i*320-cam,141)
			if pivot.x < -130 or pivot.x>770:continue
			for j in 12:
				var a:=j*TAU/12-t*.23
				var u:=Vector2.from_angle(a)
				c.draw_arc(pivot,49,a,a+.21,6,Color("a3f9e5"),2)
				c.draw_line(pivot+u*67,pivot+u*71,Color("81f4eb"),2)
			var hand:=Vector2.from_angle(-t*.48-PI/2)
			c.draw_line(pivot-hand*19,pivot+hand*103,Color("3d2632"),5)
			c.draw_line(pivot-hand*18,pivot+hand*102,Color("ffd98b"),2)
			c.draw_circle(pivot,8,Color("653734"))
			c.draw_circle(pivot,5,Color("ffd679"))
	elif room in ["path","grove","town","roof"]:
		for j in 38:
			var pos:=Vector2(fposmod(113*j-cam*1.13+t*27+sin(j+t)*23,693)-25,fposmod(t*23+j*79,325))
			var leaf:=Vector2(5,sin(t*3+j)*3)
			var shade:=Color("7fcf78" if room=="path" else "ee3144" if room=="roof" else "ff99b1",.65)
			c.draw_line(pos,pos+leaf,shade,2)
			c.draw_line(pos+leaf,pos+leaf*.6+Vector2(1,-1),Color("ffe19cb0"))
		if room=="path":
			for i in 9:
				var x:=i*184-cam*.83+sin(t*.43+i)*17
				c.draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+45,0),Vector2(x-103,280),Vector2(x-183,280)]),Color("fffed012"))
	else:
		var lamps:Dictionary={room=[349,1159],hall=[594],temple=[329,927],shrine=[365,889]}
		for u in lamps.get(room,[]):
			var y:=183 if room=="room" else 218 if room=="hall" else 244
			c.draw_texture(tex("halo"),Vector2(u-cam-72,y-72),Color(1,1,1,.52+.19*sin(t*8+u)+.13*sin(t*13)))
			for j in 8:
				var dy:=fposmod(13*j+17*t,57)
				c.draw_rect(Rect2(u-cam+29*sin(j)+3*cos(t+j),y-dy,1,2),Color("ffc777",1-dy/57))

func walkway(c,room:String,x:float,y:float,w:float,t:float):
	if x+w < -35 or x>675:return
	var forest:=room in ["grove","path"]
	var beam:=Color("2d1b2a")
	var dark:=Color("29203c" if room=="vault" else "19313b" if forest else "412035")
	var mid:=Color("366270" if room=="vault" else "497464" if forest else "88443b")
	var rim:=Color("83e3da" if room=="vault" else "a9d27d" if forest else "ffb577")
	c.draw_rect(Rect2(x+5,y+8,w,7),Color("100b213a"))
	for s in [1,-1]:
		var u:=x+15 if s==1 else x+w-15
		if room in ["room","hall","town","temple","shrine"]:
			var height:=minf(280-y,49)
			c.draw_line(Vector2(u,y+7),Vector2(u,y+height),beam,7)
			c.draw_line(Vector2(u,y+7),Vector2(u,y+height),mid,3)
			c.draw_line(Vector2(u,y+34),Vector2(u+s*28,y+8),beam,6)
			c.draw_line(Vector2(u,y+32),Vector2(u+s*27,y+7),mid,2)
			c.draw_rect(Rect2(u-5,y+height-5,10,6),dark)
			c.draw_rect(Rect2(u-4,y+height-4,8,1),rim)
		if forest:
			c.draw_line(Vector2(u,y+9),Vector2(u-s*21,0),dark,2)
			for j in range(12,int(y),22):c.draw_line(Vector2(u-s*21*j/y,y-j),Vector2(u-s*21*j/y+7,y-j+8),mid,3)
		if room in ["vault","roof"]:
			for k in 4:c.draw_rect(Rect2(u-12+k*2,y+8+k*3,24-k*4,3),dark if k%2 else mid)
			c.draw_arc(Vector2(u,y+14),10+2*sin(t*3),.25,PI-.25,12,rim,1)
	c.draw_rect(Rect2(x,y,w,11),beam)
	c.draw_rect(Rect2(x,y+1,w,6),mid)
	c.draw_rect(Rect2(x,y,w,2),rim)
	for j in range(4,int(w)-9,14):
		c.draw_rect(Rect2(x+j,y+2,2,6),dark)
		c.draw_rect(Rect2(x+j+2,y+3,1,1),rim)
		if forest:
			c.draw_line(Vector2(x+j,y+5),Vector2(x+j+sin(t+j)*4,y+11+j%12),mid,2)
			c.draw_line(Vector2(x+j,y+6),Vector2(x+j+4,y+12),rim,2)
	for u in [x+8,x+w-10]:
		c.draw_rect(Rect2(u-3,y+1,8,11),dark)
		c.draw_rect(Rect2(u-3,y+5,8,2),rim)

func villager(c,id:String,t:float,pos:Vector2):
	var scale_factor:=.74 if id=="child" else 1.
	var beat:=sin(t*2.7)
	var lift:=roundf(beat)
	c.draw_set_transform(pos,0,Vector2.ONE*scale_factor)
	c.draw_texture_rect_region(tex(id),Rect2(-20,-64+lift,40,42),Rect2(0,0,40,42))
	c.draw_texture_rect_region(tex(id),Rect2(-20,-22,40,22),Rect2(0,42,40,22))
	if fposmod(t,3.9)<.13:
		for x in [-7,1]:
			c.draw_rect(Rect2(x,-49+lift,2,4),Color("ffcf95"))
			c.draw_rect(Rect2(x-1,-47+lift,4,1),Color("2b1927"))
	var u:=clampf((sin(t*1.9)+.1)*1.65,0,1)
	var wrist:=Vector2(-5,-27-u*12)
	var cloth:=Color("9a6235" if id=="monk" else "7a3c44" if id=="host" else "464374" if id=="guest" else "205457" if id=="trader" else "bf5143")
	c.draw_line(Vector2(-11,-31),wrist,Color("231727"),11)
	c.draw_line(Vector2(-11,-31),wrist,cloth,8)
	c.draw_circle(wrist,3,Color("ffc095"))
	match id:
		"trader","guest":
			c.draw_rect(Rect2(wrist.x,wrist.y-3,10,6),Color("c3d3cb"))
			c.draw_rect(Rect2(wrist.x,wrist.y-4,10,2),Color("63352e"))
			for j in 6:
				var h:=fposmod(t*9+j*2,13)
				c.draw_rect(Rect2(wrist.x+4+sin(h*.4+t)*2,wrist.y-h-5,2,2),Color("fff8dc",.56-h*.04))
		"child":
			c.draw_line(wrist,wrist+Vector2(-15,-20),Color("edbb63"),2)
			for j in 4:
				var dir:=Vector2.from_angle(t*4+j*PI/2)
				var p:=wrist+Vector2(-15,-20)
				c.draw_line(p,p+dir*9,Color("f54b39" if j%2 else "ffe89d"),4)
		"host":
			c.draw_rect(Rect2(-4,-32,17,14),Color("edd890"))
			for j in 4:c.draw_rect(Rect2(j*3,-30,1,7),Color("926244"))
			c.draw_line(wrist+Vector2(-6,-7),wrist+Vector2(10,4),Color("321d23"),2)
		"monk":
			for j in 10:c.draw_circle(wrist+Vector2(4*cos(j*.62),8+sin(j*.62)*8),2,Color("562938" if j%2 else "ffae57"))
	c.draw_set_transform(Vector2.ZERO)

func bridge(c,x:float,t:float):
	# Keep the clue just below the deck, under the moving waterline.
	var stone:=Color("626077")
	var pale:=Color("bda48b")
	var shade:=Color("24223d")
	for i in 16:
		var r:=1.-absf(i-7.5)/8.
		var u:=x+(i-8)*19
		var h:=int(22*r)
		c.draw_rect(Rect2(u,247-h,19,33+h),shade)
		c.draw_rect(Rect2(u+1,247-h,17,29+h),stone)
		c.draw_rect(Rect2(u,247-h,19,4),pale)
		for j in 3:c.draw_rect(Rect2(u+2,259-h+j*5,3+(i*j)%11,1),Color("48445f"))
		if i%3==0:
			c.draw_rect(Rect2(u,228-h,14,52+h),shade)
			c.draw_rect(Rect2(u+1,230-h,9,47+h),stone)
			c.draw_rect(Rect2(u+2,230-h,2,47+h),pale)
			c.draw_circle(Vector2(u+6,228-h),8,stone)
			c.draw_circle(Vector2(u+5,225-h),5,pale)
	for j in 15:
		var u:=x-145+j*19
		c.draw_rect(Rect2(u,280,20,19),shade)
		c.draw_rect(Rect2(u+1,281,18,13),stone)
		c.draw_rect(Rect2(u,281,19,2),pale)
	for j in range(0,64,2):
		var w:=sqrt(float(j))*15
		c.draw_rect(Rect2(x-w,296+j,w*2,2),Color("174359").lerp(Color("37778b"),j/64.))
		for k in [-1,1]:
			c.draw_rect(Rect2(x+k*w-7,296+j,14,2),stone if j%10 else shade)
			c.draw_rect(Rect2(x+k*w-2,296+j,3,2),pale)
	for j in 63:
		var y:=j*43%56+5
		var w:=sqrt(float(y))*14
		c.draw_line(Vector2(x+(w-14)*sin(t+j),296+y),Vector2(x+(w-14)*sin(t+j)+10,296+y),Color("96e8ee80"))
