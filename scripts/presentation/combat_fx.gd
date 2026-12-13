extends RefCounted
## Screen-space decoration only. The duel is the sole source of hit events.
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const SLASH: Texture2D = preload("res://assets/vfx/dimensional_slash_sheet.png")
const BOLT = preload("res://assets/vfx/pixelfx/bolt.png")
const PORTAL = preload("res://assets/vfx/pixelfx/portal.png")
const RUNE = preload("res://assets/vfx/pixelfx/rune.png")
const JAB = preload("res://assets/vfx/pixelfx/jab.png")
const UPPER = preload("res://assets/vfx/pixelfx/upper.png")
const MAGIC = preload("res://assets/vfx/pixelfx/magic.png")
const SPARK = preload("res://assets/vfx/pixelfx/spark.png")
const Motion = preload("res://scripts/presentation/xuanling_motion.gd")
const ICE := Color("71f5ff")
const HOT := Color("ffb443")
const WHITE := Color("fffbe7")

# Four columns per atlas. Local origin is authored in the source frame.
static func cell(c:CanvasItem,tex:Texture2D,index:int,size:Vector2,origin:Vector2,at:Vector2,scale:Vector2,opacity:float,angle:=0.0) -> void:
	if opacity<=0: return
	var src:=Rect2(Vector2(index%4,index/4)*size,size)
	c.draw_set_transform(at.round(),angle,scale)
	c.draw_texture_rect_region(tex,Rect2(-origin,size),src,Color(1,1,1,opacity))
	c.draw_set_transform(Vector2.ZERO)

static func rune(c:CanvasItem,x:int,t:int,reduced:bool) -> void:
	var u:=clampf((t-4)/7.0,0,1)
	var fade:=1.0-smoothstep(16,30,t)
	var radius:=0.56+0.33*smoothstep(0,1,u)
	cell(c,RUNE,clampi(t-4,0,31),Vector2(136,100),Vector2(68,80),Vector2(x,279),Vector2.ONE*radius,u*fade*(0.64 if reduced else 1.0))

static func stamp(c: CanvasItem, tex: Texture2D, cell: int, at: Vector2, size: Vector2, alpha: float, angle:=0.0) -> void:
	var cols := tex.get_width()/128
	c.draw_set_transform(at.round(),angle)
	c.draw_texture_rect_region(tex,Rect2(-size/2,size),Rect2(cell%cols*128,cell/cols*128,128,128),Color(Color.WHITE,clampf(alpha,0,1)))
	c.draw_set_transform(Vector2.ZERO)

static func streak(c: CanvasItem, a: Vector2,b: Vector2, width: float, color: Color) -> void:
	if a.distance_squared_to(b)<1 or width<0.05:
		return
	var axis := (b-a).normalized().orthogonal()*width
	var mid := a.lerp(b,0.73)
	c.draw_colored_polygon(PackedVector2Array([a,mid+axis,b,mid-axis]),color)

