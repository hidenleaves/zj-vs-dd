extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
## Isolated Bailu/Yelan idle pass. Reads the sampled clock only.
## Feet-relative units stay in the 144x112 coordinate space of the legacy art.
const SCALE:=.90
const GRID:=6.
const ORIGIN:=Vector2(192,370)
const RECT:=Rect2(-ORIGIN*SCALE/GRID,Vector2(384,384)*SCALE/GRID)
const BOOKS:=["bailu_atlas","r2/yelan_finish"]
static var pages:Dictionary={}
static var smooth:Dictionary={}
static var folder:String=""
const BAILU=[
    [0, Vector2(4.54, -38.69), Vector2(8.57, -38.23)],
    [14, Vector2(4.50, -38.77), Vector2(8.94, -38.16)],
    [18, Vector2(5.08, -39.71), Vector2(10.47, -40.24)],
    [32, Vector2(4.33, -38.85), Vector2(12.22, -41.32)],
    [39, Vector2(3.96, -38.61), Vector2(12.08, -41.06)],
    [45, Vector2(5.41, -39.71), Vector2(13.76, -41.73)],
    [51, Vector2(6.39, -40.40), Vector2(15.64, -44.83)],
    [56, Vector2(5.24, -39.76), Vector2(16.39, -46.27)],
    [61, Vector2(5.16, -39.83), Vector2(16.95, -46.57)],
    [65, Vector2(5.55, -40.47), Vector2(19.79, -48.44)],
    [70, Vector2(5.90, -40.69), Vector2(21.38, -49.05)],
    [79, Vector2(5.61, -40.60), Vector2(21.23, -49.02)],
    [90, Vector2(5.60, -40.23), Vector2(19.38, -48.28)],
    [96, Vector2(6.41, -40.53), Vector2(17.49, -47.57)],
    [101, Vector2(5.15, -38.94), Vector2(13.72, -42.77)],
    [106, Vector2(5.25, -38.68), Vector2(13.31, -42.09)],
    [114, Vector2(4.79, -38.68), Vector2(9.13, -38.37)],
    [121, Vector2(4.84, -39.09), Vector2(9.13, -38.63)],
    [125, Vector2(4.40, -38.94), Vector2(8.99, -38.63)],
    [139, Vector2(4.50, -38.68), Vector2(8.99, -38.37)],
]
const YELAN=[
    [0, Vector2(-4.40, -26.69), Vector2(0.00, 0.00)],
    [19, Vector2(-4.12, -27.39), Vector2(0.00, 0.00)],
    [29, Vector2(-3.18, -29.05), Vector2(0.00, 0.00)],
    [37, Vector2(-3.09, -31.74), Vector2(0.00, 0.00)],
    [44, Vector2(-2.23, -33.48), Vector2(0.00, 0.00)],
    [51, Vector2(-1.70, -35.98), Vector2(0.00, 0.00)],
    [58, Vector2(-1.69, -39.15), Vector2(0.00, 0.00)],
    [63, Vector2(-1.83, -40.21), Vector2(0.00, 0.00)],
    [76, Vector2(-1.83, -40.37), Vector2(0.00, 0.00)],
    [83, Vector2(-3.18, -40.94), Vector2(0.00, 0.00)],
    [87, Vector2(-0.64, -37.31), Vector2(0.00, 0.00)],
    [91, Vector2(-2.10, -35.13), Vector2(0.00, 0.00)],
    [98, Vector2(-2.68, -31.77), Vector2(0.00, 0.00)],
    [106, Vector2(-4.02, -27.82), Vector2(0.00, 0.00)],
    [114, Vector2(-4.26, -23.64), Vector2(0.00, 0.00)],
    [129, Vector2(-4.97, -23.58), Vector2(0.00, 0.00)],
    [138, Vector2(-5.03, -24.82), Vector2.ZERO],
    [147, Vector2(-4.57, -25.77), Vector2.ZERO],
]


