extends RefCounted
const ShenHD=preload("res://scripts/presentation/shen_hd.gd")
## Contact pixels use the original key poses. The extra drawings are visual only.
const ActionCels=preload("res://scripts/characters/shenbaiye/action_cels.gd")
var actions:=ActionCels.new()
const SwordPose=preload("res://scripts/characters/shenbaiye/sword_pose.gd")
var sword:=SwordPose.new()
var contact_sprite:=AtlasTexture.new()
const Rules = preload("res://scripts/characters/shenbaiye/rules.gd")
const Canopy=preload("res://scripts/characters/shenbaiye/umbrella_pose.gd")
var canopy:=Canopy.new()
const Silk=preload("res://scripts/characters/shenbaiye/silk.gd")
var silk:=Silk.new()
const ROOT := "res://assets/characters/shenbaiye/"
const PIVOT := Vector2(72,100)
# Authored grips, key cels and contact masks stay in atlas pixels.
const DRAW_SCALE:=.90
var _weapon_origin:=Vector2.ZERO
# Grip centres relative to the heel anchor. The alternate grips are the sleeve-side hand.
const GRIP := [
	Vector2(13,-44),Vector2(14,-43),Vector2(11,-40),Vector2(11,-37),
	Vector2(11,-36),Vector2(8,-39),Vector2(8,-42),Vector2(10,-43),
	Vector2(2,-44),Vector2(13,-48),Vector2(5,-46),Vector2(-4,-32),
	Vector2(27,-6),Vector2(8,-21),Vector2(10,-50),Vector2(2,-44),
	Vector2(24,-52),Vector2(17,-46),Vector2(22,-63),Vector2(4,-43),
	Vector2(22,-41),Vector2(16,-49),Vector2(13,-58),Vector2(4,-46),
	Vector2(21,-44),Vector2(14,-62),Vector2(24,-42),Vector2(23,-26),
	Vector2(14,-65),Vector2(7,-31),Vector2(15,-47),Vector2(5,-36),
	Vector2(4,-44),Vector2(14,-48),Vector2(10,-46),Vector2(4,-43),
	Vector2(11,-32),Vector2(8,-32),Vector2(3,-33),Vector2(2,-34),
	Vector2(5,-33),Vector2(9,-37),Vector2(14,-41),Vector2(19,-47),
	Vector2(5,-28),Vector2(15,-39),Vector2(7,-47),Vector2(12,-44),
	Vector2(5,-34),Vector2(7,-36),Vector2(12,-33),Vector2(10,-33),
	Vector2(9,-29),Vector2(12,-35),Vector2(9,-38),Vector2(10,-40),
	Vector2(3,-46),Vector2(13,-48),Vector2(2,-45),Vector2(3,-32),
	Vector2(38,-7),Vector2(11,-22),Vector2(9,-51),Vector2(2,-43)
]
const DANCE := [16,17,18,19,20,21]
const EDGE := [24,25,26,27,28,29]
const TURN := [32,32,33,33,34,34,35,35,36,36,37,37,38,38,39,39,40,40,40,41,41,42,42,43,43,43,41,48]
const RUN := [2,3,4,5,3,6]
static var page:Texture2D
static var reverse:Texture2D
var weapons:Texture2D
var petals:Texture2D
var blossom:Texture2D
var sprite:=AtlasTexture.new()
var frame:=0
var time:=0
var facing:=1
var night:=false
var transition:=-1
var orbit:=false
var angle:=0.0

func _init():
	if page==null:
		page=load(ROOT+"body.png")
		var image:Image=page.get_image().duplicate()
		image.flip_x()
		reverse=ImageTexture.create_from_image(image)
	weapons=load(ROOT+"weapons.png")
	petals=load(ROOT+"petals.png")
	blossom=load(ROOT+"blossom.png")
	sprite.filter_clip=true
	contact_sprite.filter_clip=true

func contact_texture()->AtlasTexture:
	return contact_sprite

