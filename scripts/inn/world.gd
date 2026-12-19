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
		var x:float=a[0]-cam
		var w:float=a[1]-a[0]
		var y:float=a[2]
		c.draw_rect(Rect2(x,y,w,10),Color("251a30"))
		c.draw_rect(Rect2(x,y+1,w,4),Color("547878" if forest else "945341"))
		c.draw_rect(Rect2(x,y,w,1),Color("a1e796" if forest else "ffb871"))
		for j in range(5,int(w)-3,17):
			c.draw_rect(Rect2(x+j,y+2,2,6),Color("422634"))
			if forest:c.draw_line(Vector2(x+j,y+4),Vector2(x+j+5,y+10+j%9),Color("336047"),2)
		for u in [x+8,x+w-10]:
			c.draw_rect(Rect2(u-3,y+4,8,9),Color("402438"))
			c.draw_rect(Rect2(u-3,y+5,8,2),Color("cea36b"))
	for o in objects:
		var x:float=o.x-cam
		if x< -70 or x>710: continue
		if o.type=="npc" and CAST.has(o.id):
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
	match o.type:
		"npc":
			var h:=44 if o.id=="child" else 63
			h+=roundi(sin(t*3+o.x))
			c.draw_texture_rect(tex(o.id),Rect2(-19,-h,38,h),false)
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
			var rise:float=1.-pow(1.-clampf((t-c.opened_at.get(o.id,t-1.))/.32,0.,1.),3.) if done else 0.
			c.draw_rect(Rect2(-17,-22-9*rise,34,7),wood)
			for x in [-13,10]:c.draw_rect(Rect2(x,-21,3,19),gold)
			c.draw_rect(Rect2(-3,-18,6,6),gold)
		"sign":
			c.draw_rect(Rect2(-4,-44,8,44),wood)
			c.draw_rect(Rect2(-21,-56,42,35),ink)
			c.draw_rect(Rect2(-17,-53,34,27),Color("e3bb86"))
			for j in 5:c.draw_rect(Rect2(-11+j*5,-49,2,11+(j*7)%10),wood)
			c.draw_rect(Rect2(7,-34,5,5),Color("bd2632"))
		"stone":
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