static func swing(c: CanvasItem,p,hue: Color,reduced: bool) -> void:
	var spec: Dictionary=p.moves[p.move]
	var t: int=p.age-spec.start
	if p.spirit and p.move==4: return
	if p.kind == 2 and p.move == 8:
		var face := float(p.face)
		var hand := Vector2(p.x + face*24, 280 + p.y - 40)
		if t < 0:
			var charge := clampf((p.age-1)/maxf(spec.start-1,1),0,1)
			var frame: Texture2D = Pixels.SHURIKEN[clampi(p.age-1,0,5)]
			var size := Vector2(17,10)*(0.55+charge*0.45)
			c.draw_texture_rect(frame,Rect2(hand-size/2,size),false)
			c.draw_arc(hand,8+charge*7,-PI/2,TAU*charge-PI/2,18,Color(ICE,0.35+charge*0.55),1)
			return
		if p.strike().has_area() and not p.contact:
			var dst := Rect2(p.strike())
			dst.position.y += 280
			var frame_index: int = (p.age-spec.start)%Pixels.SHURIKEN.size()
			if not reduced:
				streak(c,dst.get_center()-Vector2(face*25,0),dst.get_center(),2.0,Color(ICE,0.55))
				streak(c,dst.get_center()-Vector2(face*12,-3),dst.get_center(),1.0,Color(WHITE,0.8))
			c.draw_texture_rect(Pixels.SHURIKEN[frame_index],dst,false)
		return
	if p.kind==1 and p.move==5:
		var origin:=Vector2(p.x+p.face*24,248)
		if t<0:
			var u:float=p.age/60.0
			var size:=Vector2.ONE*(6+36*u)
			c.draw_texture_rect(Pixels.WAVE,Rect2(origin-size/2,size),false)
			c.draw_arc(origin,26,-PI/2,TAU*u-PI/2,40,ICE,2)
			if not reduced:
				for k in 7:
					var a:float=k*TAU/7+p.age*.09
					streak(c,origin+Vector2.from_angle(a)*(40-18*u),origin+Vector2.from_angle(a)*12,1.3,ICE)
		elif p.strike().has_area():
			var dst:=Rect2(p.strike())
			dst.position.y+=280
			for j in 3:
				var q:=dst.get_center()+Vector2(0,(j-1)*10)
				streak(c,q-Vector2(p.face*minf(t*22,85),0),q,5,Color(ICE,.68))
			c.draw_texture_rect(Pixels.WAVE,dst,false)
		return
	if p.kind==1 and p.move in [4,9]:
		var center:=Vector2(p.x+13*p.face,250+p.y)
		if p.move==4:
			for j in 4:
				var q:=center+Vector2(0,j*6-9)
				streak(c,q-Vector2(44*p.face,0),q,1.5,Color(HOT,.72))
		elif p.age<=14:
			for j in 3:
				var a:float=j*TAU/3+p.age*.46*p.face
				c.draw_arc(center,32+j*2,a,a+1.6,18,WHITE if j==0 else HOT,2)
		return
	if t < -3 or t>spec.active+5:
		return
	var root:=Vector2(p.x,280+p.y)
	var face:=float(p.face)
	if p.kind==1 and p.move in [1,2,3,7]:
		var feet:=Vector2(Motion.pose_x(p),280+p.y)
		if p.move==7:
			for j in (1 if reduced else 3):
				var local:=t-j*2
				if local<0 or local>=20: continue
				var offset:=Vector2(face*(18-j*6),-31+((local/4*7+j*11)%19)-9)
				cell(c,JAB,local%4+2,Vector2(196,76),Vector2(34,42),feet+offset,Vector2(face*0.68,0.9),0.83-j*0.22)
				var fist:=feet+offset+Vector2(face*(13+local%4*3),0)
				c.draw_set_transform(fist,0,Vector2(face,1))
				var tint:=Color(1,.89,.65,.83-j*.19)
				c.draw_rect(Rect2(-7,-3,11,7),Color(.18,.1,.2,tint.a))
				c.draw_rect(Rect2(-6,-2,9,5),tint)
				c.draw_rect(Rect2(-3,-3,6,2),tint)
				c.draw_line(Vector2(-4,1),Vector2(2,0),Color(.55,.29,.23,tint.a))
				c.draw_set_transform(Vector2.ZERO)
		elif p.move==1:
			cell(c,JAB,clampi(t+3,0,11),Vector2(196,76),Vector2(34,42),feet+Vector2(0,-35),Vector2(face*.8,1),.72)
		else:
			cell(c,UPPER,clampi(t+3,0,11),Vector2(132,128),Vector2(48,110),feet,Vector2(face,1),.75)
		return
	if p.spirit and p.move in [1,2,7]:
		var frame:=clampi(t+3,0,11)
		var feet:=Vector2(Motion.pose_x(p),280+p.y)
		var alpha:=(0.52 if reduced else 0.93)*(1.0-smoothstep(5,9,t))
		if p.move==2:
			# The original uppercut reaches its apex at 76 ms, sampled at frame 3.
			cell(c,UPPER,frame,Vector2(132,128),Vector2(48,110),feet-Vector2(6*face,0),Vector2(face*0.9,0.94),alpha)
		elif p.move==1:
			cell(c,JAB,frame,Vector2(196,76),Vector2(34,42),feet+Vector2(0,-31),Vector2(face*0.79,1),alpha)
		else:
			cell(c,UPPER,frame,Vector2(132,128),Vector2(56,85),feet+Vector2(2*face,-34),Vector2(face*0.88,-0.68),alpha,-0.27*face)
		return
	var strength:=clampf(minf((t+4)/4.0,(spec.active+6-t)/6.0),0,1)
	var reach:=float(spec.reach)
	var u:=clampf((t+3.0)/6,0,1)
	var upper: bool=p.move==2
	var kick: bool=p.move in [3,6,7]
	if upper or kick:
		var start:= -0.44 if kick else 0.19
		var sweep:=1.05 if kick else -1.77
		var origin:=root+Vector2(9*face,-24 if kick else -19)
		var radius:=reach*(0.75 if kick else 0.62)
		for lane in (1 if reduced else 3):
			var line:=PackedVector2Array()
			for j in 14:
				var a:=start+sweep*(u*0.72-0.10+j/45.0+0.023*lane)
				line.append(origin+Vector2(face*cos(a),sin(a))*(radius-lane*4))
			c.draw_polyline(line,Color(hue,strength*(0.8-lane*0.23)),3 if lane==0 else 1.5,true)
			if lane==0:
				c.draw_polyline(line.slice(5),Color(WHITE,strength),1.25,true)
	else:
		var mid:=root+Vector2(0,-31)
		var tip:=mid+Vector2(face*reach*(0.56+0.43*u),-3*u)
		for j in range(-2,3):
			if reduced and j!=0:
				continue
			var end:=tip+Vector2(-face*abs(j)*5,j*3)
			streak(c,mid+Vector2(face*(5+u*9),j*6),end,2.5 if j==0 else 1.25,Color(WHITE if j==0 else hue,strength))
		if p.move in [4,5]:
			stamp(c,SLASH,clampi((t+3)*2,0,32),tip,Vector2(76,66),strength*0.8,0.0 if face>0 else PI)

