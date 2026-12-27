extends RefCounted
## Yanqiu's arrival sheet has its own drawings and clock. Only the loose
## brush and the crane share painted textures with her stage repertoire.
const Ink = preload("res://scripts/presentation/fx/ink.gd")
const START := [0, 7, 14, 22, 30, 38, 43, 50, 58, 68, 74, 82, 89, 99, 109, 121]
const BRUSH := Vector2(64, 41)
const NIB := Vector2(.5, 18.5)

# Local tick, tip relative to the feet, unwrapped shaft angle in degrees.
# The tip meets the extended fingers on drawings 3, 5–8, 11 and 12.
const KEYS := [
	Vector4(0, -37, -13, 24), Vector4(8, -42, -8, 42),
	Vector4(13, -45, -40, 100), Vector4(18, -9, -74, 219),
	Vector4(22, 34, -55, 351), Vector4(27, 22, -10, 425),
	Vector4(28, 22, -9, 424),
	Vector4(32, 31, -2, 403), Vector4(36, 40, -18, 423),
	Vector4(41, 23, -54, 478), Vector4(46, 21, -50, 490),
	Vector4(53, 23, -52, 501), Vector4(60, 24, -42, 508),
	Vector4(65, 35, -39, 488), Vector4(70, 46, -31, 443),
	Vector4(76, 43, -18, 397), Vector4(83, 26, -2, 408),
	Vector4(87, 27, -2, 421), Vector4(91, 34, -7, 433),
	Vector4(94, 36, -7, 432), Vector4(99, 44, -21, 391),
	Vector4(105, 24, -63, 302), Vector4(109, -14, -70, 215),
	Vector4(113, -39, -48, 140), Vector4(117, -44, -20, 67),
	Vector4(124, -37, -13, 24),
]


static func cel(t:int) -> int:
	return clampi(START.bsearch(t, false) - 1, 0, 15)


static func offset(t:int) -> Vector2:
	# The back foot compresses before takeoff. Keep the same landing
	# mark through the puddle, then take the weight back on the rear foot.
	var flight := clampf((t - 41.) / 38., 0., 1.)
	var x := 2. - 3. * smoothstep(19., 31., t) + 9. * flight - 6. * smoothstep(96., 105., t)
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
	var settle := 1. - smoothstep(0., 8., t) + smoothstep(117., 124., t)
	var point := Vector2(k.y, k.z).lerp(idle, settle)
	return Vector3(point.x, minf(-1.5, point.y), deg_to_rad(k.w))


static func _crane(c:Node2D, mark:Vector2, side:int, t:int) -> void:
	# The tail begins at her raised fingers. Once released, the bird has
	# its own trajectory in stage space, independent of her descent.
	var u := clampf((t - 51.) / 38., 0., 1.)
	var bird := Vector2(24., -72.).bezier_interpolate(Vector2(62., -95.), Vector2(94., -88.), Vector2(124., -77.), u)
	var spread := smoothstep(51., 60., t)
	var fade := spread * (1. - smoothstep(74., 89., t))
	var wings:int = [0, 1, 2, 3, 3, 2, 1, 0][(t - 51) / 3 % 8]
	var width := 13. + 44. * spread - 15. * smoothstep(66., 87., t)
	Ink.stamp(c, 8 + wings, mark + bird * Vector2(side, 1), Vector2(width, width * .74), side, fade, lerpf(-.35, .12, u))


static func _stroke(c:Node2D, mark:Vector2, side:int, tip:Vector2, t:int) -> void:
	# Both strokes start on fixed stage marks and end at the moving nib.
	var down := t >= 70
	var start := Vector2(49., -50.) if down else Vector2(28., -2.)
	var alpha := smoothstep(32., 40., t) * (1. - smoothstep(44., 56., t))
	if down:
		alpha = smoothstep(70., 79., t) * (1. - smoothstep(82., 90., t))
	var length := tip.distance_to(start)
	var angle := (tip - start).angle() + (.32 if down else .22)
	var size := Vector2(length, length * (.68 if down else .46))
	var center := tip - (size * Vector2(.46, -.13)).rotated(angle)
	Ink.stamp(c, 1, mark + center * Vector2(side, 1), size, side, .79 * alpha, angle)


static func draw(canvas:Node2D, p, pose, t:int, frame:int, behind:bool, quiet:bool) -> void:
	if canvas.debug_suppress_weapons or t < 0 or t >= 132:
		return
	# Cross behind the hair on both passes. Restore the idle layer order
	# when the brush settles at her shoulder.
	var paint_brush := behind == (frame in [1, 2] or (t >= 103 and t < 121))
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
		if t > 27 and t < 54:
			var dip := smoothstep(27., 32., t) * (1. - smoothstep(35., 54., t))
			Ink.stamp(canvas, 13, mark + Vector2(28. * side, -2.), Vector2(30., 9.), side, dip)
		if (t > 32 and t < 56) or (t > 70 and t < 90):
			_stroke(canvas, mark, side, tip + shift, t)
		if t > 51 and t < 89:
			_crane(canvas, mark, side, t)
		if t > 80 and t < 108:
			var pool := smoothstep(80., 88., t) * (1. - smoothstep(91., 108., t))
			var width := lerpf(12., 52., smoothstep(80., 100., t))
			Ink.stamp(canvas, 13, mark + Vector2(33. * side, -2.5), Vector2(width, 14.), side, .92 * pool)
	if paint_brush:
		Ink.stamp(canvas, 15, feet + (tip - NIB.rotated(brush.z)) * axis, BRUSH, side, 1., brush.z)
