extends RefCounted
## 折扇飞行时的前后景花瓣。

const Detail = preload("res://scripts/presentation/fx/duelist_details.gd")


static func flying_fan_petals(c: CanvasItem, path: Array[Vector2], spin: float, flight: Dictionary) -> void:
	var center := path[0]
	var face := float(flight.face)
	var tick := int(flight.ticks)
	var back := int(flight.back)
	var fade := 1.0 - smoothstep(24.0, 32.0, float(back))
	# Two silk threads peel off opposite ribs, following the actual return arc.
	for side in [-1.0, 1.0]:
		var prev: Vector2 = center + Vector2.from_angle(spin + 1.1 * face) * side * 10.0
		for j in range(1, mini(7, path.size())):
			var u := 1.0 - j / 7.0
			var at: Vector2 = path[j] + Vector2.from_angle(spin + (1.1 - 0.54*j)*face) * side * (10.0 + j)
			c.draw_line(prev, at, Color(0.68,0.01,0.12,0.50*u*fade), 3.5*u)
			c.draw_line(prev, at, Color(1.0,0.32,0.26,0.85*u*fade), 1.0)
			prev = at
	# Seed by emission tick, so individual petals tumble and drift independently.
	for age in path.size():
		var born := tick - age
		var life := age / 11.0
		for lane in 2:
			var seed := born * 2.39996 + lane * 3.42
			var theta := born * 0.54 * face + lane * PI + 0.48 * sin(seed)
			var radial := Vector2.from_angle(theta)
			var pos := path[age] + radial * (13.0 + life * (9.0 + 6.0*cos(seed)))
			pos += Vector2(-radial.y,radial.x) * face * age * 1.5
			pos.y += life * life * 12.0
			if pos.distance_squared_to(center) < 115.0:
				continue
			var strength := fade * (1.0 - smoothstep(0.32,1.0,life))
			var axis := Vector2.from_angle(theta + age*(0.26 + 0.16*sin(seed)))
			Detail.blood_petal(c, pos, axis*(3.1+1.1*sin(seed)), strength, seed + age*0.5)
			if (born + lane*2) % 5 == 0:
				Detail.rose_glint(c, pos + radial*4.0, 1.6, strength)
	# A brief bloom marks the change of direction on impact.
	if back >= 0 and back < 11 and back < path.size():
		var t := back / 11.0
		for i in 9:
			var axis := Vector2.from_angle(i*TAU/9.0 + face*t*0.55)
			var pos := path[back] + axis*(11.0 + (1.0-(1.0-t)*(1.0-t))*(19.0+6.0*sin(i*5.0)))
			Detail.blood_petal(c, pos, axis.rotated(t*2.2)*3.8, 1.0-t, i+t*4)
	for i in 2:
		var a := spin + i*PI
		c.draw_arc(center, 12.0, a - face*1.55, a, 12, Color(0.74,0.02,0.15,0.76*fade), 2.5)
		c.draw_arc(center, 12.5, a - face*0.9, a, 9, Color(1.0,0.84,0.44,fade), 1.0)


static func fan_foreground(c: CanvasItem, center: Vector2, spin: float, flight: Dictionary) -> void:
	var age := float(flight.ticks)
	var fade := 1.0 - smoothstep(24.0,32.0,float(flight.back))
	for i in 5:
		var phase := age*0.22 + i*TAU/5.0
		var angle := spin*0.64 + i*2.4
		var at := center + Vector2.from_angle(angle)*(10.0+6.0*cos(phase))
		var axis := Vector2.from_angle(angle + phase)*(3.2+0.9*sin(phase))
		Detail.blood_petal(c,at,axis,fade*(0.83+0.17*cos(phase)),phase)


# The fan itself is already gone. Only previously shed petals settle.
static func settle_fan_petals(c: CanvasItem, path: Array[Vector2], flight: Dictionary, elapsed: int) -> void:
	var t := elapsed/16.0
	for age in path.size():
		var born := int(flight.ticks) - 1 - age
		for lane in 2:
			var seed := born*2.39996 + lane*3.42
			var theta := born*0.54*float(flight.face) + lane*PI + 0.48*sin(seed)
			var radial := Vector2.from_angle(theta)
			var drift := age/11.0 + t
			var pos := path[age] + radial*(13.0 + drift*(9.0 + 6.0*cos(seed)))
			pos += Vector2(-radial.y,radial.x)*float(flight.face)*drift*16.5
			pos.y += drift*drift*19.0
			var strength := 1.0-smoothstep(0.32,1.0,drift)
			if strength > 0.0:
				Detail.blood_petal(c,pos,Vector2.from_angle(theta+drift*3.6)*(3.1+1.1*sin(seed)),strength,seed+drift*5.5)
