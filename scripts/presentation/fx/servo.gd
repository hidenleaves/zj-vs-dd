extends RefCounted
## ZJ keeps the original contact-pixel pilot, arm path and exact piston tip.
## Rigid hardware is independent of the two optional charge layers.
const FIST=preload("res://assets/arena/duel/gauntlet.png")
const BOOT=preload("res://assets/arena/duel/sabatons.png")
const COIL=preload("res://assets/arena/duel/coil.png")
const FLASH=preload("res://assets/arena/duel/arc_flash.png")
const INK:=Color("0d122e")
const SHELL:=Color("6675ab")
const CAP:=Color("e5ebff")

static func piston(c,anchor:Vector2,tip:Vector2,color:Color):
	var d:=tip-anchor
	var mag:=d.length()
	var dir:=d.normalized()
	var n:=dir.orthogonal()
	c.draw_line(anchor,tip,INK,10.)
	c.draw_line(anchor,tip,SHELL,7.)
	c.draw_line(anchor+2*n,tip+2*n,CAP,1.4)
	c.draw_line(anchor-n,tip-n,color,2.)
	for i in range(4,roundi(mag)-4,10):
		var at:=anchor+i*dir
		c.draw_line(at-4*n,at+4*n,INK,2.)
		c.draw_line(at-2*n,at+2*n,Color("9386b7"),1.)
	c.draw_circle(anchor,5.,INK)
	c.draw_circle(anchor,3.,SHELL)
	c.draw_circle(anchor,1.5,color)

static func strike(c,i:int,p,tip:Vector2,feet:Vector2,angle:float,facing:float,tint:Color):
	var color:Color=c.hud.COLORS[i]
	var mount:=Vector2(2,-30)
	var show:bool=not c.debug_suppress_combat_fx
	var quiet:bool=c.hud.reduced or not GameInput.flash
	var local:=Transform2D(angle,Vector2(facing,1.),0.,feet)
	var art:=Color.WHITE.lerp(color,.2)
	if tint.r>1.5:art=tint
	if not c.debug_suppress_weapons:
		if p.move in [3,6]:
			var heel:=tip+Vector2(3,8)
			piston(c,Vector2(0,-14),heel,color)
			c.draw_texture(BOOT,heel-Vector2(7,7),art)
		piston(c,mount,tip,color)
		c.draw_texture(FIST,tip-Vector2(9,7),art)
	if not show or p.move!=5:return
	var spec:Dictionary=p.moves[5]
	var charge:=smoothstep(0,spec.start,p.age)
	var hit:=smoothstep(spec.start-2,spec.start+1,p.age)
	var alpha:=smoothstep(0,4,p.age)*(1.-smoothstep(spec.start+spec.active-2,mini(spec.start+spec.active+8,spec.end-1),p.age))
	var progress:=float(p.age)
	if c.cinematic and c.cinematic.phase==&"stop":
		progress+=float(c.cinematic.age)*.36
	var center:Vector2=local*Vector2(maxf(25.,tip.x+5.),tip.y)
	var r:=12.+7.*charge+3.*hit
	var spin:=0. if quiet else progress*.061*facing
	var gain:=alpha*(.62 if quiet else .94)
	c.draw_set_transform(center.round(),spin)
	c.draw_texture_rect(COIL,Rect2(-r,-r,r*2,r*2),false,Color(art,gain))
	if not quiet:
		for k in 4:
			var ang:=TAU*k/4.+.22
			c.draw_arc(Vector2.ZERO,r+3,ang,ang+.56*charge,9,Color(color,.63*alpha),1.)
			c.draw_line(Vector2.from_angle(ang)*(r+7.),Vector2.from_angle(ang)*(r+3.),Color(color,.66*alpha),1.)
	c.draw_set_transform(center.round(),-spin*.71)
	var size:=8.+11.*charge+(3. if not quiet else 0.)*sin(progress*.60)
	c.draw_texture_rect(FLASH,Rect2(-size*.5,-size*.5,size,size),false,Color(1,1,1,gain*.91))
	c.draw_set_transform(Vector2.ZERO)
