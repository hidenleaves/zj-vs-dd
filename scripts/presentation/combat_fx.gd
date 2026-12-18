extends RefCounted
## Screen-space decoration only. The duel is the sole source of hit events.
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const SLASH: Texture2D = preload("res://assets/vfx/dimensional_slash_sheet.png")
const BOLT = preload("res://assets/vfx/pixelfx/bolt.png")
const PORTAL = preload("res://assets/vfx/pixelfx/portal.png")
const RUNE = preload("res://assets/vfx/pixelfx/rune.png")
const JAB = preload("res://assets/vfx/pixelfx/jab.png")
const UPPER = preload("res://assets/vfx/pixelfx/upper.png")
const MAGIC = preload("res://assets/vfx/pixelfx/magic.png")
const SPARK = preload("res://assets/vfx/pixelfx/spark.png")
const Motion = preload("res://scripts/presentation/xuanling_motion.gd")
const CharacterMotion = preload("res://scripts/presentation/character_atlas_motion.gd")
const ICE := Color("71f5ff")
const HOT := Color("ffb443")
const WHITE := Color("fffbe7")

# Four columns per atlas. Local origin is authored in the source frame.
static func cell(c:CanvasItem,tex:Texture2D,index:int,size:Vector2,origin:Vector2,at:Vector2,scale:Vector2,opacity:float,angle:=0.0) -> void:
	if opacity<=0: return
	var src:=Rect2(Vector2(index%4,index/4)*size,size)
	c.draw_set_transform(at.round(),angle,scale)
	c.draw_texture_rect_region(tex,Rect2(-origin,size),src,Color(1,1,1,opacity))
	c.draw_set_transform(Vector2.ZERO)

static func rune(c:CanvasItem,x:int,t:int,reduced:bool) -> void:
	var u:=clampf((t-4)/7.0,0,1)
	var fade:=1.0-smoothstep(16,30,t)
	var radius:=0.56+0.33*smoothstep(0,1,u)
	cell(c,RUNE,clampi(t-4,0,31),Vector2(136,100),Vector2(68,80),Vector2(x,279),Vector2.ONE*radius,u*fade*(0.64 if reduced else 1.0))

static func stamp(c: CanvasItem, tex: Texture2D, cell: int, at: Vector2, size: Vector2, alpha: float, angle:=0.0) -> void:
	var cols := tex.get_width()/128
	c.draw_set_transform(at.round(),angle)
	c.draw_texture_rect_region(tex,Rect2(-size/2,size),Rect2(cell%cols*128,cell/cols*128,128,128),Color(Color.WHITE,clampf(alpha,0,1)))
	c.draw_set_transform(Vector2.ZERO)

static func streak(c: CanvasItem, a: Vector2,b: Vector2, width: float, color: Color) -> void:
	if a.distance_squared_to(b)<1 or width<0.05:
		return
	var axis := (b-a).normalized().orthogonal()*width
	var mid := a.lerp(b,0.73)
	c.draw_colored_polygon(PackedVector2Array([a,mid+axis,b,mid-axis]),color)

static func attack_bounds(p) -> Rect2:
	# During the active window this is the exact rectangle queried by Duel.
	if p.state == p.State.ATTACK:
		var active := Rect2(p.strike())
		if active.has_area():
			# Hurtboxes never extend below the floor. Clip the visual envelope to
			# the effective damage region without changing Fighter.strike().
			var ground_bottom := minf(active.end.y, 0.0)
			if ground_bottom <= active.position.y:
				return Rect2()
			active.size.y = ground_bottom - active.position.y
			active.position.y += 280.0
			return active
	if p.state != p.State.ATTACK or p.move <= 0:
		return Rect2()
	var spec: Dictionary = p.moves[p.move]
	var face := int(p.face)
	var reach := float(spec.reach)
	var origin_x := float(p.x) if face > 0 else float(p.x) - reach
	var baseline := 280.0 + float(p.y)
	if p.kind in [4, 5]:
		if p.move in [4, 5]:
			var height := 62.0 if p.move == 4 else 72.0
			return Rect2(origin_x, baseline - height, reach, height)
		if p.move == 8 and p.kind == 4:
			if p.age >= spec.start:
				return Rect2()
			return Rect2(origin_x, baseline - 42, reach, 22)
		if p.move == 8:
			return Rect2(p.sword_mark.x - 15, 280 + p.sword_mark.y - 144, 30, 144)
	if p.kind == 1 and p.move in [4, 9]:
		return Rect2(float(p.x) if face > 0 else float(p.x) - 54.0, baseline - 58.0, 54.0, 55.0)
	if p.kind == 1 and p.move == 3:
		return Rect2(origin_x, baseline - 60.0, reach, 57.0)
	return Rect2(origin_x, baseline - 49.0, reach, 64.0 if p.move == 6 else 37.0)

static func effect_envelope_size(motion, clip: StringName) -> Vector2:
	var entries: Array = motion.effects.get(String(clip), []) as Array
	var width := 1
	var height := 1
	for item: Dictionary in entries:
		var rect: Array = item.get("rect", [0, 0, 1, 1]) as Array
		width = maxi(width, int(rect[2]))
		height = maxi(height, int(rect[3]))
	return Vector2(width, height)

static func fitted_effect_size(
	motion,
	clip: StringName,
	texture_size: Vector2,
	bounds: Rect2,
	scale_multiplier: float = 1.0
) -> Vector2:
	var envelope := effect_envelope_size(motion, clip)
	var fit_scale := minf(
		bounds.size.x / maxf(1.0, envelope.x),
		bounds.size.y / maxf(1.0, envelope.y)
	) * maxf(0.05, scale_multiplier)
	return Vector2(
		maxf(1.0, roundf(texture_size.x * fit_scale)),
		maxf(1.0, roundf(texture_size.y * fit_scale))
	)

static func cell_in_bounds(
	c: CanvasItem,
	tex: Texture2D,
	index: int,
	source_size: Vector2,
	bounds: Rect2,
	face: float,
	opacity: float,
	angle: float = 0.0,
	vertical_scale: float = 1.0
) -> void:
	if not bounds.has_area() or opacity <= 0.0:
		return
	var columns := maxi(1, int(tex.get_width() / source_size.x))
	var source := Rect2(
		Vector2(index % columns, index / columns) * source_size,
		source_size
	)
	c.draw_set_transform(
		bounds.get_center().round(),
		angle,
		Vector2(face, vertical_scale)
	)
	c.draw_texture_rect_region(
		tex,
		Rect2(-bounds.size * 0.5, bounds.size),
		source,
		Color(1, 1, 1, clampf(opacity, 0.0, 1.0))
	)
	c.draw_set_transform(Vector2.ZERO)

static func stamp_in_bounds(
	c: CanvasItem,
	tex: Texture2D,
	cell: int,
	bounds: Rect2,
	alpha: float,
	face: float
) -> void:
	if not bounds.has_area() or alpha <= 0.0:
		return
	var columns := maxi(1, tex.get_width() / 128)
	var source := Rect2(cell % columns * 128, cell / columns * 128, 128, 128)
	c.draw_set_transform(bounds.get_center().round(), 0.0, Vector2(face, 1.0))
	c.draw_texture_rect_region(
		tex,
		Rect2(-bounds.size * 0.5, bounds.size),
		source,
		Color(1, 1, 1, clampf(alpha, 0.0, 1.0))
	)
	c.draw_set_transform(Vector2.ZERO)

static func _draw_effect_piece(
	c: CanvasItem,
	texture: Texture2D,
	rect: Rect2,
	face: float,
	opacity: float,
	vertical_scale: float = 1.0
) -> void:
	if opacity <= 0.0 or not rect.has_area():
		return
	c.draw_set_transform(
		rect.get_center().round(),
		0.0,
		Vector2(face, vertical_scale)
	)
	c.draw_texture_rect(
		texture,
		Rect2(-rect.size * 0.5, rect.size),
		false,
		Color(1, 1, 1, clampf(opacity, 0.0, 1.0))
	)
	c.draw_set_transform(Vector2.ZERO)

static func _supplied_effect(
	c: CanvasItem,
	motion,
	clip: StringName,
	progress: float,
	at: Vector2,
	face: float,
	opacity: float,
	offset: Vector2 = Vector2.ZERO,
	alignment_bounds: Rect2 = Rect2(),
	scale_multiplier: float = 1.0,
	vertical_scale: float = 1.0,
	alignment_mode: String = "",
	repeat_across: bool = false
) -> bool:
	if motion == null or opacity <= 0.0:
		return false
	var effect: Dictionary = motion.effect_frame(clip, clampf(progress, 0.0, 0.9999))
	if effect.is_empty():
		return false
	var anchor: Vector2 = effect["anchor"]
	var texture: Texture2D = effect["texture"]
	var pose_scale: float = float(effect["scale"])
	if alignment_bounds.has_area():
		# One uniform envelope scale preserves the pixel art aspect ratio. Large
		# effects may repeat across a wide damage strip instead of being stretched.
		var texture_size := texture.get_size()
		var draw_size := fitted_effect_size(
			motion,
			clip,
			texture_size,
			alignment_bounds,
			scale_multiplier
		)
		var bottom_anchored := (
			anchor.y >= texture_size.y * 0.75
			or alignment_mode.contains("bottom")
		)
		var rect_y := (
			alignment_bounds.end.y - draw_size.y
			if bottom_anchored
			else alignment_bounds.get_center().y - draw_size.y * 0.5
		)
		if repeat_across:
			var copies := maxi(1, ceili(alignment_bounds.size.x / maxf(1.0, draw_size.x * 0.88)))
			var span := alignment_bounds.size.x - draw_size.x
			for index in copies:
				var rect_x := alignment_bounds.position.x + span * float(index) / maxf(1.0, float(copies - 1))
				_draw_effect_piece(
					c,
					texture,
					Rect2(roundf(rect_x), roundf(rect_y), draw_size.x, draw_size.y),
					face,
					opacity,
					vertical_scale
				)
			return true
		var rect_x := alignment_bounds.get_center().x - draw_size.x * 0.5
		if alignment_mode.contains("forward"):
			rect_x = (
				alignment_bounds.end.x - draw_size.x
				if face > 0.0
				else alignment_bounds.position.x
			)
		_draw_effect_piece(
			c,
			texture,
			Rect2(roundf(rect_x), roundf(rect_y), draw_size.x, draw_size.y),
			face,
			opacity,
			vertical_scale
		)
		return true
	var local_scale := pose_scale * maxf(0.05, scale_multiplier)
	c.draw_set_transform(
		(at + offset).round(),
		0.0,
		Vector2(face * local_scale, local_scale * vertical_scale)
	)
	c.draw_texture(texture, -anchor, Color(1, 1, 1, clampf(opacity, 0.0, 1.0)))
	c.draw_set_transform(Vector2.ZERO)
	return true