const TRAVEL:=32
const TRAVEL_BOOKS:=["travel/r2/day_atlas","travel/r2/night_atlas"]
const TRAVEL_ORIGIN:=Vector2(270,370)
const TRAVEL_RECT:=Rect2(-TRAVEL_ORIGIN*SCALE/GRID,Vector2(528,384)*SCALE/GRID)
const DAY=[
	Vector2(5.76, -40.31),
	Vector2(8.15, -36.27),
	Vector2(9.90, -35.26),
	Vector2(11.90, -32.90),
	Vector2(11.77, -35.27),
	Vector2(13.37, -33.82),
	Vector2(12.38, -33.37),
	Vector2(14.30, -32.96),
	Vector2(13.59, -34.01),
	Vector2(11.49, -34.12),
	Vector2(11.43, -35.48),
	Vector2(11.97, -35.37),
	Vector2(12.61, -36.19),
	Vector2(13.17, -33.80),
	Vector2(12.69, -34.65),
	Vector2(12.57, -32.93),
	Vector2(10.82, -33.03),
	Vector2(12.38, -32.81),
	Vector2(13.10, -33.26),
	Vector2(12.45, -35.13),
	Vector2(12.33, -35.93),
	Vector2(12.17, -33.95),
	Vector2(12.90, -35.46),
	Vector2(12.56, -33.76),
	Vector2(9.72, -34.17),
	Vector2(9.85, -33.73),
	Vector2(9.88, -34.88),
	Vector2(8.39, -36.85),
]
const NIGHT=[
	Vector2(-2.23, -28.94),
	Vector2(1.63, -28.70),
	Vector2(7.60, -31.96),
	Vector2(12.38, -32.61),
	Vector2(16.24, -32.20),
	Vector2(15.13, -30.57),
	Vector2(16.37, -30.93),
	Vector2(16.96, -31.31),
	Vector2(20.21, -32.75),
	Vector2(19.73, -33.13),
	Vector2(19.48, -34.56),
	Vector2(18.27, -34.03),
	Vector2(16.10, -32.52),
	Vector2(14.80, -30.64),
	Vector2(16.43, -30.73),
	Vector2(16.68, -31.00),
	Vector2(20.12, -32.06),
	Vector2(20.67, -32.70),
	Vector2(19.75, -33.93),
	Vector2(18.12, -33.21),
	Vector2(13.54, -29.59),
	Vector2(10.14, -28.27),
	Vector2(5.21, -27.52),
	Vector2(-0.26, -26.75),
]

const BACK:=64
const BACK_BOOKS:=["retreat/r2/day_atlas","retreat/r2/night_atlas"]
const DAY_BACK=[
	Vector2(3.65, -39.78),
	Vector2(-0.47, -40.72),
	Vector2(-3.49, -42.05),
	Vector2(-7.23, -41.33),
	Vector2(-9.72, -41.51),
	Vector2(-9.36, -40.27),
	Vector2(-9.45, -39.19),
	Vector2(-8.10, -38.97),
	Vector2(-6.99, -40.99),
	Vector2(-6.51, -41.24),
	Vector2(-6.23, -41.94),
	Vector2(-7.59, -42.01),
	Vector2(-9.23, -42.73),
	Vector2(-10.41, -41.75),
	Vector2(-9.93, -41.06),
	Vector2(-9.87, -40.20),
	Vector2(-10.86, -40.60),
	Vector2(-8.96, -39.31),
	Vector2(-6.92, -39.21),
	Vector2(-5.81, -40.95),
	Vector2(-4.94, -42.50),
	Vector2(-7.02, -42.89),
	Vector2(-8.75, -43.03),
	Vector2(-9.80, -42.27),
	Vector2(-8.30, -39.78),
	Vector2(-6.02, -42.67),
	Vector2(-1.31, -41.79),
	Vector2(3.27, -39.84),
]
const NIGHT_BACK=[
	Vector2(-0.19, -31.58),
	Vector2(5.80, -34.50),
	Vector2(11.65, -35.95),
	Vector2(17.11, -37.61),
	Vector2(19.04, -37.99),
	Vector2(16.81, -35.80),
	Vector2(17.68, -35.36),
	Vector2(19.17, -34.96),
	Vector2(16.84, -36.16),
	Vector2(19.30, -37.89),
	Vector2(19.60, -38.31),
	Vector2(19.20, -38.62),
	Vector2(18.69, -37.11),
	Vector2(16.03, -36.82),
	Vector2(17.41, -36.66),
	Vector2(18.79, -35.63),
	Vector2(18.30, -36.92),
	Vector2(19.40, -38.58),
	Vector2(18.94, -38.73),
	Vector2(18.85, -38.73),
	Vector2(16.88, -38.09),
	Vector2(13.18, -36.90),
	Vector2(7.35, -34.20),
	Vector2(1.04, -31.43),
]


