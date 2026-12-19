extends RefCounted
## 玄一与青崖的基础动作和命中装饰。

const Atlas = preload("res://scripts/presentation/fx/atlas_effects.gd")
const Detail = preload("res://scripts/presentation/fx/duelist_details.gd")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const WHITE := Color("fffbe7")


static func character_dash(c: CanvasItem, p, motion, reduced: bool) -> void:
	if p.kind not in [4, 5] or p.state != p.State.DASH or motion == null:
		return
	var progress := clampf(float(7 - maxi(p.dash, 0)) / 7.0, 0.0, 1.0)
	var face := float(motion.facing)
	var feet := Vector2(Motion.pose_x(p), 280 + p.y)
	var opacity := 0.72 if reduced else 0.90
	var fade := 1.0 - progress * 0.78
	if p.kind == 4:
		Atlas.supplied_effect(c, motion, &"fan_afterimage", progress, feet, face, opacity * 0.68 * fade, Vector2(-face * 17, -21))
	else:
		Atlas.supplied_effect(c, motion, &"sword_afterimage", progress, feet, face, opacity * 0.68 * fade, Vector2(-face * 17, -21))
		Atlas.supplied_effect(c, motion, &"step_impact", progress, feet, face, opacity * 0.78 * fade, Vector2(-face * 15, -3))


# Spectral scenery behind both players. All phases use simulation ticks so
# hit stop, facing and recovery stay in sync with the original five strikes.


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
				Detail.rose_glint(c, point, 4.0, 0.96)
			else:
				Detail.jade_shard(c, point-Vector2(0,4),point+Vector2(0,4),1.6,0.94)
		if blocked and i in [3, 8, 13]:
			c.draw_line(point - Vector2.UP*1.6, point + Vector2.UP*1.6, Color(Color.WHITE, intensity), 0.9)
		prev = point
	if blocked:
		var center := feet - Vector2(0, 29)
		for j in range(3):
			var a := -0.84 + j*0.58
			c.draw_arc(center, 29, a if face > 0 else PI-a-0.51, a+0.51 if face > 0 else PI-a, 11, Color(hue, intensity * 0.82), 1.25)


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
			Detail.rose_flourish(c, feet, face, bounds, p.move, t, alpha)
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
	var damage_bounds := Atlas.attack_bounds(p)
	if p.move == 8:
		return
	if p.kind == 4 and p.move == 3:
		Detail.gilt_fan(c, feet, face, damage_bounds, int(p.age) - int(spec.start), opacity, reduced)
		return
	var visual := Atlas.attack_visual_state(p, spec, 5)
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
				Detail.ground_crests(c, damage_bounds, face, warm, u * 0.86, visual_opacity)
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
			if phase == "startup":
				Atlas.ground_warning(c, damage_bounds, face, float(visual["u"]), int(p.kind))
			else:
				_edge(c, p, feet, face, damage_bounds.size.x, visual_opacity, reduced)
		8:
			var afterimage := &"fan_afterimage" if p.kind == 4 else &"sword_afterimage"
			var projectile := &"ranged_blade" if p.kind == 4 else &"ranged_sword_qi"
			if phase != "startup":
				Atlas.supplied_effect(
					c,
					motion,
					afterimage,
					clampf(float(visual["u"]) * 0.82, 0.0, 0.98),
					feet,
					face,
					opacity * 0.56 * float(visual["opacity"]),
					Vector2(-face * 19, -21)
				)
			Atlas.supplied_effect(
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


static func duelist_contact(c: CanvasItem, at: Vector2, side: float, move: int, warm: bool, age: int, reduced: bool) -> void:
	if warm and not reduced:
		Detail.rose_burst(c, at, side, age, move)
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


# One moving edge per beat. Width comes from the same stroke as contact.
static func _edge(c: CanvasItem, p, feet: Vector2, face: float, width: float, alpha: float, reduced: bool) -> void:
	var age := int(p.age) - int(p.moves[4].start)
	var origin := feet + Vector2(face * 14, -31)
	var tip := feet + Vector2(face * width, -30)
	if p.kind == 5:
		var steel := Color("78deed", alpha)
		var rise := 7.0 - 2 * mini(5, age)
		origin.y += rise
		tip.y -= rise
		c.draw_colored_polygon(PackedVector2Array([origin, origin.lerp(tip,.42)+Vector2(0,-4), tip, origin.lerp(tip,.62)+Vector2(0,3)]), steel)
		c.draw_line(origin,tip,Color("ffffef",alpha),2)
		for j in int(p.cast_intent):
			var offset := Vector2(0, 9 if j == 0 else -9)
			c.draw_line(origin+offset,tip-Vector2(face*9,0),steel,1)
		return
	var u := float(age % 4) / 3.0
	var sign_y := -1 if age / 4 == 1 else 1
	for j in (2 if reduced else 6):
		var arc := PackedVector2Array()
		for k in 19:
			var t := k / 18.0
			var h := sign_y * sin(t*PI) * (22 - 6*j) + (u-.5)*8*t
			arc.append(origin.lerp(tip,t) + Vector2(-face*j*t*2,h))
		c.draw_polyline(arc,Color("ffcc78" if j == 0 else "ea274c",alpha*(1.0-j*.12)),1 if j == 0 else 2)
		if j % 2 == 0:
			var petal := arc[9+j]
			c.draw_colored_polygon(PackedVector2Array([petal,petal+Vector2(face*5,-3),petal+Vector2(face*8,1),petal+Vector2(face*3,2)]),Color("ff8190",alpha))