static func _forward_slice(bounds: Rect2, face: float, fraction: float) -> Rect2:
	var width := bounds.size.x * clampf(fraction, 0.1, 1.0)
	return Rect2(
		bounds.position.x if face > 0.0 else bounds.end.x - width,
		bounds.position.y,
		width,
		bounds.size.y
	)

static func _band_bounds(
	bounds: Rect2,
	face: float,
	leading_from: float,
	leading_to: float
) -> Rect2:
	var near := clampf(minf(leading_from, leading_to), 0.0, 1.0)
	var far := clampf(maxf(leading_from, leading_to), 0.0, 1.0)
	var width := bounds.size.x * maxf(0.0, far - near)
	var x := (
		bounds.position.x + bounds.size.x * near
		if face > 0.0
		else bounds.position.x + bounds.size.x * (1.0 - far)
	)
	return Rect2(x, bounds.position.y, width, bounds.size.y)

static func _attack_visual_state(p, spec: Dictionary, trail: int = 5) -> Dictionary:
	var age := int(p.age)
	var start := int(spec.start)
	var active_end := start + int(spec.active)
	var recovery_end := mini(int(spec.end), active_end + trail)
	if age < 1 or age >= recovery_end:
		return {"visible": false}
	if age < start:
		var u := clampf(float(age - 1) / maxf(1.0, float(start - 1)), 0.0, 1.0)
		return {
			"visible": true,
			"phase": "startup",
			"u": u,
			"progress": 0.02 + 0.16 * u,
			"opacity": lerpf(0.22, 0.55, u),
			"scale": lerpf(0.84, 0.92, u),
		}
	if age < active_end:
		var u := clampf(float(age - start + 1) / maxf(1.0, float(active_end - start)), 0.0, 1.0)
		return {
			"visible": true,
			"phase": "active",
			"u": u,
			"progress": 0.18 + 0.80 * u,
			"opacity": 1.0,
			"scale": 1.0,
		}
	var u := clampf(
		float(age - active_end + 1) / maxf(1.0, float(recovery_end - active_end)),
		0.0,
		1.0
	)
	return {
		"visible": true,
		"phase": "recovery",
		"u": u,
		"progress": 0.98,
		"opacity": pow(1.0 - u, 1.6),
		"scale": lerpf(0.92, 0.72, u),
	}

static func _ground_warning(c: CanvasItem, bounds: Rect2, face: float, opacity: float, kind: int) -> void:
	if not bounds.has_area():
		return
	var color := Color("ff695d") if kind == 4 else Color("78dcff")
	var y := bounds.end.y - 1.0
	streak(
		c,
		Vector2(bounds.position.x + 4.0, y),
		Vector2(bounds.end.x - 4.0, y),
		1.0,
		Color(color, 0.24 * opacity)
	)
	for index in 5:
		var t := (float(index) + 0.5) / 5.0
		var x := bounds.position.x + bounds.size.x * t
		var width := 10.0 + 5.0 * (0.5 + 0.5 * sin(t * TAU - opacity * PI))
		c.draw_rect(
			Rect2(roundf(x - width * 0.5), y - 2.0, roundf(width), 3.0),
			Color(color, opacity * (0.28 + 0.42 * absf(cos(t * PI))))
		)


static func character_dash(c: CanvasItem, p, motion, reduced: bool) -> void:
	if p.kind not in [4, 5] or p.state != p.State.DASH or motion == null:
		return
	var progress := clampf(float(7 - maxi(p.dash, 0)) / 7.0, 0.0, 1.0)
	var face := float(motion.facing)
	var feet := Vector2(Motion.pose_x(p), 280 + p.y)
	var opacity := 0.72 if reduced else 0.90
	var fade := 1.0 - progress * 0.78
	if p.kind == 4:
		_supplied_effect(c, motion, &"fan_afterimage", progress, feet, face, opacity * 0.68 * fade, Vector2(-face * 17, -21))
	else:
		_supplied_effect(c, motion, &"sword_afterimage", progress, feet, face, opacity * 0.68 * fade, Vector2(-face * 17, -21))
		_supplied_effect(c, motion, &"step_impact", progress, feet, face, opacity * 0.78 * fade, Vector2(-face * 15, -3))


# Spectral scenery behind both players. All phases use simulation ticks so
# hit stop, facing and recovery stay in sync with the original five strikes.
static var _mist: GradientTexture2D

static func _halo(c: CanvasItem, at: Vector2, radius: Vector2, ink: Color, strength: float) -> void:
	if strength < 0.005:
		return
	if _mist == null:
		_mist = GradientTexture2D.new()
		_mist.width = 192
		_mist.height = 192
		_mist.fill = GradientTexture2D.FILL_RADIAL
		_mist.fill_from = Vector2(0.5,0.5)
		_mist.fill_to = Vector2(1,0.5)
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0,0.22,0.55,1])
		ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.72),Color(1,1,1,0.24),Color(1,1,1,0)])
		_mist.gradient = ramp
	c.draw_texture_rect(_mist,Rect2(at-radius,2*radius),false,Color(ink,strength))

static func _facet(c: CanvasItem, pts: PackedVector2Array, ink: Color, alpha: float) -> void:
	c.draw_colored_polygon(pts,Color(ink,alpha))

static func _sparkle(c: CanvasItem, at: Vector2, r: float, hue: Color, a: float) -> void:
	_halo(c,at,Vector2.ONE*r*2,hue,a*0.65)
	var u := Vector2.UP*r
	var v := Vector2.RIGHT*r*0.67
	_facet(c,[at-u,at+v*0.16,at+u,at-v*0.16],WHITE,a)
	_facet(c,[at-v,at+u*0.08,at+v,at-u*0.08],WHITE,a)

static func _silk(c: CanvasItem, pivot: Vector2, t: float, phase: float, a: float, face: float) -> void:
	var spread := smoothstep(-6,12,t)
	var rise := smoothstep(3.1,4.0,phase)
	var r := (94.0 + 14*rise + 5*sin(t*0.19))*spread
	if r < 13:
		return
	var gold := Color("ffca70")
	var angle := 1.32*spread
	var lean := face*(0.36*(1-spread)+0.055*sin(t*0.18))
	_halo(c,pivot+Vector2.UP*r*0.56,Vector2(172,132),Color("ff0840"),a*0.64)
	# Sixteen pleats with gilt ribs, shaded silk and a scalloped inlay.
	for i in 16:
		var l := Vector2.UP.rotated(lean+angle*(i/8.0-1))
		var h := Vector2.UP.rotated(lean+angle*((i+1)/8.0-1))
		var m := (l+h)*0.5
		var ink := Color("760d31") if i%2 else Color("b11034")
		var sweep := 0.5-0.5*face*cos(PI*phase)
		var shine := exp(-pow((i/15.0-sweep)*5.0,2))
		if shine > 0.08:
			_halo(c,pivot+m*r*0.81,Vector2(24,24),gold,a*shine*0.53)
			c.draw_line(pivot+m*r*0.28,pivot+m*r*0.86,Color(WHITE,a*shine),1.05,true)
		_facet(c,[pivot+l*r*0.19,pivot+l*r,pivot+h*r,pivot+h*r*0.19],ink,a*0.91)
		_facet(c,[pivot+l*r*0.24,pivot+l*r*0.96,pivot+m*r*0.87],Color("ff4e33"),a*(0.23+0.44*shine))
		_facet(c,[pivot+l*r*0.96,pivot+m*r*0.82,pivot+h*r*0.96],Color("420b2b"),a*0.86)
		c.draw_polyline([pivot+l*r*0.96,pivot+m*r*0.82,pivot+h*r*0.96],Color(gold,a*0.8),0.65,true)
		c.draw_line(pivot+l*r,pivot+h*r,Color(gold,a),1.2,true)
		c.draw_line(pivot+l*r*0.18,pivot+l*r,Color(gold,a*(0.44+0.52*shine)),0.85,true)
		c.draw_line(pivot+m*r*0.36,pivot+m*r*0.75,Color("ff8753",a*shine),0.8,true)
		_sparkle(c,pivot+m*r*0.92,1.3+2.3*shine,gold,a)
		if i%2 == 0:
			_sparkle(c,pivot+l*r,2.0+6*shine,gold,a)
		if i==15:
			c.draw_line(pivot,pivot+h*r,Color(gold,a),1.4,true)
	for ratio in [0.24,0.29,0.79,1.06]:
		c.draw_arc(pivot,r*float(ratio),lean-PI/2-angle,lean-PI/2+angle,64,Color(gold,a*0.68),0.8,true)
	_halo(c,pivot,Vector2(62,56),Color("ff5620"),a)
	_halo(c,pivot,Vector2(32,24),WHITE,a*0.91)

static func _jian(c: CanvasItem, tip: Vector2, height: float, a: float, wave: float) -> void:
	var blue := Color("36faff")
	var gold := Color("ffe295")
	var w := height*0.038
	var u := Vector2.UP*height
	var v := Vector2.RIGHT*w
	var guard := tip+u*0.75
	_halo(c,tip+u*0.5,Vector2(w*8,height*0.87),Color("00cfff"),a*0.78)
	for side in [-1.0,1.0]:
		var edge: Vector2 = v*side
		var bevel := tip+u*0.14+edge*0.76
		_facet(c,[tip,bevel,guard+edge,guard],Color("1880bc") if side < 0 else Color("baffff"),a)
		c.draw_polyline([tip,bevel,guard+edge],Color(blue,a),1.25,true)
		var wing := guard+edge*2.6+u*0.045
		_facet(c,[guard-u*0.065,wing-u*0.024,wing,guard+u*0.022],Color("137394"),a)
		c.draw_polyline([guard-u*0.065,wing,guard+u*0.022],Color(gold,a),0.95,true)
		c.draw_line(guard+edge*0.28,tip+u*0.93+edge*0.28,Color(blue,a),1.2,true)
	c.draw_line(tip,guard,Color(WHITE,a),1.1,true)
	_facet(c,[tip+u,tip+u*0.94+v*0.7,tip+u*0.88,tip+u*0.94-v*0.7],gold,a)
	_sparkle(c,guard,w*2.2,blue,a)
	_sparkle(c,tip+u*(0.68-0.62*wave),w*1.8,blue,a)