static func impact(c: CanvasItem, event: Dictionary,age:int,reduced:bool) -> void:
	var q:=Vector2(event.pos)+Vector2(0,280)
	var u:=age/14.0
	var side:=float(event.side)
	var tint:=ICE if event.blocked else HOT
	if event.get("boxer",false) and not event.blocked:
		var size:=0.49 if event.move==7 else 0.64
		cell(c,SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*size,(0.6 if reduced else 0.93)*(1-u),-0.65*side if event.move in [2,3] else 0.0)
		return
	if event.get("shuriken",false) and not event.blocked:
		var tex: Texture2D = Pixels.SHURIKEN[age%Pixels.SHURIKEN.size()]
		var size := Vector2(35,20)*(0.8+age*0.07)
		c.draw_set_transform(q, age*0.58*side, Vector2.ONE)
		c.draw_texture_rect(tex,Rect2(-size/2,size),false,Color(1,1,1,1-u))
		c.draw_set_transform(Vector2.ZERO)
		if age<5 and not reduced:
			c.draw_circle(q,7-age*1.2,Color(WHITE,0.85*(1-u)))
		return
	if event.spirit and not event.blocked and not reduced:
		var factor:=0.52 if event.move==5 else (0.76 if event.move==1 else 1.0)
		var angle:float=-0.88*side if event.move in [2,3] else 0.08*side
		cell(c,MAGIC if event.move in [3,8] else SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*factor,1-u*0.6,angle)
		return
	if event.blocked:
		if event.get("perfect",false):
			for ring in (1 if reduced else 3):
				c.draw_arc(q,10+ring*5+u*14,0,TAU,24,Color(WHITE if ring==0 else ICE,1-u),2)
			if not reduced:
				c.draw_circle(q,5+u*8,Color(WHITE,0.92*(1-u)))
			c.draw_string(ThemeDB.fallback_font,q+Vector2(-29,-17-age*0.3),"PERFECT",0,-1,10,Color(WHITE,1-u))
			return
		var angle:=PI if side>0 else 0.0
		c.draw_arc(q+Vector2(side*8,0),10+u*13,angle-1.0,angle+1.0,14,Color(ICE,1-u),2)
	else:
		var spin:float= -0.8*side if event.move==2 else 0.14*side
		if not reduced:
			stamp(c,SLASH,clampi(11+age*2,0,34),q,Vector2(57,48),0.68*(1-u),spin)
		if age<4 and not reduced:
			c.draw_circle(q,5-age,WHITE)
	for k in (5 if reduced else 10):
		var dir:=Vector2(side,0).rotated(k*2.399+0.21)
		var distance:float=(14+(k*13)%17)*(1.0-pow(1.0-u,3))
		var tail:=q+dir*(1+distance)
		var tip:=tail+dir*(1-u)*(6+k%4*3)
		streak(c,tail,tip,(1-u)*1.9,Color(WHITE if k%3==0 else tint,1-u))