const DEFEND:=96
const CASE_HAND:=[
	Vector2(4.6,-1.5),Vector2(3.7,0),Vector2(3.0,1.2),Vector2(3.4,-1.),
	Vector2(3.2,-.4),Vector2(2.9,.3),Vector2(3.,0),Vector2(3.,.1),
	Vector2(2.7,-1),Vector2(2.1,-1.),Vector2(2.,-.5),Vector2(2.1,-.5),
	Vector2(3.,0),Vector2(3.4,1.),Vector2(4.,-.3),Vector2(6.,0)
]
const GUARD_BOOKS:=["guard/r2/day_atlas","guard/r2/night_atlas"]
const DAY_GUARD=[
	Vector2(4.90, -38.53),
	Vector2(6.12, -37.92),
	Vector2(7.56, -37.62),
	Vector2(8.37, -37.79),
	Vector2(8.69, -38.62),
	Vector2(8.80, -38.53),
	Vector2(8.96, -39.14),
	Vector2(8.79, -38.26),
	Vector2(2.75, -37.39),
	Vector2(-0.44, -34.99),
	Vector2(-2.24, -35.93),
	Vector2(2.63, -38.18),
	Vector2(8.42, -38.10),
	Vector2(7.41, -37.67),
	Vector2(6.17, -37.05),
	Vector2(5.22, -38.01),
]
const NIGHT_GUARD=[
	Vector2(-0.32, -30.44),
	Vector2(2.53, -33.35),
	Vector2(4.89, -35.78),
	Vector2(6.63, -37.10),
	Vector2(7.39, -36.58),
	Vector2(7.18, -37.07),
	Vector2(7.17, -36.48),
	Vector2(7.12, -36.19),
	Vector2(13.66, -36.92),
	Vector2(14.59, -36.31),
	Vector2(12.95, -36.47),
	Vector2(10.98, -36.91),
	Vector2(6.79, -36.68),
	Vector2(4.64, -35.61),
	Vector2(1.34, -32.21),
	Vector2(-2.01, -28.58),
]

static func shield(n:int)->bool:
	return n>=DEFEND and n<DEFEND+16


const STRIKE:=112
const CUT_BOOKS:=["attack/day_atlas","attack/night_atlas"]
# These entries are keyed to Fighter.age, which stays frozen during hit stop.
const FIRST_DAY:=[0,1,2,3,4,5,6,7,8,9,10,11,12,12,13,13,14,14,15,15]
const FIRST_NIGHT:=[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15]
const DAY_CUT=[
	Vector2(5.01, -39.01),
	Vector2(6.58, -40.21),
	Vector2(9.61, -39.67),
	Vector2(15.00, -39.30),
	Vector2(21.59, -37.74),
	Vector2(22.59, -38.96),
	Vector2(24.56, -37.00),
	Vector2(22.51, -34.52),
	Vector2(18.33, -35.74),
	Vector2(11.95, -35.86),
	Vector2(8.90, -39.12),
	Vector2(9.19, -38.46),
	Vector2(6.98, -39.73),
	Vector2(6.39, -39.68),
	Vector2(5.50, -39.94),
	Vector2(4.64, -38.50),
]
const NIGHT_CUT=[
	Vector2(0.24, -31.84),
	Vector2(7.98, -34.31),
	Vector2(19.07, -35.34),
	Vector2(26.17, -32.91),
	Vector2(26.11, -33.29),
	Vector2(24.26, -30.10),
	Vector2(17.96, -31.28),
	Vector2(14.08, -30.65),
	Vector2(7.73, -29.36),
	Vector2(2.14, -26.49),
	Vector2(1.19, -25.27),
	Vector2(1.30, -27.86),
	Vector2(-1.03, -27.43),
	Vector2(-1.75, -25.62),
	Vector2(-3.76, -25.96),
	Vector2(-4.15, -27.63),
]