const COLUMNS:=14
func _region(index:int)->Rect2:
	var col:=index%COLUMNS
	return Rect2((col if facing>0 else COLUMNS-1-col)*144,index/COLUMNS*112,144,112)

func texture()->AtlasTexture:
	return sprite

func pivot()->Vector2:
	return PIVOT

func body_rect(feet:Vector2)->Rect2:
	return Rect2(feet-PIVOT*DRAW_SCALE,sprite.get_size()*DRAW_SCALE)

func _socket(feet:Vector2,offset:Vector2)->Vector2:
	return _world(feet,offset*DRAW_SCALE)

func advance(p)->void:
	time+=1
	facing=p.face
	var u:Dictionary=p.umbrella
	transition=-1
	if u.phase==Rules.Phase.AWAKENING:transition=u.shift
	elif u.phase==Rules.Phase.RETURNING:transition=Rules.SHIFT_TICKS-1-u.shift
	night=u.phase==Rules.Phase.YELAN or transition>=Rules.NIGHT_CEL
	var base:=48 if night else 0
	orbit=false
	angle=(1.98 if night else -0.42)+0.035*sin(time*0.10)
	match p.state:
		p.State.ATTACK:frame=_contact_attack(p)
		p.State.DASH:
			frame=45 if night else 6
			angle=2.14 if night else -1.13
		p.State.GUARD,p.State.BLOCK:
			if transition>=0 and p.state==p.State.GUARD:
				frame=TURN[transition]
			else:
				frame=base+(9 if p.state==p.State.BLOCK else 8)
				angle=0.42 if night else 1.50
		p.State.STUN,p.State.KO:
			frame=base+(10 if p.grounded and p.state!=p.State.KO else 11)
			angle=2.03 if night else -1.03
		p.State.DOWN:
			frame=base+12
			angle=1.59 if night else -1.49
		p.State.RISE:
			frame=base+13
			angle=1.68 if night else -0.94
		_:
			if not p.grounded:
				frame=base+(7 if p.vy<0 else 6)
				angle=1.84 if night else -0.72
			elif p.moving:
				frame=base+RUN[time/3%RUN.size()]
				angle=1.92 if night else -0.83
			else:frame=base+([0,1,1,0][time/13%4])
	contact_sprite.atlas=page if facing>0 else reverse
	contact_sprite.region=_region(frame)
	frame=actions.sample(p,self,frame)
	if not night or transition>=0:
		canopy.sample(p,self,_grip())
	silk.sample(p,canopy,not night and p.state==p.State.ATTACK,DRAW_SCALE)
	if night or transition>=9:
		sword.sample(p,self,_grip())
		angle=sword.direction
	sprite.atlas=contact_sprite.atlas
	sprite.region=_region(frame)

# Sample the original contacts first. Weapon motion uses the separate
# rig and is never used for an extra strike or a larger hurt region.
func _contact_attack(p)->int:
	var t:int=p.age
	var spec:Dictionary=p.moves[p.move]
	var d:int=t-spec.start
	if p.move==4:
		if t>=spec.end-8:
			return 63 if night else 15
		if night:
			if d<0:
				return 46
			var beat:=clampi(d/6,0,7)
			return [26,25,24,27,28,26,25,29][beat]
		orbit=p.confirmed and t>=12 and t<77
		angle=lerpf(-0.4,1.42,smoothstep(1,10,t))
		if t>61:angle=lerpf(1.42,-0.44,smoothstep(62,77,t))
		return [14,16,21,18,17,22,19,16,17,18,22,21,14][mini(t/6,12)]
	if p.move==5:
		return 62 if d<-7 else 46 if d<0 else 27 if d<5 else 24 if d<12 else 31
	if p.move==8:
		return 63 if d<-4 else 25 if d<0 else 30 if d<7 else 24 if d<15 else 48
	if p.move==6:
		return 29 if night else 22
	var n:=Rules.CHAIN.find(p.move)
	if n<0:return 48 if night else 0
	var hit:int=(EDGE if night else DANCE)[n]
	if d< -2:
		return ([63,24,46,45,27,28] if night else [14,16,17,6,19,15])[n]
	if night and n==2 and d<3:
		return 57
	if d>6 and d>int(spec.end-spec.start)-8:
		return 63 if night else 15
	return hit