const ROAR=preload("res://assets/characters/xuanling/roar.png")

static func summon_fire(c:CanvasItem,p,reduced:bool) -> void:
	var t:=int(p.age)
	var face:=float(p.face)
	var mouth:=Vector2(Pixels.mouth(p))+Vector2(0,280)
	var shoulder:=Vector2(Motion.display_x(p.x)-15*face,233+p.y)
	var grow:=smoothstep(1,15,t)*(1-smoothstep(88,103,t))
	var at:=shoulder.lerp(mouth,grow)
	var size:=0.35+grow*1.28
	var f:=0 if t<9 or t>94 else (mini(3,(t-9)/2) if t<16 else 3+(t/3)%5)
	var heat:=clampf((t-4)/11.0,0,1)*(1-smoothstep(86,98,t))
	if not reduced:
		c.draw_circle(at-Vector2(face*22,0),40*grow,Color("ff873818",0.13*heat))
	cell(c,ROAR,f,Vector2(64,80),Vector2(57,37),at,Vector2(face,1)*size,1)
	if t>=5 and t<16:
		c.draw_arc(at,16-heat*12,0,TAU,20,Color("ffb64a",heat),1.5)
		c.draw_circle(at,heat*5,Color("fff8bc"))

static func breath(c:CanvasItem,p,reduced:bool) -> void:
	var t:=int(p.age)
	var mouth:=Vector2(Pixels.mouth(p))+Vector2(0,280)
	if t>=p.moves[5].start and t<p.moves[5].start+p.moves[5].active+7:
		var scale:=Pixels.fire_scale(p)
		c.draw_set_transform(mouth,0,scale)
		var alpha:float=(0.78 if reduced else 1.0)*(1-smoothstep(88,95,t))
		c.draw_texture_rect_region(Pixels.BREATH,Rect2(-12,-72,160,116),Rect2(Pixels.fire_region(p)),Color(1,1,1,alpha))
		c.draw_set_transform(Vector2.ZERO)

static func pounce(c:CanvasItem,t:int,dst:Rect2,opacity:float) -> void:
	var src:=Rect2(Pixels.pounce_region(t))
	var visible:=clampf((280-dst.position.y)/dst.size.y,0,1)
	src.size.y*=visible
	dst.size.y*=visible
	if visible>0 and opacity>0:
		c.draw_texture_rect_region(Pixels.POUNCE,dst,src,Color(1,1,1,opacity))

