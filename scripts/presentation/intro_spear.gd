extends RefCounted
## Yan Chi arrives after the weapon. All positions are in facing-local pixels,
## measured from the committed spawn point. Never move the playable fighter.
const Rig=preload("res://scripts/characters/yanchi/spear_rig.gd")
const IMPACT:=15
const CHASE:=23
const CATCH:=44
const PULL:=53
const TURN:=61
const WAIST:=79
const RELEASE:=101
const READY:=103
const LAND:=108
const IDLE:=130
const MARK:=Vector2(46.,0.)
const SLOPE:=PI*.25
const LENGTH:=90.
const EMBED:=4.5
# Pixel centres on the 2x drawing. One hand catches the inclined shaft.
# The other hand joins only on the descent, before the leading toe plants.
const PALM:=[
	Vector2(126,49),Vector2(129,59),Vector2(126,59),Vector2(124,39),
	Vector2(125,45),Vector2(116,25),Vector2(122,65),Vector2(110,90),
	Vector2(97,84),Vector2(84,82),Vector2(106,83),Vector2(113,82),
	Vector2(101,86),Vector2(91,85),Vector2(86,86),Vector2(78,87),
	Vector2(127,54),Vector2(129,54),Vector2(135,56),Vector2(123,31),
	Vector2(90,88),Vector2(81,89),Vector2(76,89),Vector2(76,89),
	Vector2(106,88),Vector2(123,82),Vector2(92,82),Vector2(78,85),
	Vector2(94,91),Vector2(93,99),Vector2(96,87),Vector2(79,88)]
const SUPPORT:={
	12:Vector2(127,66),13:Vector2(131,70),14:Vector2(120,65),15:Vector2(117,64),
	26:Vector2(124,65),27:Vector2(126,70),28:Vector2(125,70),29:Vector2(133,85),
	30:Vector2(127,66),31:Vector2(120,66)}
# One pass of the wrist, followed by a separate turn around the belt in depth.
const WRIST:=[45,45,45,45,45,45,45,45,43,38,29,15,-3,-25,-53,-81,
	-99,-129,-159,-171,-196,-226,-256,-278,-303,-328]
