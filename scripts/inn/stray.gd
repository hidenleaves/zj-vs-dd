extends RefCounted
## 无面客。格斗判定由原 Duel 计算，本脚本只读取帧号、落点和朝向。
const ROOT="res://assets/inn/scroll/"
const SIZE=Vector2(192,144)
const DEST=Rect2(-48,-69,96,72)
var actors:Texture2D
var smoke:Texture2D

func body(c,at:Vector2,face:int,frame:int,tint:Color):
	if not actors:actors=load(ROOT+"stray.webp")
	var src=Rect2(Vector2(frame%4,frame/4)*SIZE,SIZE)
	c.draw_set_transform(at.round(),0,Vector2(face,1))
	c.draw_texture_rect_region(actors,Rect2(DEST.position-Vector2(.5,.5),DEST.size),src,Color(.61,1.57,1.14,.7*tint.a))
	c.draw_texture_rect_region(actors,DEST,src,tint)
	c.draw_set_transform(Vector2.ZERO)

func breath(c,at:Vector2,frame:int,face:int,size:Vector2,opacity:float,angle:=0.):
	if opacity<=0.:return
	if not smoke:smoke=load(ROOT+"borrowed.webp")
	c.draw_set_transform(at.round(),angle*face,Vector2(face,1))
	var src=Rect2(frame%4*112,frame/4*112,112,112)
	c.draw_texture_rect_region(smoke,Rect2(-size*.5,size),src,Color(1.25,1.34,1.41,clampf(opacity,0.,1.)))
	c.draw_set_transform(Vector2.ZERO)

# He begs for his wandering foot before grasping at the courier's ankle.
func wait_by_road(c,at:Vector2,face:int,t:float,air:bool):
	var u=1.-smoothstep(46.,155.,absf(c.r.x-c.cam-at.x))
	var frame=0 if u<.18 else 1 if u<.49 else 2 if u<.94 else [2,2,3,2,1,2][int(t*2.7)%6]
	if air:frame=14 if at.y<263. else 15
	if c.mode=="talk" and c.who=="无面客":frame=31 if c.elapsed<.98 else 27
	var width=21.+sin(t*3.)*4.
	if not air:breath(c,at+Vector2(-8*face,-5),12,face,Vector2(width,21),.81)
	body(c,at,face,frame,Color(1.13,1.1,1.12))
	if not air:breath(c,at+Vector2(-11*face,-3),9,face,Vector2(width,13),.73)

func farewell(c,at:Vector2,face:int,t:float):
	var lift=smoothstep(.16,.48,t)
	var end=smoothstep(.91,1.54,t)
	var opacity=1.-smoothstep(.94,1.26,t)
	var frame=28 if t<.29 else 29 if t<.48 else 30
	if opacity>.001:
		c.draw_set_transform(at,0,Vector2(1.,.18))
		c.draw_circle(Vector2.ZERO,16.,Color(.08,.08,.12,.5*opacity))
		c.draw_set_transform(Vector2.ZERO)
		body(c,at,face,frame,Color(1.19,1.14,1.06,opacity))
	breath(c,at+Vector2(4*face,-19),14,face,Vector2(26.,26.)*(1.+1.25*lift),sin(PI*lift))
	if t>.83:
		breath(c,at+Vector2(25.*end,-20.-13.*end),11,face,Vector2(55.,56.),sin(PI*end))
	for i in 5:
		var life=clampf((t-.91-.12*i)*.84,0.,1.)
		var delta=Vector2(-4+i*4+life*(10.+19.*i),-17.-life*(30.-i*9.)+7.*sin(life*4.+i))
		breath(c,at+delta,15,face,Vector2(22.,20.),sin(PI*life),life*3.+i)

func strike_pose(p)->int:
	var age=p.age-int(p.moves[p.move].start)
	if p.move==8:return 20 if p.age<4 else 22 if p.age<15 else 27
	if p.move==5:return 31 if age< -16 else 20 if age< -4 else 22 if age<6 else 21
	if age<0:return 14 if p.move==6 else 20 if p.move in [2,4,11] else 16
	if age<p.moves[p.move].active+3:
		return {1:17,2:18,3:19,4:21,6:23,10:22,11:21}.get(p.move,17)
	return 15 if p.move in [2,6,10] else 16 if age<p.moves[p.move].active+7 else 1

func combat_frame(p,tick:int)->int:
	match p.state:
		p.State.ATTACK:return strike_pose(p)
		p.State.STUN:return 13 if p.grounded else 24
		p.State.DOWN,p.State.KO:return 25 if p.grounded else 24
		p.State.RISE:return 26 if p.lock>6 else 27
		p.State.DASH:return 23 if p.lock>4 else 15
		p.State.BLOCK,p.State.GUARD:return 12
	if not p.grounded:return 14 if p.vy<0 else 15
	if p.moving:return 4+(tick/3)%8
	return [1,2,2,3,2,1,0][(tick/8)%7]