static func _sword_gate(c: CanvasItem, pivot: Vector2, t: float, phase: float, a: float, face: float) -> void:
	var jade := Color("73fff2")
	var center := pivot+Vector2.UP*62
	var bloom := smoothstep(-8,7,t)
	_halo(c,center,Vector2(205,148),Color("022545"),a*0.97)
	_halo(c,center,Vector2(145,112),Color("0189a9"),a*0.76)
	for i in 12:
		var theta := i*TAU/12 + t*0.014*face
		c.draw_arc(center,87*bloom,theta,theta+0.46,14,Color(jade,a*0.57),1.0,true)
		c.draw_arc(center,83*bloom,theta,theta+0.51,14,Color("ffd382",a*0.66),0.72,true)
		var n := Vector2.from_angle(theta)
		var q := center+n*87*bloom
		c.draw_line(q-n*7,q+n*3,Color(jade,a),1,true)
		if i%3==0:
			_sparkle(c,q,6,jade,a)
	for i in 7:
		var k := i-3
		var fall := smoothstep(-0.64+absi(k),0.02+absi(k),phase)
		if fall <= 0:
			continue
		var x := k*32.0*face
		var h := 144.0-absi(k)*25+sin(t*0.24+k)*3
		var charge := smoothstep(3.12,3.87,phase)*(1.0-smoothstep(3.87,4.03,phase))
		var tip := pivot+Vector2(x,-(1-fall)*82-4-charge*(22-absi(k)*4))
		var flare := 1.0-smoothstep(0.0,0.58,minf(absf(phase-absi(k)),absf(phase-4.0)))
		_halo(c,tip+Vector2.UP*h*0.42,Vector2(15,h),WHITE,a*flare*0.64)
		_sparkle(c,tip,1.0+11.0*flare,jade,a*flare)
		_halo(c,tip+Vector2.UP*90,Vector2(12,148),jade,a*(1-fall*0.8))
		_jian(c,tip,h,a*fall,fposmod(t/16.0+k*0.24,1))
		_halo(c,tip,Vector2(34,8),jade,a*fall)

static func _ultimate_stage(c: CanvasItem, warm: bool, feet: Vector2, face: float, spec: Dictionary, age: int, reduced: bool) -> void:
	var t := float(age-int(spec.start))
	var fade := 1.0-smoothstep(float(spec.active)-3,float(spec.end)-float(spec.start),t)
	var a := smoothstep(-11,2,t)*fade*(0.54 if reduced else 1.0)
	if a < 0.001:
		return
	var pivot := feet+Vector2(face*float(spec.reach)*0.5,-3)
	var hue := Color("ff3944") if warm else Color("40ffff")
	var gold := Color("ffda88")
	var beat := fposmod(maxf(t,0),float(spec.interval))/float(spec.interval)
	var finish := float((int(spec.hits)-1)*int(spec.interval))
	var peak := smoothstep(finish-4,finish,t)*(1-smoothstep(finish,finish+10,t))
	if not warm:
		c.draw_rect(Rect2(-640,-360,1920,1080),Color("031937",a*0.69))
	_halo(c,pivot,Vector2(212,46),hue,a*0.67)
	_halo(c,feet,Vector2(65,18),hue,a*0.67)
	var radius := 124.0*smoothstep(-10,2,t)
	c.draw_set_transform(pivot,0,Vector2(1,0.16))
	for i in 8:
		var theta := i*PI/4+t*0.039*face
		c.draw_arc(Vector2.ZERO,radius,theta,theta+0.72,24,Color(gold,a*0.88),1.7,true)
		c.draw_arc(Vector2.ZERO,radius*0.94,theta,theta+0.78,24,Color(hue,a),2,true)
	c.draw_set_transform(Vector2.ZERO)
	var body := a*(1-smoothstep(float(spec.active)-6,float(spec.active)+5,t))
	if body > 0:
		if warm:
			_silk(c,pivot,t,t/float(spec.interval),body,face)
		else:
			_sword_gate(c,pivot,t,t/float(spec.interval),body,face)
	if reduced:
		return
	# Flowing trails taper into fine tips. Keep the upper sky clear.
	for j in 2:
		var prev := pivot
		for i in 49:
			var u := i/48.0
			var phase := u*4.7+t*0.13+j*PI
			var q := pivot+Vector2(face*(u-0.5)*260,-28-36*sin(phase)-u*46-peak*24*u)
			var weight := sin(u*PI)
			if i>0:
				c.draw_line(prev,q,Color(hue,a*weight*0.28),6*weight+0.01,true)
				c.draw_line(prev,q,Color(gold if warm else WHITE,a*weight),1.55*weight+0.01,true)
			prev=q
	for i in 52:
		var u := fposmod(i*0.618+t*(0.012+0.003*(i%4)),1)
		var theta := i*2.4+t*0.055
		var pos := pivot+Vector2(face*sin(theta)*(74+i%70+u*42),10-u*(98+i%5*17))
		var light := a*sin(u*PI)
		if i%3==0:
			_sparkle(c,pos,1.5+3*pow(cos(theta),4),gold,light)
		elif warm:
			_blood_petal(c,pos,Vector2.from_angle(theta+u*5)*(1.8+i%4),light,theta)
		else:
			c.draw_line(pos,pos+Vector2.UP*(2+i%9),Color(gold if i%5==0 else hue,light),0.9,true)
	if t >= 0 and t < float(spec.active):
		_halo(c,pivot,Vector2(96,26),WHITE,body*0.46*(1-beat))
	if peak>0:
		_halo(c,pivot+Vector2.UP*32,Vector2(162,100),hue,peak*0.46)
		for i in 23:
			var d := Vector2.UP.rotated((i-11)*0.123)
			var dist := (t-finish+5)*(6+i%6)
			var pos := pivot+d*dist
			c.draw_line(pos-d*23,pos,Color(gold if warm else WHITE,peak*0.72),1,true)
			_sparkle(c,pos,2+i%4,hue,peak)


static func character_ultimate(c: CanvasItem,p,motion,reduced:bool) -> void:
	if p.kind not in [4,5] or p.state!=p.State.ATTACK or p.move!=5 or motion==null:
		return
	var spec: Dictionary = p.moves[5]
	var age := int(p.age)
	var start := int(spec.start)
	var active_end := start + int(spec.active)
	var end := int(spec.end)
	var feet := Vector2(Motion.pose_x(p), 280 + p.y)
	var face := float(motion.facing)
	var opacity := 0.78 if reduced else 1.0
	var damage_bounds := attack_bounds(p)
	_ultimate_stage(c,p.kind==4,feet,face,spec,age,reduced)
	if age < start:
		var startup_u := clampf(float(age - 1) / maxf(1.0, float(start - 1)), 0.0, 1.0)
		var warning_opacity := opacity * lerpf(0.24, 0.58, startup_u) * (1.0-smoothstep(0.72,1.0,startup_u))
		if p.kind == 4:
			_supplied_effect(
				c,
				motion,
				&"cast_ring",
				0.04 + 0.38 * startup_u,
				feet,
				face,
				warning_opacity,
				Vector2(0, -24),
				Rect2(),
				lerpf(0.82, 0.94, startup_u)
			)
		else:
			_supplied_effect(
				c,
				motion,
				&"cast_mark",
				0.04 + 0.38 * startup_u,
				feet,
				face,
				warning_opacity,
				Vector2(0, -34),
				Rect2(),
				lerpf(0.82, 0.94, startup_u)
			)
		return
	if age >= active_end:
		return

	var active_u := clampf(float(age - start + 1) / maxf(1.0, float(active_end - start)), 0.0, 1.0)
	var interval := maxi(1, int(spec.get("interval", 6)))
	var pulse_delay := fposmod(float(age - start), float(interval)) / float(interval)
	var pulse := 1.0 - 0.20 * pulse_delay
	if p.kind == 4:
		var blade_lanes := [
			[0.02, 0.22, 0.14, 0.60],
			[0.24, 0.46, 0.25, 0.48],
			[0.47, 0.68, 0.36, 0.54],
			[0.69, 0.96, 0.11, 0.44],
		]
		var blades_visible := active_u >= 0.06 and active_u <= 0.96
		if blades_visible:
			for index in blade_lanes.size():
				var lane: Array = blade_lanes[index] as Array
				var flow := fposmod(active_u * 1.72 + index * 0.23, 1.0)
				var blade_opacity := pow(sin(flow * PI), 0.78)
				if blade_opacity <= 0.04:
					continue
				var lane_bounds := _band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				_supplied_effect(
					c,
					motion,
					&"fan_arc",
					clampf(0.10 + float(lane[2]) + flow * 0.68, 0.0, 0.98),
					feet,
					face,
					opacity * blade_opacity * float(lane[3]) * (0.72 + 0.28 * pulse),
					Vector2.ZERO,
					lane_bounds,
					1.0,
					1.0,
					"bottom",
					false
				)
	else:
		var qi_lanes := [
			[0.61, 0.76, 0.10, 0.56],
			[0.75, 0.94, 0.30, 0.46],
		]
		var qi_visible := active_u >= 0.22 and active_u <= 0.94
		if qi_visible:
			for index in qi_lanes.size():
				var lane: Array = qi_lanes[index] as Array
				var flow := fposmod(active_u * 1.86 + index * 0.31, 1.0)
				var qi_opacity := pow(sin(flow * PI), 0.72)
				if qi_opacity <= 0.04:
					continue
				var qi_bounds := _band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				_supplied_effect(
					c,
					motion,
					&"ranged_sword_qi",
					clampf(0.12 + float(lane[2]) + flow * 0.70, 0.0, 0.98),
					feet,
					face,
					opacity * qi_opacity * float(lane[3]) * (0.72 + 0.28 * pulse),
					Vector2.ZERO,
					qi_bounds,
					1.0,
					1.0,
					"bottom",
					false
				)
		var ground_lanes := [
			[0.20, 0.36, 0.10, 0.48],
			[0.61, 0.82, 0.34, 0.42],
		]
		var ground_visible := active_u >= 0.18 and active_u <= 0.90
		if ground_visible:
			for index in ground_lanes.size():
				var lane: Array = ground_lanes[index] as Array
				var flow := fposmod(active_u * 1.58 + index * 0.41, 1.0)
				var burst_opacity := pow(sin(flow * PI), 0.82)
				if burst_opacity <= 0.04:
					continue
				var burst_bounds := _band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				_supplied_effect(
					c,
					motion,
					&"step_impact",
					clampf(0.08 + float(lane[2]) + flow * 0.74, 0.0, 0.98),
					feet,
					face,
					opacity * burst_opacity * float(lane[3]) * (0.70 + 0.30 * pulse),
					Vector2.ZERO,
					burst_bounds,
					1.0,
					1.0,
					"bottom",
					false
				)
	if not reduced:
		_formation_trim(c, damage_bounds, face, p.kind == 4, active_u, opacity)


