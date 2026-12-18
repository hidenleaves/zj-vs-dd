extends RefCounted
## Pixel-art entity weapons shared by gameplay and capture tests.
## Weapon placement follows the visible wrist and shoulder samples only.

const CombatFX = preload("res://scripts/presentation/combat_fx.gd")
const ATLAS: Texture2D = preload("res://assets/characters/equipped_weapons.png")
const DATA_PATH := "res://assets/characters/equipped_weapons.json"

static var _data: Dictionary = {}
static var _cell_textures: Dictionary = {}
static var _pivots: Dictionary = {}


static func _ensure_loaded() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = (parsed as Dictionary).duplicate(true)
	var cell_data: Array = _data.get("cell_size", [64, 64]) as Array
	var cell_size := Vector2(float(cell_data[0]), float(cell_data[1]))
	var columns := int(_data.get("columns", 6))
	var groups: Dictionary = _data.get("cells", {}) as Dictionary
	for character: String in groups.keys():
		var states: Dictionary = groups[character] as Dictionary
		for state: String in states.keys():
			var entry: Dictionary = states[state] as Dictionary
			var cell := int(entry.get("cell", 0))
			var key := "%d" % cell
			if not _cell_textures.has(key):
				var texture := AtlasTexture.new()
				texture.atlas = ATLAS
				texture.region = Rect2(
					float((cell % columns) * cell_size.x),
					float((cell / columns) * cell_size.y),
					cell_size.x,
					cell_size.y
				)
				texture.filter_clip = true
				_cell_textures[key] = texture
			var pivot_data: Array = entry.get("pivot", [0, 0]) as Array
			_pivots["%s:%s" % [character, state]] = Vector2(
				float(pivot_data[0]),
				float(pivot_data[1])
			)


static func _cell(character: String, state: String) -> Texture2D:
	_ensure_loaded()
	var groups: Dictionary = _data.get("cells", {}) as Dictionary
	var states: Dictionary = groups.get(character, {}) as Dictionary
	var entry: Dictionary = states.get(state, {}) as Dictionary
	return _cell_textures.get("%d" % int(entry.get("cell", 0)), null) as Texture2D


static func _pivot(character: String, state: String) -> Vector2:
	_ensure_loaded()
	return _pivots.get("%s:%s" % [character, state], Vector2.ZERO) as Vector2


static func _spec(p) -> Dictionary:
	if p.move <= 0 or not p.moves.has(p.move):
		return {}
	return p.moves[p.move] as Dictionary


static func fan_state(p) -> String:
	if p.state == p.State.GUARD or p.state == p.State.BLOCK:
		return "open"
	if p.state != p.State.ATTACK:
		return "closed"
	var spec := _spec(p)
	if spec.is_empty():
		return "closed"
	var start := int(spec.start)
	var active_end := start + int(spec.active)
	var end := int(spec.end)
	if int(p.age) < start:
		return "half" if int(p.age) >= start - 2 else "closed"
	if int(p.age) < active_end:
		return "open"
	var recovery_u := clampf(
		float(int(p.age) - active_end + 1) / maxf(1.0, float(end - active_end)),
		0.0,
		1.0
	)
	if recovery_u < 0.34:
		return "open"
	if recovery_u < 0.72:
		return "half"
	return "closed"


static func sword_state(p) -> String:
	if p.kind == 5 and p.state == p.State.ATTACK and p.move == 8:
		return "sheathed"
	if p.state == p.State.GUARD or p.state == p.State.BLOCK:
		return "drawn"
	if p.state != p.State.ATTACK:
		return "sheathed"
	var spec := _spec(p)
	if spec.is_empty():
		return "sheathed"
	var end := int(spec.end)
	if int(p.age) >= end - 2:
		return "sheathed"
	if int(p.age) >= end - 6:
		return "sheathing"
	return "drawn"


static func describe(p, motion) -> Dictionary:
	if p == null or motion == null or not motion.get("is_atlas_motion"):
		return {"character": "", "layers": []}
	if p.kind not in [4, 5]:
		return {"character": "", "layers": []}
	if motion.has_method("drawing_pose"):
		motion = motion.drawing_pose(p)
	var f: Dictionary = motion.current
	var size: Vector2 = motion.texture().get_size()
	var grip := Vector2(f.hand[0], f.hand[1]) / size
	var swing := deg_to_rad(float(f.angle))
	if p.kind == 4:
		if not p.fan.is_empty():
			return {"character": "xuanyi", "fan_state": "away", "layers": []}
		var fan := String(f.get("fan", fan_state(p)))
		# Keep the radius fixed in world space while opening or switching poses.
		var ratio := 0.46
		return {"character": "xuanyi", "fan_state": fan, "layers": [
			{"asset": fan, "slot": "front", "hand_uv": grip, "angle": swing, "scale": ratio, "width": f.get("fan_width", 1.0)}
		]}
	var state := sword_state(p)
	var back := Vector2(f.back[0], f.back[1]) / size
	var layers := [{"asset": "sheathed" if state == "sheathed" else "scabbard",
		"slot": "front", "hand_uv": back, "angle": deg_to_rad(float(f.sheath_angle)), "scale": 0.625}]
	if state != "sheathed":
		var ratio := 0.5275
		layers.append({"asset": "drawn", "slot": "front", "hand_uv": grip, "angle": swing, "scale": ratio, "exposed": f.get("exposed", 1.0)})
	return {"character": "qingya", "sword_state": state, "layers": layers}


