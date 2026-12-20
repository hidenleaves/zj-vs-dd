extends RefCounted
## Bronze night watch. No actor fields are mutated. In combat the endpoint
## follows the same angled rod as contact_pixels.robot_hand on either side.
const Pixels=preload("res://scripts/combat/contact_pixels.gd")
const Signs=preload("scroll_fx.gd")
const ROOT="res://assets/inn/scroll/"
const SIZE=Vector2(192,144)
const DST=Rect2(-48,-69,96,72)
var poses:Texture2D
var cylinder:Texture2D

func body(c,feet:Vector2,face:int,index:int,tint:Color,cut:=48.):
	if not poses:poses=load(ROOT+"watchman.webp")
	var off=Vector2(index%4,index/4)*SIZE
	var dst=DST
	dst.size.x=cut+48.
	var src=Rect2(off,dst.size*2.)
	c.draw_set_transform(feet,0,Vector2(face,1.))
	c.draw_texture_rect_region(poses,Rect2(dst.position-Vector2(.5,.5),dst.size),src,Color(.52,1.26,1.14,.63))
	c.draw_texture_rect_region(poses,dst,src,tint)
	c.draw_set_transform(Vector2.ZERO)

func vigil(c,feet:Vector2,face:int,t:float,awake:float):
	var index=0 if awake<.2 else 1 if awake<.5 else 2 if awake<.93 else [2,3,3,2,2][int(t*2.5)%5]
	body(c,feet.round(),face,index,Color(.95,1.12,1.14).lerp(Color(1.12,1.22,1.18),awake))

func fight(c,p,tick:int):
	var foot=Vector2(p.x,280+p.y)
	var facing=int(p.visual_facing)
	var tint=Color(1.12,1.22,1.18)
	var low=c.hud.reduced or not c.get_node("/root/GameInput").flash
	var index=[2,3,3,2,2][(tick/11)%5]
	var fx=not c.debug_suppress_combat_fx
	match p.state:
		p.State.GUARD,p.State.BLOCK:
			index=12
			if fx:Signs.glyph(c,8,foot+Vector2(16*facing,-31),38.,.77,tick*.022)
		p.State.STUN:
			index=13 if p.grounded else 24
			if not low:tint=Color(1.52,1.08,.94)
		p.State.DOWN,p.State.KO:index=25 if p.grounded else 24
		p.State.RISE:index=26 if p.lock>5 else 27
		p.State.DASH:index=8 if tick%6<3 else 11
		p.State.ATTACK:
			var spec=p.moves[p.move]
			var age=p.age-spec.start
			if p.move in [4,5]:
				index=20 if age< -2 else 16 if age<0 else 21 if age<spec.active+5 else 27 if age<spec.active+10 else 3
				if fx and age<1:Signs.glyph(c,8,foot+Vector2(12*facing,-29),28.+17.*clampf(float(p.age)/spec.start,0.,1.),.61,age*.15)
				if fx and p.move==5 and age>=0 and age<spec.active:
					var span=spec.reach*(.56+.43*clampf((age+3.)/6.,0.,1.))
					Signs.glyph(c,8,foot+Vector2(facing*(span-7.),-34.),41.,.96,age*.37)
			elif age< -1:
				index=22 if p.move==6 else 16 if p.move==1 else 20 if p.move==2 else 19
			elif age<spec.active+4:
				piston(c,p,foot,tint,age,fx)
				return
			elif age<spec.active+10:index=23 if p.move==6 else 18 if p.move in [2,3] else 16
		_:
			if not p.grounded:index=14 if p.vy<0 else 15
			elif p.moving:index=4+(tick/4)%8
	body(c,foot,facing,index,tint)

func piston(c,p,foot:Vector2,tint:Color,elapsed:int,fx:bool):
	if not cylinder:cylinder=load(ROOT+"piston.webp")
	var side=float(p.face)
	# The crop ends inside the sleeve of the straight punch, before the fist.
	body(c,foot,p.face,17,tint,18.)
	var base=Vector2(15.,-30.)
	var tip=Pixels.robot_hand(p).rotated(Pixels.lean(p))
	var delta=tip-base
	var length=maxf(delta.length(),9.)
	var at=foot+Vector2(side*base.x,base.y)
	c.draw_set_transform(at,side*delta.angle(),Vector2(side,1.))
	var grip=Rect2(0,0,25,24)
	var x=-2.
	while x<length-4.:
		var w=minf(12.,length-x)
		c.draw_texture_rect_region(cylinder,Rect2(x,-4.5,w+1.,9.),grip,tint)
		x+=w
	var h=15. if p.move in [3,6] else 12.
	c.draw_texture_rect_region(cylinder,Rect2(length-9.,-6.,15.,h),Rect2(17,0,29,24),tint)
	c.draw_set_transform(Vector2.ZERO)
	if fx and elapsed>=0 and elapsed<int(p.moves[p.move].active):
		Signs.glyph(c,0,foot+tip*Vector2(side,1.),13.+elapsed*3.,.97,elapsed*.3,side)