# Ornament follows the real grip. A blocked strike lights the outer edge only.
static func duelist_guard(c: CanvasItem, p, motion, feet: Vector2, reduced: bool) -> void:
	if p.kind == 4 and not p.fan.is_empty():
		return
	var warm: bool = p.kind == 4
	var blocked: bool = p.state == p.State.BLOCK
	var face := float(motion.facing)
	var hand: Array = motion.current.hand
	var grip: Vector2 = feet + (Vector2(hand[0], hand[1]) - motion.anchor) * Vector2(face, 1) * float(motion.pose_scale)
	var intensity := 0.26 if not blocked else 0.92
	if reduced:
		intensity *= 0.55
	var hue := Color("ffb849") if warm else Color("58ecff")
	var under := Color("de1643") if warm else Color("386be8")
	var direction := deg_to_rad(float(motion.current.angle))
	var prev := Vector2.ZERO
	for i in range(17):
		var u := i / 16.0
		var point: Vector2
		if warm:
			point = grip + Vector2.from_angle(direction + (u - 0.5) * 1.52) * Vector2(face, 1) * 15.0
		else:
			var blade := Vector2.from_angle(direction) * Vector2(face, 1)
			point = grip + blade * (4 + 19*u) - blade.orthogonal() * face * (1.3 + sin(u*PI)*1.3)
		if i > 0:
			c.draw_line(prev, point, Color(under, intensity * 0.54), 2.4)
			c.draw_line(prev, point, Color(hue, intensity), 0.9)
		if blocked and i == 8 and not reduced:
			if warm:
				_rose_glint(c, point, 4.0, 0.96)
			else:
				_jade_shard(c, point-Vector2(0,4),point+Vector2(0,4),1.6,0.94)
		if blocked and i in [3, 8, 13]:
			c.draw_line(point - Vector2.UP*1.6, point + Vector2.UP*1.6, Color(Color.WHITE, intensity), 0.9)
		prev = point
	if blocked:
		var center := feet - Vector2(0, 29)
		for j in range(3):
			var a := -0.84 + j*0.58
			c.draw_arc(center, 29, a if face > 0 else PI-a-0.51, a+0.51 if face > 0 else PI-a, 11, Color(hue, intensity * 0.82), 1.25)


static func _jade_shard(c: CanvasItem, base: Vector2, tip: Vector2, w: float, opacity: float) -> void:
	var normal := (tip - base).normalized().orthogonal() * w
	var ridge := base.lerp(tip, 0.28)
	c.draw_colored_polygon(PackedVector2Array([base, ridge+normal, tip, ridge-normal]), Color(0.08,0.41,0.93,opacity*0.8))
	c.draw_colored_polygon(PackedVector2Array([base, ridge+normal, tip]), Color(0.26,0.93,1.0,opacity))
	c.draw_line(ridge, tip, Color(0.87,1.0,1.0,opacity), 0.8)


static func _ground_crests(c: CanvasItem, bounds: Rect2, face: float, warm: bool, u: float, alpha: float) -> void:
	var origin := Vector2(bounds.position.x if face > 0 else bounds.end.x, bounds.end.y - 3.0)
	var count := 7 if warm else 5
	var hue := Color("ffbe65") if warm else Color("78f3ff")
	for i in range(count):
		var f := float(i) / count
		var v := clampf((u - f * 0.52) / 0.48, 0.0, 1.0)
		if v <= 0.0 or v >= 1.0:
			continue
		var power := sin(PI * v)
		var base := origin + Vector2(face * (0.13 + f*0.83)*bounds.size.x, 0)
		var tip := base + Vector2(face * (7+6*v), -(13 + 19*power + 4*(i%2)))
		if warm:
			for side: int in [-1, 0, 1]:
				var bloom := power * (0.78 + 0.22 * sin(1.7*i))
				var axis := (tip - base).rotated(side * 0.54 * v) * (0.72 if side else 1.0)
				var peak := base + axis
				var waist := base + axis*0.52
				var wing := axis.orthogonal().normalized() * (1.0 + 1.7*bloom)
				c.draw_colored_polygon(PackedVector2Array([base, waist+wing, peak, waist-wing]), Color(0.9,0.07,0.23,alpha*bloom))
				c.draw_line(waist-wing, peak, Color(hue, alpha*power), 0.8)
			_rose_petal(c, tip+Vector2(-face*5, -4*v), Vector2.from_angle(4*v+i)*2.8, alpha*power)
			_rose_glint(c, tip, 2.0, alpha*power)
		else:
			_jade_shard(c, base, tip, 3.1, alpha*power)
			_jade_shard(c, base-Vector2(face*5,0), base.lerp(tip,0.64), 1.6, alpha*power)
		c.draw_line(base, tip, Color(hue, alpha*power*0.75), 0.7)


static func _formation_trim(c: CanvasItem, bounds: Rect2, face: float, warm: bool, t: float, alpha: float) -> void:
	var mirror := Vector2(face,1)
	var origin := Vector2(bounds.position.x if face > 0 else bounds.end.x,bounds.get_center().y)
	var power := alpha * smoothstep(0.0,0.15,t) * (1.0-smoothstep(0.86,1.0,t))
	var hue := Color("ffd87c") if warm else Color("8afaff")
	for lane in [-1,1]:
		var previous := Vector2.ZERO
		for i in range(49):
			var f := i/48.0
			var h := float(lane) * (6 + 20*sin(PI*f)) + 3*sin(f*TAU + 7*t)
			var pos := origin + Vector2(bounds.size.x*(0.12+0.83*f), h)*mirror
			if i > 0:
				c.draw_line(previous,pos,Color(hue,power*0.58*sin(f*PI)),0.85)
			previous = pos
		for j in range(6):
			var u := fposmod(t*1.45+j/6.0,1.0)
			var h := float(lane)*(6+20*sin(PI*u))+3*sin(u*TAU+7*t)
			var pos := origin + Vector2(bounds.size.x*(0.12+0.83*u), h)*mirror
			var strength := power * sin(u*PI)
			if warm:
				var axis := Vector2(1.0, float(lane)*0.33*cos(PI*u)).normalized()*mirror
				_fan_knife(c,pos,axis*1.18,strength,sin(t*28+j))
				_rose_petal(c,pos-axis*9,axis.rotated(t*13+j)*2.1,strength)
			else:
				var dir := Vector2(face*0.85,-0.52*float(lane))
				_jade_shard(c,pos-dir*6,pos+dir*6,1.8,strength)
				c.draw_line(pos-Vector2.UP*2,pos+Vector2.UP*2,Color(hue,strength),0.8)




# Small, two-tone petals. Their phase follows animation age so hit-stop also freezes them.
static func _rose_petal(c: CanvasItem, pos: Vector2, axis: Vector2, alpha: float) -> void:
	var wing := axis.orthogonal() * 0.46
	var left := pos - axis
	var tip := pos + axis
	c.draw_colored_polygon(PackedVector2Array([left, pos + wing, tip, pos - wing]), Color(0.65, 0.025, 0.20, alpha))
	c.draw_colored_polygon(PackedVector2Array([left, pos + wing, tip]), Color(1.0, 0.29, 0.43, alpha))
	c.draw_line(pos + wing, tip, Color(1.0, 0.79, 0.44, alpha), 0.65)


static func _rose_glint(c: CanvasItem, pos: Vector2, radius: float, alpha: float) -> void:
	c.draw_circle(pos, radius * 0.78, Color(1.0, 0.36, 0.14, 0.22 * alpha))
	var gold := Color(1.0, 0.86, 0.5, alpha)
	c.draw_line(pos - Vector2.UP * radius, pos + Vector2.UP * radius, gold, 0.85)
	c.draw_line(pos - Vector2.RIGHT * radius * 0.65, pos + Vector2.RIGHT * radius * 0.65, gold, 0.75)
	c.draw_circle(pos, 0.75, Color(1.0, 1.0, 0.87, alpha))


static func _rose_flourish(c: CanvasItem, feet: Vector2, face: float, box: Rect2,
		move: int, t: float, alpha: float) -> void:
	if box.size.x < 10 or box.size.y < 10:
		return
	var safe := box.grow(-1.6)
	var mirror := Vector2(face, 1.0)
	var head := minf(1.0, t)
	var drift := maxf(0.0, t - 1.0)
	for lane: int in [-1, 1]:
		var last := Vector2.ZERO
		for i in range(25):
			var f := i / 24.0
			var u := lerpf(maxf(0.0, t - 0.94), head, f)
			var q: Vector2
			match move:
				1:
					var offset := lane * sin(PI * u) * 4.3
					q = Vector2(18 + 15*u + 17*sin(PI*u) + offset + 8*drift, -13 - 35*u)
				2:
					var phi := u * TAU + t * 0.65
					q = Vector2(24 + head*13 + 13*drift + cos(phi)*(4 + lane), -34 + sin(phi)*(9 + lane*1.6) - 2*cos(phi))
				_:
					q = Vector2(30 + u*43, -37 + lane*(3 + u*9)*sin(u*TAU - 0.7*t) - 5*(1-head))
			var pt := (feet + q * mirror).clamp(safe.position, safe.end)
			if i > 0:
				var intensity := alpha * sin(PI * f) * (0.72 if lane == -1 else 1.0)
				c.draw_line(last, pt, Color(0.88, 0.06, 0.22, intensity * 0.52), 2.8)
				c.draw_line(last, pt, Color(1.0, 0.66, 0.27, intensity), 0.85)
			last = pt
	var amount := 13 if move == 3 else 8
	for i in range(amount):
		var seed := float(i) * 2.39996
		var u := t - 0.095 * (i % 7)
		if u < 0.0 or u > 1.28:
			continue
		var q: Vector2
		match move:
			1:
				q = Vector2(23 + 16*sin(u*2.35) + 10*cos(seed), -15 - u*28 + 5*sin(seed))
			2:
				q = Vector2(24 + u*23 + 6*cos(seed), -33 + (6+6*u)*sin(seed+u))
			_:
				q = Vector2(32 + u*35 + 5*cos(seed), -35 + (5+12*u)*sin(seed+u*1.5))
		var pos := feet + q * mirror
		if not box.grow(-3.6).has_point(pos):
			continue
		var opacity := alpha * sin(PI * u / 1.28)
		if i % 3 == 0:
			_rose_glint(c, pos, 1.6 + absf(cos(seed + t*4)), opacity)
		else:
			var axis := Vector2.from_angle(seed + u*4) * mirror
			_rose_petal(c, pos, axis * (2.1 + 0.7*cos(seed)), opacity)


static func _rose_burst(c: CanvasItem, at: Vector2, side: float, age: int, move: int) -> void:
	var u := age / (11.0 if move == 3 else 8.0)
	if u >= 1.0:
		return
	var size := 18.0 if move == 3 else 13.0
	var fade := 1.0 - u*u
	for j in range(7):
		var angle := TAU*j/7.0 + 0.24 + 0.36*u
		var axis := Vector2.from_angle(angle) * Vector2(side, 1)
		var pos := at + axis * size * (0.18 + sqrt(u)) + Vector2(side*3*u, u*u*4)
		_rose_petal(c, pos, axis.rotated(side*u*2.2) * (3.3 - u), fade)
		if j % 2 == 0:
			_rose_glint(c, pos + axis.orthogonal()*3.2, 2.2, fade)