static func attacking(n:int)->bool:
	return n>=STRIKE and n<STRIKE+16

static func chain_slot(p,m)->int:
	if p.state!=p.State.ATTACK or p.move!=1:return -1
	var clock:Array=FIRST_NIGHT if m.night else FIRST_DAY
	return STRIKE+clock[maxi(0,p.age-1)] if p.age<=clock.size() else 0

static func large(n:int)->bool:
	return step(n) or shield(n) or attacking(n)

static func block_slot(p,m)->int:
	var age:int=m.actions.state_age
	if p.state==p.State.BLOCK:
		return DEFEND+8+mini(3,age)
	if p.state==p.State.GUARD:
		if age<4:
			if m.night:
				if (age==0 and m.frame==122) or (age in [1,2] and m.sword.cross==1.):return DEFEND+4
			elif m.canopy.tilt>1.25 and age<3:return DEFEND+4
			return DEFEND+age
		return DEFEND+4+posmod((age-4)/5,4)
	if p.state==p.State.FREE and p.grounded and not p.moving and m.actions.lowering_guard and age<4:
		return DEFEND+12+age
	return -1

static func step(n:int)->bool:
	return n>=TRAVEL and n<BACK+32

static func retreat(n:int)->bool:
	return n>=BACK and n<BACK+32

static func book(m,n:int)->String:
	if attacking(n):return CUT_BOOKS[int(m.night)]
	if shield(n):return GUARD_BOOKS[int(m.night)]
	if retreat(n):return BACK_BOOKS[int(m.night)]
	return TRAVEL_BOOKS[int(m.night)] if step(n) else BOOKS[int(m.night)]

static func board(n:int)->Rect2:
	return TRAVEL_RECT if large(n) else RECT

static func local_foot(n:int)->Vector2:
	return TRAVEL_ORIGIN if large(n) else ORIGIN

static func foot(p,m,n:int,feet:Vector2)->Vector2:
	if step(n) and m.night and p.moving:
		return feet+Vector2((.375-float(p.umbrella.walk)*.25)*m.facing*(-1 if retreat(n) else 1),0.)
	return feet

static func run_slot(m)->int:
	var bank:=BACK if m.actions.backwards else TRAVEL
	var count:int=16 if m.night else 20
	var age:int=m.actions.run_age
	if m.actions.brake:
		return bank+4+count+5-m.actions.brake if m.actions.brake>=2 else 0
	if age<=0:return -1
	if age<=4:return bank+age-1
	return bank+4+posmod(age-3,count)

static func slot(p,m)->int:
	if not Engine.has_meta(&"hd_action_sheets") or p.kind!=7 or m==null:return -1
	if p.has_meta(&"intro_art") or m.transition>=0:return -1
	var cut:=chain_slot(p,m)
	if cut>=0:return cut
	var blocking:=block_slot(p,m)
	if blocking>=0:return blocking
	if p.state!=p.State.FREE or not p.grounded or m.actions.settle:return -1
	if p.moving or m.actions.brake or m.actions.run_age:return run_slot(m)
	if m.night:
		if m.frame<136 or m.frame>143:return -1
		if m.actions.lowering_guard and m.actions.state_age<4:return -1
	else:
		if m.frame<128 or m.frame>135:return -1
	var trail:Array=YELAN if m.night else BAILU
	for j in range(trail.size()-1,0,-1):
		if m.actions.rest>=trail[j][0]:return j
	return 0

