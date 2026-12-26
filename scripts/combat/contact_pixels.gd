extends RefCounted

const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const BOT = preload("res://assets/arena/robot.webp")
const MISS := Vector2i(-1000,-1000)
static var masks := {}

# All coordinates are relative to the floor. Cache the atlas, never a mutable region.
static func mask(tex: Texture2D) -> BitMap:
	if not masks.has(tex):
		var bits := BitMap.new()
		bits.create_from_image_alpha(tex.get_image(),0.1)
		masks[tex] = bits
	return masks[tex]

const RASEN = [preload("res://assets/characters/naruto/rasen_a.png"), preload("res://assets/characters/naruto/rasen_b.png")]
const SHURIKEN = [
	preload("res://assets/characters/naruto/shuriken/01.png"),
	preload("res://assets/characters/naruto/shuriken/02.png"),
	preload("res://assets/characters/naruto/shuriken/03.png"),
	preload("res://assets/characters/naruto/shuriken/04.png"),
	preload("res://assets/characters/naruto/shuriken/05.png"),
	preload("res://assets/characters/naruto/shuriken/06.png"),
]
const WAVE=preload("res://assets/characters/naruto/wave.png")
const POUNCE = preload("res://assets/characters/xuanling/pounce.png")
const BREATH = preload("res://assets/vfx/pixelfx/breath.png")
static var flame_image:Image

static func fox_rect(x:int,t:int,floor_y:=0) -> Rect2i:
	var u:=clampf((t-11)/11.0,0,1)
	var point:=Vector2(x,18-102*(1-pow(1-u,2)))
	var extent:=Vector2(64,80)*(0.74+0.56*smoothstep(0,0.56,u))
	return Rect2i((point-extent/2).round()+Vector2(0,floor_y),extent.round())

static func pounce_region(t:int) -> Rect2i:
	var f:=clampi(t-12,0,11)
	return Rect2i(f%4*64,f/4*80,64,80)

static func fox_region(t:int) -> Rect2i:
	var f:=clampi(t-9,0,14)
	return Rect2i(f%5*80+24,f/5*64+33,32,26)

static func mouth(p) -> Vector2i:
	return Vector2i(Motion.display_x(p.x,p.right_wall)+19*p.face,p.y-39)

static func fire_scale(p) -> Vector2:
	var start:int=p.moves[5].start
	var stop:int=start+p.moves[5].active
	var k:float=(0.3+0.7*smoothstep(start-1,start+7,p.age))*(1-smoothstep(stop-1,stop+7,p.age))
	return Vector2(1.5*k*p.face,0.98*sqrt(k))

static func fire_region(p) -> Rect2i:
	var f:=clampi((int(p.age)-int(p.moves[5].start))/2,0,43)
	return Rect2i(f%4*160,f/4*116,160,116)

static func flame_test(p) -> Callable:
	if flame_image==null: flame_image=BREATH.get_image()
	var origin:=Vector2(mouth(p))
	var scale:=fire_scale(p)
	var region:=fire_region(p)
	return func(pt:Vector2i):
		var local:=(Vector2(pt)+Vector2(0.5,0.5)-origin)/scale
		if local.x<0: return false
		var uv:=region.position+Vector2i(12,72)+Vector2i(local.floor())
		if not region.has_point(uv): return false
		# Restrict the damaging volume to opaque hot pixels, excluding smoke and glow.
		var color:=flame_image.get_pixelv(uv)
		if color.a<=0.86 or color.r<=0.78 or color.g<=0.22 or color.r<color.b: return false
		# Isolated embers outside the stream do not count.
		if uv.y<=region.position.y or uv.y>=region.end.y-1: return false
		return flame_image.get_pixel(uv.x,uv.y-1).a>0.8 and flame_image.get_pixel(uv.x,uv.y+1).a>0.8

static func robot_frame(p,tick:int) -> int:
	if p.state in [p.State.GUARD,p.State.BLOCK,p.State.KO]: return 42
	if p.state==p.State.ATTACK: return 2 if p.strike().has_area() else 7
	if not p.grounded: return 45 if p.vy<0 else 48
	return (tick/4)%10 if p.moving else 30+(tick/10)%4

static func lean(p) -> float:
	if p.state==p.State.ATTACK:
		return -0.18 if p.age<p.moves[p.move].start else (0.28 if p.strike().has_area() else 0.06)
	return -0.32 if p.state==p.State.STUN else 0.0

