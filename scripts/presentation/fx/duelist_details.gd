extends RefCounted
## 玄一与青崖共用的扇刃、花瓣和剑芒。



static func jade_shard(c: CanvasItem, base: Vector2, tip: Vector2, w: float, opacity: float) -> void:
	var normal := (tip - base).normalized().orthogonal() * w
	var ridge := base.lerp(tip, 0.28)
	c.draw_colored_polygon(PackedVector2Array([base, ridge+normal, tip, ridge-normal]), Color(0.08,0.41,0.93,opacity*0.8))
	c.draw_colored_polygon(PackedVector2Array([base, ridge+normal, tip]), Color(0.26,0.93,1.0,opacity))
	c.draw_line(ridge, tip, Color(0.87,1.0,1.0,opacity), 0.8)


static func ground_crests(c: CanvasItem, bounds: Rect2, face: float, warm: bool, u: float, alpha: float) -> void:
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
			rose_glint(c, tip, 2.0, alpha*power)
		else:
			jade_shard(c, base, tip, 3.1, alpha*power)
			jade_shard(c, base-Vector2(face*5,0), base.lerp(tip,0.64), 1.6, alpha*power)
		c.draw_line(base, tip, Color(hue, alpha*power*0.75), 0.7)


static func formation_trim(c: CanvasItem, bounds: Rect2, face: float, warm: bool, t: float, alpha: float) -> void:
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
				jade_shard(c,pos-dir*6,pos+dir*6,1.8,strength)
				c.draw_line(pos-Vector2.UP*2,pos+Vector2.UP*2,Color(hue,strength),0.8)


# Small, two-tone petals. Their phase follows animation age so hit-stop also freezes them.
static func _rose_petal(c: CanvasItem, pos: Vector2, axis: Vector2, alpha: float) -> void:
	var wing := axis.orthogonal() * 0.46
	var left := pos - axis
	var tip := pos + axis
	c.draw_colored_polygon(PackedVector2Array([left, pos + wing, tip, pos - wing]), Color(0.65, 0.025, 0.20, alpha))
	c.draw_colored_polygon(PackedVector2Array([left, pos + wing, tip]), Color(1.0, 0.29, 0.43, alpha))
	c.draw_line(pos + wing, tip, Color(1.0, 0.79, 0.44, alpha), 0.65)


static func rose_glint(c: CanvasItem, pos: Vector2, radius: float, alpha: float) -> void:
	c.draw_circle(pos, radius * 0.78, Color(1.0, 0.36, 0.14, 0.22 * alpha))
	var gold := Color(1.0, 0.86, 0.5, alpha)
	c.draw_line(pos - Vector2.UP * radius, pos + Vector2.UP * radius, gold, 0.85)
	c.draw_line(pos - Vector2.RIGHT * radius * 0.65, pos + Vector2.RIGHT * radius * 0.65, gold, 0.75)
	c.draw_circle(pos, 0.75, Color(1.0, 1.0, 0.87, alpha))


static func rose_flourish(c: CanvasItem, feet: Vector2, face: float, box: Rect2,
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
			rose_glint(c, pos, 1.6 + absf(cos(seed + t*4)), opacity)
		else:
			var axis := Vector2.from_angle(seed + u*4) * mirror
			_rose_petal(c, pos, axis * (2.1 + 0.7*cos(seed)), opacity)


static func rose_burst(c: CanvasItem, at: Vector2, side: float, age: int, move: int) -> void:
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
			rose_glint(c, pos + axis.orthogonal()*3.2, 2.2, fade)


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


static func gilt_fan(c: CanvasItem, feet: Vector2, face: float, bounds: Rect2, age: int, opacity: float, reduced: bool, motion) -> void:
	if age < 0 or age > 10 or bounds.size.x < 45.0 or bounds.size.y < 24.0:
		return
	# The fan's gilding is a surface highlight, not a second fan projected
	# in front of the actor. Follow the same grip and facing as the weapon.
	var pose: Dictionary = motion.current
	if not pose.has("hand") or pose.get("fan", "open") != "open":
		return
	var mirror := Vector2(face, 1)
	var local_grip := Vector2(pose.hand[0], pose.hand[1]) - Vector2(motion.anchor)
	var grip := (feet + Vector2(motion.visual_offset) + local_grip * mirror * float(motion.pose_scale)).round()
	var angle := deg_to_rad(float(pose.angle))
	var width := float(pose.get("fan_width", 1.0))
	var flare := smoothstep(0.0, 3.0, age)
	var fade := opacity * (1.0 - smoothstep(5.0, 9.0, age))
	var rim := 30.0 * 0.46
	var ribs := 6 if reduced else 10
	var last := Vector2.ZERO
	for i in range(ribs + 1):
		var a := lerpf(-0.91, 0.91, float(i) / ribs)
		var ray := (Vector2.from_angle(a) * Vector2(1.0, width)).rotated(angle) * mirror
		var point := grip + ray * (rim + 3.4 * flare)
		if i > 0:
			c.draw_line(last, point, Color(0.98, 0.23, 0.09, fade * 0.55), 1.65)
			c.draw_line(last, point, Color(1.0, 0.94, 0.64, fade * 0.80), 0.8)
		if flare > 0.0 and i % 2 == 0:
			c.draw_line(grip + ray * 10.0, point, Color(1.0, 0.78, 0.29, fade * flare * 0.55), 0.65)
		if not reduced and i == int(lerpf(0.23, 0.88, flare) * ribs):
			rose_glint(c, point, 1.6, fade)
		last = point
	# Reach the forward edge of the fan before emitting. The simulation's
	# active frames, hit stop and number of contacts remain unchanged.
	var edge := grip + Vector2.from_angle(angle) * mirror * rim
	for wave in range(3):
		var tick := age - 2 - 2 * wave
		if tick < 0 or tick > 4:
			continue
		var u := tick / 4.0
		var strength := opacity * (1.0 - smoothstep(0.80, 1.08, u))
		for lane in range(-1, 2):
			var x := lerpf(37.0, 68.0, u) - absf(lane) * (1.5 + 2.0 * u)
			var flight := feet + Vector2(face * x, -31 + lane * (5.0 + 6.5 * u))
			var pos := (edge + Vector2(0, lane * 3.6)).lerp(flight, smoothstep(0.0, 0.75, u))
			pos = pos.clamp(bounds.position + Vector2(5, 3), bounds.end - Vector2(5, 3))
			var axis := Vector2.from_angle(lane * 0.19) * mirror * (1.0 - 0.07 * wave)
			_fan_knife(c, pos, axis, strength, sin(tick * 1.5 + wave + lane))


static func blood_petal(c: CanvasItem, pos: Vector2, axis: Vector2, alpha: float, tilt: float) -> void:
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
