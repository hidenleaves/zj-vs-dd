extends RefCounted
## 玄玲的雷击放电路径和余辉。

const Draw = preload("res://scripts/presentation/fx/primitives.gd")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const ICE := Color("71f5ff")
const WHITE := Color("fffbe7")


# Displace successive midpoints in local space. The seed belongs to this
# discharge only, so hit stop holds the same forks and facing mirrors them.
static func _arc_path(rng:RandomNumberGenerator, a:Vector2, b:Vector2, offset:float, depth:int) -> PackedVector2Array:
	var pts := PackedVector2Array([a,b])
	for level in depth:
		var next := PackedVector2Array([a])
		for i in range(1,pts.size()):
			var d := pts[i]-pts[i-1]
			var mid := pts[i-1]+d*rng.randf_range(0.35,0.65)
			var sign_y := -1.0 if rng.randf()<0.5 else 1.0
			next.append(mid+d.orthogonal().normalized()*offset*sign_y*rng.randf_range(0.4,1.0))
			next.append(pts[i])
		pts=next
		offset*=0.52
	return pts


static func _arc_fork(c:CanvasItem, rng:RandomNumberGenerator, root:Vector2, end:Vector2, a:float, split:bool) -> void:
	var pts := _arc_path(rng,root,end,root.distance_to(end)*0.23,3)
	c.draw_polyline(pts,Color("5862ff",a*0.42),2.6,true)
	for i in range(1,pts.size()):
		var f := i/8.0
		c.draw_line(pts[i-1],pts[i],Color(ICE,a*(1-0.64*f)),1.6-f,true)
	if split:
		var v := end-root
		var twig := pts[4]+v.rotated(rng.randf_range(-1.1,1.1))*0.55
		c.draw_polyline(_arc_path(rng,pts[4],twig,v.length()*0.1,2),Color("bebaff",a*0.86),0.8,true)


static func fox_beam(c:CanvasItem,p,reduced:bool) -> void:
	var t := int(p.age)
	var face := float(p.face)
	var spec:Dictionary=p.moves[8]
	var dt := t-int(spec.start)
	var live := int(spec.active)
	if t<4 or dt>=live+6:
		return
	var mouth := Vector2(Motion.display_x(p.x,p.right_wall)+14*face,234+p.cast_y())
	var span := absf(float(p.x)+face*spec.reach-mouth.x)
	var rng := RandomNumberGenerator.new()
	var phase := 0 if reduced or dt<3 else 1
	rng.seed=7391+phase*919
	c.draw_set_transform(mouth,0,Vector2(face,1))
	if dt<0:
		var charge := smoothstep(3,spec.start,t)
		Draw.halo(c,Vector2.ZERO,Vector2(26,22),Color("595aff"),charge*0.86)
		if not reduced:
			rng.seed=761+t/2
			for i in 4:
				var pos := Vector2.from_angle(i*PI/2+rng.randf_range(-0.7,0.7))*(23-11*charge)
				_arc_fork(c,rng,Vector2.ZERO,pos,charge,false)
		Draw.sparkle(c,Vector2.ZERO,1+charge*6,ICE,charge)
		c.draw_set_transform(Vector2.ZERO)
		return

	var tail := smoothstep(live-1,live+6,dt)
	var strength := 0.53 if reduced else (1.0 if dt==0 or dt==3 else 0.72)
	var a := strength*(1-tail)
	var center := Vector2(span*0.5,0)
	Draw.halo(c,center,Vector2(span*0.85,56),Color("242261"),a*0.93)
	Draw.halo(c,center+Vector2(0,44),Vector2(span*0.67,15),Color("737aff"),a*0.47)
	var axis := PackedVector2Array([Vector2.ZERO])
	# A return stroke follows the same broad channel with different fine kinks.
	var knots := [Vector2(0.14,-7),Vector2(0.24,10),Vector2(0.41,-14),Vector2(0.49,-3),Vector2(0.58,-7),Vector2(0.68,9),Vector2(0.81,-2),Vector2(0.9,6),Vector2(1,0)]
	for k:Vector2 in knots:
		var q := Vector2(k.x*span,k.y*(0.6 if reduced else 1.0))
		var section := _arc_path(rng,axis[-1],q,6.6,3)
		axis.append_array(section.slice(1))
	if not reduced:
		for i in [6,14,20,28,32,42,48,56,62,68]:
			var pos := axis[i]
			var dir := -1.0 if pos.y<0 else 1.0
			var fork := pos+Vector2(rng.randf_range(-14,38),dir*rng.randf_range(13,33))
			fork.x=clampf(fork.x,0,span)
			_arc_fork(c,rng,pos,fork,a,i%4==0)
			Draw.halo(c,pos,Vector2(23,18),Color("578aff"),a*0.91)
	if dt<live:
		c.draw_polyline(axis,Color("4337ef",a*0.24),12,true)
		c.draw_polyline(axis,Color("547bff",a*0.56),5,true)
		c.draw_polyline(axis,Color(ICE,a*0.69),2.6,true)
		c.draw_polyline(axis,Color(WHITE,0.96 if not reduced else 0.78),1.06,true)
		if not reduced:
			for i in range(1,axis.size()):
				var w := rng.randf_range(0.65,2.1)*(1.12-i*0.006)
				c.draw_line(axis[i-1],axis[i],Color(WHITE,a),w,true)
			for i in [15,34,53]:
				var root := axis[i]
				var branch := root+Vector2(12,-29 if i==34 else 24)
				_arc_fork(c,rng,root,branch,a,true)
				_arc_fork(c,rng,branch,branch+Vector2(28,9 if i==34 else -6),a*0.74,true)
				Draw.halo(c,root,Vector2(10,9),ICE,a*0.85)
	else:
		# Cool in broken sections, leaving no sustained beam after recovery.
		for i in range(1,axis.size()):
			if rng.randf()>tail:
				c.draw_line(axis[i-1],axis[i],Color(ICE,a),1.35,true)
	Draw.sparkle(c,Vector2.ZERO,10*a,ICE,a)
	Draw.sparkle(c,Vector2(span,0),5*a,ICE,a)
	c.draw_set_transform(Vector2.ZERO)
