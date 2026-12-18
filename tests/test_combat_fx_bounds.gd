extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const CombatFx = preload("res://scripts/presentation/combat_fx.gd")
const CharacterMotion = preload("res://scripts/characters/shared/character_atlas_motion.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred(&"run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func approx(a: float, b: float) -> bool:
	return is_equal_approx(a, b)


func rect_approx(a: Rect2, b: Rect2) -> bool:
	return (
		approx(a.position.x, b.position.x)
		and approx(a.position.y, b.position.y)
		and approx(a.size.x, b.size.x)
		and approx(a.size.y, b.size.y)
	)


func run() -> void:
	for kind in range(6):
		var duel := Duel.new()
		var p = duel.players[0]
		p.select(kind)
		p.x = 180
		p.y = 0
		p.face = 1
		for move in [1, 2, 3, 4, 5, 6, 8]:
			if not p.moves.has(move):
				continue
			p.energy = 100
			p.cooldown = 0
			p.begin(move)
			p.confirmed = kind == 3 and move == 5
			var spec: Dictionary = p.moves[move]
			p.age = int(spec.start) + maxi(0, int(spec.active) / 2)
			if kind == 4 and move == 8:
				var sample_age: int = p.age
				p.age = 1
				for step in sample_age - 1:
					p.advance({}, 1)
			p.contact = false
			var expected := Rect2(p.strike())
			check(expected.has_area(), "kind %d move %d has an active damage rectangle" % [kind, move])
			var effective_bottom := minf(expected.end.y, 0.0)
			if effective_bottom > expected.position.y:
				expected.size.y = effective_bottom - expected.position.y
			expected.position.y += 280.0
			var actual: Rect2 = CombatFx.attack_bounds(p)
			check(
				rect_approx(actual, expected),
				"kind %d move %d effect bounds equal the live damage rectangle" % [kind, move]
			)
			check(actual.end.x >= actual.position.x and actual.end.y >= actual.position.y, "kind %d move %d bounds are ordered" % [kind, move])

	for kind in [4, 5]:
		var duel := Duel.new()
		var p = duel.players[0]
		p.select(kind)
		for move in [1, 2, 3, 4, 5, 6, 8]:
			var spec: Dictionary = p.moves[move]
			var start := int(spec.start)
			var active := int(spec.active)
			p.energy = 100
			p.begin(move)
			p.age = maxi(1, start - 1)
			var startup: Dictionary = CombatFx._attack_visual_state(p, spec, 5)
			check(String(startup.get("phase", "")) == "startup", "kind %d move %d has a startup phase" % [kind, move])
			check(float(startup.get("progress", 1.0)) < 0.18, "kind %d move %d warning uses only early effect frames" % [kind, move])
			check(float(startup.get("opacity", 1.0)) < 0.6, "kind %d move %d warning is dimmer than active" % [kind, move])
			p.age = start + active - 1
			var active_state: Dictionary = CombatFx._attack_visual_state(p, spec, 5)
			check(String(active_state.get("phase", "")) == "active", "kind %d move %d peaks during active frames" % [kind, move])
			check(float(active_state.get("progress", 0.0)) > 0.9, "kind %d move %d reaches its final active art before recovery" % [kind, move])
			p.age = start + active
			var recovery: Dictionary = CombatFx._attack_visual_state(p, spec, 5)
			check(String(recovery.get("phase", "")) == "recovery", "kind %d move %d has a recovery fade" % [kind, move])
			check(float(recovery.get("progress", 0.0)) <= 0.98, "kind %d move %d never grows to a newer effect frame in recovery" % [kind, move])
			check(float(recovery.get("scale", 1.0)) < 1.0, "kind %d move %d effect starts shrinking in recovery" % [kind, move])
			p.age = start + active + 6
			check(not bool(CombatFx._attack_visual_state(p, spec, 5).get("visible", true)), "kind %d move %d effect finishes fading after active" % [kind, move])

	for kind in [4, 5]:
		var motion = CharacterMotion.new("xuanyi" if kind == 4 else "qingya")
		for clip in motion.effects.keys():
			var sample: Dictionary = motion.effect_frame(StringName(clip), 0.5)
			var texture_size: Vector2 = (sample["texture"] as Texture2D).get_size()
			var dest := CombatFx.fitted_effect_size(motion, StringName(clip), texture_size, Rect2(100, 200, 180, 60))
			check(dest.x <= 181.0 and dest.y <= 61.0, "kind %d %s stays inside the damage envelope" % [kind, clip])
			var source_ratio := texture_size.x / maxf(1.0, texture_size.y)
			var dest_ratio := dest.x / maxf(1.0, dest.y)
			check(absf(source_ratio - dest_ratio) <= maxf(0.08, source_ratio * 0.08), "kind %d %s keeps uniform pixel aspect" % [kind, clip])

	var fx_source := FileAccess.get_file_as_string("res://scripts/presentation/fx/duelist_ultimate.gd")
	check(not fx_source.contains("sword_clone"), "Qingya ultimate no longer draws the extra character-clone layer")

	for kind in [4, 5]:
		var duel := Duel.new()
		var p = duel.players[0]
		p.select(kind)
		var motion = CharacterMotion.new("xuanyi" if kind == 4 else "qingya")
		p.direction = 1
		p.visual_facing = 1
		p.state = p.State.DASH
		p.dash = 4
		motion.advance(p)
		check(motion.clip == &"dash", "kind %d dash maps to its own animation clip" % kind)
		p.state = p.State.GUARD
		p.guard_window = 4
		motion.advance(p)
		check(motion.clip == &"guard", "kind %d guard does not reuse dash" % kind)
		p.state = p.State.STUN
		p.lock = 8
		motion.advance(p)
		check(motion.clip == &"hurt", "kind %d hitstun uses its own hurt pose" % kind)
		for move in [1, 2, 3]:
			p.state = p.State.ATTACK
			p.move = move
			p.age = int(p.moves[move].start)
			p.contact = false
			motion.advance(p)
			check(motion.clip == StringName("attack_%d" % move), "kind %d attack %d maps to its own clip" % [kind, move])
	print("COMBAT_FX_BOUNDS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