const ORBIT:=[0,7,18,32,50,66,84,102,120,137,155,171,187,205,224,242,264,284,306,324,341,354]
const SPIN:=[8,8,9,9,20,20,21,21,22,22,23,23,11,11,24,24,10,10,25,25,25,25]
# Nonuniform exposure: compress the fast rotations and hold the knee on impact.
const FLIGHT:=[23,26,29,33,36,40,44,47,50,61,63,66,69,72,76]
const DRAWINGS:=[0,16,1,2,18,17,3,19,5,19,3,4,6,7,8]
const DESCENT:=[101,103,105,107,109,115,118,121,124,127]
const BRACE:=[12,28,26,27,29,13,30,14,31,15]
const SWING:=[-8.,-5.,-3.,-1.5,-.7,-.5,-.8,-1.7,-3.]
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
		var cel:int=DRAWINGS[FLIGHT.bsearch(t,false)-1]
		if t<CATCH:
			var u:=float(t-CHASE)/(CATCH-CHASE)
			var dx:=-234.+283.*u-75.5*u*u
			var dy:=-18.+10.*u-118.*u*(1.-u)
			_body(p,cel,Vector2(dx,dy))
			return
		# Her arm closes on the prop. All three tuck poses are solved on the
		# same fixed diagonal; the bent knee and heels swing under the fist.
		var dy:float=SWING[t-CATCH]
		_body(p,cel,Vector2(MARK.x+grip(cel).y-grip(cel).x+dy,dy))
		carried=true
		return
	if t>=IDLE:
		pose.remove_meta(&"lance_entry")
		page=null
		return
	carried=true
	# A single ballistic path, without a plateau at the top of the waist turn.
	var flight:=clampf(float(t-PULL+1)/(LAND-PULL+1),0.,1.)
	var y:=(-3.-124.*flight)*(1.-flight)
	var x:=-40.*(1.-smoothstep(TURN-1.,RELEASE+4.,t))
	var feet:=Vector2(x,y)
	var reach:=42.
	if t<WAIST:
		var cel:int=DRAWINGS[FLIGHT.bsearch(t,false)-1]
		angle=deg_to_rad(WRIST[t-PULL])
		if t<TURN:feet.x=MARK.x+grip(cel).y-grip(cel).x+y
		_body(p,cel,feet)
		# Pull along the shaft, then shorten the lever at the hand.
		reach=lerpf(76.,42.,smoothstep(PULL-1.,TURN+2.,t))
		reach+=4.*smoothstep(WAIST-3.,WAIST,t)
	elif t<RELEASE:
		var j:=t-WAIST
		_body(p,SPIN[j],feet)
		orbit=deg_to_rad(ORBIT[j])
		var axis:=Vector2(cos(orbit),.32*sin(orbit))
		span=LENGTH*axis.length()
		angle=axis.angle()+deg_to_rad(19.)*(1.-smoothstep(0.,3.,j))
		# Thread the pole around the waist. As she passes it from one hand
		# to the other behind her back, keep the centre of the pole in place.
		var along:=(grip(form)-Vector2(1.,-22.)).dot(Vector2.from_angle(angle))
		reach=clampf(span*.54-along,span*.24,span*.81)
	else:
		var cel:int=BRACE[DESCENT.bsearch(t,false)-1]
		_body(p,cel,feet)
		span=LENGTH
		var direction:Vector2=SUPPORT[cel]-PALM[cel]
		angle=direction.angle()
		if t<READY:angle=lerp_angle(-.04,angle,smoothstep(RELEASE-1.,READY,t))
		reach=lerpf(42.,55.,smoothstep(RELEASE-1.,LAND+3.,t))
		# Let the shaft travel through the palms when the knee absorbs
		# the weight. The release is slower than the initial compression.
		reach+=4.*(smoothstep(LAND-1.,LAND+3.,t)-smoothstep(LAND+3.,LAND+11.,t))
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
	if age>=LAND and age<LAND+14:
		var u:=smoothstep(LAND,LAND+14.,age)
		pose.brush(c,2,Vector2(8.,-1.),Vector2(19.+39.*u,5.+4.*u),.52*(1.-u))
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
		if front_head!=behind and age>=IMPACT:
			_tassel(c,base,dir,axis,pose.facing)
		if not behind and carried and form>=0:
			c.draw_set_transform(base+(hand-grip(form))*axis,0.,axis)
			_knuckles(c,PALM[form])
			if age>=READY:_knuckles(c,SUPPORT[form])
	c.draw_set_transform(Vector2.ZERO)


func _tassel(c,base:Vector2,dir:Vector2,axis:Vector2,face:int):
	# Reuse the painted silk below the ferrule. Its knot is fixed to the
	# shaft; the loose end follows the pull and overshoots at footfall.
	var silk:=.16+.31*sin((age-IMPACT)*.52)*exp(-.12*(age-IMPACT))
	var size:=7.
	if age>=TURN and age<WAIST:
		silk=1.13
	elif age>=WAIST and age<RELEASE:
		silk=.86*sin(orbit-.62)
	elif age>=RELEASE:
		var k:=float(age-LAND)
		silk=.11+.87*sin((k-2.)*.37)*exp(-.13*maxf(0.,k))
		size*=1.-smoothstep(LAND+8.,IDLE,age)
	if size<.4:return
	var knot:=tip-dir*(span*.258)+dir.orthogonal()*-4.4
	c.draw_set_transform(base+knot*axis,(angle+silk)*face,axis)
	c.draw_texture_rect_region(Rig.lance,Rect2(-3.,-1.,5.,size),Rect2(67,12,5,7))


func _knuckles(c,at:Vector2):
	var corner:Vector2=page.region().position+at
	c.draw_texture_rect_region(page.sheet,Rect2((at-page.PIVOT)*.5-Vector2(1.5,1.5),Vector2(3,3)),
			Rect2(corner-Vector2(3,3),Vector2(6,6)))
