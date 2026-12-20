extends RefCounted
## Render only. Timings come from the current move so a tuning change cannot
## cause the release to precede the live hit. Posture and damage stay in Duel.
const DIR="res://assets/arena/duel/"
const FRAME=preload(DIR+"magnet.png")
const VOLT=preload(DIR+"ion.png")
const WIND=preload(DIR+"surge.png")
const BURST=preload(DIR+"wake.png")
const AQUA:=Color("78f7ff")
const LIGHT:=Color("ffdb8f")

static func visible(p)->bool:
	return not p.spirit and p.kind in [0,1] and p.state==p.State.ATTACK and p.move==5

static func behind(c,quiet:bool):
	if c.duel.result!="" or c.get("chapter_duel") or c.get("adventure_battle"):return
	var light:=0.
	for p in c.players:
		if not visible(p):continue
		var peak:=smoothstep(0,p.moves[5].start*.70,p.age)
		light=maxf(light,peak*(1.-smoothstep(1,10,p.age-p.moves[5].start)))
	if light<=0.:return
	if not quiet:
		var z:float=c.camera_zoom
		c.draw_rect(Rect2(-c.position/z,Vector2(640,360)/z),Color("0d1435",.38*light))
	for p in c.players:
		if not visible(p):continue
		var time:int=p.age-p.moves[5].start
		if time>12:continue
		var q:=smoothstep(0,p.moves[5].start,p.age)
		var gain:=smoothstep(0.,.48,q)*(1.-smoothstep(0.,10.,time))
		var travel:float=p.age
		if c.cinematic and c.cinematic.phase==&"stop":travel+=c.cinematic.age*.37
		var feet:=Vector2(p.x,p.y+280)
		c.draw_set_transform(feet,0,Vector2(p.face,1))
		if p.kind==0:
			_capacitor(c,q,gain,travel,quiet)
		else:
			_palm(c,q,gain,travel,quiet)
		if not quiet and time>=0:_release(c,p.kind,time)
		c.draw_set_transform(Vector2.ZERO)

static func _capacitor(c,q:float,gain:float,travel:float,quiet:bool):
	var center:=Vector2(-11,-49)
	var r:=lerpf(25.,43.,q) if not quiet else 38.
	for n in 3:
		c.draw_circle(center,r+4-n*9,Color(AQUA,gain*.09))
	var w:=roundf(r*2.8)
	var h:=roundf(w*.72)
	c.draw_texture_rect(FRAME,Rect2(center-Vector2(w*.5,h*.5).round(),Vector2(w,h)),false,Color(1,1,1,gain*(.53 if quiet else .92)))
	if quiet:return
	for i in 12:
		var a:=TAU*i/12.+travel*.046
		var energy:=smoothstep(0,.07,q-i/14.)
		var color:Color=AQUA if i%3 else LIGHT
		c.draw_arc(center,r+2,a,a+.38,6,Color(color,.78*gain*energy),1.5)
		var offset:=Vector2.from_angle(a)
		var from:=center+offset*(r+6.+8.*fposmod(i*.312-travel*.07,1.))
		c.draw_line(from.round(),(from+offset*4.).round(),Color(color,gain*.70),1.)
	# Floor contact in the same plane as the fighter's boot.
	for line in 3:
		var width:=17.+26.*fposmod(line*.33+travel*.037,1.)
		c.draw_line(Vector2(-width,1.),Vector2(width,1.),Color(AQUA,gain*.32),1.)

static func _palm(c,q:float,gain:float,travel:float,quiet:bool):
	var size:=lerpf(55.,110.,q) if not quiet else 83.
	var height:=roundf(size*.83)
	var art:=Color(1,1,1,gain*(.48 if quiet else .84))
	c.draw_texture_rect(WIND,Rect2(roundf(-size*.66),1.-height,roundf(size),height),false,art)
	if quiet:return
	for i in 10:
		var u:=fposmod(i*.38+travel*(.018+.002*(i%4)),1.)
		var from:=Vector2(-104.+u*110.,-(i*17%73)-2.)
		var to:=from+Vector2(12.+5.*(i%3),(absf(from.y)-31.)*.18)
		c.draw_line(from.round(),to.round(),Color(LIGHT if i%3==1 else AQUA,gain*sin(PI*u)*.78),1.)
	for i in 3:
		var x:=-13.-fposmod(travel*1.3+17*i,50.)
		c.draw_rect(Rect2(roundf(x),-1+i,14+4*i,1),Color("e0f7fa",.55*gain))

static func _release(c,kind:int,time:int):
	var u:=smoothstep(0.,11.,time)
	var beam:=VOLT if kind==0 else BURST
	var size:=Vector2(91,43) if kind==0 else Vector2(67,57)
	var at:=Vector2(18.,-34.) if kind==0 else Vector2(7.,-32.)
	var left:=at+Vector2(u*17.,-size.y*.5)
	c.draw_texture_rect(beam,Rect2(left.round(),size),false,Color(1,1,1,.87*(1.-u)))
	var mid:=at+Vector2(11,0)
	for i in 7:
		var dir:=Vector2.from_angle((i-3)*.37)
		c.draw_line(mid+dir*(18.+52.*u),mid+dir*(37.+59.*u+i%2*7),Color(LIGHT if i%2 else AQUA,.92*(1.-u)),1.)
