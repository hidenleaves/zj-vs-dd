extends RefCounted
## Yan Chi arrives after the weapon. All positions are in facing-local pixels,
## measured from the committed spawn point. Never move the playable fighter.
const Rig=preload("res://scripts/characters/yanchi/spear_rig.gd")
const IMPACT:=15
const CHASE:=29
const CATCH:=53
const PULL:=60
const TURN:=68
const WAIST:=86
const RELEASE:=107
const READY:=114
const IDLE:=126
const MARK:=Vector2(46.,0.)
const SLOPE:=PI*.25
const LENGTH:=90.
const EMBED:=4.5
# Pixel centres of the painted hand in each 176 x 144 body-only drawing.
# After the pull, the unwrapped wrist completes a full revolution. At the
# change of plane the receiving hand meets the shaft at waist height.
const PALM:=[
	Vector2(126,49),Vector2(129,59),Vector2(126,59),Vector2(124,39),
	Vector2(125,45),Vector2(116,25),Vector2(122,65),Vector2(110,90),
	Vector2(97,84),Vector2(84,82),Vector2(106,83),Vector2(113,82),
	Vector2(101,86),Vector2(91,85),Vector2(86,86),Vector2(78,87)]
const SUPPORT:=[Vector2(127,66),Vector2(131,70),Vector2(120,65),Vector2(117,64)]
const WRIST:=[45,45,45,45,45,45,45,45,43,38,29,15,-3,-25,-53,-81,
	-99,-129,-159,-189,-196,-226,-256,-286,-301,-328]
# A full change of plane after the wrist circle. These are rotations about
# the waist in *depth*, not angles in screen space. The shaft shortens when
# it points into the lens, then the hand and the trailing tassel swap sides.
const ORBIT:=[0,8,18,34,51,61,82,104,126,144,160,177,196,217,240,256,279,302,324,340,352]
const SPIN:=[8,8,8,8,9,9,9,9,9,9,10,10,10,10,10,10,11,11,11,11,11]
const CATCH_STEP:=[-9,-6,-4,-2,-1,0,0]
var span:=LENGTH
var orbit:=0.
var home:Vector2i
var age:=-1
var tip:=Vector2.ZERO
var angle:=0.
var form:=-1
var hand:=Vector2.ZERO
var carried:=false
var page:RefCounted


func _init(p):
	home=Vector2i(p.x,p.y)


static func grip(cel:int)->Vector2:
	return (PALM[cel]-Vector2(88,132))*.5


func _body(p,cel:int,feet:Vector2)->void:
	form=cel
	page.frame=cel
	var rounded:=feet.round()
	page.offset=feet-rounded
	p.x=home.x+p.face*int(rounded.x)
	p.y=home.y+int(rounded.y)
	p.grounded=feet.y==0.
	hand=feet+grip(cel)


func sample(p,pose,t:int,art):
	age=t
	page=art
	if t<IMPACT:
		# Match the trajectory tangent to the buried angle at contact.
		var u:=float(t)/IMPACT
		tip=MARK+Vector2(-286.*(1.-u),-216.+146.*u+70.*u*u)
		angle=atan2(146.+140.*u,286.)
		return
	if t<PULL:
		var k:=float(t-IMPACT)
		angle=SLOPE+.094*exp(-.26*k)*sin(.91*k) if t<CATCH else SLOPE
		tip=MARK+Vector2.from_angle(angle)*EMBED
		if t<CHASE:return
		if t<CATCH:
			var u:=float(t-CHASE)/(CATCH-CHASE)
			var dx:=-266.+326.*u-88.*u*u
			var dy:=-18.+9.*u-148.*u*(1.-u)
			_body(p,0 if u<.37 else 1 if u<.7 else 2,Vector2(dx,dy))
			return
		# The airborne hand closes on the inclined shaft. The athlete's
		# downward weight slides the fingers a little before the lift.
		var dy:int=CATCH_STEP[t-CATCH]
		_body(p,3,Vector2(46.+grip(3).y-grip(3).x+dy,dy))
		carried=true
		return
	if t>=IDLE:
		pose.remove_meta(&"lance_entry")
		page=null
		return
	carried=true
	var reach:=sqrt(2.)*46.5+EMBED
	if t<WAIST:
		var j:=t-PULL
		angle=deg_to_rad(WRIST[j])
		# Free the blade on the original diagonal. After the pull, steer the
		# centre of mass, not the wrist. A change of hand pose must never
		# teleport the feet or the ponytail partway through the somersault.
		var cel:=3 if j<4 else 4 if j<10 else 5 if j<16 else 6 if j<20 else 7
		if j<8:
			var wrist:=Vector2(-4.5,-50.5)-Vector2.ONE*float(j)*1.65
			_body(p,cel,wrist-grip(cel))
		else:
			var u:=float(j-8)/18.
			var feet:=Vector2(-35.,-19.5).bezier_interpolate(Vector2(-34.,-20.),Vector2(-17.,-31.),Vector2(-2.,-32.),u)
			_body(p,cel,feet)
		reach=lerpf(reach,42.,smoothstep(PULL+1.,TURN+3.,t))
		reach+=5.*smoothstep(WAIST-3.,WAIST,t)
	elif t<RELEASE:
		var j:=t-WAIST
		var u:=float(j)/(READY-WAIST)
		var feet:=Vector2(-2.+9.*sin(PI*u),-32.+32.*u*u)
		_body(p,SPIN[j],feet)
		orbit=deg_to_rad(ORBIT[j])
		var axis:=Vector2(cos(orbit),.32*sin(orbit))
		span=LENGTH*axis.length()
		angle=axis.angle()+deg_to_rad(19.)*(1.-smoothstep(0.,3.,j))
		reach=span*.56
	elif t<READY:
		var u:=float(t-RELEASE)/(READY-RELEASE)
		var feet:=Vector2(9.,-15.).lerp(Vector2.ZERO,u)
		_body(p,12,feet)
		angle=deg_to_rad(lerpf(-2.,-21.,smoothstep(.0,1.,u)))
		span=LENGTH
		reach=lerpf(43.,58.,u)
	else:
		var cel:=13 if t<118 else 14 if t<122 else 15
		_body(p,cel,Vector2.ZERO)
		# Align the same lance through both hands all the way to the idle pose.
		angle=(SUPPORT[cel-12]-PALM[cel]).angle()
		reach=lerpf(58.,55.,smoothstep(READY,IDLE,t))
	tip=hand+Vector2.from_angle(angle)*reach


