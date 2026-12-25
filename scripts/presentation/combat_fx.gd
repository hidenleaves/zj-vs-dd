extends RefCounted
## 战斗特效入口。调用者传入模拟状态，由此分发到对应的表现模块。

const Atlas = preload("res://scripts/presentation/fx/atlas_effects.gd")
const Blade = preload("res://scripts/presentation/fx/duelist_actions.gd")
const Draw = preload("res://scripts/presentation/fx/primitives.gd")
const Fan = preload("res://scripts/presentation/fx/fan_flight.gd")
const Fox = preload("res://scripts/presentation/fx/xuanling_actions.gd")
const Ink = preload("res://scripts/presentation/fx/ink.gd")
const Roar = preload("res://scripts/presentation/fx/xuanling_ultimate.gd")
const Ult = preload("res://scripts/presentation/fx/duelist_ultimate.gd")
const Wolf = preload("res://scripts/presentation/fx/wolf.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const SLASH: Texture2D = preload("res://assets/vfx/dimensional_slash_sheet.png")
const JAB = preload("res://assets/vfx/pixelfx/jab.png")
const UPPER = preload("res://assets/vfx/pixelfx/upper.png")
const MAGIC = preload("res://assets/vfx/pixelfx/magic.png")
const SPARK = preload("res://assets/vfx/pixelfx/spark.png")
const Motion = preload("res://scripts/characters/xuanling/motion.gd")
const BoxerMotion = preload("res://scripts/characters/boxer/motion.gd")
const ICE := Color("71f5ff")
const HOT := Color("ffb443")
const WHITE := Color("fffbe7")
const WOLF_ATLAS = Wolf.WOLF_ATLAS
const FLURRY_HEIGHT := [33.5, 28.0, 36.0, 31.0, 32.5]


static func swing(c: CanvasItem,p,hue: Color,reduced: bool,motion=null) -> void:
	if p.kind in [4,5]:
		Blade.character_swing(c,p,motion,reduced)
		return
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
				Draw.streak(c,dst.get_center()-Vector2(face*25,0),dst.get_center(),2.0,Color(ICE,0.55))
				Draw.streak(c,dst.get_center()-Vector2(face*12,-3),dst.get_center(),1.0,Color(WHITE,0.8))
			c.draw_texture_rect(Pixels.SHURIKEN[frame_index],dst,false)
		return
	if p.kind==1 and p.move==5:
		var origin:=Vector2(p.x+p.face*24,248+p.y)
		if t<0:
			var u:float=p.age/maxf(1.,spec.start-1.)
			var span:=36. if c.get("chapter_duel") or c.get("adventure_battle") else 28.
			var size:=Vector2.ONE*(6+span*u)
			c.draw_texture_rect(Pixels.WAVE,Rect2(origin-size/2,size),false)
			c.draw_arc(origin,26,-PI/2,TAU*u-PI/2,40,ICE,2)
			if not reduced:
				for k in 7:
					var a:float=k*TAU/7+p.age*.09
					Draw.streak(c,origin+Vector2.from_angle(a)*(40-18*u),origin+Vector2.from_angle(a)*12,1.3,ICE)
		elif p.strike().has_area():
			var dst:=Rect2(p.strike())
			dst.position.y+=280
			for j in 3:
				var q:=dst.get_center()+Vector2(0,(j-1)*10)
				Draw.streak(c,q-Vector2(p.face*minf(t*22,85),0),q,5,Color(ICE,.68))
			c.draw_texture_rect(Pixels.WAVE,dst,false)
		return
	if p.kind==1 and p.move in [4,9]:
		var center:=Vector2(BoxerMotion.battle_x(p),250+p.y)
		if p.move==4:
			for j in 4:
				var q:=center+Vector2(0,j*6-9)
				Draw.streak(c,q-Vector2(44*p.face,0),q,1.5,Color(HOT,.72))
		elif p.age<=14:
			for j in 3:
				var a:float=j*TAU/3-p.age*.46*p.face
				c.draw_arc(center,32+j*2,a,a+1.6,18,WHITE if j==0 else HOT,2)
		return
	if t < -3 or t>spec.active+5:
		return
	var root:=Vector2(p.x,280+p.y)
	var face:=float(p.face)
	if p.kind==1 and p.move in [1,2,3,7]:
		var feet:=Vector2(BoxerMotion.battle_x(p),280+p.y)
		if p.move==7:
			# One short painted trail per extension. The hands are already in the cels.
			if t < 0 or t >= spec.active or t % spec.interval > 1: return
			var height: float = FLURRY_HEIGHT[mini(t / spec.interval, FLURRY_HEIGHT.size() - 1)]
			var at := feet + Vector2(face * 9, -height)
			Draw.cell(c,JAB,3+t%spec.interval,Vector2(196,76),Vector2(34,42),at,Vector2(face*.46,.53),.34 if reduced else .57)
		elif p.move==1:
			Draw.cell(c,JAB,clampi(t+3,0,11),Vector2(196,76),Vector2(34,42),feet+Vector2(7*face,-35),Vector2(face*.55,.7),.60)
		else:
			Draw.cell(c,UPPER,clampi(t+3,0,11),Vector2(132,128),Vector2(48,110),feet+Vector2(9*face,-6),Vector2(face*.68,.8),.62)
		return
	if p.spirit and p.move in [1,2,7]:
		Fox.fox_fist(c,Vector2(Motion.pose_x(p),280+p.y),face,p.move,t,reduced)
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
			Draw.streak(c,mid+Vector2(face*(5+u*9),j*6),end,2.5 if j==0 else 1.25,Color(WHITE if j==0 else hue,strength))
		if p.move == 5:
			Draw.stamp(c,SLASH,clampi((t+3)*2,0,32),tip,Vector2(76,66),strength*0.8,0.0 if face>0 else PI)


const Paint = preload("res://scripts/presentation/fx/painted.gd")
const CONTACT := preload("res://assets/vfx/painted/contact.png")
const GOLD_IMPACT := preload("res://assets/vfx/painted/burst.png")
const DuelContact = preload("res://scripts/presentation/duel_contact.gd")

static func impact(c:CanvasItem, event:Dictionary, age:int, reduced:bool) -> void:
	var perfect:bool=event.get("perfect",false)
	if event.get("weapon_guard",false) and not perfect:return
	# Keep authored projectile and ink trails. The dry brush is reserved
	# for physical contacts and the defender's parry, under the HUD.
	var accent:bool=event.get("versus",false) and not reduced and (
		event.blocked or (not event.get("shuriken",false) and event.move in [1,2,3,6,7]))
	if accent and age<7:
		DuelContact.strike(c,event,age)
		if age<3:return
	var at:=Vector2(event.pos)+Vector2(0,280)
	var side:=float(event.side)
	var kind:=int(event.get("source_kind",-1))
	var spec:Dictionary=event.get("spec",{})
	var heavy:=int(spec.get("damage",6))>=12 or bool(spec.get("knockdown",false))
	var multi:=int(spec.get("hits",1))>1 and int(event.move)!=5
	var opacity:float=(.72 if reduced else 1.0)*(1.0-smoothstep(8,14,age))
	if accent:opacity*=smoothstep(2.,6.,age)*.8
	var frame:=clampi(age/3,0,3)
	var span:=46.0 if multi else 76.0 if heavy else 56.0
	if kind == 1 and event.move in [1, 2, 3] and not event.blocked:
		if age >= 8: return
		opacity *= 1.0 - smoothstep(3.0, 8.0, age)
		frame = mini(age / 2, 3)
		span = 42.0 if event.move == 3 else 36.0
	if kind == 1 and event.move == 7 and not perfect:
		if age >= 5: return
		opacity *= 1.0 - smoothstep(1.0, 5.0, age)
		frame = mini(age, 3)
		span = 30.0
		if event.blocked:
			Paint.pose(c,CONTACT,Vector2i(4,4),4+frame,at,Vector2(30,34),opacity,side)
			return
	if event.blocked:
		if perfect:
			var breakback:bool=event.get("guard_breakback",false)
			Paint.pose(c,CONTACT,Vector2i(4,4),8+frame,at,Vector2.ONE*(76 if breakback else 58),opacity,side)
			if breakback and not reduced:
				Paint.pose(c,GOLD_IMPACT,Vector2i(3,2),mini(5,1+age/2),at,Vector2(108,95),opacity,-side)
			if not event.get("versus",false):
				c.draw_string(ThemeDB.fallback_font,at+Vector2(-20,-23-age*.3),"完美防御",0,-1,10,Color(WHITE,opacity))
		else:
			Paint.pose(c,CONTACT,Vector2i(4,4),4+frame,at,Vector2(46,52),opacity,side)
		return
	if kind==5:
		Paint.pose(c,CONTACT,Vector2i(4,4),12+frame,at,Vector2.ONE*span,opacity,side)
	elif kind in [3,4]:
		Paint.pose(c,GOLD_IMPACT,Vector2i(3,2),mini(5,age/2),at,Vector2.ONE*span,opacity,side)
	elif event.get("shuriken",false):
		var tex:Texture2D=Pixels.SHURIKEN[age%Pixels.SHURIKEN.size()]
		Paint.pose(c,tex,Vector2i.ONE,0,at,Vector2(36,22),opacity,side,age*.58*side)
	elif event.spirit:
		Draw.cell(c,MAGIC if event.move in [3,8] else SPARK,age,Vector2(136,80),Vector2(44,64),at,Vector2(side,1)*.7,opacity,0.0)
	else:
		Paint.pose(c,CONTACT,Vector2i(4,4),frame,at,Vector2.ONE*span,opacity,side)


static func attack_bounds(p) -> Rect2:
	return Atlas.attack_bounds(p)


static func fitted_effect_size(
	motion,
	clip: StringName,
	texture_size: Vector2,
	bounds: Rect2,
	scale_multiplier: float = 1.0
) -> Vector2:
	return Atlas.fitted_effect_size(motion, clip, texture_size, bounds, scale_multiplier)


static func _attack_visual_state(p, spec: Dictionary, trail: int = 5) -> Dictionary:
	return Atlas.attack_visual_state(p, spec, trail)


static func character_dash(c: CanvasItem, p, motion, reduced: bool) -> void:
	Blade.character_dash(c, p, motion, reduced)


static func character_ultimate(c: CanvasItem,p,motion,reduced:bool) -> void:
	Ult.character_ultimate(c, p, motion, reduced)


static func duelist_guard(c: CanvasItem, p, motion, feet: Vector2, reduced: bool) -> void:
	Blade.duelist_guard(c, p, motion, feet, reduced)


static func rune(c:CanvasItem,x:int,t:int,reduced:bool,floor_y:=0) -> void:
	Fox.rune(c, x, t, reduced, floor_y)


static func summon_fire(c:CanvasItem,p,reduced:bool) -> void:
	Roar.summon_fire(c, p, reduced)


static func spirit(c: CanvasItem,p,motion, reduced: bool) -> void:
	Fox.spirit(c, p, motion, reduced)


static func wolf_frame(age: int, attack: int) -> int:
	return Wolf.wolf_frame(age, attack)


static func wolf(c: CanvasItem, w: Dictionary) -> void:
	Wolf.wolf(c, w)


static func ink(c: CanvasItem,p,debug: bool) -> void:
	Ink.ink(c, p, debug)


static func flying_fan_petals(c: CanvasItem, path: Array[Vector2], spin: float, flight: Dictionary) -> void:
	Fan.flying_fan_petals(c, path, spin, flight)


static func fan_foreground(c: CanvasItem, center: Vector2, spin: float, flight: Dictionary) -> void:
	Fan.fan_foreground(c, center, spin, flight)


static func settle_fan_petals(c: CanvasItem, path: Array[Vector2], flight: Dictionary, elapsed: int) -> void:
	Fan.settle_fan_petals(c, path, flight, elapsed)
