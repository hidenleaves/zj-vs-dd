extends RefCounted

const INK_FRAMES = preload("res://assets/characters/yanqiu/Yanqiu.tres")
const INK_ART = preload("res://assets/characters/yanqiu/strokes.png")
const Seal = preload("res://scripts/presentation/fx/yanqiu_seal.gd")


static func stamp(c: CanvasItem, id: int, at: Vector2, size: Vector2, face := 1, alpha := 1.0, angle := 0.0):
	if alpha <= 0: return
	c.draw_set_transform(at,angle*face,Vector2(face,1))
	c.draw_texture_rect_region(INK_ART,Rect2(-size/2,size),Rect2(id%4*192+2,id/4*192+2,188,188),Color(1,1,1,minf(1,alpha)))
	c.draw_set_transform(Vector2.ZERO)

static func scenery(c: CanvasItem, p, reduced: bool):
	var phase := smoothstep(1,17,p.age)*(1.0-smoothstep(46,58,p.age))
	var drift: float = 0.0 if reduced else 0.7*p.age
	if reduced: return
	for j in 3:
		stamp(c,8+[0,1,2,3,2,1][(p.age/3+j)%6],Vector2(120+j*122+drift*4,120-14*j+sin(p.age*.24+j)*6),Vector2(45,34),1,phase*.85)

static func brush(c: CanvasItem, p, m, feet: Vector2):
	var side: int = m.facing
	var u := float(m.frame)/maxi(1,INK_FRAMES.get_frame_count(m.animation)-1)
	var pt := Vector2(-30,-30+sin(m.time*.09)*3-m.skip_height())
	var angle := 0.42
	match m.clip:
		&"ko",&"down",&"fly",&"hurt",&"rise":
			pt = Vector2(-32,-5)
			angle = PI/2
		&"guard",&"block":
			pt = Vector2(21,-34)
			angle = .15 if m.clip == &"guard" else -.24
		&"dash",&"run",&"start":
			pt.x -= 5
			angle = -1.32
		&"attack_1",&"attack_2",&"attack_3",&"attack_4",&"cast",&"ranged",&"air_kick":
			var power := sin(PI*u)
			var reach: float = p.moves[p.move].reach
			if m.clip == &"cast": reach += p.cast_intent
			# Sweep under the sleeve on entry and return behind the trailing shoulder.
			var cast := smoothstep(0.0,.35,u)*(1.0-smoothstep(.75,1.0,u))
			pt.x = lerpf(-30.0,18+(reach-32)*power,cast)
			pt.y = lerpf(-47,-22,u) if m.clip == &"attack_2" else lerpf(-9,-58,u) if m.clip == &"attack_3" else -30
			pt.y = lerpf(-30.0,pt.y,cast)+14*sin(TAU*u)*sin(PI*cast)
			angle = lerpf(.42,-1.55*power,cast)
		&"attack_5":
			var drop := smoothstep(.47,.81,u)
			pt = Vector2(lerpf(-24,52,drop),lerpf(-62,-18,drop))
			angle = -.42 + drop*.42
		&"ultimate_start",&"ultimate_release":
			var t := u*PI + (PI if m.clip == &"ultimate_release" else 0.0)
			pt = Vector2(-37*cos(t),-40-26*sin(t)-m.skip_height())
			angle = -t
	stamp(c,15,feet+Vector2(side*pt.x,pt.y),Vector2(64,41),side,1.0,angle)

