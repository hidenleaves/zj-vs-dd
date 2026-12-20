extends RefCounted
## 玄玲的拳路、召唤和追击。

const Draw = preload("res://scripts/presentation/fx/primitives.gd")
const Roar = preload("res://scripts/presentation/fx/xuanling_ultimate.gd")
const Thunder = preload("res://scripts/presentation/fx/xuanling_lightning.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const PORTAL = preload("res://assets/vfx/pixelfx/portal.png")
const RUNE = preload("res://assets/vfx/pixelfx/rune.png")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const ICE := Color("71f5ff")
const HOT := Color("ffb443")
const WHITE := Color("fffbe7")
const FOX_RISE := preload("res://assets/characters/xuanling/fox_rise.png")


# Xuanling's fist trails use the pose origin. Contact flashes are drawn
# separately from Duel events so a miss never produces the hit burst.
static func _fox_trail(c:CanvasItem, root:Vector2, bend:Vector2, end:Vector2, width:float, hue:Color, a:float) -> void:
	var prev := root
	for i in range(1,21):
		var u := i*0.05
		var q := root.lerp(bend,u).lerp(bend.lerp(end,u),u)
		var w := width*sin((u-0.025)*PI)
		c.draw_line(prev,q,Color(hue,a*0.23),w*2.6,true)
		c.draw_line(prev,q,Color(hue,a*0.88),w,true)
		c.draw_line(prev,q,Color(WHITE,a),maxf(0.4,w*0.34),true)
		prev=q


static func fox_fist(c:CanvasItem, feet:Vector2, face:float, move:int, t:int, reduced:bool) -> void:
	var u := smoothstep(-3,3,t)
	var a := smoothstep(-3,0,t)*(1.0-smoothstep(1,8,t))
	if a<0.01:
		return
	var root := Vector2(6,-27)
	var bend := Vector2(16,-29)
	var tip := Vector2(17+23*u,-32)
	if move==2:
		root=Vector2(4,-13)
		bend=Vector2(35,-19)
		tip=Vector2(30-12*u,-32-35*u)
	elif move==7:
		root=Vector2(-15,-57)
		bend=Vector2(38,-64)
		tip=Vector2(38,-43+39*u)
	var axis := Vector2(face,1)
	var q := feet+tip*axis
	var ember := Color("ff4c29")
	var light := Color("ffb344")
	if reduced:
		_fox_trail(c,feet+root*axis,feet+bend*axis,q,2.2,light,a*0.53)
		return
	Draw.halo(c,q,Vector2.ONE*(19 if move==1 else 28),ember,a*0.81)
	var normal := (tip-bend).normalized().orthogonal()
	for i in range(-1,2):
		var shift := normal*i*(0.63 if move==1 else 1.0)
		var tail := root+shift*3-Vector2(absf(i)*2,0)
		var point := tip+shift*4-(tip-bend).normalized()*absf(i)*4
		_fox_trail(c,feet+tail*axis,feet+(bend+shift*8)*axis,feet+point*axis,3.6 if i==0 else 1.25,light if i==0 else ember,a)
	for j in 9:
		var k := fposmod(j*0.618+0.053*t,1)
		var dust := root.lerp(bend,k).lerp(bend.lerp(tip,k),k)+normal*sin(j*33.0)*(4+u*7)
		var at := feet+dust*axis
		Draw.streak(c,at,at+(tip-root).normalized()*axis*(3+j%4),0.74,Color(HOT,a*sin(k*PI)))


static func fox_hit(c:CanvasItem, at:Vector2, move:int, face:float, age:int) -> void:
	var u := clampf(age/12.0,0,1)
	var a := (1-u)*(1-u)
	var cold := move in [3,8]
	var hue := Color("68eeff") if cold else Color("ffb133")
	var outer := Color("9662ff") if cold else Color("ff4422")
	var angle := -1.27 if move in [2,3] else (0.91 if move==7 else -0.09)
	var axis := Vector2(face,1)
	Draw.halo(c,at,Vector2.ONE*26,outer,a*0.87)
	Draw.sparkle(c,at,11*a+1,hue,a)
	for j in 13:
		var ray := Vector2.from_angle(angle+sin(j*2.4)*1.24)*axis
		var r := (11+j%5*5)*(0.42+1.25*u)
		var point := at+ray*r
		var start := at+ray*r*(0.21+0.75*u)
		Draw.streak(c,start,point,1.36,Color(hue if j%2 else outer,a))
		if j%3==0:
			Draw.sparkle(c,point,2.6,hue,a)
	var slash := Vector2.from_angle(angle)*axis*(16+u*17)
	Draw.streak(c,at-slash*0.62,at+slash,1.45,Color(WHITE,a))


static func _fox_seal(c:CanvasItem, at:Vector2, t:int, reduced:bool) -> void:
	var a := smoothstep(4,12,t)*(1.0-smoothstep(15,27,t))
	if a<0.01:
		return
	var violet := Color("9961ff")
	Draw.halo(c,at,Vector2(69,19),violet,a*0.8)
	if reduced:
		return
	var r := 45*smoothstep(4,12,t)+smoothstep(13,24,t)*10
	c.draw_set_transform(at,0,Vector2(1,0.26))
	for j in 6:
		var phase := j*TAU/6+t*0.072
		c.draw_arc(Vector2.ZERO,r,phase,phase+0.86,18,Color(ICE,a*0.84),1.4,true)
		c.draw_arc(Vector2.ZERO,maxf(0.5,r-3),phase,phase+1.0,18,Color(violet,a),1.2,true)
	c.draw_set_transform(Vector2.ZERO)
	for j in 6:
		var phase := j*TAU/6+t*0.072
		var q := at+Vector2.from_angle(phase)*Vector2(r,r*0.26)
		Draw.sparkle(c,q,3.4,ICE,a)


static func _fox_rise(c:CanvasItem, floor_at:Vector2, center:Vector2, t:int) -> void:
	var u := (t-11)/11.0
	var a := maxf(0,sin(u*PI))
	var height := maxf(6,floor_at.y-center.y+14)
	Draw.halo(c,center,Vector2(51,66),Color("9350ff"),a*0.78)
	for i in [-1,1]:
		var side := float(i)
		var root := floor_at+Vector2(8*side,0)
		var bend := floor_at+Vector2(53*side,-height*0.43)
		var tip := floor_at+Vector2(23*side,-height)
		_fox_trail(c,root,bend,tip,3.1,ICE,a)
		for j in 8:
			var k := fposmod(j*0.618+0.06*t,1)
			var at := root.lerp(bend,k).lerp(bend.lerp(tip,k),k)
			at.x+=side*(4+j%3*3)
			Draw.sparkle(c,at,1.5+j%3,ICE,a*sin(k*PI))


static func rune(c:CanvasItem,x:int,t:int,reduced:bool,floor_y:=0) -> void:
	_fox_seal(c,Vector2(x,279+floor_y),t,reduced)
	var u:=clampf((t-4)/7.0,0,1)
	var fade:=1.0-smoothstep(16,30,t)
	var radius:=0.56+0.33*smoothstep(0,1,u)
	Draw.cell(c,RUNE,clampi(t-4,0,31),Vector2(136,100),Vector2(68,80),Vector2(x,279+floor_y),Vector2.ONE*radius,u*fade*(0.64 if reduced else 1.0))


static func pounce(c:CanvasItem,t:int,dst:Rect2,opacity:float,floor_y:=0) -> void:
	var frame := clampi(t-12,0,11)
	var src := Rect2((frame%4)*128,(frame/4)*160,128,160)
	var visible:=clampf((280+floor_y-dst.position.y)/dst.size.y,0,1)
	src.size.y*=visible
	dst.size.y*=visible
	if visible>0 and opacity>0:
		c.draw_texture_rect_region(FOX_RISE,dst,src,Color(1,1,1,opacity))


static func return_fox(c:CanvasItem,face:float,age:int,x:int,to:Vector2,v:float,floor_y:=0) -> void:
	var initial:=Rect2(Pixels.fox_rect(x,age,floor_y))
	var center:=(initial.get_center()+Vector2(0,280)).lerp(to,smoothstep(0,1,v))+Vector2(0,-19*sin(PI*v))
	var extent:=initial.size.lerp(Vector2(26,32.5),smoothstep(0,0.63,v))
	var turn:=smoothstep(0.32,0.54,v)
	pounce(c,age+roundi(v*10),Rect2(center-extent/2,extent),1-turn,floor_y)
	if turn>0:
		var fox:Texture2D=Motion.SHEETS[&"fox"][int(face<0)]
		var small:=Vector2(32,26)*(1.5-turn*0.5)
		c.draw_texture_rect_region(fox,Rect2((center-small/2).round(),small.round()),Rect2(Pixels.fox_region(age+4)),Color(1,1,1,turn))


static func spirit(c: CanvasItem,p,motion, reduced: bool) -> void:
	var t:=int(p.age)
	var face:=float(p.face)
	if p.move==5:
		Roar.breath(c,p,reduced)
		return
	if p.move==8:
		Thunder.fox_beam(c,p,reduced)
		return
	var floor_point:=Vector2(p.summon_x,279+p.summon_y)
	if p.move==7:
		if t>12:
			return
		var end:=Vector2(Motion.pose_x(p)-21*face,235+p.y)
		return_fox(c,face,p.summon_age,p.summon_x,end,t/12.0,p.summon_y)
		return
	var from:=Vector2(Motion.display_x(p.x,p.right_wall)-21*face,236+p.cast_y())
	var sheet: Texture2D=Motion.SHEETS[&"fox"][int(face<0)]
	var f:=clampi(t-9,0,14)
	var point:Vector2
	var scale:float
	if t<=11:
		var u:=minf(t/6.0,1.0)
		var gate:=from+Vector2(-face*6,9)
		var open:=sin(PI*t/12.0)
		Draw.cell(c,PORTAL,t-1,Vector2(152,116),Vector2(76,76),gate,Vector2(face,1)*(0.22+0.49*open),open*(0.72 if reduced else 1.0))
		if t>=6: return
		point=from.lerp(gate,u*u)
		scale=1.0-u*u
	elif t<=22:
		var dst:=Rect2(Pixels.fox_rect(p.summon_x,t,p.summon_y))
		dst.position.y+=280
		point=dst.get_center()
		if not reduced:
			_fox_rise(c,floor_point,point,t)
		# Mark the upper corners of the original active silhouette with foxfire.
		if t<=18:
			var power := 1.0-smoothstep(16,18,t)
			for side in [-1,1]:
				var claw := point+dst.size*Vector2(side*0.38,-0.32)
				var root := point+dst.size*Vector2(side*0.29,-0.08)
				Draw.halo(c,claw,Vector2(9,12),ICE,power*0.63)
				Draw.streak(c,root,claw+Vector2(side*2,-6),2.2,Color(ICE,power))
				Draw.sparkle(c,claw,3.5,WHITE,power)
		pounce(c,t,dst,1.0,p.summon_y)
		return
	else:
		return_fox(c,face,22,p.summon_x,from,(t-22)/8.0,p.summon_y)
		return
	var extent:=Vector2(32,26)*scale
	var rect:=Rect2((point-extent/2).round(),extent.round())
	c.draw_texture_rect_region(sheet,rect,Rect2(f%5*80+24,f/5*64+33,32,26))