static func cel(m,n:int)->Array:
	if attacking(n):return [-1,(NIGHT_CUT if m.night else DAY_CUT)[n-STRIKE],Vector2.ZERO]
	if shield(n):return [-1,(NIGHT_GUARD if m.night else DAY_GUARD)[n-DEFEND],Vector2.ZERO]
	if retreat(n):return [-1,(NIGHT_BACK if m.night else DAY_BACK)[n-BACK],Vector2.ZERO]
	if step(n):return [-1,(NIGHT if m.night else DAY)[n-TRAVEL],Vector2.ZERO]
	return YELAN[n] if m.night else BAILU[n]

static func page(key:String)->Texture2D:
	if not pages.has(key):
		if folder.is_empty():folder=Sheets.ROOT.path_join("QDashHD/bailu")
		var img:=Sheets.image(folder.path_join(key+".png"))
		assert(img and not img.is_empty())
		if key in BOOKS:assert(img.get_size()==Vector2i(1536,1920))
		img.generate_mipmaps()
		var tex:=ImageTexture.create_from_image(img)
		pages[key]=tex
		var wrapper:=CanvasTexture.new()
		wrapper.diffuse_texture=tex
		wrapper.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		smooth[key]=wrapper
		Sheets.track(pages[key],pages,[key],Sheets.joint,smooth)
	Sheets.use(pages[key])
	return pages[key]

static func source(n:int)->Rect2:
	if large(n):
		var i:=n-(STRIKE if attacking(n) else DEFEND if shield(n) else BACK if retreat(n) else TRAVEL)
		return Rect2(i%4*528,i/4*384,528,384)
	return Rect2(n%4*384,n/4*384,384,384)

static func prepare(skin,light,p,i:int,stage:int,m,feet:Vector2,trial_images:Array)->bool:
	var n:=slot(p,m)
	if n<0:return false
	var sheet:=page(book(m,n))
	if sheet not in trial_images:trial_images.append(sheet)
	var pose:=Transform2D(0.,Vector2(m.facing,1.),0.,foot(p,m,n,feet))
	skin.prepare(light,sheet,source(n),board(n),pose,p,i,stage)
	return true

static func body(c:CanvasItem,m,n:int,feet:Vector2,tint:Color)->void:
	var key:=book(m,n)
	page(key)
	c.draw_set_transform(feet,0.,Vector2(m.facing,1.))
	c.draw_texture_rect_region(smooth[key],board(n),source(n),tint)
	c.draw_set_transform(Vector2.ZERO)

static func _piece(c:CanvasItem,key:String,feet:Vector2,side:int,point:Vector2,angle:float,size:Vector2,axis:Vector2,first:=0.,last:=1.)->void:
	var tex:=page(key)
	var plane:=Vector2(side,1.)
	var rectangle:=Rect2(Vector2(-axis.x,first-axis.y)*size,size*Vector2(1,last-first))
	var cut:=Rect2(Vector2(0,first)*tex.get_size(),tex.get_size()*Vector2(1,last-first))
	c.draw_set_transform(feet+point*plane*SCALE,angle*side,plane*SCALE)
	c.draw_texture_rect_region(smooth[key],rectangle,cut)
	c.draw_set_transform(Vector2.ZERO)

static func _fingers(c:CanvasItem,m,n:int,feet:Vector2,hand:Vector2)->void:
	var key:=book(m,n)
	page(key)
	var half:=Vector2(11.,9.) if m.night else Vector2(8.,9.)
	var at:=local_foot(n)+(hand*GRID).round()-half
	var pos:=Rect2((at-local_foot(n))*SCALE/GRID,2.*half*SCALE/GRID)
	var cut:=Rect2(source(n).position+at,2.*half)
	c.draw_set_transform(feet,0.,Vector2(m.facing,1.))
	c.draw_texture_rect_region(smooth[key],pos,cut)
	c.draw_set_transform(Vector2.ZERO)

