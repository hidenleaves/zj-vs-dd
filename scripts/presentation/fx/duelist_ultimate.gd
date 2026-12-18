extends RefCounted
## 血月扇阵与青金剑阵。

const Atlas = preload("res://scripts/presentation/fx/atlas_effects.gd")
const Detail = preload("res://scripts/presentation/fx/duelist_details.gd")
const Draw = preload("res://scripts/presentation/fx/primitives.gd")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const WHITE := Color("fffbe7")


static func _silk(c: CanvasItem, pivot: Vector2, t: float, phase: float, a: float, face: float) -> void:
	var spread := smoothstep(-6,12,t)
	var rise := smoothstep(3.1,4.0,phase)
	var r := (94.0 + 14*rise + 5*sin(t*0.19))*spread
	if r < 13:
		return
	var gold := Color("ffca70")
	var angle := 1.32*spread
	var lean := face*(0.36*(1-spread)+0.055*sin(t*0.18))
	Draw.halo(c,pivot+Vector2.UP*r*0.56,Vector2(172,132),Color("ff0840"),a*0.64)
	# Sixteen pleats with gilt ribs, shaded silk and a scalloped inlay.
	for i in 16:
		var l := Vector2.UP.rotated(lean+angle*(i/8.0-1))
		var h := Vector2.UP.rotated(lean+angle*((i+1)/8.0-1))
		var m := (l+h)*0.5
		var ink := Color("760d31") if i%2 else Color("b11034")
		var sweep := 0.5-0.5*face*cos(PI*phase)
		var shine := exp(-pow((i/15.0-sweep)*5.0,2))
		if shine > 0.08:
			Draw.halo(c,pivot+m*r*0.81,Vector2(24,24),gold,a*shine*0.53)
			c.draw_line(pivot+m*r*0.28,pivot+m*r*0.86,Color(WHITE,a*shine),1.05,true)
		Draw.facet(c,[pivot+l*r*0.19,pivot+l*r,pivot+h*r,pivot+h*r*0.19],ink,a*0.91)
		Draw.facet(c,[pivot+l*r*0.24,pivot+l*r*0.96,pivot+m*r*0.87],Color("ff4e33"),a*(0.23+0.44*shine))
		Draw.facet(c,[pivot+l*r*0.96,pivot+m*r*0.82,pivot+h*r*0.96],Color("420b2b"),a*0.86)
		c.draw_polyline([pivot+l*r*0.96,pivot+m*r*0.82,pivot+h*r*0.96],Color(gold,a*0.8),0.65,true)
		c.draw_line(pivot+l*r,pivot+h*r,Color(gold,a),1.2,true)
		c.draw_line(pivot+l*r*0.18,pivot+l*r,Color(gold,a*(0.44+0.52*shine)),0.85,true)
		c.draw_line(pivot+m*r*0.36,pivot+m*r*0.75,Color("ff8753",a*shine),0.8,true)
		Draw.sparkle(c,pivot+m*r*0.92,1.3+2.3*shine,gold,a)
		if i%2 == 0:
			Draw.sparkle(c,pivot+l*r,2.0+6*shine,gold,a)
		if i==15:
			c.draw_line(pivot,pivot+h*r,Color(gold,a),1.4,true)
	for ratio in [0.24,0.29,0.79,1.06]:
		c.draw_arc(pivot,r*float(ratio),lean-PI/2-angle,lean-PI/2+angle,64,Color(gold,a*0.68),0.8,true)
	Draw.halo(c,pivot,Vector2(62,56),Color("ff5620"),a)
	Draw.halo(c,pivot,Vector2(32,24),WHITE,a*0.91)


