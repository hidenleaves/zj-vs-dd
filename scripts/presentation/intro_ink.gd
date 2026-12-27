extends RefCounted
## Yanqiu's arrival sheet has its own drawings and clock. Only the loose
## brush and the crane share painted textures with her stage repertoire.
const Ink = preload("res://scripts/presentation/fx/ink.gd")
# The first 16 drawings remain intact. New lifts, fingertip rotations and
# windblown ribbons are exposed between them. The last row bridges both
# deep crouches to the standing poses without teleporting the shoulder.
const START := [0,5,9,13,17,20,23,26,29,32,35,38,41,44,47,51,55,59,63,67,71,74,77,80,83,86,89,92,95,98,102,106,110,115,120,125]
const FRAMES := [0,16,1,17,2,18,19,3,20,4,32,33,21,22,5,6,23,7,24,25,8,9,26,10,27,28,11,29,12,34,35,30,13,31,14,15]
const BRUSH := Vector2(64, 41)
const NIB := Vector2(.5, 18.5)
const BIRTH := 53

# Facing-local nib coordinates in the athlete's moving frame. Opening flick,
# wrist brake, pressure at floor level, upward hook and a slower return.
const KEYS := [
	Vector4(0, -37, -13, 24), Vector4(7, -40, -18, 31),
	Vector4(11, -41, -42, 76), Vector4(15, -20, -66, 149),
	Vector4(18, 9, -65, 226), Vector4(21, 27, -37, 329),
	Vector4(24, 24, -20, 367), Vector4(28, 22, -10, 386),
	Vector4(31, 25, -2, 412), Vector4(34, 27, -2, 426),
	Vector4(36, 26, -11, 446), Vector4(39, 23, -29, 466),
	Vector4(42, 21, -41, 483), Vector4(46, 21, -50, 496),
	Vector4(49, 23, -53, 499), Vector4(53, 23, -52, 495),
	Vector4(57, 26, -51, 497), Vector4(61, 22, -48, 501),
	Vector4(65, 26, -44, 482), Vector4(68, 24, -40, 463),
	Vector4(72, 24, -40, 456), Vector4(75, 23, -37, 444),
	Vector4(78, 24, -26, 419), Vector4(81, 23, -19, 406),
	Vector4(84, 26, -4, 411), Vector4(88, 25, -2, 424),
	Vector4(92, 24, -3, 428), Vector4(96, 34, -7, 436),
	Vector4(100, 35, -12, 417), Vector4(104, 29, -20, 395),
	Vector4(108, 24, -25, 388), Vector4(111, 28, -50, 326),
	Vector4(114, 9, -67, 259), Vector4(117, -20, -66, 180),
	Vector4(120, -35, -46, 92), Vector4(124, -37, -13, 24),
]


static func cel(t:int) -> int:
	return FRAMES[clampi(START.bsearch(t, false) - 1, 0, FRAMES.size()-1)]


static func offset(t:int) -> Vector2:
	var flight := clampf((t - 42.) / 41., 0., 1.)
	var x := 2. - 3. * smoothstep(19., 31., t) + 9. * flight - 6. * smoothstep(96., 108., t)
	return Vector2(roundf(x), roundf(-104. * flight * (1. - flight)))


static func _brush(t:int, idle_time:int) -> Vector3:
	var idle := Vector2(-30., -30. + 3. * sin(idle_time * .09)) + NIB.rotated(.42)
	if t == 0 or t >= 124:
		return Vector3(idle.x, idle.y, .42)
	var i := 0
	while KEYS[i + 1].x < t:
		i += 1
	var a:Vector4 = KEYS[i]
	var b:Vector4 = KEYS[i + 1]
	var pre:Vector4 = KEYS[maxi(0, i - 1)]
	var post:Vector4 = KEYS[mini(i + 2, KEYS.size() - 1)]
	var u := (t - a.x) / (b.x - a.x)
	var k := a.cubic_interpolate_in_time(b, pre, post, u, b.x - a.x, pre.x - a.x, post.x - a.x)
	var settle := 1. - smoothstep(0., 8., t) + smoothstep(119., 124., t)
	var point := Vector2(k.y, k.z).lerp(idle, settle)
	return Vector3(point.x, minf(-1.5, point.y), deg_to_rad(k.w))


static func launch_point() -> Vector2:
	var nib := _brush(BIRTH, 0)
	return Vector2(nib.x, nib.y) + offset(BIRTH)


static func crane_centre(t:int) -> Vector2:
	var u := clampf((t - BIRTH) / 38., 0., 1.)
	# Glide out of the stroke tangentially, then gain altitude on the downbeat.
	return launch_point().bezier_interpolate(Vector2(56., -81.), Vector2(85., -93.), Vector2(118., -76.), u)


