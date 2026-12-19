extends SceneTree

const Fighter = preload("res://scripts/combat/fighter.gd")
const XuanlingMotion = preload("res://scripts/characters/xuanling/motion.gd")
const BoxerMotion = preload("res://scripts/characters/boxer/motion.gd")
const NarutoMotion = preload("res://scripts/characters/naruto/motion.gd")
const YanqiuMotion = preload("res://scripts/characters/yanqiu/motion.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func anim(motion) -> String:
	return String(motion.animation)


func land_on_platform(p, motion, platforms: Array) -> bool:
	p.advance({"jump": true}, -1, platforms)
	motion.advance(p)
	for frame in 120:
		if p.grounded:
			return true
		p.advance({}, -1, platforms)
		motion.advance(p)
	return false


# Advance only the visual sampler at the fixed support point. Simulation
# movement and the platform endpoints are tested separately below.
func check_landing(p, motion):
	if motion is YanqiuMotion:
		check(motion.clip == &"land", "Yanqiu absorbs the landing")
		for i in 10:
			if motion.clip == &"run": break
			motion.advance(p)

func verify_motion(title: String, p, motion, platforms: Array) -> void:
	check(land_on_platform(p, motion, platforms), title + " lands on roof")
	check(p.grounded and p.y == -60 and p.support_y == -60, title + " is grounded at raised height")
	p.advance({"axis": -1}, -1, platforms)
	motion.advance(p)
	check(p.moving and p.grounded, title + " moves while supported by roof")
	check_landing(p, motion)
	check(anim(motion).begins_with("run"), title + " plays run animation on roof")
	check(not anim(motion).contains("jump"), title + " does not show jump while running on roof")

	p.advance({}, -1, platforms)
	motion.advance(p)
	if motion is YanqiuMotion:
		check(motion.clip == &"stop", "Yanqiu brakes before idle")
		for tick in 6: motion.advance(p)
	check(anim(motion).begins_with("idle"), title + " returns to idle on roof")

	p.advance({"jump": true}, -1, platforms)
	motion.advance(p)
	check(not p.grounded and not anim(motion).begins_with("run"), title + " shows airborne pose after jumping from roof")
	for frame in 120:
		if p.grounded:
			break
		p.advance({}, -1, platforms)
		motion.advance(p)
	check(p.grounded and p.y == -60, title + " lands again on roof")
	p.advance({"axis": -1}, -1, platforms)
	motion.advance(p)
	check_landing(p, motion)
	check(anim(motion).begins_with("run"), title + " resumes run after landing on roof")


func verify_walkoff(title: String, p, motion, platforms: Array) -> void:
	check(land_on_platform(p, motion, platforms), title + " starts grounded on roof")
	var fell := false
	for frame in 12:
		p.advance({"axis": 1}, 1, platforms)
		motion.advance(p)
		if not p.grounded:
			fell = true
			check(not anim(motion).begins_with("run"), title + " leaves run animation when walking off roof")
			break
	check(fell and p.x == 140 and p.y < 0, title + " drops at open right roof endpoint")
	for frame in 160:
		if p.grounded:
			break
		p.advance({"axis": 1}, 1, platforms)
		motion.advance(p)
	check(p.grounded and p.y == 0 and p.moving, title + " lands on main floor while moving")
	check_landing(p, motion)
	check(anim(motion).begins_with("run"), title + " plays run animation after landing on main floor")


func run() -> void:
	var platforms := [{"x_from": 80, "x_to": 140, "y": -60, "kind": "roof"}]
	var cases := [
		["xuanling", 0, true, XuanlingMotion.new()],
		["boxer", 1, false, BoxerMotion.new()],
		["naruto", 2, false, NarutoMotion.new()],
		["yanqiu", 3, false, YanqiuMotion.new()],
	]
	for entry in cases:
		var p := Fighter.new(110)
		p.select(int(entry[1]), bool(entry[2]))
		var motion = entry[3]
		verify_motion(String(entry[0]), p, motion, platforms)
		var edge := Fighter.new(137)
		edge.select(int(entry[1]), bool(entry[2]))
		verify_walkoff(String(entry[0]), edge, motion, platforms)

	var robot := Fighter.new(110)
	robot.select(0, false)
	robot.advance({"jump": true}, 1, platforms)
	for frame in 120:
		if robot.grounded:
			break
		robot.advance({}, 1, platforms)
	check(robot.grounded and robot.y == -60, "robot lands on roof")
	robot.advance({"axis": 1}, 1, platforms)
	check(robot.moving and robot.grounded, "robot moves on roof")
	check(Pixels.robot_frame(robot, 8) < 10, "robot uses run frames on roof")
	robot.advance({}, 1, platforms)
	check(Pixels.robot_frame(robot, 8) >= 30, "robot uses idle frames on roof")
	robot.advance({"jump": true}, 1, platforms)
	check(Pixels.robot_frame(robot, 8) >= 45, "robot uses airborne frames after leaving roof")

	print("PLATFORM_MOTION checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