static func _jian(c: CanvasItem, tip: Vector2, height: float, a: float, wave: float) -> void:
	var blue := Color("36faff")
	var gold := Color("ffe295")
	var w := height*0.038
	var u := Vector2.UP*height
	var v := Vector2.RIGHT*w
	var guard := tip+u*0.75
	Draw.halo(c,tip+u*0.5,Vector2(w*8,height*0.87),Color("00cfff"),a*0.78)
	for side in [-1.0,1.0]:
		var edge: Vector2 = v*side
		var bevel := tip+u*0.14+edge*0.76
		Draw.facet(c,[tip,bevel,guard+edge,guard],Color("1880bc") if side < 0 else Color("baffff"),a)
		c.draw_polyline([tip,bevel,guard+edge],Color(blue,a),1.25,true)
		var wing := guard+edge*2.6+u*0.045
		Draw.facet(c,[guard-u*0.065,wing-u*0.024,wing,guard+u*0.022],Color("137394"),a)
		c.draw_polyline([guard-u*0.065,wing,guard+u*0.022],Color(gold,a),0.95,true)
		c.draw_line(guard+edge*0.28,tip+u*0.93+edge*0.28,Color(blue,a),1.2,true)
	c.draw_line(tip,guard,Color(WHITE,a),1.1,true)
	Draw.facet(c,[tip+u,tip+u*0.94+v*0.7,tip+u*0.88,tip+u*0.94-v*0.7],gold,a)
	Draw.sparkle(c,guard,w*2.2,blue,a)
	Draw.sparkle(c,tip+u*(0.68-0.62*wave),w*1.8,blue,a)


static func _sword_gate(c: CanvasItem, pivot: Vector2, t: float, phase: float, a: float, face: float) -> void:
	var jade := Color("73fff2")
	var center := pivot+Vector2.UP*62
	var bloom := smoothstep(-8,7,t)
	Draw.halo(c,center,Vector2(205,148),Color("022545"),a*0.97)
	Draw.halo(c,center,Vector2(145,112),Color("0189a9"),a*0.76)
	for i in 12:
		var theta := i*TAU/12 + t*0.014*face
		c.draw_arc(center,87*bloom,theta,theta+0.46,14,Color(jade,a*0.57),1.0,true)
		c.draw_arc(center,83*bloom,theta,theta+0.51,14,Color("ffd382",a*0.66),0.72,true)
		var n := Vector2.from_angle(theta)
		var q := center+n*87*bloom
		c.draw_line(q-n*7,q+n*3,Color(jade,a),1,true)
		if i%3==0:
			Draw.sparkle(c,q,6,jade,a)
	for i in 7:
		var k := i-3
		var fall := smoothstep(-0.64+absi(k),0.02+absi(k),phase)
		if fall <= 0:
			continue
		var x := k*32.0*face
		var h := 144.0-absi(k)*25+sin(t*0.24+k)*3
		var charge := smoothstep(3.12,3.87,phase)*(1.0-smoothstep(3.87,4.03,phase))
		var tip := pivot+Vector2(x,-(1-fall)*82-4-charge*(22-absi(k)*4))
		var flare := 1.0-smoothstep(0.0,0.58,minf(absf(phase-absi(k)),absf(phase-4.0)))
		Draw.halo(c,tip+Vector2.UP*h*0.42,Vector2(15,h),WHITE,a*flare*0.64)
		Draw.sparkle(c,tip,1.0+11.0*flare,jade,a*flare)
		Draw.halo(c,tip+Vector2.UP*90,Vector2(12,148),jade,a*(1-fall*0.8))
		_jian(c,tip,h,a*fall,fposmod(t/16.0+k*0.24,1))
		Draw.halo(c,tip,Vector2(34,8),jade,a*fall)