# Display only. The three volleys share the original third strike and hit-stop clock.
static func _fan_knife(c: CanvasItem, pos: Vector2, axis: Vector2, alpha: float, flutter: float) -> void:
	var n := axis.orthogonal()
	var guard := pos - axis * 1.6
	var tip := pos + axis * 5.0 - n * 0.6
	var heel := pos - axis * 4.2
	var gold := Color(1.0, 0.76, 0.24, alpha)
	c.draw_line(heel, heel - axis * 2.8 + n * flutter, Color(1.0, 0.08, 0.19, alpha), 1.0)
	c.draw_line(heel, guard, Color(0.33, 0.06, 0.14, alpha), 1.8)
	c.draw_line(heel, guard, Color(0.99, 0.33, 0.14, alpha), 0.75)
	c.draw_circle(heel, 0.7, gold)
	var spine := guard - n * 1.4
	var edge := guard + n * 1.4
	c.draw_colored_polygon(PackedVector2Array([spine, tip, pos + axis * 1.5 + n, edge]), Color(0.13, 0.11, 0.22, alpha))
	c.draw_colored_polygon(PackedVector2Array([guard, tip, pos + axis * 1.5 + n, edge]), Color(0.95, 0.99, 1.0, alpha))
	c.draw_line(spine + n * 0.5, tip, Color(0.62, 0.79, 1.0, alpha), 0.8)
	c.draw_line(guard - n * 1.9, guard + n * 1.9, gold, 1.0)


static func _gilt_fan(c: CanvasItem, feet: Vector2, face: float, bounds: Rect2, age: int, opacity: float, reduced: bool) -> void:
	if age < 0 or age > 10 or bounds.size.x < 45.0 or bounds.size.y < 24.0:
		return
	var mirror := Vector2(face, 1)
	var fade := opacity * (1.0 - smoothstep(6.0, 10.0, age))
	var phase := smoothstep(0.0, 2.5, age)
	var base := feet + Vector2(face * lerpf(23, 31, phase), lerpf(-46, -31, phase))
	var aperture := lerpf(0.42, 1.10, phase)
	var gold := Color(1.0, 0.78, 0.29, fade)
	var ribs := 6 if reduced else 10
	var last := Vector2.ZERO
	for i in range(ribs + 1):
		var a := lerpf(-aperture, aperture, float(i) / ribs) + 0.39 * (1.0 - phase)
		var ray := Vector2.from_angle(a) * mirror
		var point := (base + ray * lerpf(11.0, 18.0, phase)).clamp(bounds.position + Vector2(2, 2), bounds.end - Vector2(2, 2))
		if i > 0:
			c.draw_colored_polygon(PackedVector2Array([base, last, point]), Color(0.98, 0.12, 0.19, fade * (0.18 if i % 2 else 0.32)))
			c.draw_line(last, point, Color(0.85, 0.015, 0.18, fade * 0.75), 3.0)
			c.draw_line(last, point, Color(1.0, 0.94, 0.64, fade), 0.8)
			c.draw_line(base.lerp(last, 0.82), base.lerp(point, 0.82), gold, 0.7)
		c.draw_line(base, point, gold, 0.65)
		if not reduced and i % 3 == 1:
			_rose_glint(c, point, 1.6, fade)
		last = point
	for wave in range(3):
		var tick := age - 1 - 2 * wave
		if tick < 0 or tick > 5:
			continue
		var u := tick / 5.0
		var strength := opacity * (1.0 - smoothstep(0.83, 1.08, u))
		for lane in range(-1, 2):
			var x := lerpf(37.0, 68.0, u) - absf(lane) * (1.5 + 2.0 * u)
			var pos := feet + Vector2(face * x, -31 - (6.0 if age == 1 else 0.0) + lane * (5.0 + 6.5 * u))
			var axis := Vector2.from_angle(lane * 0.19) * mirror * (1.0 - 0.07 * wave)
			_fan_knife(c, pos, axis, strength, sin(tick * 1.5 + wave + lane))




# Quadratic trails use fighter-local coordinates measured from the weapon and boot poses.
static func _duelist_trail(c: CanvasItem, feet: Vector2, face: float, bounds: Rect2,
		path: Array, t: float, fade: float, width: float, warm: bool, reduced: bool) -> void:
	var a: Vector2 = path[0]
	var b: Vector2 = path[1]
	var end: Vector2 = path[2]
	var ink := Color("bd2448") if warm else Color("235ac4")
	var edge := Color("ff9754") if warm else Color("48e5ed")
	var core := Color("fff3c6") if warm else Color("e4ffff")
	var head := minf(1.0, t)
	var tail := maxf(0.0, t - 0.83)
	if head <= tail or not bounds.has_area():
		return
	var safe := bounds.grow(-1.0)
	var previous := Vector2.ZERO
	var last_side := Vector2.ZERO
	for i in range(19):
		var f := i / 18.0
		var u := lerpf(tail, head, f)
		var point := a.lerp(b, u).lerp(b.lerp(end, u), u)
		var dir := (b - a).lerp(end - b, u).normalized()
		var normal := Vector2(-dir.y, dir.x)
		if end.y > a.y:
			normal = -normal
		var w := sin(f * PI) * width * (0.6 + f)
		var pos := (feet + Vector2(face * point.x, point.y)).clamp(safe.position, safe.end)
		var side := (pos + Vector2(normal.x * face, normal.y) * w).clamp(safe.position, safe.end)
		if i > 0 and pos.distance_squared_to(previous) > 0.01:
			var strength := fade * sin(f * 2.8)
			# Avoid degenerate quads as the stroke tapers or touches the envelope.
			var fill := Color(ink, strength * 0.54)
			if absf((pos - previous).cross(side - previous)) > 0.02:
				c.draw_colored_polygon(PackedVector2Array([previous, pos, side]), fill)
			if absf((side - previous).cross(last_side - previous)) > 0.02:
				c.draw_colored_polygon(PackedVector2Array([previous, side, last_side]), fill)
			c.draw_line(previous, pos, Color(edge, strength * 0.84), 1.8)
			c.draw_line(previous, pos, Color(core, strength), 0.8)
			if not reduced and i > 4 and i < 16:
				c.draw_line(last_side, side, Color(edge, strength * 0.67), 0.7)
		previous = pos
		last_side = side
	if reduced:
		return
	for j in range(5):
		var u := clampf(head - 0.12 * j, 0.0, 1.0)
		var v := a.lerp(b, u).lerp(b.lerp(end, u), u)
		v += Vector2((j % 3 + 1) * (t + 0.6), sin(j * 4.7) * (t + 1.0) * 2.4)
		var pt := feet + Vector2(v.x * face, v.y)
		if bounds.grow(-3).has_point(pt):
			c.draw_line(pt, pt + Vector2(face * 1.5, -0.75), Color(core if j % 2 else edge, fade * 0.9), 1.0)


static func _duelist_basic(c: CanvasItem, p, feet: Vector2, face: float, bounds: Rect2,
		spec: Dictionary, alpha: float, reduced: bool) -> void:
	var age := int(p.age) - int(spec.start)
	if age < 0:
		return
	var count := int(spec.active)
	var t := minf((age + 1.0) / count, 1.0) + maxf(0.0, age - count + 1.0) * 0.19
	if p.kind == 4:
		if not reduced:
			_rose_flourish(c, feet, face, bounds, p.move, t, alpha)
		match int(p.move):
			1:
				_duelist_trail(c, feet, face, bounds, [Vector2(19,-12), Vector2(58,-26), Vector2(32,-48)], t, alpha, 3.3, true, reduced)
			2:
				_duelist_trail(c, feet, face, bounds, [Vector2(15,-26), Vector2(26,-38), Vector2(40,-39)], minf(t * 1.65, 1.0) + maxf(t - 0.75, 0.0), alpha, 2.5, true, reduced)
				if not reduced:
					_duelist_trail(c, feet, face, bounds, [Vector2(16,-24), Vector2(33,-26), Vector2(41,-37)], minf(t * 1.6, 1.0) + maxf(t - 0.75, 0.0), alpha * 0.68, 1.4, true, true)
	else:
		match int(p.move):
			1:
				_duelist_trail(c, feet, face, bounds, [Vector2(18,-46), Vector2(49,-44), Vector2(46,-26)], t, alpha, 4.0, false, reduced)
			2:
				_duelist_trail(c, feet, face, bounds, [Vector2(30,-13), Vector2(62,-27), Vector2(34,-49)], t, alpha, 5.0, false, reduced)
			3:
				_duelist_trail(c, feet, face, bounds, [Vector2(17,-49), Vector2(56,-43), Vector2(39,-12)], t * 1.22, alpha, 7.0, false, reduced)
				if not reduced:
					_duelist_trail(c, feet, face, bounds, [Vector2(23,-49), Vector2(60,-35), Vector2(44,-12)], t * 1.22 - 0.11, alpha * 0.72, 2.2, false, true)



static func character_swing(c: CanvasItem,p,motion,reduced:bool) -> void:
	if p.kind not in [4, 5] or motion == null:
		return
	var spec: Dictionary = p.moves[p.move]
	var face := float(motion.facing)
	var feet := Vector2(Motion.pose_x(p), 280 + p.y)
	var opacity := 0.72 if reduced else 1.0
	var damage_bounds := attack_bounds(p)
	if p.move == 8:
		return
	if p.kind == 4 and p.move == 3:
		_gilt_fan(c, feet, face, damage_bounds, int(p.age) - int(spec.start), opacity, reduced)
		return
	var visual := _attack_visual_state(p, spec, 5)
	if not bool(visual.get("visible", false)):
		return
	var phase := String(visual["phase"])
	var visual_progress := float(visual["progress"])
	var visual_opacity := opacity * float(visual["opacity"])
	var visual_scale := float(visual["scale"])
	if p.move in [1, 2, 3]:
		_duelist_basic(c, p, feet, face, damage_bounds, spec, visual_opacity, reduced)
		return
	if phase == "active" and not reduced:
		var u := float(visual["u"])
		var warm: bool = p.kind == 4
		match int(p.move):
			4:
				_ground_crests(c, damage_bounds, face, warm, u * 0.86, visual_opacity)
			8:
				_duelist_trail(c, feet, face, damage_bounds, [Vector2(15,-28), Vector2(38,-41), Vector2(58,-34)], u, visual_opacity, 3.2, warm, false)
	match int(p.move):
		6:
			if phase != "startup":
				var progress := 1.0 if phase == "recovery" else float(visual["u"])
				var warm: bool = p.kind == 4
				_duelist_trail(c, feet, face, damage_bounds, [Vector2(12,-44), Vector2(62,-31), Vector2(32,7)], progress, visual_opacity, 4.5, warm, reduced)
				if not reduced:
					_duelist_trail(c, feet, face, damage_bounds, [Vector2(22,-46), Vector2(66,-27), Vector2(38,5)], progress-0.09, visual_opacity*0.75, 2.0, warm, true)
		4:
			var wave := &"ground_wave" if p.kind == 4 else &"ground_sword_wave"
			if phase == "startup":
				_ground_warning(
					c,
					damage_bounds,
					face,
					float(visual["u"]),
					int(p.kind)
				)
				return
			# The logical move is a multi-hit ground strip, not a remote burst.
			# Keep the surge visible across the full existing damage zone with
			# staggered, differently sized wave segments plus a continuous
			# contact ribbon. The strip itself is never widened or shortened.
			_ground_warning(
				c,
				damage_bounds,
				face,
				visual_opacity * (0.72 if phase == "active" else 0.42),
				int(p.kind)
			)
			var wave_lanes := [
				[0.08, 0.36, 0.08, 0.64],
				[0.34, 0.66, 0.27, 0.52],
				[0.64, 0.98, 0.43, 0.58],
			]
			for index in wave_lanes.size():
				var lane: Array = wave_lanes[index] as Array
				var travel := fposmod(visual_progress * 1.35 + index * 0.31, 1.0)
				var lane_bounds := _band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				_supplied_effect(
					c,
					motion,
					wave,
					clampf(0.10 + float(lane[2]) + travel * 0.66, 0.0, 0.98),
					feet,
					face,
					visual_opacity * float(lane[3]) * (0.74 + 0.26 * sin(travel * PI)),
					Vector2.ZERO,
					lane_bounds,
					visual_scale * 0.94,
					1.0,
					"bottom",
					false
				)
		8:
			var afterimage := &"fan_afterimage" if p.kind == 4 else &"sword_afterimage"
			var projectile := &"ranged_blade" if p.kind == 4 else &"ranged_sword_qi"
			if phase != "startup":
				_supplied_effect(
					c,
					motion,
					afterimage,
					clampf(float(visual["u"]) * 0.82, 0.0, 0.98),
					feet,
					face,
					opacity * 0.56 * float(visual["opacity"]),
					Vector2(-face * 19, -21)
				)
			_supplied_effect(
				c,
				motion,
				projectile,
				visual_progress,
				feet,
				face,
				visual_opacity,
				Vector2.ZERO,
				damage_bounds,
				visual_scale
			)
		_:
			return

