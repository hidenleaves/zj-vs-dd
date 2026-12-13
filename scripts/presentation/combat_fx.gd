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
	if t < -3 or t>spec.active+5:
		return
	var root:=Vector2(p.x,280+p.y)
	var face:=float(p.face)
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
	if event.spirit and not event.blocked and not reduced:
		var factor:=0.52 if event.move==5 else (0.76 if event.move==1 else 1.0)
		var angle:float=-0.88*side if event.move in [2,3] else 0.08*side
		cell(c,MAGIC if event.move in [3,8] else SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*factor,1-u*0.6,angle)
		return
	if event.blocked:
		var angle:=PI if side>0 else 0.0
		c.draw_arc(q+Vector2(side*8,0),10+u*13,angle-1.0,angle+1.0,14,Color(ICE,1-u),2)
	else:
		var spin:float= -0.8*side if event.move==2 else 0.14*side
		if not reduced:
			stamp(c,SLASH,clampi(11+age*2,0,34),q,Vector2(57,48),0.68*(1-u),spin)
		if age<4:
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