# Restore the near sleeve from this exact body frame over the back mount.
# The hand-held blade is drawn by the next layer, above the sleeve.
static func _draw_near_arm(c: CanvasItem, motion, feet: Vector2, angle: float, face: float, scale: float, tint: Color) -> void:
	var pose: Dictionary = motion.current
	if not pose.has("near_arm"):
		return
	var body := motion.texture() as AtlasTexture
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var size := body.atlas.get_size()
	for point in pose.near_arm:
		var xy := Vector2(point[0], point[1])
		points.append(xy - motion.anchor)
		uv.append((body.region.position + xy) / size)
	c.draw_set_transform(feet, angle, Vector2(face * scale, scale))
	c.draw_colored_polygon(points, tint, uv, body.atlas)


static func _draw_slot(
	c: CanvasItem,
	p,
	motion,
	feet: Vector2,
	character_angle: float,
	face: float,
	pose_scale: float,
	tint: Color,
	slot: String
) -> void:
	var description := describe(p, motion)
	var character := String(description.get("character", ""))
	if character == "":
		return
	var layers: Array = description.get("layers", []) as Array
	var frame_size: Vector2 = motion.texture().get_size()
	for item: Dictionary in layers:
		if String(item.get("slot", "")) != slot:
			continue
		var uv: Vector2 = item.get("hand_uv", Vector2(0.5, 0.5)) as Vector2
		var local_hand := Vector2(
			uv.x * frame_size.x - motion.anchor.x,
			uv.y * frame_size.y - motion.anchor.y
		)
		var scaled_local := Vector2(
			local_hand.x * face * pose_scale,
			local_hand.y * pose_scale
		)
		var hand_world := feet + scaled_local.rotated(character_angle)
		var native_angle := float(item.get("angle", 0.0))
		var world_angle := (
			native_angle
			if face > 0.0
			else -native_angle
		) + character_angle
		var asset := String(item.get("asset", ""))
		var texture := _cell(character, asset)
		if texture == null:
			continue
		var draw_scale := float(item.get("scale", 1.0))
		var pivot := _pivot(character, asset)
		c.draw_set_transform(
			hand_world.round(),
			world_angle,
			Vector2(face * draw_scale, draw_scale * float(item.get("width", 1.0)))
		)
		var exposed := float(item.get("exposed", 1.0))
		var color := Color(tint.r, tint.g, tint.b, 1.0)
		if exposed < 1.0 and asset == "drawn":
			var size := Vector2(15 + round(34 * exposed), 64)
			c.draw_texture_rect_region(texture, Rect2(-pivot, size), Rect2(Vector2.ZERO, size), color)
		else:
			c.draw_texture(texture, -pivot, color)
		if asset in ["sheathed", "scabbard"]:
			_draw_near_arm(c, motion, feet, character_angle, face, pose_scale, tint)
		else:
			var patch := Rect2(uv * frame_size - Vector2(2, 2), Vector2(5, 5))
			c.draw_set_transform(hand_world.round(), character_angle, Vector2(face * pose_scale, pose_scale))
			c.draw_texture_rect_region(motion.texture(), Rect2(-Vector2(2, 2), patch.size), patch, color)
	c.draw_set_transform(Vector2.ZERO)


static func draw_behind(
	c: CanvasItem,
	p,
	motion,
	feet: Vector2,
	character_angle: float,
	face: float,
	pose_scale: float,
	tint: Color
) -> void:
	_draw_slot(c, p, motion, feet, character_angle, face, pose_scale, tint, "behind")


static func draw_front(
	c: CanvasItem,
	p,
	motion,
	feet: Vector2,
	character_angle: float,
	face: float,
	pose_scale: float,
	tint: Color
) -> void:
	_draw_slot(c, p, motion, feet, character_angle, face, pose_scale, tint, "front")



static func draw_flying_fan(c: CanvasItem, p, motion, effects: bool) -> void:
	var flight: Dictionary = p.fan
	var center := Vector2(flight.x, 280 + flight.y)
	var face := float(flight.face)
	var spin := 0.54 * float(flight.ticks) * face
	var fan_scale := 0.46
	if flight.back >= 0:
		# Recompute the catch in the live grip pose even if the owner dashes or turns.
		var hand: Array = motion.current.hand
		var facing := float(motion.facing)
		var grip: Vector2 = Vector2(p.x, 280 + p.y) + motion.visual_offset
		grip += (Vector2(hand[0], hand[1]) - motion.anchor) * Vector2(facing, 1) * motion.pose_scale
		var t := float(flight.back) / float(p.FAN_RETURN_TICKS)
		var catch_angle := deg_to_rad(float(motion.current.angle)) * facing
		var target := grip + Vector2.from_angle(catch_angle) * (9.0 * facing)
		var progress := t + t * t * (1.0 - t)
		var arc := 4.0 * progress * (1.0 - progress)
		center = center.lerp(target, progress) + Vector2(-face * 9.0, -62.0) * arc
		var align := smoothstep(0.78, 1.0, t)
		var final_spin: float = 0.54 * (float(flight.ticks - flight.back) + p.FAN_RETURN_TICKS) * face
		spin += wrapf(catch_angle + (PI if facing < 0 else 0.0) - final_spin, -PI, PI) * align
	if effects:
		motion.trace_fan(int(flight.ticks), center)
		CombatFX.flying_fan_petals(c, motion.fan_path, spin, flight)
	c.draw_set_transform(center, spin, Vector2.ONE * fan_scale)
	c.draw_texture(_cell("xuanyi", "open"), -Vector2(30, 32))
	c.draw_set_transform(Vector2.ZERO)

	if effects:
		CombatFX.fan_foreground(c, center, spin, flight)