static func blade_angle(m,hand:Vector2)->float:
	# Maintain the original tip clearance when the painted wrist rests lower.
	var safe:=PI*.5+asin(clampf((-2.5-hand.y)/45.82,0.,1.))
	return minf(m.sword.direction,safe)


# Rigid rod. Folding alters rib pitch, while the ferrule stays 46.8 from the handle.
# The original action sampler remains responsible for gameplay and effects.
const FAN_PATH:={
	112:[0,Vector2(63,26)],113:[1,Vector2(60,27)],
	114:[2,Vector2(56,29)],115:[3,Vector2(55,29)],
	123:[2,Vector2(59,28)],124:[3,Vector2(56,31)],
	125:[1,Vector2(60,27)],126:[0,Vector2(63,26)],

	33:[0, Vector2(63,26)],
	34:[1, Vector2(60,27)],
	35:[2, Vector2(57,29)],
	56:[3, Vector2(55,32),-.916],
	57:[2, Vector2(58,29),-.765],
	58:[1, Vector2(61,27),-.617],
	59:[0, Vector2(63,26),-.508]
}
# The simulation already supplies the other fighter's horizontal aim.
# It is sampled only for the perspective and layers of the rendered weapon.
static func guard_pressure(p)->float:
	if p==null:return 0.
	return (1.-smoothstep(41.,68.,absf(p.aim_x-p.x)))*(1.-smoothstep(18.,48.,absf(p.aim_y-p.y)))

static func lip_angle(m,p)->float:
	var s=m.sword
	return lerpf(s.sheath_angle,.13,guard_pressure(p)*s.cross)

static func silk_view(m,n:int,hand:Vector2,p=null)->Array:
	var u=m.canopy
	if shield(n) and p!=null:
		var tight:=guard_pressure(p)*smoothstep(.35,1.4,u.tilt)
		if tight>.001:
			# Turn the shaft into depth as the gap closes. The mass of the
			# near arm is taken by the drawing, separately from this projection.
			var impact:=n>=104 and n<=107
			var edge:float=([22.8,21.9,20.8,22.0][n-104] if impact else 23.9)
			var pitch:=lerpf(u.tilt,1.585 if impact else 1.56,tight)
			var extent:=Vector2(lerpf(63.,56.,tight),lerpf(23.,10.,tight))
			var span:=lerpf(46.8-u.slide,edge-hand.x,tight)
			var slide:float=u.slide*span/(46.8-u.slide)
			var shell:="travel/shade8" if tight>.64 else "travel/shade12"
			var hub:=hand+Vector2.UP.rotated(pitch)*(span-extent.y*.5)
			var bar:float=slide+span-extent.y*(.72 if shell=="travel/shade12" else .2)
			return [pitch,shell,extent,hub,bar,slide]

	if n==127:return [u.tilt,"canopy",Vector2(64,39),hand+Vector2.UP.rotated(u.tilt)*(46.8-u.slide-19.5),37.5]
	if shield(n) and u.cell==7 and u.tilt>1.15:
		return [u.tilt,"travel/shade12",Vector2(63,23),hand+Vector2.UP.rotated(u.tilt)*(46.8-u.slide-11.5),30.48]
	if n in FAN_PATH:
		var state:Array=FAN_PATH[n]
		var tilt:float=state[2] if state.size()>2 else u.tilt
		var extent:Vector2=state[1]
		var contact:float=46.8-u.slide
		return [tilt,"travel/r2/fold"+str(state[0]),extent,hand+Vector2.UP.rotated(tilt)*(contact-extent.y*.5),46.8-extent.y*.24+.7]
	var tex:String="travel/shade"+str(u.cell) if large(n) and u.cell in [7,8,9,10,12] else "canopy"
	return [u.tilt,tex,u.size,u.center+hand-u.hand,hand.distance_to(u.hub+hand-u.hand)+.7+u.slide]