static func _ultimate_stage(c: CanvasItem, warm: bool, feet: Vector2, face: float, spec: Dictionary, age: int, reduced: bool) -> void:
	var t := float(age-int(spec.start))
	var fade := 1.0-smoothstep(float(spec.active)-3,float(spec.end)-float(spec.start),t)
	var a := smoothstep(-11,2,t)*fade*(0.54 if reduced else 1.0)
	if a < 0.001:
		return
	var pivot := feet+Vector2(face*float(spec.reach)*0.5,-3)
	var hue := Color("ff3944") if warm else Color("40ffff")
	var gold := Color("ffda88")
	var beat := fposmod(maxf(t,0),float(spec.interval))/float(spec.interval)
	var finish := float((int(spec.hits)-1)*int(spec.interval))
	var peak := smoothstep(finish-4,finish,t)*(1-smoothstep(finish,finish+10,t))
	if not warm:
		c.draw_rect(Rect2(-640,-360,1920,1080),Color("031937",a*0.69))
	Draw.halo(c,pivot,Vector2(212,46),hue,a*0.67)
	Draw.halo(c,feet,Vector2(65,18),hue,a*0.67)
	var radius := 124.0*smoothstep(-10,2,t)
	c.draw_set_transform(pivot,0,Vector2(1,0.16))
	for i in 8:
		var theta := i*PI/4+t*0.039*face
		c.draw_arc(Vector2.ZERO,radius,theta,theta+0.72,24,Color(gold,a*0.88),1.7,true)
		c.draw_arc(Vector2.ZERO,radius*0.94,theta,theta+0.78,24,Color(hue,a),2,true)
	c.draw_set_transform(Vector2.ZERO)
	var body := a*(1-smoothstep(float(spec.active)-6,float(spec.active)+5,t))
	if body > 0:
		if warm:
			_silk(c,pivot,t,t/float(spec.interval),body,face)
		else:
			_sword_gate(c,pivot,t,t/float(spec.interval),body,face)
	if reduced:
		return
	# Flowing trails taper into fine tips. Keep the upper sky clear.
	for j in 2:
		var prev := pivot
		for i in 49:
			var u := i/48.0
			var phase := u*4.7+t*0.13+j*PI
			var q := pivot+Vector2(face*(u-0.5)*260,-28-36*sin(phase)-u*46-peak*24*u)
			var weight := sin(u*PI)
			if i>0:
				c.draw_line(prev,q,Color(hue,a*weight*0.28),6*weight+0.01,true)
				c.draw_line(prev,q,Color(gold if warm else WHITE,a*weight),1.55*weight+0.01,true)
			prev=q
	for i in 52:
		var u := fposmod(i*0.618+t*(0.012+0.003*(i%4)),1)
		var theta := i*2.4+t*0.055
		var pos := pivot+Vector2(face*sin(theta)*(74+i%70+u*42),10-u*(98+i%5*17))
		var light := a*sin(u*PI)
		if i%3==0:
			Draw.sparkle(c,pos,1.5+3*pow(cos(theta),4),gold,light)
		elif warm:
			Detail.blood_petal(c,pos,Vector2.from_angle(theta+u*5)*(1.8+i%4),light,theta)
		else:
			c.draw_line(pos,pos+Vector2.UP*(2+i%9),Color(gold if i%5==0 else hue,light),0.9,true)
	if t >= 0 and t < float(spec.active):
		Draw.halo(c,pivot,Vector2(96,26),WHITE,body*0.46*(1-beat))
	if peak>0:
		Draw.halo(c,pivot+Vector2.UP*32,Vector2(162,100),hue,peak*0.46)
		for i in 23:
			var d := Vector2.UP.rotated((i-11)*0.123)
			var dist := (t-finish+5)*(6+i%6)
			var pos := pivot+d*dist
			c.draw_line(pos-d*23,pos,Color(gold if warm else WHITE,peak*0.72),1,true)
			Draw.sparkle(c,pos,2+i%4,hue,peak)