# Angles are measured clockwise from the upright shaft. A reflected grip
# reverses both spin and blade direction without mirroring a second time.
func _stamp(c:CanvasItem,tex:Texture2D,index:int,at:Vector2,rotation:float,size:Vector2,axis:Vector2,alpha:=1.0,clip:=1.0,top:=1.0)->void:
	if alpha<=0.01 or clip<=0.01:return
	var src:=Rect2(index%3*192+2,index/3*192+2,188,188)
	src.position.y+=188*(1.-clip)
	var fraction:=clip+top-1.
	src.size.y*=fraction
	if tex==weapons:
		at=_weapon_origin+(at-_weapon_origin)*DRAW_SCALE
		size*=DRAW_SCALE
	c.draw_set_transform(at,rotation*facing,Vector2(facing,1))
	c.draw_texture_rect_region(tex,Rect2(Vector2(-axis.x,1.-axis.y-clip)*size,size*Vector2(1,fraction)),src,Color(1,1,1,alpha))
	c.draw_set_transform(Vector2.ZERO)

func _world(feet:Vector2,offset:Vector2)->Vector2:
	return feet+Vector2(offset.x*facing,offset.y)

func _grip()->Vector2:
	if frame>=64:return ActionCels.GRIPS[frame-64]
	return (GRIP[frame]+(Vector2(5,0) if frame>=32 and frame<48 else Vector2.ZERO))*.925

func _draw_canopy(c:CanvasItem,feet:Vector2,rear:bool)->void:
	# Retreat: the silk passes behind the head, but she holds the shaft
	# against her near shoulder. End it at the rim, not on top of the silk.
	var shoulder:=frame>=224 and frame<=231 and canopy.rear and canopy.cell==7
	if rear!=canopy.rear and not shoulder:return
	var center:=_world(feet,canopy.center)
	if shoulder and rear:
		_stamp(c,weapons,canopy.cell,center,canopy.tilt,canopy.size,Vector2(.5,.5))
		return
	if canopy.airborne and canopy.cell==14:
		_stamp(c,weapons,canopy.cell,center,canopy.tilt,canopy.size,Vector2(.5,.5))
		return
	var hand:=_world(feet,canopy.hand)
	var tilt:=canopy.tilt
	var length:=canopy.hand.distance_to(canopy.hub)+.7
	var inside:=canopy.cell in [12,13]
	if shoulder:
		length=canopy.distance-canopy.size.y*.36
	if inside:_stamp(c,weapons,canopy.cell,center,tilt,canopy.size,Vector2(.5,.5))
	# Both ends share the hand pivot. Keep the exposed handle behind the
	# palm when she chokes up on the shaft instead of shortening the prop.
	length+=canopy.slide
	_stamp(c,weapons,15,hand,tilt,Vector2(2.1,length),Vector2(.5,1.-canopy.slide/length),1.,1.,.94 if shoulder else 1.)
	if not inside and not shoulder:_stamp(c,weapons,canopy.cell,center,tilt,canopy.size,Vector2(.5,.5))
	# Keep the bead on the handle axis. Only the soft silk is free to swing.
	var span:=12. if canopy.airborne else 16.
	var heel:=_world(feet,canopy.heel)
	var join:=_world(heel,Vector2.DOWN.rotated(tilt)*span*.30)
	_stamp(c,weapons,16,heel,tilt,Vector2(4.2,span),Vector2(.5,.1),1.,1.,.40)
	_stamp(c,weapons,16,join,canopy.tassel,Vector2(4.2,span),Vector2(.5,.4),1.,.60)