static func swing(c: CanvasItem,p,hue: Color,reduced: bool,motion=null) -> void:
	if p.kind in [4,5]:
		character_swing(c,p,motion,reduced)
		return
	var spec: Dictionary=p.moves[p.move]
	var t: int=p.age-spec.start
	if p.spirit and p.move==4: return
	if p.kind == 2 and p.move == 8:
		var face := float(p.face)
		var hand := Vector2(p.x + face*24, 280 + p.y - 40)
		if t < 0:
			var charge := clampf((p.age-1)/maxf(spec.start-1,1),0,1)
			var frame: Texture2D = Pixels.SHURIKEN[clampi(p.age-1,0,5)]
			var size := Vector2(17,10)*(0.55+charge*0.45)
			c.draw_texture_rect(frame,Rect2(hand-size/2,size),false)
			c.draw_arc(hand,8+charge*7,-PI/2,TAU*charge-PI/2,18,Color(ICE,0.35+charge*0.55),1)
			return
		if p.strike().has_area() and not p.contact:
			var dst := Rect2(p.strike())
			dst.position.y += 280
			var frame_index: int = (p.age-spec.start)%Pixels.SHURIKEN.size()
			if not reduced:
				streak(c,dst.get_center()-Vector2(face*25,0),dst.get_center(),2.0,Color(ICE,0.55))
				streak(c,dst.get_center()-Vector2(face*12,-3),dst.get_center(),1.0,Color(WHITE,0.8))
			c.draw_texture_rect(Pixels.SHURIKEN[frame_index],dst,false)
		return
	if p.kind==1 and p.move==5:
		var origin:=Vector2(p.x+p.face*24,248)
		if t<0:
			var u:float=p.age/60.0
			var size:=Vector2.ONE*(6+36*u)
			c.draw_texture_rect(Pixels.WAVE,Rect2(origin-size/2,size),false)
			c.draw_arc(origin,26,-PI/2,TAU*u-PI/2,40,ICE,2)
			if not reduced:
				for k in 7:
					var a:float=k*TAU/7+p.age*.09
					streak(c,origin+Vector2.from_angle(a)*(40-18*u),origin+Vector2.from_angle(a)*12,1.3,ICE)
		elif p.strike().has_area():
			var dst:=Rect2(p.strike())
			dst.position.y+=280
			for j in 3:
				var q:=dst.get_center()+Vector2(0,(j-1)*10)
				streak(c,q-Vector2(p.face*minf(t*22,85),0),q,5,Color(ICE,.68))
			c.draw_texture_rect(Pixels.WAVE,dst,false)
		return
	if p.kind==1 and p.move in [4,9]:
		var center:=Vector2(p.x+13*p.face,250+p.y)
		if p.move==4:
			for j in 4:
				var q:=center+Vector2(0,j*6-9)
				streak(c,q-Vector2(44*p.face,0),q,1.5,Color(HOT,.72))
		elif p.age<=14:
			for j in 3:
				var a:float=j*TAU/3+p.age*.46*p.face
				c.draw_arc(center,32+j*2,a,a+1.6,18,WHITE if j==0 else HOT,2)
		return
	if t < -3 or t>spec.active+5:
		return
	var root:=Vector2(p.x,280+p.y)
	var face:=float(p.face)
	if p.kind==1 and p.move in [1,2,3,7]:
		var feet:=Vector2(Motion.pose_x(p),280+p.y)
		if p.move==7:
			for j in (1 if reduced else 3):
				var local:=t-j*2
				if local<0 or local>=20: continue
				var offset:=Vector2(face*(18-j*6),-31+((local/4*7+j*11)%19)-9)
				cell(c,JAB,local%4+2,Vector2(196,76),Vector2(34,42),feet+offset,Vector2(face*0.68,0.9),0.83-j*0.22)
				var fist:=feet+offset+Vector2(face*(13+local%4*3),0)
				c.draw_set_transform(fist,0,Vector2(face,1))
				var tint:=Color(1,.89,.65,.83-j*.19)
				c.draw_rect(Rect2(-7,-3,11,7),Color(.18,.1,.2,tint.a))
				c.draw_rect(Rect2(-6,-2,9,5),tint)
				c.draw_rect(Rect2(-3,-3,6,2),tint)
				c.draw_line(Vector2(-4,1),Vector2(2,0),Color(.55,.29,.23,tint.a))
				c.draw_set_transform(Vector2.ZERO)
		elif p.move==1:
			cell(c,JAB,clampi(t+3,0,11),Vector2(196,76),Vector2(34,42),feet+Vector2(0,-35),Vector2(face*.8,1),.72)
		else:
			cell(c,UPPER,clampi(t+3,0,11),Vector2(132,128),Vector2(48,110),feet,Vector2(face,1),.75)
		return
	if p.spirit and p.move in [1,2,7]:
		var frame:=clampi(t+3,0,11)
		var feet:=Vector2(Motion.pose_x(p),280+p.y)
		var alpha:=(0.52 if reduced else 0.93)*(1.0-smoothstep(5,9,t))
		if p.move==2:
			# The original uppercut reaches its apex at 76 ms, sampled at frame 3.
			cell(c,UPPER,frame,Vector2(132,128),Vector2(48,110),feet-Vector2(6*face,0),Vector2(face*0.9,0.94),alpha)
		elif p.move==1:
			cell(c,JAB,frame,Vector2(196,76),Vector2(34,42),feet+Vector2(0,-31),Vector2(face*0.79,1),alpha)
		else:
			cell(c,UPPER,frame,Vector2(132,128),Vector2(56,85),feet+Vector2(2*face,-34),Vector2(face*0.88,-0.68),alpha,-0.27*face)
		return
	var strength:=clampf(minf((t+4)/4.0,(spec.active+6-t)/6.0),0,1)
	var reach:=float(spec.reach)
	var u:=clampf((t+3.0)/6,0,1)
	var upper: bool=p.move==2
	var kick: bool=p.move in [3,6,7]
	if upper or kick:
		var start:= -0.44 if kick else 0.19
		var sweep:=1.05 if kick else -1.77
		var origin:=root+Vector2(9*face,-24 if kick else -19)
		var radius:=reach*(0.75 if kick else 0.62)
		for lane in (1 if reduced else 3):
			var line:=PackedVector2Array()
			for j in 14:
				var a:=start+sweep*(u*0.72-0.10+j/45.0+0.023*lane)
				line.append(origin+Vector2(face*cos(a),sin(a))*(radius-lane*4))
			c.draw_polyline(line,Color(hue,strength*(0.8-lane*0.23)),3 if lane==0 else 1.5,true)
			if lane==0:
				c.draw_polyline(line.slice(5),Color(WHITE,strength),1.25,true)
	else:
		var mid:=root+Vector2(0,-31)
		var tip:=mid+Vector2(face*reach*(0.56+0.43*u),-3*u)
		for j in range(-2,3):
			if reduced and j!=0:
				continue
			var end:=tip+Vector2(-face*abs(j)*5,j*3)
			streak(c,mid+Vector2(face*(5+u*9),j*6),end,2.5 if j==0 else 1.25,Color(WHITE if j==0 else hue,strength))
		if p.move in [4,5]:
			stamp(c,SLASH,clampi((t+3)*2,0,32),tip,Vector2(76,66),strength*0.8,0.0 if face>0 else PI)

static func _duelist_contact(c: CanvasItem, at: Vector2, side: float, move: int, warm: bool, age: int, reduced: bool) -> void:
	if warm and not reduced:
		_rose_burst(c, at, side, age, move)
	var life := 10.0 if move == 3 else 7.0
	var t := age / life
	if t >= 1.0:
		return
	var edge := Color("fb4b49") if warm else Color("35a6ef")
	var core := Color("ffe9ab") if warm else Color("d2ffff")
	var power := (1.0 - t) * (0.62 if reduced else 1.0)
	var radius := (14.0 if move == 3 else 10.0) * (0.55 + 0.8 * sqrt(t))
	var tilt := [-0.8, -0.15, 0.08] if warm else [0.18, -0.85, 0.91]
	var rays := 6 if reduced else 10
	for i in range(rays):
		var direction := Vector2.from_angle(float(tilt[move - 1]) + TAU * i / rays)
		direction.x *= side
		var length := radius * (1.25 if i % 3 == 0 else (0.56 if i % 2 else 0.82))
		var root := at + direction * length * t
		var point := at + direction * length
		var cross_axis := direction.orthogonal() * (1.0 - t) * 1.65
		c.draw_colored_polygon(PackedVector2Array([root - cross_axis, point, root + cross_axis]), Color(edge, power))
		c.draw_line(root, root.lerp(point, 0.84), Color(core, power), 1.0)
	if t < 0.45:
		c.draw_circle(at, 3.2 * (1.0 - t), Color(core, power))