static func body(p,m,tick:int) -> Callable:
	if m!=null:
		var tex:AtlasTexture=m.contact_texture() if p.kind==7 else m.texture()
		var bits:=mask(tex.atlas)
		var region:=Rect2i(tex.region)
		if m.get("is_atlas_motion"):
			var scale:=float(m.pose_scale)
			var anchor:Vector2=m.anchor
			var horizontal:=float(m.facing_scale(int(m.facing)))
			var origin:=Vector2(Motion.pose_x(p),p.y)+Vector2(m.visual_offset)
			return func(pt:Vector2i):
				var screen:=Vector2(pt)+Vector2(0.5,0.5)-origin
				var local:=Vector2(screen.x/(scale*horizontal),screen.y/scale)+anchor
				var uv:=Vector2i(local.floor())+region.position
				return region.has_point(uv) and bits.get_bitv(uv)
		var pivot:=Vector2i(72,100) if p.kind==7 else Vector2i(72,89) if p.kind==6 else Vector2i(48,98-m.skip_height()) if p.kind==3 else Vector2i(120,96) if p.kind==2 and m.using_sheet else Vector2i(40,58)
		var offset:=Vector2i(Motion.pose_x(p),p.y)-pivot
		return func(pt:Vector2i):
			var uv:=pt-offset+region.position
			return region.has_point(uv) and bits.get_bitv(uv)
	var bits:=mask(BOT)
	var f:=robot_frame(p,tick)
	var base:=Vector2i(f%8*64,f/8*64)
	var visual_face := int(p.visual_facing)
	var angle:float=-lean(p)*visual_face
	var origin:=Vector2(p.x,p.y)
	var flip:=Vector2(visual_face,1)
	return func(pt:Vector2i):
		var uv:=Vector2i(((Vector2(pt)+Vector2(0.5,0.5)-origin).rotated(angle)*flip).floor())+Vector2i(32,61)
		return uv.x>=0 and uv.y>=0 and uv.x<64 and uv.y<64 and bits.get_bitv(base+uv)