static func flourish(c: CanvasItem,p,m,feet: Vector2,reduced := false):
	var f: int = m.facing
	var h: int = m.skip_height()
	var t: int = m.time
	match m.clip:
		&"idle",&"play":
			stamp(c,13,feet+Vector2(-30*f,0),Vector2(15+sin(t*.1)*4,7),f,.48)
		&"start",&"run",&"stop",&"dash",&"land":
			stamp(c,13,feet-Vector2(16*f,2),Vector2(54,13),f,.7)
			if h>0:
				stamp(c,3,feet-Vector2(0,30+h),Vector2(85,59),f,h*.029,t*.17)
			elif m.clip == &"dash":
				for i in [2,1]:
					c.draw_texture(m.texture(),feet-m.pivot()-Vector2(14*f*i,0),Color(.25,.87,.82,.22/i))
				stamp(c,0,feet-Vector2(31*f,18),Vector2(92,36),f,.86)
		&"guard",&"block":
			stamp(c,14,feet+Vector2(18*f,-31),Vector2(33,64),f,.95 if m.clip==&"block" else .45)
		&"ko",&"down":
			stamp(c,13,feet,Vector2(88,23),f,.85)
			if m.clip==&"ko": stamp(c,2,feet-Vector2(0,t),Vector2(65,49),f,1-t*.045)
	if not p.ink.is_empty():
		Seal.draw(c,p,feet,reduced)
		if p.ink.swapped:
			var elapsed:int=p.ink.age-p.ink.again
			if elapsed>=-3 and elapsed<=6:
				var line:=preload("res://scripts/characters/yanqiu/rules.gd").stroke(p.ink)
				var alpha:=smoothstep(-4.,0.,elapsed)*(1.-smoothstep(2.,6.,elapsed))
				for j in line.size():line[j].y+=280
				if line.size()>1:
					c.draw_polyline(line,Color("061c31",alpha*.87),12*alpha)
					c.draw_polyline(line,Color("27bdaa",alpha*.86),5*alpha)
					for j in range(1,line.size(),2):
						var at:=line[j]+Vector2(0,sin(j*3.7)*(4+elapsed))
						stamp(c,1,at,Vector2(23,14),p.ink.face,alpha*.82)
					stamp(c,13,line[-1]+Vector2(0,28),Vector2(62,17),p.ink.face,alpha)
	if p.state != p.State.ATTACK: return
	var age: int = p.age
	if p.move == 10:
		# The mirrored silhouette is visual only. It never enters the duel.
		var alpha := smoothstep(1,5,age)*(1.0-smoothstep(9,15,age))
		var gap := clampf((p.aim_x-p.x)*f,36,72)
		var ghost := feet+Vector2(f*(gap+34+18*(1-alpha)),0)
		var tex := INK_FRAMES.get_frame_texture(&"attack_4_left" if f>0 else &"attack_4",m.frame)
		c.draw_texture(tex,ghost-m.pivot(),Color(.12,.92,.87,.86*alpha))
		stamp(c,13,ghost,Vector2(49,13),-f,alpha)
		for side in [-1,1]:
			stamp(c,1,feet+Vector2(f*gap+side*20,-30),Vector2(54,48),-side,alpha)
	elif p.move == 11:
		var alpha := smoothstep(6,10,age)*(1.0-smoothstep(13,23,age))
		stamp(c,13,feet+Vector2(f*43,-7),Vector2(96,40),f,alpha)
		stamp(c,2,feet+Vector2(f*44,-27),Vector2(79,67),f,alpha,-1.5)
	elif p.move == 5:
		var fade := 1.0-smoothstep(46,58,age)
		stamp(c,13,feet,Vector2(60+age*3,45),f,fade)
		stamp(c,14,feet-Vector2(0,40+h),Vector2(132,125),f,fade*.75,age*.13)
		var q := smoothstep(12,40,age)
		var crest := feet+Vector2(f*(q*121-15),-62)
		stamp(c,4+clampi((age-15)/5,0,3),crest+Vector2(0,18),Vector2(175,106),f,fade*smoothstep(12,24,age)*(1.0-smoothstep(24,29,age))*.87)
		stamp(c,8+[0,1,2,3,2,1][age/2%6],crest-Vector2(0,33+19*sin(q*PI)),Vector2(155,113),f,fade*smoothstep(9,18,age))
		if age>=40 and p.confirmed:
			var size := lerpf(118,59,smoothstep(40,46,age))
			stamp(c,12,feet+Vector2(86*f,-54),Vector2.ONE*size,f,fade,-.17)
	elif p.move in [4,8]:
		return
	else:
		var spec: Dictionary = p.moves[p.move]
		var phase := smoothstep(spec.start-4,spec.start,age)*(1.0-smoothstep(spec.start+spec.active,spec.start+spec.active+6,age))
		var width: int = spec.reach+(p.cast_intent if p.move==4 else 0)
		var id: int = {1:0,2:1,3:2,4:6,6:3}.get(p.move,0)
		stamp(c,id,feet+Vector2(f*width*.55,-30),Vector2(width*1.25,52 if id else 34),f,phase)

static func ink(c: CanvasItem,p,debug: bool) -> void:
	if not debug or p.ink.is_empty():return
	var snapshot:Dictionary=p.ink.duplicate()
	# Show the consumed shape during hit stop as well as the active frames.
	snapshot.hit=false
	var rules=preload("res://scripts/characters/yanqiu/rules.gd")
	var area:Rect2i=rules.ink_box(snapshot,p.moves)
	if not area.has_area():return
	area.position.y+=280
	c.draw_rect(Rect2(area),Color("ff7560"),false,1.5)
	if not snapshot.swapped or snapshot.age<snapshot.again:return
	var path:PackedVector2Array=rules.stroke(snapshot)
	if path.size()<2:return
	for j in path.size():path[j].y+=280
	c.draw_polyline(path,Color("ff516e99"),12)
	c.draw_polyline(path,Color("fff2aa"),1)
	for k in [0,path.size()-1]:c.draw_circle(path[k],6,Color("fff2aa"),false,1)