static func impact(c: CanvasItem, event: Dictionary,age:int,reduced:bool) -> void:
	if event.get("weapon_guard", false) and not event.get("perfect", false):
		# The weapon-local response is rendered by duelist_guard throughout block stun.
		return
	var q:=Vector2(event.pos)+Vector2(0,280)
	var u:=age/14.0
	var side:=float(event.side)
	var tint:=ICE if event.blocked else HOT
	var source_kind := int(event.get("source_kind", -1))
	var hit_spec: Dictionary = event.get("spec", {}) as Dictionary
	var damage := int(hit_spec.get("damage", 6))
	var heavy_hit := damage >= 12 or bool(hit_spec.get("knockdown", false))
	var multi_light := int(hit_spec.get("hits", 1)) > 1 and int(event.get("move", 0)) != 5
	if source_kind in [4, 5] and not event.blocked:
		var basic := int(event.get("move", 0))
		if basic == 5 and not reduced and age < 9:
			var strike := int(event.get("strike_index",1))
			var last := strike == int(hit_spec.get("hits",5))
			var strength := 1.0-smoothstep(0,9,age)
			var hue := Color("ff6135") if source_kind == 4 else Color("46faff")
			var axis := Vector2(side, -0.62 if strike%2 else 0.62).normalized()
			var width := axis.orthogonal()*strength*(2.4 if last else 1.2)
			var ray := axis*(1.0+age*0.11)*(66 if last else 36)
			_halo(c,q,Vector2(44,36),hue,strength*0.56)
			_facet(c,[q-ray,q+width,q+ray,q-width],WHITE,strength)
			_sparkle(c,q,18 if last else 9,hue,strength)
			for i in 7:
				var dir := axis.rotated((i-3)*0.31)
				var point := q+dir*(8+age*(4+i%3))
				if source_kind == 4:
					_blood_petal(c,point,dir*3.2,strength,i+age*0.45)
				else:
					_jade_shard(c,point-dir*8,point,1.3,strength)
		if basic in [1, 2, 3]:
			_duelist_contact(c, q, side, basic, source_kind == 4, age, reduced)
			return
		if basic in [4, 5, 6, 8]:
			_duelist_contact(c, q, side, 3 if heavy_hit else 1, source_kind == 4, age, reduced or multi_light)
			return
		var impact_clip := &"fan_impact" if source_kind == 4 else &"step_impact"
		var impact_life := 14.0 if heavy_hit else 10.0
		var impact_progress := clampf(float(age + 1) / impact_life, 0.0, 0.9999)
		var impact_opacity := (
			(0.64 if reduced else 0.92)
			* (1.0 - smoothstep(impact_life - 3.0, impact_life, float(age)))
		)
		var impact_scale := 0.68 if multi_light else (1.0 if heavy_hit else 0.80)
		var impact_motion = CharacterMotion.new("xuanyi" if source_kind == 4 else "qingya")
		if _supplied_effect(
			c,
			impact_motion,
			impact_clip,
			impact_progress,
			q,
			side,
			impact_opacity,
			Vector2.ZERO,
			Rect2(),
			impact_scale
		):
			return
	if event.get("boxer",false) and not event.blocked:
		var size:=0.49 if event.move==7 else 0.64
		cell(c,SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*size,(0.6 if reduced else 0.93)*(1-u),-0.65*side if event.move in [2,3] else 0.0)
		return
	if event.get("shuriken",false) and not event.blocked:
		var tex: Texture2D = Pixels.SHURIKEN[age%Pixels.SHURIKEN.size()]
		var size := Vector2(35,20)*(0.8+age*0.07)
		c.draw_set_transform(q, age*0.58*side, Vector2.ONE)
		c.draw_texture_rect(tex,Rect2(-size/2,size),false,Color(1,1,1,1-u))
		c.draw_set_transform(Vector2.ZERO)
		if age<5 and not reduced:
			c.draw_circle(q,7-age*1.2,Color(WHITE,0.85*(1-u)))
		return
	if event.spirit and not event.blocked and not reduced:
		var factor:=0.52 if event.move==5 else (0.76 if event.move==1 else 1.0)
		var angle:float=-0.88*side if event.move in [2,3] else 0.08*side
		cell(c,MAGIC if event.move in [3,8] else SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*factor,1-u*0.6,angle)
		return
	if event.blocked:
		if event.get("perfect",false):
			for ring in (1 if reduced else 3):
				c.draw_arc(q,10+ring*5+u*14,0,TAU,24,Color(WHITE if ring==0 else ICE,1-u),2)
			if not reduced:
				c.draw_circle(q,5+u*8,Color(WHITE,0.92*(1-u)))
			c.draw_string(ThemeDB.fallback_font,q+Vector2(-29,-17-age*0.3),"PERFECT",0,-1,10,Color(WHITE,1-u))
			return
		var angle:=PI if side>0 else 0.0
		c.draw_arc(q+Vector2(side*8,0),10+u*13,angle-1.0,angle+1.0,14,Color(ICE,1-u),2)
	else:
		var spin:float= -0.8*side if event.move==2 else 0.14*side
		if not reduced:
			stamp(c,SLASH,clampi(11+age*2,0,34),q,Vector2(57,48),0.68*(1-u),spin)
		if age<4 and not reduced:
			c.draw_circle(q,5-age,WHITE)
	for k in (5 if reduced else 10):
		var dir:=Vector2(side,0).rotated(k*2.399+0.21)
		var distance:float=(14+(k*13)%17)*(1.0-pow(1.0-u,3))
		var tail:=q+dir*(1+distance)
		var tip:=tail+dir*(1-u)*(6+k%4*3)
		streak(c,tail,tip,(1-u)*1.9,Color(WHITE if k%3==0 else tint,1-u))


const ROAR=preload("res://assets/characters/xuanling/roar.png")

static func summon_fire(c:CanvasItem,p,reduced:bool) -> void:
	var t:=int(p.age)
	var face:=float(p.face)
	var mouth:=Vector2(Pixels.mouth(p))+Vector2(0,280)
	var shoulder:=Vector2(Motion.display_x(p.x)-15*face,233+p.y)
	var grow:=smoothstep(1,15,t)*(1-smoothstep(88,103,t))
	var at:=shoulder.lerp(mouth,grow)
	var size:=0.35+grow*1.28
	var f:=0 if t<9 or t>94 else (mini(3,(t-9)/2) if t<16 else 3+(t/3)%5)
	var heat:=clampf((t-4)/11.0,0,1)*(1-smoothstep(86,98,t))
	if not reduced:
		c.draw_circle(at-Vector2(face*22,0),40*grow,Color("ff873818",0.13*heat))
	cell(c,ROAR,f,Vector2(64,80),Vector2(57,37),at,Vector2(face,1)*size,1)
	if t>=5 and t<16:
		c.draw_arc(at,16-heat*12,0,TAU,20,Color("ffb64a",heat),1.5)
		c.draw_circle(at,heat*5,Color("fff8bc"))

static func breath(c:CanvasItem,p,reduced:bool) -> void:
	var t:=int(p.age)
	var mouth:=Vector2(Pixels.mouth(p))+Vector2(0,280)
	if t>=p.moves[5].start and t<p.moves[5].start+p.moves[5].active+7:
		var scale:=Pixels.fire_scale(p)
		c.draw_set_transform(mouth,0,scale)
		var alpha:float=(0.78 if reduced else 1.0)*(1-smoothstep(88,95,t))
		c.draw_texture_rect_region(Pixels.BREATH,Rect2(-12,-72,160,116),Rect2(Pixels.fire_region(p)),Color(1,1,1,alpha))
		c.draw_set_transform(Vector2.ZERO)

static func pounce(c:CanvasItem,t:int,dst:Rect2,opacity:float) -> void:
	var src:=Rect2(Pixels.pounce_region(t))
	var visible:=clampf((280-dst.position.y)/dst.size.y,0,1)
	src.size.y*=visible
	dst.size.y*=visible
	if visible>0 and opacity>0:
		c.draw_texture_rect_region(Pixels.POUNCE,dst,src,Color(1,1,1,opacity))

static func return_fox(c:CanvasItem,face:float,age:int,x:int,to:Vector2,v:float) -> void:
	var initial:=Rect2(Pixels.fox_rect(x,age))
	var center:=(initial.get_center()+Vector2(0,280)).lerp(to,smoothstep(0,1,v))+Vector2(0,-19*sin(PI*v))
	var extent:=initial.size.lerp(Vector2(32,26),smoothstep(0,0.63,v))
	var turn:=smoothstep(0.32,0.54,v)
	pounce(c,age+roundi(v*10),Rect2((center-extent/2).round(),extent.round()),1-turn)
	if turn>0:
		var fox:Texture2D=Motion.SHEETS[&"fox"][int(face<0)]
		var small:=Vector2(32,26)*(1.5-turn*0.5)
		c.draw_texture_rect_region(fox,Rect2((center-small/2).round(),small.round()),Rect2(Pixels.fox_region(age+4)),Color(1,1,1,turn))

static func spirit(c: CanvasItem,p,motion, reduced: bool) -> void:
	var t:=int(p.age)
	var face:=float(p.face)
	if p.move==5:
		breath(c,p,reduced)
		return
	if p.move==8:
		var mouth:=Vector2(Motion.display_x(p.x)+14*face,234)
		if t>=6 and t<=10:
			var charge:=(t-5)*0.2
			c.draw_arc(mouth,14-10*charge,0,TAU,20,Color(ICE,charge),1.3)
			c.draw_circle(mouth,3*charge,WHITE)
		if t>=11 and t<=22:
			var tip:=Vector2(p.x+face*p.moves[8].reach,234)
			var power:=1.0-smoothstep(16,22,t)
			# Turn the vertical strike sideways, with the discharge at the fox's mouth.
			var stretch:=absf(tip.x-mouth.x)/228.0
			cell(c,BOLT,t-11,Vector2(240,264),Vector2(120,228),mouth,Vector2(0.50,stretch),power*(0.36 if reduced else 0.82),face*PI/2)
			if t<=16:
				c.draw_line(mouth,tip,Color(ICE,0.72),6)
				c.draw_line(mouth,tip,WHITE,2)
			c.draw_circle(mouth,4*power,WHITE)
		return
	var floor_point:=Vector2(p.summon_x,279)
	if p.move==7:
		if t>12:
			return
		var end:=Vector2(Motion.pose_x(p)-21*face,235+p.y)
		return_fox(c,face,p.summon_age,p.summon_x,end,t/12.0)
		return
	var from:=Vector2(Motion.display_x(p.x)-21*face,236)
	var sheet: Texture2D=Motion.SHEETS[&"fox"][int(face<0)]
	var f:=clampi(t-9,0,14)
	var point:Vector2
	var scale:float
	if t<=11:
		var u:=minf(t/6.0,1.0)
		var gate:=from+Vector2(-face*6,9)
		var open:=sin(PI*t/12.0)
		cell(c,PORTAL,t-1,Vector2(152,116),Vector2(76,76),gate,Vector2(face,1)*(0.22+0.49*open),open*(0.72 if reduced else 1.0))
		if t>=6: return
		point=from.lerp(gate,u*u)
		scale=1.0-u*u
	elif t<=22:
		var dst:=Rect2(Pixels.fox_rect(p.summon_x,t))
		dst.position.y+=280
		point=dst.get_center()
		if not reduced:
			for j in range(-2,3):
				var root:=floor_point+Vector2(j*9,0)
				streak(c,root,point+Vector2(j*4,abs(j)*8),2.3,Color(ICE if j%2 else WHITE,0.7))
		pounce(c,t,dst,1.0)
		return
	else:
		return_fox(c,face,22,p.summon_x,from,(t-22)/8.0)
		return
	var extent:=Vector2(32,26)*scale
	var rect:=Rect2((point-extent/2).round(),extent.round())
	c.draw_texture_rect_region(sheet,rect,Rect2(f%5*80+24,f/5*64+33,32,26))