static func weapon(c:CanvasItem,m,feet:Vector2,p,rear:bool)->bool:
	var n:=slot(p,m)
	if n<0:return false
	feet=foot(p,m,n,feet)
	var hand:Vector2=cel(m,n)[1]
	var side:int=m.facing
	if m.night:
		var s=m.sword
		if shield(n):
			var other:Vector2=hand+CASE_HAND[n-DEFEND]
			var pose:=lip_angle(m,p)
			var target:=other+Vector2.UP.rotated(pose)*1.3
			var lip:=Vector2(0.,-29.).lerp(target,s.cross)
			if rear!=(s.shift_front and n>=104 and n<108):
				_piece(c,"case",feet,side,lip,pose,Vector2(16,s.sheath_span),Vector2(.70,.16))
				if not rear:_fingers(c,m,n,feet,other)
		elif rear:
			_piece(c,"case",feet,side,s.mouth,s.sheath_angle,Vector2(16,s.sheath_span),Vector2(.70,.16))
		if not rear:
			var rad:=blade_angle(m,hand)
			if step(n) and s.projection<1.:
				# Keep the hilt full size and preserve SwordPose's depth projection.
				var guard:=hand+Vector2.UP.rotated(rad)*11.02
				_piece(c,"sword",feet,side,guard,rad,Vector2(12,58*s.projection),Vector2(.5,.60),0.,.6)
				_piece(c,"sword",feet,side,hand,rad,Vector2(12,58),Vector2(.5,.79),.6)
			else:
				_piece(c,"sword",feet,side,hand,rad,Vector2(12,58),Vector2(.5,.79))
			_fingers(c,m,n,feet,hand)
	else:
		var u=m.canopy
		var shape:=silk_view(m,n,hand,p)
		var angle:float=shape[0]
		var slide:float=shape[5] if shape.size()>5 else u.slide
		var heel:Vector2=hand+Vector2.DOWN.rotated(angle)*slide
		var shaft:float=shape[4]
		var axis:=Vector2(.5,1.-slide/shaft)
		var bar:=Vector2(2.1,shaft)
		if shield(n) or attacking(n):
			# Guard presents the inside to the camera. Keep the socket in front of the silk.
			var behind:bool=u.tilt<.34 or (shield(n) and shape.size()>5 and u.tilt<1.34)
			if rear==behind:
				var inside:bool=shape[1]=="travel/shade12" or u.cell==13
				if inside:_piece(c,shape[1],feet,side,shape[3],angle,shape[2],Vector2(.5,.5))
				_piece(c,"rod",feet,side,hand,angle,bar,axis)
				if not inside:_piece(c,shape[1],feet,side,shape[3],angle,shape[2],Vector2(.5,.5))
			if rear:return true
		elif rear:
			_piece(c,"rod",feet,side,hand,angle,bar,axis)
			_piece(c,shape[1],feet,side,shape[3],angle,shape[2],Vector2(.5,.5))
		if not rear:
			if (not shield(n) and not attacking(n)) or u.tilt<.34 or (shield(n) and shape.size()>5 and u.tilt<1.34):_piece(c,"rod",feet,side,hand,angle,bar,axis,maxf(0.,axis.y-6.5/shaft))
			var join:Vector2=heel+Vector2.DOWN.rotated(angle)*4.8
			_piece(c,"pin",feet,side,heel,angle,Vector2(4.2,16),Vector2(.5,.1),0.,.4)
			_piece(c,"pin",feet,side,join,u.tassel,Vector2(4.2,16),Vector2(.5,.4),.4,1.)
			_fingers(c,m,n,feet,hand)
	return true

static func butterfly(p,m,original:Vector2)->Vector2:
	var n:=slot(p,m)
	if n<0 or large(n):return original
	var card:=cel(m,n)
	if m.night:
		return card[1]+Vector2.UP.rotated(blade_angle(m,card[1]))*40.+Vector2(0.,-6.)
	return card[2]+Vector2(0.,-6.1)
