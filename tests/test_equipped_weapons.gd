extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const CharacterMotion = preload("res://scripts/characters/shared/character_atlas_motion.gd")
const EquippedWeapons = preload("res://scripts/presentation/equipped_weapons.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred(&"run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func layer_assets(description: Dictionary) -> Array:
	var result: Array = []
	for layer: Dictionary in description.get("layers", []) as Array:
		result.append(String(layer.get("asset", "")))
	return result


func layer_angles(description: Dictionary) -> Array:
	var result: Array = []
	for layer: Dictionary in description.get("layers", []) as Array:
		result.append(float(layer.get("angle", 0.0)))
	return result


func validate_layers(description: Dictionary, label: String) -> void:
	var layers: Array = description.get("layers", []) as Array
	for layer: Dictionary in layers:
		var uv: Vector2 = layer.get("hand_uv", Vector2.ZERO) as Vector2
		var angle := float(layer.get("angle", 0.0))
		var scale := float(layer.get("scale", 0.0))
		check(uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0, "%s hand anchor stays on the character frame" % label)
		check(not is_nan(angle) and not is_inf(angle), "%s weapon angle is finite" % label)
		check(scale >= 0.30 and scale <= 0.9, "%s weapon uses game-scale pixel art" % label)


func run() -> void:
	var atlas_image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/characters/equipped_weapons.png"))
	check(atlas_image != null and atlas_image.get_width() == 384 and atlas_image.get_height() == 64, "weapon atlas has six fixed 64px cells")
	var visible_pixels := 0
	if atlas_image != null:
		for y in atlas_image.get_height():
			for x in atlas_image.get_width():
				if atlas_image.get_pixel(x, y).a > 0.5:
					visible_pixels += 1
	check(visible_pixels > 1000, "weapon atlas contains readable opaque pixel art")

	# Xuanyi: closed / half / open entity fan and directional swings.
	var xuan_duel := Duel.new()
	var xuan = xuan_duel.players[0]
	xuan.select(4)
	var xuan_motion = CharacterMotion.new("xuanyi")
	xuan.state = xuan.State.FREE
	xuan.moving = false
	xuan_motion.advance(xuan)
	var xuan_idle: Dictionary = EquippedWeapons.describe(xuan, xuan_motion)
	check(String(xuan_idle.get("fan_state", "")) == "open", "Xuanyi idle holds the fan open")
	check(layer_assets(xuan_idle) == ["open"], "Xuanyi idle draws one open fan")
	validate_layers(xuan_idle, "Xuanyi idle")
	var idle_states := []
	var wafts := 0
	var tipped := false
	var fixed_grip := true
	var gentle_arc := true
	var idle_rect: Array = xuan_motion.drawing_pose(xuan).current.rect
	for tick in 92:
		var idle := EquippedWeapons.describe(xuan, xuan_motion)
		var fan: String = idle.fan_state
		if idle_states.is_empty() or idle_states.back() != fan:
			idle_states.append(fan)
		var angle := rad_to_deg(float(idle.layers[0].angle))
		fixed_grip = fixed_grip and idle.layers[0].hand_uv == xuan_idle.layers[0].hand_uv and xuan_motion.drawing_pose(xuan).current.rect == idle_rect
		gentle_arc = gentle_arc and angle >= -76.01 and angle <= -55.99
		var inward := fan == "open" and angle < -75.0
		if inward and not tipped:
			wafts += 1
		tipped = inward
		xuan_motion.advance(xuan)
	check(idle_states == ["open"], "Xuanyi never folds the fan while idle")
	check(fixed_grip, "Idle fan keeps the arm and grip stationary")
	check(gentle_arc, "Idle fan stays within a twenty-degree arc")
	check(wafts == 2, "Xuanyi fans himself twice")
	check(EquippedWeapons.describe(xuan, xuan_motion) == xuan_idle, "Xuanyi fan loop joins seamlessly")

	xuan.state = xuan.State.GUARD
	xuan_motion.advance(xuan)
	var xuan_guard: Dictionary = EquippedWeapons.describe(xuan, xuan_motion)
	check(String(xuan_guard.get("fan_state", "")) == "open", "Xuanyi guard opens the fan as a shield")
	check(layer_assets(xuan_guard) == ["open"], "Xuanyi guard draws one open fan")

	for move in [1, 2, 3, 4, 5, 6, 8]:
		var spec: Dictionary = xuan.moves[move]
		var start := int(spec.start)
		var end := int(spec.end)
		xuan.energy = 100
		xuan.begin(move)
		xuan.age = maxi(1, start - 3)
		xuan_motion.advance(xuan)
		var startup: Dictionary = EquippedWeapons.describe(xuan, xuan_motion)
		check(String(startup.get("fan_state", "")) == "closed", "Xuanyi move %d starts from a closed fan" % move)
		xuan.age = maxi(1, start - 1)
		xuan_motion.advance(xuan)
		var draw: Dictionary = EquippedWeapons.describe(xuan, xuan_motion)
		check(String(draw.get("fan_state", "")) == ("closed" if move in [1, 2] else "half"), "Xuanyi move %d startup fan pose" % move)
		xuan.age = start + int(spec.active) / 2
		xuan_motion.advance(xuan)
		var active: Dictionary = EquippedWeapons.describe(xuan, xuan_motion)
		check(String(active.get("fan_state", "")) == ("closed" if move in [1, 2] else "open"), "Xuanyi move %d active fan pose" % move)
		validate_layers(active, "Xuanyi move %d active" % move)
		xuan.age = end - 1
		xuan_motion.advance(xuan)
		var finish: Dictionary = EquippedWeapons.describe(xuan, xuan_motion)
		check(String(finish.get("fan_state", "")) == "closed", "Xuanyi move %d closes the fan by recovery end" % move)

	for move in [1, 2, 3]:
		var spec: Dictionary = xuan.moves[move]
		xuan.begin(move)
		xuan.age = int(spec.start) + 1
		xuan_motion.advance(xuan)
		var early := layer_angles(EquippedWeapons.describe(xuan, xuan_motion))[0] as float
		xuan.age = int(spec.start) + int(spec.active) - 1
		xuan_motion.advance(xuan)
		var late := layer_angles(EquippedWeapons.describe(xuan, xuan_motion))[0] as float
		check(not is_equal_approx(early, late), "Xuanyi attack %d visibly changes fan angle" % move)

	# Qingya: full back sword/sheath, empty scabbard when drawn, one sword only.
	var qing_duel := Duel.new()
	var qing = qing_duel.players[0]
	qing.select(5)
	var qing_motion = CharacterMotion.new("qingya")
	qing.state = qing.State.FREE
	qing.moving = false
	qing_motion.advance(qing)
	var qing_idle: Dictionary = EquippedWeapons.describe(qing, qing_motion)
	check(String(qing_idle.get("sword_state", "")) == "sheathed", "Qingya idle uses the sheathed state")
	check(layer_assets(qing_idle) == ["sheathed"], "Qingya idle has one full back sword and sheath")
	validate_layers(qing_idle, "Qingya idle")

	qing.moving = true
	qing_motion.advance(qing)
	var qing_run: Dictionary = EquippedWeapons.describe(qing, qing_motion)
	check(layer_assets(qing_run) == ["sheathed"], "Qingya run keeps exactly one back-mounted sheathed sword")

	var angles := {}
	var mounts := {}
	for tick in 24:
		var mount: Dictionary = EquippedWeapons.describe(qing, qing_motion).layers[0]
		angles[mount.angle] = true
		mounts[mount.hand_uv] = true
		qing_motion.advance(qing)
	check(angles.size() >= 4 and mounts.size() >= 6, "Qingya scabbard follows shoulder rotation and position")
	check(EquippedWeapons.describe(qing, qing_motion) == qing_run, "Qingya scabbard run loop closes")

	qing.state = qing.State.GUARD
	qing_motion.advance(qing)
	var qing_guard: Dictionary = EquippedWeapons.describe(qing, qing_motion)
	check(layer_assets(qing_guard) == ["scabbard", "drawn"], "Qingya guard shows one drawn sword and an empty scabbard")

	for move in [1, 2, 3, 4, 5, 6, 8]:
		var spec: Dictionary = qing.moves[move]
		var start := int(spec.start)
		var end := int(spec.end)
		qing.energy = 100
		qing.begin(move)
		qing.age = maxi(1, start - 1)
		qing_motion.advance(qing)
		var active: Dictionary = EquippedWeapons.describe(qing, qing_motion)
		if move == 8:
			for age in [1, start, end-1]:
				qing.age = age
				qing_motion.advance(qing)
				check(layer_assets(EquippedWeapons.describe(qing, qing_motion)) == ["sheathed"], "Sword seal keeps one sheathed weapon")
			continue
		check(String(active.get("sword_state", "")) == "drawn", "Qingya move %d draws the front sword" % move)
		check(layer_assets(active) == ["scabbard", "drawn"], "Qingya move %d never shows a second full sword" % move)
		check(layer_assets(active).count("drawn") == 1, "Qingya move %d has exactly one drawn blade" % move)
		validate_layers(active, "Qingya move %d active" % move)
		qing.age = end - 4
		qing_motion.advance(qing)
		var sheathing: Dictionary = EquippedWeapons.describe(qing, qing_motion)
		check(layer_assets(sheathing) == ["scabbard", "drawn"], "Qingya move %d sheathes the same single blade near recovery end" % move)
		qing.age = end - 1
		qing_motion.advance(qing)
		var finish: Dictionary = EquippedWeapons.describe(qing, qing_motion)
		check(layer_assets(finish) == ["sheathed"], "Qingya move %d finishes with the sword fully returned to the sheath" % move)

	for move in [2, 3, 6]:
		var spec: Dictionary = qing.moves[move]
		qing.begin(move)
		qing.age = int(spec.start) + 1
		qing_motion.advance(qing)
		var early_layers: Array = EquippedWeapons.describe(qing, qing_motion).get("layers", []) as Array
		var early_angle := float((early_layers[1] as Dictionary).get("angle", 0.0))
		qing.age = int(spec.start) + int(spec.active) - 1
		qing_motion.advance(qing)
		var late_layers: Array = EquippedWeapons.describe(qing, qing_motion).get("layers", []) as Array
		var late_angle := float((late_layers[1] as Dictionary).get("angle", 0.0))
		check(absf(late_angle - early_angle) > 0.25, "Qingya move %d has a clear blade swing" % move)

	print("EQUIPPED_WEAPONS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