const WOLF_ATLAS = preload("res://assets/characters/xuanling/red_wolf/wolf.png")
const WOLF_CELL := Vector2(88,48)

static func wolf_frame(age: int, attack: int) -> int:
	if attack == 0:
		return (age / 3) % 4
	if attack <= 7:
		return 4 + (attack - 1) / 2
	if attack <= 9:
		return 8
	if attack <= 12:
		return 9 if attack == 10 else 10 if attack == 11 else 11
	if attack <= 22:
		return 12 + mini(3, (attack - 13) / 3)
	return 15

static func wolf(c: CanvasItem, w: Dictionary) -> void:
	var frame := wolf_frame(w.age,w.attack)
	var lift := roundi(7.0 * sin(PI * clampf((w.attack - 7) / 8.0,0,1)))
	var origin := Vector2(w.x,280 - lift)
	var region := Rect2(Vector2(frame % 4,frame / 4) * WOLF_CELL,WOLF_CELL)
	c.draw_set_transform(origin,0,Vector2(w.face,1))
	c.draw_texture_rect_region(WOLF_ATLAS,Rect2(Vector2(-44,-44),WOLF_CELL),region)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(origin.x-17,origin.y-46,34,5),Color("291429"))
	c.draw_rect(Rect2(origin.x-16,origin.y-45,32*w.hp/30.0,3),Color("ee2847"))
	for j in 3-w.count:
		c.draw_rect(Rect2(origin.x-16+j*6,origin.y-50,4,2),Color("ff8965"))

const INK_FRAMES = preload("res://assets/characters/yanqiu/Yanqiu.tres")

const INK_ART = preload("res://assets/arena/ink.png")

static func _brush(c:CanvasItem, row:int, frame:int, center:Vector2, size:Vector2, face:int, alpha:=1.0):
	var cell:=INK_ART.get_size()/4
	var src:=Rect2(Vector2(clampi(frame,0,3),row)*cell+Vector2(8,6),cell-Vector2(16,12))
	var rect:=Rect2(center-size/2,size)
	rect.size.x*=face
	c.draw_texture_rect_region(INK_ART,rect,src,Color(1,1,1,alpha))

static func ink(c: CanvasItem,p,debug: bool) -> void:
	var boxes := [Pixels.ink_strip(p)]
	if not p.ink.is_empty():
		var mark: Dictionary = p.ink
		var feet := Vector2(mark.x,280)
		var elapsed:int = mark.age-mark.strike
		var active:=elapsed>=0 and elapsed<3
		var tex := INK_FRAMES.get_frame_texture("attack_2" if mark.face>0 else "attack_2_left",2 if active else 0)
		var tint:=Color(0.32,0.97,0.9,0.28 if mark.swapped else 0.61)
		c.draw_texture(tex,feet-Vector2(48,66),tint)
		var tip := feet+Vector2(mark.face*p.moves[8].reach,0)
		if elapsed<0:
			c.draw_line(feet,tip,Color("63dcd9"),2)
			if elapsed>=-6: c.draw_line(tip,tip+Vector2(0,-10),Color("ffbc83"),3)
		if not mark.swapped:
			_brush(c,2,(mark.age/5)%4,feet,Vector2(48,14),mark.face,0.8)
		# Keep the sweep readable through hit-stop after contact consumes the hitbox.
		if active:
			_brush(c,1,elapsed+1,(feet+tip)/2-Vector2(0,31),Vector2(p.moves[8].reach,50),mark.face)
			if debug: boxes.append(p.ink_box())
	if p.state==p.State.ATTACK and p.move==8 and not p.ink.is_empty():
		for at in [p.x,p.ink.x] if p.ink.swapped else [p.x]:
			_brush(c,2,(p.age-1)/3,Vector2(at,251),Vector2(78,78),p.face,0.74)
	for j in boxes.size():
		var r:=Rect2(boxes[j])
		if not r.has_area(): continue
		r.position.y+=280
		var direction:int = p.face if j==0 else p.ink.face
		var row:int = 0 if j==1 or p.move in [1,6] else 3 if p.move==5 else 1
		var age:int = p.age-p.moves[p.move].start if j==0 else p.ink.age-p.ink.strike
		var h:float = [32,58,0,94][row]
		if j==0: _brush(c,row,age%4 if row==3 else age+1,r.get_center(),Vector2(r.size.x,h),direction)
		if debug: c.draw_rect(r,Color.RED,false)



static func flying_fan_petals(c: CanvasItem, path: Array[Vector2], spin: float, flight: Dictionary) -> void:
	var center := path[0]
	var face := float(flight.face)
	var tick := int(flight.ticks)
	var back := int(flight.back)
	var fade := 1.0 - smoothstep(24.0, 32.0, float(back))
	# Two silk threads peel off opposite ribs, following the actual return arc.
	for side in [-1.0, 1.0]:
		var prev: Vector2 = center + Vector2.from_angle(spin + 1.1 * face) * side * 10.0
		for j in range(1, mini(7, path.size())):
			var u := 1.0 - j / 7.0
			var at: Vector2 = path[j] + Vector2.from_angle(spin + (1.1 - 0.54*j)*face) * side * (10.0 + j)
			c.draw_line(prev, at, Color(0.68,0.01,0.12,0.50*u*fade), 3.5*u)
			c.draw_line(prev, at, Color(1.0,0.32,0.26,0.85*u*fade), 1.0)
			prev = at
	# Seed by emission tick, so individual petals tumble and drift independently.
	for age in path.size():
		var born := tick - age
		var life := age / 11.0
		for lane in 2:
			var seed := born * 2.39996 + lane * 3.42
			var theta := born * 0.54 * face + lane * PI + 0.48 * sin(seed)
			var radial := Vector2.from_angle(theta)
			var pos := path[age] + radial * (13.0 + life * (9.0 + 6.0*cos(seed)))
			pos += Vector2(-radial.y,radial.x) * face * age * 1.5
			pos.y += life * life * 12.0
			if pos.distance_squared_to(center) < 115.0:
				continue
			var strength := fade * (1.0 - smoothstep(0.32,1.0,life))
			var axis := Vector2.from_angle(theta + age*(0.26 + 0.16*sin(seed)))
			_blood_petal(c, pos, axis*(3.1+1.1*sin(seed)), strength, seed + age*0.5)
			if (born + lane*2) % 5 == 0:
				_rose_glint(c, pos + radial*4.0, 1.6, strength)
	# A brief bloom marks the change of direction on impact.
	if back >= 0 and back < 11 and back < path.size():
		var t := back / 11.0
		for i in 9:
			var axis := Vector2.from_angle(i*TAU/9.0 + face*t*0.55)
			var pos := path[back] + axis*(11.0 + (1.0-(1.0-t)*(1.0-t))*(19.0+6.0*sin(i*5.0)))
			_blood_petal(c, pos, axis.rotated(t*2.2)*3.8, 1.0-t, i+t*4)
	for i in 2:
		var a := spin + i*PI
		c.draw_arc(center, 12.0, a - face*1.55, a, 12, Color(0.74,0.02,0.15,0.76*fade), 2.5)
		c.draw_arc(center, 12.5, a - face*0.9, a, 9, Color(1.0,0.84,0.44,fade), 1.0)

static func _blood_petal(c: CanvasItem, pos: Vector2, axis: Vector2, alpha: float, tilt: float) -> void:
	var wing := axis.orthogonal() * (0.37 + 0.29*absf(cos(tilt)))
	var stem := pos - axis
	var tip := pos + axis
	var lip := tip - axis*0.23
	var upper := pos + wing
	var lower := pos - wing*0.78
	var rim := tip + wing*0.43
	var curl := pos + axis*0.61 + wing*0.93
	var fold := pos + axis*0.60 - wing*0.86
	c.draw_colored_polygon(PackedVector2Array([stem,upper,curl,rim,lip,tip-wing*0.5,fold,lower]), Color(0.59,0.0,0.09,alpha))
	c.draw_colored_polygon(PackedVector2Array([stem,upper,curl,rim,lip]), Color(1.0,0.065,0.18,alpha))
	c.draw_line(curl,rim,Color(1.0,0.54,0.48,alpha),0.75)

static func fan_foreground(c: CanvasItem, center: Vector2, spin: float, flight: Dictionary) -> void:
	var age := float(flight.ticks)
	var fade := 1.0 - smoothstep(24.0,32.0,float(flight.back))
	for i in 5:
		var phase := age*0.22 + i*TAU/5.0
		var angle := spin*0.64 + i*2.4
		var at := center + Vector2.from_angle(angle)*(10.0+6.0*cos(phase))
		var axis := Vector2.from_angle(angle + phase)*(3.2+0.9*sin(phase))
		_blood_petal(c,at,axis,fade*(0.83+0.17*cos(phase)),phase)

# The fan itself is already gone. Only previously shed petals settle.
static func settle_fan_petals(c: CanvasItem, path: Array[Vector2], flight: Dictionary, elapsed: int) -> void:
	var t := elapsed/16.0
	for age in path.size():
		var born := int(flight.ticks) - 1 - age
		for lane in 2:
			var seed := born*2.39996 + lane*3.42
			var theta := born*0.54*float(flight.face) + lane*PI + 0.48*sin(seed)
			var radial := Vector2.from_angle(theta)
			var drift := age/11.0 + t
			var pos := path[age] + radial*(13.0 + drift*(9.0 + 6.0*cos(seed)))
			pos += Vector2(-radial.y,radial.x)*float(flight.face)*drift*16.5
			pos.y += drift*drift*19.0
			var strength := 1.0-smoothstep(0.32,1.0,drift)
			if strength > 0.0:
				_blood_petal(c,pos,Vector2.from_angle(theta+drift*3.6)*(3.1+1.1*sin(seed)),strength,seed+drift*5.5)