static func contact(a,b,ma,mb,tick:int,area:Rect2i,wolf:=false) -> Vector2i:
	var target:=body(b,mb,tick) if not wolf else func(_pt): return true
	var attack:Callable
	if a.kind == 3:
		# Visible ink ribbon uses the same strip as the pixel test.
		area = area.intersection(ink_strip(a))
		attack = func(_pt): return true
	elif a.spirit and a.move==3:
		var rect:=fox_rect(a.summon_x,a.age,a.summon_y)
		var region:=pounce_region(a.age)
		var bits:=mask(POUNCE)
		area=area.intersection(rect)
		attack=func(pt:Vector2i):
			var uv:=Vector2i((Vector2(pt-rect.position)+Vector2(0.5,0.5))*Vector2(region.size)/Vector2(rect.size))
			return bits.get_bitv(region.position+uv)
	elif a.spirit and a.move==5:
		attack=flame_test(a)
	elif a.spirit and a.move==8:
		var mouth:int=Motion.display_x(a.x,a.right_wall)+14*a.face
		var height:int=a.cast_y()
		attack=func(pt:Vector2i): return (pt.x-mouth)*a.face>=0 and absf(pt.y-height+46.5)<=3
	elif a.kind == 2 and a.move == 8:
		var rect: Rect2i = a.strike()
		var tex: Texture2D = SHURIKEN[(a.age - int(a.moves[a.move].start)) % SHURIKEN.size()]
		var bits: BitMap = mask(tex)
		attack=func(pt:Vector2i):
			var uv:=Vector2i(
				(Vector2(pt-rect.position)+Vector2(.5,.5))*Vector2(tex.get_width(),tex.get_height())/Vector2(rect.size)
			)
			return uv.x >= 0 and uv.y >= 0 and uv.x < tex.get_width() and uv.y < tex.get_height() and bits.get_bitv(uv)
	elif a.kind == 2 and a.move in [1,2,3]:
		var body_hit: Callable = body(a,ma,tick)
		var spec: Dictionary = a.moves[a.move]
		var face := float(a.face)
		var root := Vector2(a.x + face*8, a.y-31)
		var lift := -3.0 if a.move==2 else -5.0 if a.move==3 else 0.0
		var tip := Vector2(a.x + face*spec.reach, a.y-31+lift)
		var segment := tip-root
		attack=func(pt:Vector2i):
			if body_hit.call(pt):
				return true
			var point := Vector2(pt)+Vector2(.5,.5)
			var u := clampf((point-root).dot(segment)/segment.length_squared(),0,1)
			return point.distance_to(root+segment*u)<=4.0
	elif a.kind==1 and a.move==5:
		var rect:Rect2i=a.strike()
		var bits:=mask(WAVE)
		attack=func(pt:Vector2i): return bits.get_bitv(Vector2i((Vector2(pt-rect.position)+Vector2(.5,.5))*64/58))
	elif a.kind==1 and a.move==9:
		var center:=Vector2(a.x+13*a.face, a.y-30)
		attack=func(pt:Vector2i):
			var delta:=Vector2(pt)-center
			return absf(delta.length()-34)<3 and fposmod(delta.angle()-a.age*.46*a.face,TAU/3)<1.6
	elif a.kind == 2 and a.move == 5:
		var origin: Vector2i = a.strike().position
		var bits := mask(RASEN[a.age % 2])
		attack = func(pt: Vector2i): return bits.get_bitv(pt - origin)
	elif a.kind in [4, 5, 6, 7, 8]:
		# The authored fan/blade sweep is the visible silhouette; the strike rectangle is exact.
		attack=func(_pt): return true
	elif a.kind in [1,2] and a.move==4:
		attack=body(a,ma,tick)
	elif a.move in [4,5]:
		var u:=clampf((a.age-a.moves[a.move].start+3.0)/6,0,1)
		var tip:=Vector2(a.x,a.y-31)+Vector2(a.face*a.moves[a.move].reach*(0.56+0.43*u),-3*u)
		var start:=Vector2(a.x+a.face*(5+u*9),a.y-31)
		var axis:=(tip-start).orthogonal().normalized()*2.5
		var mid:=start.lerp(tip,0.73)
		var poly:=PackedVector2Array([start,mid+axis,tip,mid-axis])
		attack=func(pt:Vector2i): return Geometry2D.is_point_in_polygon(Vector2(pt)+Vector2(0.5,0.5),poly)
	elif ma!=null:
		attack=body(a,ma,tick)
		area=area.intersection(Rect2i(Motion.pose_x(a) if a.face>0 else Motion.pose_x(a)-40,a.y-58,40,64))
	else:
		var angle:float=-lean(a)*a.face
		var hand:=robot_hand(a)
		attack=func(pt:Vector2i):
			var local:=(Vector2(pt)+Vector2(0.5,0.5)-Vector2(a.x,a.y)).rotated(angle)*Vector2(a.face,1)
			# The extending piston can hit at point blank as well as at the tip.
			var rod := Geometry2D.get_closest_point_to_segment(local, Vector2(2,-30), hand)
			return rod.distance_squared_to(local) <= 25 or Rect2(hand-Vector2(6,6),Vector2(13,12)).has_point(local) or (a.move in [3,6] and Rect2(hand+Vector2(-3,4),Vector2(14,9)).has_point(local))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var pt:=Vector2i(x,y)
			if attack.call(pt) and target.call(pt): return pt
	return MISS

static func robot_hand(p) -> Vector2:
	var spec:Dictionary=p.moves[p.move]
	var wind:=clampf(float(p.age)/spec.start,0,1)
	var release:=clampf(float(p.age-spec.start+2)/2.0,0,1)
	var recover:=clampf(float(p.age-spec.start-spec.active)/8.0,0,1)
	var u:=release*(1-recover)
	var h:=lerpf(-25.0,[-25,-38,-23,-47,-28,-34,-9][p.move],u)
	var reach:=minf(spec.reach-5,68)-absf(h)*0.22
	return Vector2(lerpf(13.0-18*wind,reach,u),h)

static func ink_strip(p) -> Rect2i:
	var box: Rect2i = p.strike()
	if not box.has_area(): return Rect2i()
	if p.move == 5: return box # The waterfall fills the arena.
	var height := 8
	var top := -17 if p.move == 6 else -43 if p.move == 3 else -35
	return box.intersection(Rect2i(box.position.x,p.y+top,box.size.x,height))