static func return_fox(c:CanvasItem,face:float,age:int,x:int,to:Vector2,v:float) -> void:
	var initial:=Rect2(Pixels.fox_rect(x,age))
	var center:=(initial.get_center()+Vector2(0,280)).lerp(to,smoothstep(0,1,v))+Vector2(0,-19*sin(PI*v))
	var extent:=initial.size.lerp(Vector2(32,26),smoothstep(0,0.63,v))
	var turn:=smoothstep(0.32,0.54,v)
	pounce(c,age+roundi(v*10),Rect2((center-extent/2).round(),extent.round()),1-turn)
	if turn>0:
		var fox:Texture2D=Motion.SHEETS[&"fox"][int(face<0)]
		var small:=Vector2(32,26)*(1.5-turn*0.5)
		c.draw_texture_rect_region(fox,Rect2((center-small/2).round(),small.round()),Rect2(Pixels.fox_region(age+4)),Color(1,1,1,turn))

static func spirit(c: CanvasItem,p,motion, reduced: bool) -> void:
	var t:=int(p.age)
	var face:=float(p.face)
	if p.move==5:
		breath(c,p,reduced)
		return
	if p.move==8:
		var mouth:=Vector2(Motion.display_x(p.x)+14*face,234)
		if t>=6 and t<=10:
			var charge:=(t-5)*0.2
			c.draw_arc(mouth,14-10*charge,0,TAU,20,Color(ICE,charge),1.3)
			c.draw_circle(mouth,3*charge,WHITE)
		if t>=11 and t<=22:
			var tip:=Vector2(p.x+face*p.moves[8].reach,234)
			var power:=1.0-smoothstep(16,22,t)
			# Turn the vertical strike sideways, with the discharge at the fox's mouth.
			var stretch:=absf(tip.x-mouth.x)/228.0
			cell(c,BOLT,t-11,Vector2(240,264),Vector2(120,228),mouth,Vector2(0.50,stretch),power*(0.36 if reduced else 0.82),face*PI/2)
			if t<=16:
				c.draw_line(mouth,tip,Color(ICE,0.72),6)
				c.draw_line(mouth,tip,WHITE,2)
			c.draw_circle(mouth,4*power,WHITE)
		return
	var floor_point:=Vector2(p.summon_x,279)
	if p.move==7:
		if t>12:
			return
		var end:=Vector2(Motion.pose_x(p)-21*face,235+p.y)
		return_fox(c,face,p.summon_age,p.summon_x,end,t/12.0)
		return
	var from:=Vector2(Motion.display_x(p.x)-21*face,236)
	var sheet: Texture2D=Motion.SHEETS[&"fox"][int(face<0)]
	var f:=clampi(t-9,0,14)
	var point:Vector2
	var scale:float
	if t<=11:
		var u:=minf(t/6.0,1.0)
		var gate:=from+Vector2(-face*6,9)
		var open:=sin(PI*t/12.0)
		cell(c,PORTAL,t-1,Vector2(152,116),Vector2(76,76),gate,Vector2(face,1)*(0.22+0.49*open),open*(0.72 if reduced else 1.0))
		if t>=6: return
		point=from.lerp(gate,u*u)
		scale=1.0-u*u
	elif t<=22:
		var dst:=Rect2(Pixels.fox_rect(p.summon_x,t))
		dst.position.y+=280
		point=dst.get_center()
		if not reduced:
			for j in range(-2,3):
				var root:=floor_point+Vector2(j*9,0)
				streak(c,root,point+Vector2(j*4,abs(j)*8),2.3,Color(ICE if j%2 else WHITE,0.7))
		pounce(c,t,dst,1.0)
		return
	else:
		return_fox(c,face,22,p.summon_x,from,(t-22)/8.0)
		return
	var extent:=Vector2(32,26)*scale
	var rect:=Rect2((point-extent/2).round(),extent.round())
	c.draw_texture_rect_region(sheet,rect,Rect2(f%5*80+24,f/5*64+33,32,26))

const WOLF_ATLAS = preload("res://assets/characters/xuanling/red_wolf/wolf.png")
const WOLF_CELL := Vector2(88,48)

static func wolf_frame(age: int, attack: int) -> int:
	if attack == 0:
		return (age / 3) % 4
	if attack <= 7:
		return 4 + (attack - 1) / 2
	if attack <= 9:
		return 8
	if attack <= 12:
		return 9 if attack == 10 else 10 if attack == 11 else 11
	if attack <= 22:
		return 12 + mini(3, (attack - 13) / 3)
	return 15