func _draw_blade(c:CanvasItem,hand:Vector2)->void:
	var visible:=1.-SwordPose.PIVOT+SwordPose.PIVOT*sword.exposed
	if sword.projection<1.:
		# The wrist turns the sword through depth on release. Preserve the
		# grip and guard scale, foreshorten only the part above the guard.
		var guard:=_world(hand,Vector2.UP.rotated(sword.direction)*SwordPose.GUARD)
		_stamp(c,weapons,4,guard,sword.direction,Vector2(12,SwordPose.LENGTH*sword.projection),Vector2(.5,.60),1.,1.,.60)
		visible=.40
	_stamp(c,weapons,4,hand,sword.direction,Vector2(12,SwordPose.LENGTH),Vector2(.50,SwordPose.PIVOT),1.,visible)

func _draw_case(c:CanvasItem,feet:Vector2)->void:
	_stamp(c,weapons,3,_world(feet,sword.mouth),sword.sheath_angle,Vector2(16,sword.sheath_span),Vector2(.70,SwordPose.MOUTH))

func draw_weapon(c:CanvasItem,feet:Vector2,p,behind:bool)->void:
	if ShenHD.weapon(c,self,feet,p,behind):return
	_weapon_origin=feet
	if not night and transition<9:
		# Shift the scaling pivot towards the released canopy. Its path around
		# the opponent stays in world space, even on a mirrored return.
		if canopy.airborne:_weapon_origin=_world(feet,canopy.center*canopy.orbit_weight)
		_draw_canopy(c,feet,behind)
		return
	var case_here:=behind!=sword.shift_front
	if case_here and not sword.sheathed:_draw_case(c,feet)
	if not behind:
		var palm:=_world(feet,_grip())
		_draw_blade(c,palm)
		if c!=null and ((frame>=152 and frame<=159) or (frame>=232 and frame<=239)):
			# The knuckles wrap over the hilt. Reuse only this cel's painted
			# hand pixels from the same, already mirrored body sheet.
			var pos:=palm-Vector2(2,2)
			var src:=sprite.region.position+PIVOT+pos-feet
			var patch:=Rect2(feet+(pos-feet)*DRAW_SCALE,Vector2(4,4)*DRAW_SCALE)
			c.draw_texture_rect_region(sprite.atlas,patch,Rect2(src,Vector2(4,4)))
	if case_here and sword.sheathed:_draw_case(c,feet)

func _trail(c:CanvasItem,index:int,at:Vector2,rot:float,size:Vector2,opacity:float)->void:
	_stamp(c,petals,index,at,rot,size,Vector2(.50,.50),opacity)

# Blossom atlas: silver/crimson wing plates behind the silhouette;
# the small etched spark stays on the drawing hand during the stop.
func draw_awakening(c:CanvasItem,feet:Vector2,clock:Dictionary,behind:bool)->void:
	var held:bool=clock.phase==&"stop"
	var u:=float(clock.age)/float(clock.total)
	var red:=1. if held else smoothstep(.54,.98,u)
	var fade:=1.-smoothstep(.18,1.,u) if held else smoothstep(0.,.28,u)
	if behind:
		var extent:=1.+.16*sin(PI*u) if held else lerpf(.32,1.,smoothstep(.0,.95,u))
		var hinge:=_socket(feet,Vector2(-5,-25))
		for side in [-1,1]:
			var tilt:=float(side)*(.06+.26*(1.-extent))
			c.draw_set_transform(hinge,tilt,Vector2(float(side),1.))
			var dest:=Rect2(Vector2(-56,-55)*extent,Vector2(74,74)*extent)
			for plate in 2:
				var opacity:=fade*(red if plate else 1.-red)
				if opacity>.01:
					c.draw_texture_rect_region(blossom,dest,Rect2(256*plate,256,256,256),Color(1,1,1,.91*opacity))
		c.draw_set_transform(Vector2.ZERO)
	elif held:
		var hand:=_socket(feet,_grip())
		var radius:=lerpf(8.,24.,smoothstep(0.,.42,u))
		c.draw_texture_rect_region(blossom,Rect2(hand-Vector2.ONE*radius,Vector2.ONE*radius*2.),Rect2(256,0,256,256),Color(1,1,1,.88*fade))
	else:
		_trail(c,0,_socket(feet,Vector2(-10.,-12.-41.*u)),u*.65,Vector2(76,44),.64*sin(PI*u))