func fight(c,p,tick:int):
	var at=Vector2(p.x,p.y+280.)
	var face=p.visual_facing
	var fx=not c.debug_suppress_combat_fx
	var low=c.hud.reduced or not c.get_node("/root/GameInput").flash
	var tint=Color(1.16,1.11,1.13)
	if p.state==p.State.STUN and not low:tint=tint.lerp(Color(1.66,.78,.68),.52)
	var index=combat_frame(p,tick)
	if c.duel.result!="":
		if p.health<=0 and p.grounded:index=31
		elif p.health>0:index=3
	if fx and p.state==p.State.DASH:
		breath(c,at+Vector2(-face*24.,-23.),13,face,Vector2(64.,57.),.88)
	if fx and p.grounded:breath(c,at+Vector2(-face*8.,-3.),9,face,Vector2(31.,20.),.83)
	body(c,at,face,index,tint)
	if not fx or c.duel.result!="":return
	if not p.ink.is_empty():trap(c,p)
	if p.state!=p.State.ATTACK or p.move==8:return
	var spec=p.moves[p.move]
	var age=p.age-spec.start
	var f=p.face
	var progress=clampf(float(age)/spec.active,0.,1.)
	var span=spec.reach+(p.cast_intent if p.move==4 else 0)
	if p.move==5:return
	if age< -4 or age>spec.active+3:return
	var start=clampf(float(age+4)*.25,0.,1.)
	var fade=1.-smoothstep(spec.active-1, spec.active+3,age)
	var width=maxf(10.,(span-9.)*lerpf(.21,1.,start))
	var swoop=p.move in [2,3,6,10,11]
	var height=47. if swoop else 35.
	var y=-24. if p.move in [2,10,4] else -32.
	var pos=at+Vector2(f*(9.+width*.5),y)
	var stage=0 if age< -1 else 1 if progress<.25 else 2 if progress<1. else 3
	breath(c,pos,stage+(4 if swoop else 0),f,Vector2(width,height),fade*(.33+.67*start))

func trap(c,p):
	var ink=p.ink
	var f=ink.face
	var w=float(p.moves[8].reach)
	var age=ink.age-ink.strike
	var mark=Vector2(ink.x,280)
	var tip=mark+Vector2(w*.5*f,-31.)
	var danger=not ink.hit and age<3
	breath(c,mark-Vector2(0,5),8,f,Vector2(27.,28.),.65 if danger else .39)
	if danger:
		var warn=smoothstep(-24.,0.,age)
		breath(c,tip+Vector2(0,24.),9,f,Vector2(w,23.),.37+.63*warn)
		breath(c,tip+Vector2(0,18.-18.*warn),10,f,Vector2(w*.81,42.),.31+.6*warn)
	if age>=0 and age<9:
		breath(c,tip,2 if age<3 else 3,f,Vector2(w,39.),1.-smoothstep(2.,9.,age))

func foley(music,p,tick:int):
	if p.state==p.State.ATTACK:
		if p.move==8 and p.age==1:music.cue("underwater")
		elif p.age==p.moves[p.move].start:music.cue("underwater" if p.move==5 else "ash")
	elif p.moving and p.grounded and tick%24==0:music.cue("grass")
	if not p.ink.is_empty() and p.ink.age==p.ink.strike:music.cue("ash")

# Anchor the whole hand-painted silhouette to the same arena as the two
# full-width impacts, below the actors so the telegraph never hides a fighter.
var tide:Texture2D
func swell(c,p):
	if c.debug_suppress_combat_fx or c.duel.result!="" or p.state!=p.State.ATTACK or p.move!=5:return
	if not tide:tide=load(ROOT+"undertow.webp")
	var spec=p.moves[5]
	var age=p.age-spec.start
	var low=c.hud.reduced or not c.get_node("/root/GameInput").flash
	var strength=.64 if low else .93
	var wet=smoothstep(-24.,-8.,age)*(1.-smoothstep(spec.interval+2.,spec.interval+9.,age))
	c.draw_texture_rect_region(tide,Rect2(-19.,255.,678.,30.),Rect2(0,4,1056,114),Color(1.06,1.14,1.08,wet*strength))
	for j in 2:
		var relative=age-j*spec.interval
		if relative< -9 or relative>17:continue
		if j>0 and not p.confirmed and age>2:continue
		var u=smoothstep(-9.,1.,relative)
		var retreat=smoothstep(2.,11.,relative)
		var smoke_up=smoothstep(.5,14.,relative)
		var fade=(1.-retreat)*u
		c.draw_set_transform(Vector2(320.,0.),0.,Vector2((1.-2.*j)*p.face,1.))
		var height=(87. if low else 139.)*(u-.43*retreat)
		if fade>.01:
			c.draw_texture_rect_region(tide,Rect2(-350.+17.*u,284.-height,700.,height),Rect2(0,143,1056,310),Color(1.16,1.25,1.22,strength*fade))
		if smoke_up>.001 and smoke_up<1.:
			var h=(92. if low else 156.)*(.58+smoke_up*.67)
			c.draw_texture_rect_region(tide,Rect2(-345.-14.*smoke_up,285.-h-20.*smoke_up,690.,h),Rect2(0,508,1056,354),Color(1.13,1.28,1.4,sin(PI*smoke_up)*strength))
		c.draw_set_transform(Vector2.ZERO)