static func wolf(c: CanvasItem, w: Dictionary) -> void:
	var frame := wolf_frame(w.age,w.attack)
	var lift := roundi(7.0 * sin(PI * clampf((w.attack - 7) / 8.0,0,1)))
	var origin := Vector2(w.x,280 - lift)
	var region := Rect2(Vector2(frame % 4,frame / 4) * WOLF_CELL,WOLF_CELL)
	c.draw_set_transform(origin,0,Vector2(w.face,1))
	c.draw_texture_rect_region(WOLF_ATLAS,Rect2(Vector2(-44,-44),WOLF_CELL),region)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(origin.x-17,origin.y-46,34,5),Color("291429"))
	c.draw_rect(Rect2(origin.x-16,origin.y-45,32*w.hp/30.0,3),Color("ee2847"))
	for j in 3-w.count:
		c.draw_rect(Rect2(origin.x-16+j*6,origin.y-50,4,2),Color("ff8965"))

const INK_FRAMES = preload("res://assets/characters/yanqiu/Yanqiu.tres")

const INK_ART = preload("res://assets/arena/ink.png")

static func _brush(c:CanvasItem, row:int, frame:int, center:Vector2, size:Vector2, face:int, alpha:=1.0):
	var cell:=INK_ART.get_size()/4
	var src:=Rect2(Vector2(clampi(frame,0,3),row)*cell+Vector2(8,6),cell-Vector2(16,12))
	var rect:=Rect2(center-size/2,size)
	rect.size.x*=face
	c.draw_texture_rect_region(INK_ART,rect,src,Color(1,1,1,alpha))

static func ink(c: CanvasItem,p,debug: bool) -> void:
	var boxes := [Pixels.ink_strip(p)]
	if not p.ink.is_empty():
		var mark: Dictionary = p.ink
		var feet := Vector2(mark.x,280)
		var elapsed:int = mark.age-mark.strike
		var active:=elapsed>=0 and elapsed<3
		var tex := INK_FRAMES.get_frame_texture("attack_2" if mark.face>0 else "attack_2_left",2 if active else 0)
		var tint:=Color(0.32,0.97,0.9,0.28 if mark.swapped else 0.61)
		c.draw_texture(tex,feet-Vector2(48,66),tint)
		var tip := feet+Vector2(mark.face*p.moves[8].reach,0)
		if elapsed<0:
			c.draw_line(feet,tip,Color("63dcd9"),2)
			if elapsed>=-6: c.draw_line(tip,tip+Vector2(0,-10),Color("ffbc83"),3)
		if not mark.swapped:
			_brush(c,2,(mark.age/5)%4,feet,Vector2(48,14),mark.face,0.8)
		# Keep the sweep readable through hit-stop after contact consumes the hitbox.
		if active:
			_brush(c,1,elapsed+1,(feet+tip)/2-Vector2(0,31),Vector2(p.moves[8].reach,50),mark.face)
			if debug: boxes.append(p.ink_box())
	if p.state==p.State.ATTACK and p.move==8 and not p.ink.is_empty():
		for at in [p.x,p.ink.x] if p.ink.swapped else [p.x]:
			_brush(c,2,(p.age-1)/3,Vector2(at,251),Vector2(78,78),p.face,0.74)
	for j in boxes.size():
		var r:=Rect2(boxes[j])
		if not r.has_area(): continue
		r.position.y+=280
		var direction:int = p.face if j==0 else p.ink.face
		var row:int = 0 if j==1 or p.move in [1,6] else 3 if p.move==5 else 1
		var age:int = p.age-p.moves[p.move].start if j==0 else p.ink.age-p.ink.strike
		var h:float = [32,58,0,94][row]
		if j==0: _brush(c,row,age%4 if row==3 else age+1,r.get_center(),Vector2(r.size.x,h),direction)
		if debug: c.draw_rect(r,Color.RED,false)
