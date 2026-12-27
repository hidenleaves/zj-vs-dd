extends RefCounted
## Render only. Timings come from the current move so a tuning change cannot
## cause the release to precede the live hit. Posture and damage stay in Duel.
const DIR="res://assets/arena/duel/"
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
		if not visible(p) or p.kind==0:continue # ZJ paints on its own side's layer
		var time:int=p.age-p.moves[5].start
		if time>12:continue
		var q:=smoothstep(0,p.moves[5].start,p.age)
		var gain:=smoothstep(0.,.48,q)*(1.-smoothstep(0.,10.,time))
		var travel:float=p.age
		if c.cinematic and c.cinematic.phase==&"stop":travel+=c.cinematic.age*.37
		var feet:=Vector2(p.x,p.y+280)
		c.draw_set_transform(feet,0,Vector2(p.face,1))
		_palm(c,q,gain,travel,quiet)
		if not quiet and time>=0:_release(c,time)
		c.draw_set_transform(Vector2.ZERO)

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

static func _release(c,time:int):
	var u:=smoothstep(0.,11.,time)
	var beam:=BURST
	var size:=Vector2(67,57)
	var at:=Vector2(7.,-32.)
	var left:=at+Vector2(u*17.,-size.y*.5)
	c.draw_texture_rect(beam,Rect2(left.round(),size),false,Color(1,1,1,.87*(1.-u)))
	var mid:=at+Vector2(11,0)
	for i in 7:
		var dir:=Vector2.from_angle((i-3)*.37)
		c.draw_line(mid+dir*(18.+52.*u),mid+dir*(37.+59.*u+i%2*7),Color(LIGHT if i%2 else AQUA,.92*(1.-u)),1.)
