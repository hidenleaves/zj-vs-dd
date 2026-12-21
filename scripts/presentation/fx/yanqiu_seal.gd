extends RefCounted
## A single set of sprites for the cast and the echo. Load only with the ink pack.
const Paint = preload("res://scripts/presentation/fx/painted.gd")
const Rules = preload("res://scripts/characters/yanqiu/rules.gd")
const CRESTS := preload("res://assets/vfx/painted/crest.png")
static var autumn:Texture2D
static var koi:Texture2D
static var tide:Texture2D
static var river:Texture2D


static func warm() -> void:
	if not river:
		autumn = load("res://assets/characters/yanqiu/autumn.png")
		koi = load("res://assets/characters/yanqiu/painted/koi.png")
		tide = load("res://assets/characters/yanqiu/painted/tide.png")
		river = load("res://assets/characters/yanqiu/painted/river.png")


static func signature(c:CanvasItem, at:Vector2, age:int, left:int, low:bool) -> void:
	var breath := .5 if low else .45+.15*cos((age-38)*.085)
	var opacity := smoothstep(0,20,left)*lerpf(.94,breath,smoothstep(38,67,age))
	Paint.pose(c,autumn,Vector2i(4,4),clampi(age-16,0,15),at-Vector2(0,21),Vector2(50,50),opacity)


static func fish(c:CanvasItem, at:Vector2, angle:float, side:int, age:int, ink:int, alpha:float) -> void:
	Paint.pose(c,koi,Vector2i(2,4),((age/3+ink*2)%4)*2+ink,
			at,Vector2(51,22),alpha,side,angle*side)


static func pool(c:CanvasItem, at:Vector2, age:int, low:bool) -> void:
	if age>=0 and age<16:
		Paint.pose(c,CRESTS,Vector2i(2,4),2*(age/4),at,Vector2(67,21),
				(.64 if low else 1.0)*(1.0-smoothstep(10,16,age)))


static func flight(start:Vector2, end:Vector2, t:float) -> Vector2:
	return start.lerp(end,t)-Vector2(0,36*sin(PI*t)+6*sin(TAU*t))


# Only map the painted strip to the movement/hit path. Adjacent UV quads share
# edges so a change of direction or floor height doesn't detach the artwork.
static func follow(c:CanvasItem, path:PackedVector2Array, frame:int, height:float, alpha:float) -> void:
	if alpha<=0.0 or path.size()<2:
		return
	var tint := PackedColorArray([Color(1,1,1,alpha)])
	var src_y := frame / 5.0
	var normals := PackedVector2Array()
	var half := height*.5
	for i in path.size():
		var tangent := path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
		normals.append(tangent.normalized().orthogonal())
	# A short cast against a wall can turn faster than the width of the
	# painted strip. Keep the inner UV edge inside the local bend radius.
	var widths := PackedFloat32Array()
	widths.resize(path.size())
	widths.fill(half)
	for i in range(1,path.size()):
		var run := path[i].distance_to(path[i-1])
		var turn := normals[i].distance_to(normals[i-1])
		if turn>.001:
			var limit:=.82*run/turn
			widths[i-1]=minf(widths[i-1],limit)
			widths[i]=minf(widths[i],limit)
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		if a.distance_squared_to(b)<.0001: continue
		var left:=normals[i-1]*widths[i-1]
		var right:=normals[i]*widths[i]
		var rect:=PackedVector2Array([a+left,b+right,b-right,a-left])
		if Geometry2D.triangulate_polygon(rect).size()!=6:
			# A stationary turnaround has no well-defined tangent.
			var offset:=(b-a).normalized().orthogonal()*minf(half,b.distance_to(a))
			rect=PackedVector2Array([a+offset,b+offset,b-offset,a-offset])
		var u0 := (i-1.0)/(path.size()-1)
		var u1 := float(i)/(path.size()-1)
		var uv := PackedVector2Array([Vector2(u0,src_y+.002),Vector2(u1,src_y+.002),
			Vector2(u1,src_y+.198),Vector2(u0,src_y+.198)])
		c.draw_polygon(rect,tint,uv,river)


static func ink_frame(elapsed:int) -> int:
	if elapsed < -1:return 0
	if elapsed < 0:return 1
	if elapsed < 3:return 2
	return 3 if elapsed < 5 else 4


static func echo(c:CanvasItem, ink:Dictionary) -> void:
	var elapsed:int=ink.age-ink.again
	if elapsed < -3 or elapsed > 6:return
	var path:PackedVector2Array=Rules.stroke(ink)
	if path.is_empty() or path[0].distance_to(path[-1])<3:return
	for i in path.size():path[i].y+=280
	follow(c,path,ink_frame(elapsed),33,1.0-smoothstep(4,7,elapsed))
	pool(c,path[-1]+Vector2(0,31),elapsed+3,false)


static func draw(c:CanvasItem, p, feet:Vector2, reduced:bool) -> void:
	warm()
	var a:Dictionary=p.ink
	var side:int=a.face
	var age:int=a.age
	var dt:int=age-a.strike
	var origin:=Vector2(a.x,279+int(a.get("y",0)))
	var span:=Vector2(side*p.moves[8].reach,0)
	var center:=origin+span*.5+Vector2(5*side,-37)
	if a.swapped:
		echo(c,a)
	elif age>=17:
		signature(c,origin,age,a.expiry-age,reduced)
	if dt>=16:return
	if dt<0:
		Paint.pose(c,river,Vector2i(1,5),0,origin+span*.5,Vector2(span.length(),12),.91,side)
	if not a.swapped and age<22:
		var from:=feet+Vector2(30*side,-34)
		var to:=center-Vector2(0,20)
		var u:=minf(1.0,age/17.0)
		var at:=flight(from,to,u)
		pool(c,from+Vector2(0,3),age,reduced)
		if not reduced and age>1:
			var course:=PackedVector2Array()
			for j in 13:
				course.append(flight(from,to,lerpf(maxf(0,(age-14)/17.0),u,j/12.0)))
			follow(c,course,1 if age<9 else 3,19,1.0-smoothstep(15,22,age))
		if age<17:
			var v:=(flight(from,to,u+.02)-at).lerp(Vector2(side*3,0),smoothstep(.72,1,u))
			fish(c,at,Vector2(v.x*side,v.y).angle(),side,age,0,1.0)
			return
	if not a.swapped:pool(c,center+Vector2(0,22),age-17,reduced)
	var fade:=1.0-smoothstep(4,16,dt)
	var swell:=smoothstep(-6,1,dt)
	var theta:=-PI*.5+(dt+13)*.152+.84*swell
	var ring:=0 if dt < -7 else 1 if dt < 0 else 2 if dt < 5 else 3
	Paint.pose(c,tide,Vector2i(2,2),ring,center,Vector2(86,75),fade,side,(theta+PI)*side)
	if dt>=-3 and dt<10:
		Paint.pose(c,river,Vector2i(1,5),ink_frame(dt),origin+span*.5-Vector2(0,30),
				Vector2(span.length()*1.08,27),1.0-smoothstep(4,10,dt),side)
	for n in 2:
		var angle:=theta+n*PI
		var strength:=fade*(smoothstep(17,22,age) if n==1 and not a.swapped else 1.0)
		var leave:=smoothstep(2,16,dt)
		var pos:=center+Vector2(side*cos(angle),sin(angle)*.86)*(24+6*swell)
		pos+=Vector2(side*(2*n-1)*23,-24)*leave
		fish(c,pos,angle+PI*.5+leave*.47,side,age,n,strength)