func cast(c:CanvasItem,feet:Vector2,age:int,fade:float)->void:
	_trail(c,2,_socket(feet,Vector2(3,-32)),.48-age*.045,Vector2(115,66),.72*fade)

# Stretch the painted white needle along the strike, keeping the crimson
# butterflies local to the blade. Never stretch an entire ring across the map.
func _night_cut(c:CanvasItem,p,feet:Vector2,behind:bool,low:bool,d:int)->void:
	if d < -2 or d>17:return
	var fade:float=(.65 if low else 1.)*(1.-smoothstep(2.,15.,d))
	var axis:=feet+Vector2(0,Rules.CUT_Y)
	if behind:
		var span:float=p.right_wall+32.
		var root:=Vector2(0. if facing>0 else span,axis.y)
		var open:=smoothstep(-2.,1.,d)
		var hot:=1.-smoothstep(1.,6.,d)
		var height:=lerpf(1.,float(Rules.CUT_HEIGHT),open)*(.23+.55*hot)
		var src:=Rect2(31,45,152,81)
		c.draw_set_transform(root,0.,Vector2(facing,1))
		c.draw_texture_rect_region(silk.atlas,Rect2(0,-height*.5,span,height),src,Color(1.,.24,.34,fade*(.22+.54*open)))
		if d>=0:
			c.draw_texture_rect_region(silk.atlas,Rect2(0,-1.25,span,2.5),Rect2(65,77,76,17),Color(1.,.75,.64,fade*hot))
		c.draw_set_transform(Vector2.ZERO)
		if p.umbrella.cut_hit and not low:
			var dt:int=p.age-p.last_hit
			var at:=Vector2(p.aim_x,axis.y)
			# Two painted wings peel away from the cut as the swordswoman exits.
			for wing in [-1,1]:
				var side:=float(wing)
				var drift:=smoothstep(0.,13.,dt)
				var pos:=at+Vector2((8.+25.*drift)*facing*side,side*(3.+15.*drift))
				c.draw_set_transform(pos,(.3+drift)*side,Vector2(facing,side))
				var w:=8.+8.*sin(PI*drift)
				c.draw_texture_rect_region(blossom,Rect2(-w,-w*.68,w*2.,w*1.36),Rect2(256,256,256,256),Color(1.,1.,1.,.78*fade))
			c.draw_set_transform(Vector2.ZERO)
	elif d>=0 and d<=5 and not low:
		var tip:=_socket(feet,_grip()+Vector2.UP.rotated(sword.direction)*SwordPose.BLADE)
		_trail(c,2,tip,sword.direction-PI*.5,Vector2(64,18),.86*(1.-smoothstep(1.,6.,d)))

