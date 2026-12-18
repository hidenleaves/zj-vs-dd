extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred(&"_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)


func _animation_is_left(motion) -> bool:
	return motion != null and String(motion.animation).ends_with("_left")


func _run() -> void:
	for kind in 6:
		var duel := Duel.new()
		var fighter = duel.players[0]
		fighter.select(kind)
		duel.players[1].select((kind + 1) % 4)
		fighter.x = 180
		duel.players[1].x = 360
		var motion = Duel.motion_for(fighter)
		if motion != null:
			motion.advance(fighter)

		# Lock-on stays to the right, but running left must face left.
		duel.advance([{axis = -1}, {}])
		if motion != null:
			motion.advance(fighter)
		_check(fighter.face == 1, "kind %d keeps lock-on face while retreating" % kind)
		_check(fighter.visual_facing == -1, "kind %d run-left uses movement facing" % kind)
		if kind > 0:
			_check(motion.facing == -1, "kind %d motion samples left-facing run" % kind)
			if not motion.get("is_atlas_motion") and kind != 2:
				_check(_animation_is_left(motion), "kind %d selects a left-facing animation" % kind)

		duel.advance([{axis = 1}, {}])
		if motion != null:
			motion.advance(fighter)
		_check(fighter.visual_facing == 1, "kind %d run-right uses movement facing" % kind)
		if kind > 0:
			_check(motion.facing == 1, "kind %d motion samples right-facing run" % kind)
			if not motion.get("is_atlas_motion") and kind != 2:
				_check(not _animation_is_left(motion), "kind %d clears the left-facing animation" % kind)

		# Dash follows its own burst direction rather than lock-on.
		duel.advance([{axis = -1, burst = true}, {}])
		if motion != null:
			motion.advance(fighter)
		_check(fighter.visual_facing == -1 and fighter.face == 1, "kind %d dash-left differs from lock-on" % kind)
		if motion != null:
			_check(motion.facing == -1, "kind %d dash effect/pose follows burst direction" % kind)

		# An attack keeps the lock-on direction.
		fighter.x = 180
		fighter.dash = 0
		fighter.state = fighter.State.FREE
		fighter.cooldown = 0
		duel.advance([{attack = true}, {}])
		if motion != null:
			motion.advance(fighter)
		_check(fighter.visual_facing == 1, "kind %d attack returns to lock-on facing" % kind)

	print("MOVEMENT_FACING checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
