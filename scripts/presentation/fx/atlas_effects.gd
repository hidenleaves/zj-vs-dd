extends RefCounted
## 招式视觉范围、图集适配与播放时序。

const Draw = preload("res://scripts/presentation/fx/primitives.gd")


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
	if p.spirit and p.move in [3,4,5,8]:
		var predicted:=Rect2(p.Moves.RULES.xuanling.strike(p,spec))
		if not predicted.has_area():return Rect2()
		predicted.position.y+=280.
		return predicted
	if p.kind == 5 and (p.move == 4 or (p.move == 8 and p.flying_sword)):
		if p.age >= spec.start: return Rect2()
		var first := Rect2(p.Moves.RULES.qingya.projectile(p,0,p.move==8))
		first.position.y += 280
		return first
	if p.kind in [4, 5]:
		if p.move == 4:
			var box: Rect2 = Rect2(p.Moves.rules_for(p.kind, p.spirit).strike(p, spec))
			box.position.y += 280
			return box
		if p.move == 5:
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


static func supplied_effect(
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


static func band_bounds(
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


static func attack_visual_state(p, spec: Dictionary, trail: int = 5) -> Dictionary:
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


static func ground_warning(c: CanvasItem, bounds: Rect2, face: float, opacity: float, kind: int) -> void:
	if not bounds.has_area():
		return
	var color := Color("ff695d") if kind == 4 else Color("78dcff")
	var y := bounds.end.y - 1.0
	Draw.streak(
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