static func _crane(c:Node2D, mark:Vector2, side:int, t:int) -> void:
	var axis := Vector2(side, 1)
	var bird := crane_centre(t)
	var spread := smoothstep(BIRTH, BIRTH+11., t)
	var fade := smoothstep(BIRTH, BIRTH+6., t) * (1. - smoothstep(74., 91., t))
	var wings:int = [0, 1, 2, 3, 3, 2, 1, 0][(t - BIRTH) / 3 % 8]
	var width := 9. + 48. * spread - 15. * smoothstep(66., 88., t)
	# Pull the pale wing from the last wet curve. Dissolve the ink thread
	# once her fingers open, never after the bird has already flown away.
	var seed := launch_point()
	if t < BIRTH+16:
		var stem := bird-seed
		var ink := 1.-smoothstep(BIRTH+5., BIRTH+16., t)
		Ink.stamp(c, 0, mark+(seed+bird)*.5*axis, Vector2(stem.length()+9., 7.+8.*spread),
			side, .89*ink, stem.angle()+.15)
	Ink.stamp(c, 8+wings, mark+bird*axis, Vector2(width, width*.74), side, fade,
		lerpf(-.24, .10, smoothstep(BIRTH, 87., t)))


static func _stroke(c:Node2D, mark:Vector2, side:int, tip:Vector2, t:int) -> void:
	var down := t >= 73
	var start := Vector2(30., -64.) if down else Vector2(26., -2.)
	var alpha := smoothstep(34., 41., t) * (1. - smoothstep(BIRTH, BIRTH+10., t))
	if down:
		alpha = smoothstep(73., 80., t) * (1. - smoothstep(83., 92., t))
	elif t>=BIRTH:
		tip = launch_point()
	var length := tip.distance_to(start)
	if length<1.: return
	# The trimmed brush art runs from (.04,.82) to (.95,.18). Solve the
	# texture's diagonal against both endpoints instead of aligning its box.
	var aspect := .56 if down else .42
	var angle := (tip-start).angle() + atan2(.64*aspect, .91)
	var size := Vector2(1., aspect)*length/Vector2(.91, .64*aspect).length()
	var center := (start+tip)*.5
	Ink.stamp(c, 1, mark+center*Vector2(side, 1), size, side, .82*alpha, angle)


static func draw(canvas:Node2D, p, pose, t:int, frame:int, behind:bool, quiet:bool) -> void:
	if canvas.debug_suppress_weapons or t < 0 or t >= 132:
		return
	# Cross behind the hair on both passes. Restore the idle layer order
	# when the brush settles at her shoulder.
	var paint_brush := behind == (t < 20 or (t >= 110 and t < 124))
	if not paint_brush and (not behind or quiet):
		return
	var side:int = p.face
	var axis := Vector2(side, 1)
	var feet := Vector2(p.x, 280. + p.y)
	var brush := _brush(t, pose.time)
	var tip := Vector2(brush.x, brush.y)
	# The new drawing is two pixels farther back than the battle stance.
	# Keep the hovering nib continuous while the fingers are away from it.
	var carry := 1. - smoothstep(0., 7., t) + smoothstep(115., 124., t)
	tip.x -= 2. * carry
	if behind and not quiet:
		var shift := offset(t)
		var mark := feet - shift * axis
		if t < 9 or t > 117:
			var rest := 1. - smoothstep(0., 9., t) + smoothstep(117., 124., t)
			Ink.stamp(canvas, 13, feet - Vector2((30. + 2. * carry) * side, 0.), Vector2(15. + 4. * sin(pose.time * .1), 7.), side, .48 * rest)
		if t > 29 and t < 53:
			var dip := smoothstep(29., 32., t) * (1. - smoothstep(35., 53., t))
			Ink.stamp(canvas, 13, mark + Vector2(26. * side, -2.), Vector2(30., 9.), side, dip)
		if (t > 34 and t < BIRTH+10) or (t > 73 and t < 92):
			_stroke(canvas, mark, side, tip + shift, t)
		if t >= BIRTH and t < 91:
			_crane(canvas, mark, side, t)
		if t > 83 and t < 111:
			var pool := smoothstep(83., 88., t) * (1. - smoothstep(96., 111., t))
			var width := lerpf(12., 52., smoothstep(83., 104., t))
			Ink.stamp(canvas, 13, mark + Vector2(33. * side, -2.5), Vector2(width, 14.), side, .92 * pool)
	if paint_brush:
		Ink.stamp(canvas, 15, feet + (tip - NIB.rotated(brush.z)) * axis, BRUSH, side, 1., brush.z)