func _snow(c,pose,dir:Vector2):
	if age<IMPACT:
		pose.brush(c,6,tip-dir*71.,Vector2(116.,98.),.66,angle+.72)
		return
	var k:=float(age-IMPACT)
	var burst:=1.-smoothstep(2.,12.,k)
	pose.brush(c,11,MARK-Vector2(0.,5.),Vector2(56.+53.*smoothstep(0.,10.,k),20.+9.*burst),.76*burst)
	pose.brush(c,2,MARK-Vector2(0.,1.5),Vector2(48.,9.),.5*(1.-smoothstep(PULL,PULL+8.,age)))
	if age>=PULL and age<PULL+12:
		var u:=smoothstep(PULL,PULL+12.,age)
		pose.brush(c,7,MARK-Vector2(12.*u,5.+13.*u),Vector2(28.+42.*u,18.+20.*u),.82*(1.-u))
	if age>=TURN and age<RELEASE:
		var winter=pose.winter
		winter._setup(c,pose.origin,pose.facing)
		if age<WAIST:
			var strength:=smoothstep(TURN,TURN+4.,age)*(1.-smoothstep(WAIST-5.,WAIST,age))
			winter._arc(c,hand,Vector2.ONE*tip.distance_to(hand)*2.48,angle,-1,.46*strength,.78*strength)
		else:
			var strength:=smoothstep(WAIST,WAIST+5.,age)*(1.-smoothstep(RELEASE-6.,RELEASE,age))
			winter._arc(c,hand,Vector2(125.,40.),orbit,1,.44*strength,.68*strength)


func draw(c,pose,behind:bool,quiet:bool)->void:
	if age<0 or age>=IDLE:return
	var base:=Vector2(home)+Vector2(0.,280.)
	var dir:=Vector2.from_angle(angle)
	var axis:=Vector2(pose.facing,1.)
	if behind and not quiet and not c.debug_suppress_weapons:
		var old:Vector2=pose.origin
		pose.origin=base
		_snow(c,pose,dir)
		pose.origin=old
	if not c.debug_suppress_weapons:
		if not Rig.lance:Rig.lance=load("res://assets/characters/yanchi/lance.png")
		# The fist is always the seam between front and rear passes. The
		# end travelling behind the shoulder cannot cross the face.
		var sunk:=EMBED if age>=IMPACT and age<PULL else 0.
		var grip:=tip.distance_to(hand) if carried else span
		var front_head:=not carried or (sin(orbit)>=0. if age>=WAIST and age<RELEASE else dir.x>=0.)
		var start:=sunk if front_head!=behind else grip
		var end:=grip if front_head!=behind else span
		if end>start:
			c.draw_set_transform(base+tip*axis,angle*pose.facing,axis)
			var width:=float(Rig.lance.get_width())
			c.draw_texture_rect_region(Rig.lance,Rect2(-end,-10,end-start,20),
					Rect2(width*(1.-end/span),0,width*(end-start)/span,Rig.lance.get_height()))
		if not behind and carried and form>=0:
			c.draw_set_transform(base+(hand-grip(form))*axis,0.,axis)
			_knuckles(c,PALM[form])
			if form>=13:_knuckles(c,SUPPORT[form-12])
	c.draw_set_transform(Vector2.ZERO)


func _knuckles(c,at:Vector2):
	var corner:Vector2=page.region().position+at
	c.draw_texture_rect_region(page.sheet,Rect2((at-page.PIVOT)*.5-Vector2(1.5,1.5),Vector2(3,3)),
			Rect2(corner-Vector2(3,3),Vector2(6,6)))