static func character_ultimate(c: CanvasItem,p,motion,reduced:bool) -> void:
	if p.kind not in [4,5] or p.state!=p.State.ATTACK or p.move!=5 or motion==null:
		return
	var spec: Dictionary = p.moves[5]
	var age := int(p.age)
	var start := int(spec.start)
	var active_end := start + int(spec.active)
	var end := int(spec.end)
	var feet := Vector2(Motion.pose_x(p), 280 + p.y)
	var face := float(motion.facing)
	var opacity := 0.78 if reduced else 1.0
	var damage_bounds := Atlas.attack_bounds(p)
	_ultimate_stage(c,p.kind==4,feet,face,spec,age,reduced)
	if age < start:
		var startup_u := clampf(float(age - 1) / maxf(1.0, float(start - 1)), 0.0, 1.0)
		var warning_opacity := opacity * lerpf(0.24, 0.58, startup_u) * (1.0-smoothstep(0.72,1.0,startup_u))
		if p.kind == 4:
			Atlas.supplied_effect(
				c,
				motion,
				&"cast_ring",
				0.04 + 0.38 * startup_u,
				feet,
				face,
				warning_opacity,
				Vector2(0, -24),
				Rect2(),
				lerpf(0.82, 0.94, startup_u)
			)
		else:
			Atlas.supplied_effect(
				c,
				motion,
				&"cast_mark",
				0.04 + 0.38 * startup_u,
				feet,
				face,
				warning_opacity,
				Vector2(0, -34),
				Rect2(),
				lerpf(0.82, 0.94, startup_u)
			)
		return
	if age >= active_end:
		return

	var active_u := clampf(float(age - start + 1) / maxf(1.0, float(active_end - start)), 0.0, 1.0)
	var interval := maxi(1, int(spec.get("interval", 6)))
	var pulse_delay := fposmod(float(age - start), float(interval)) / float(interval)
	var pulse := 1.0 - 0.20 * pulse_delay
	if p.kind == 4:
		var blade_lanes := [
			[0.02, 0.22, 0.14, 0.60],
			[0.24, 0.46, 0.25, 0.48],
			[0.47, 0.68, 0.36, 0.54],
			[0.69, 0.96, 0.11, 0.44],
		]
		var blades_visible := active_u >= 0.06 and active_u <= 0.96
		if blades_visible:
			for index in blade_lanes.size():
				var lane: Array = blade_lanes[index] as Array
				var flow := fposmod(active_u * 1.72 + index * 0.23, 1.0)
				var blade_opacity := pow(sin(flow * PI), 0.78)
				if blade_opacity <= 0.04:
					continue
				var lane_bounds := Atlas.band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				Atlas.supplied_effect(
					c,
					motion,
					&"fan_arc",
					clampf(0.10 + float(lane[2]) + flow * 0.68, 0.0, 0.98),
					feet,
					face,
					opacity * blade_opacity * float(lane[3]) * (0.72 + 0.28 * pulse),
					Vector2.ZERO,
					lane_bounds,
					1.0,
					1.0,
					"bottom",
					false
				)
	else:
		var qi_lanes := [
			[0.61, 0.76, 0.10, 0.56],
			[0.75, 0.94, 0.30, 0.46],
		]
		var qi_visible := active_u >= 0.22 and active_u <= 0.94
		if qi_visible:
			for index in qi_lanes.size():
				var lane: Array = qi_lanes[index] as Array
				var flow := fposmod(active_u * 1.86 + index * 0.31, 1.0)
				var qi_opacity := pow(sin(flow * PI), 0.72)
				if qi_opacity <= 0.04:
					continue
				var qi_bounds := Atlas.band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				Atlas.supplied_effect(
					c,
					motion,
					&"ranged_sword_qi",
					clampf(0.12 + float(lane[2]) + flow * 0.70, 0.0, 0.98),
					feet,
					face,
					opacity * qi_opacity * float(lane[3]) * (0.72 + 0.28 * pulse),
					Vector2.ZERO,
					qi_bounds,
					1.0,
					1.0,
					"bottom",
					false
				)
		var ground_lanes := [
			[0.20, 0.36, 0.10, 0.48],
			[0.61, 0.82, 0.34, 0.42],
		]
		var ground_visible := active_u >= 0.18 and active_u <= 0.90
		if ground_visible:
			for index in ground_lanes.size():
				var lane: Array = ground_lanes[index] as Array
				var flow := fposmod(active_u * 1.58 + index * 0.41, 1.0)
				var burst_opacity := pow(sin(flow * PI), 0.82)
				if burst_opacity <= 0.04:
					continue
				var burst_bounds := Atlas.band_bounds(
					damage_bounds,
					face,
					float(lane[0]),
					float(lane[1])
				)
				Atlas.supplied_effect(
					c,
					motion,
					&"step_impact",
					clampf(0.08 + float(lane[2]) + flow * 0.74, 0.0, 0.98),
					feet,
					face,
					opacity * burst_opacity * float(lane[3]) * (0.70 + 0.30 * pulse),
					Vector2.ZERO,
					burst_bounds,
					1.0,
					1.0,
					"bottom",
					false
				)
	if not reduced:
		Detail.formation_trim(c, damage_bounds, face, p.kind == 4, active_u, opacity)