func effects(c:CanvasItem,p,feet:Vector2,behind:bool,low:bool)->void:
	var t:int=p.age
	var mid:=feet+Vector2(0,-32)*DRAW_SCALE
	if not low and p.state==p.State.FREE and p.grounded and not p.moving:
		# The moth alights on Bailu's outstretched palm. Yelan sends it
		# along the blade with a flick instead. Keep the flight over the hair.
		var fly:=time*.046
		var approach:float=actions.gesture
		var home:=Vector2(-30+6*cos(fly*.71),-31-11*sin(fly))
		var palm:=Vector2(18.,-57.)
		if night:palm=_grip()+Vector2.UP.rotated(sword.direction)*40.+Vector2(0.,-6.)
		palm=ShenHD.butterfly(p,self,palm)
		var at:=home.lerp(palm,approach)-Vector2(0.,sin(PI*approach)*28.)
		if behind==(at.x<0.):
			var w:=11.+4.*cos(fly*5.)
			c.draw_texture_rect_region(blossom,Rect2(_socket(feet,at)-Vector2(w/2.,6.),Vector2(w,12)),Rect2(256 if night else 0,256,256,256),Color(1,1,1,.92))
	if transition>=0:
		var u:=transition/27.
		if behind:
			_trail(c,2 if u>.5 else 1,mid,-.45-u*.54,Vector2(108,72),.72*sin(PI*u))
		elif not low:
			# Leave the face clear as the off-white butterflies cross the
			# coloured wings. The return keeps the original cascade.
			var drift:=smoothstep(5.,13.,transition) if p.umbrella.phase==Rules.Phase.AWAKENING else 0.
			_trail(c,0,_socket(feet,Vector2(-30.*drift,-12-68*u)),u,Vector2(64,51),(.62-.38*drift)*sin(PI*u))
		return
	if p.state==p.State.DASH and behind and not low:
		c.draw_texture_rect(sprite,body_rect(feet-Vector2(p.direction*18,0)),false,Color(1.,.38,.5,.31) if night else Color(.74,.87,1,.31))
	if p.state==p.State.BLOCK and not behind:
		var guard_at:=_socket(feet,_grip()+Vector2.UP.rotated(angle)*11.) if night else _socket(feet,canopy.center)
		_trail(c,2 if night else 1,guard_at,1.48 if night else canopy.tilt,Vector2(55,32),.66)
	if p.state!=p.State.ATTACK:return
	var d:int=t-p.moves[p.move].start
	var fade:=.66 if low else 1.
	if p.move==8:
		if d<0 or d>=p.moves[8].active or p.contact:return
		var pos:=_world(feet,Vector2(30+11*d,-30))
		if not behind:
			_trail(c,2,pos,0.,Vector2(52,48),.98)
		elif not low:
			_trail(c,2,_world(pos,Vector2(-20,0)),.05,Vector2(61,38),.36)
		return
	if not night:
		var display:=c.get_node_or_null(^"/root/MobileDisplay")
		silk.attack(c,p,feet,canopy,behind,low or (display!=null and not display.options.particles))
		return
	if p.move==5:
		_night_cut(c,p,feet,behind,low,d)
		return
	if p.move==4 and night and p.confirmed and t<55:
		if behind and not low:
			c.draw_texture_rect(sprite,body_rect(feet-Vector2(facing*(16+3*(t%6)),0)),false,Color(1.,.30,.41,.33))
		var target:=feet+Vector2(p.umbrella.target_x-p.x,p.umbrella.target_y-p.y-31)
		if not behind or p.hits==8:
			_trail(c,2,target,(-.63 if p.hits%2 else .66)*(-1 if behind else 1),Vector2(91,35),fade*(1.-smoothstep(1,7,t-p.last_hit)))
		return
	if night and p.move==3 and d>=2:d-=4
	if behind or d < -2 or d > 6:return
	var a:=smoothstep(-3.,.0,d)*(1.-smoothstep(1.,7.,d))
	var arc:=angle
	var tip:=_socket(feet,_grip()+Vector2.UP.rotated(arc)*31.)
	if p.move==3 and sword.punch>.55:
		arc=sword.sheath_angle+PI
		tip=_socket(feet,sword.mouth+Vector2.UP.rotated(arc)*sword.sheath_span*(1.-SwordPose.MOUTH))
		a*=.62
	_trail(c,2,tip,arc-PI*.5,Vector2(68,38),a*fade*.85)

func impact(c:CanvasItem,event:Dictionary,age:int,low:bool)->void:
	if age>=12:return
	if not event.night:
		silk.impact(c,event,age,low)
		return
	var strength:float=1.4 if event.move==5 else 1. if event.move in [4,8,11] else .78
	var radius:=strength*(18.+11.*smoothstep(0.,6.,age))
	var rect:=Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2.)
	var src:=Rect2(256,0,256,256)
	c.draw_set_transform(event.plum_at,(.11 if event.strike_index%2 else -.18)*event.side,Vector2(event.side,1))
	c.draw_texture_rect_region(blossom,rect,src,Color(1,1,1,(.64 if low else .98)*(1.-smoothstep(1.,12.,age))))
	c.draw_set_transform(Vector2.ZERO)
