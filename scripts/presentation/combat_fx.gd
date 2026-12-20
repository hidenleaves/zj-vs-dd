extends RefCounted
## 战斗特效入口。调用者传入模拟状态，由此分发到对应的表现模块。

const Atlas = preload("res://scripts/presentation/fx/atlas_effects.gd")
const Blade = preload("res://scripts/presentation/fx/duelist_actions.gd")
const Detail = preload("res://scripts/presentation/fx/duelist_details.gd")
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
const CharacterMotion = preload("res://scripts/characters/shared/character_atlas_motion.gd")
const ICE := Color("71f5ff")
const HOT := Color("ffb443")
const WHITE := Color("fffbe7")
const WOLF_ATLAS = Wolf.WOLF_ATLAS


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
		var center:=Vector2(p.x+13*p.face,250+p.y)
		if p.move==4:
			for j in 4:
				var q:=center+Vector2(0,j*6-9)
				Draw.streak(c,q-Vector2(44*p.face,0),q,1.5,Color(HOT,.72))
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
				Draw.cell(c,JAB,local%4+2,Vector2(196,76),Vector2(34,42),feet+offset,Vector2(face*0.68,0.9),0.83-j*0.22)
				var fist:=feet+offset+Vector2(face*(13+local%4*3),0)
				c.draw_set_transform(fist,0,Vector2(face,1))
				var tint:=Color(1,.89,.65,.83-j*.19)
				c.draw_rect(Rect2(-7,-3,11,7),Color(.18,.1,.2,tint.a))
				c.draw_rect(Rect2(-6,-2,9,5),tint)
				c.draw_rect(Rect2(-3,-3,6,2),tint)
				c.draw_line(Vector2(-4,1),Vector2(2,0),Color(.55,.29,.23,tint.a))
				c.draw_set_transform(Vector2.ZERO)
		elif p.move==1:
			Draw.cell(c,JAB,clampi(t+3,0,11),Vector2(196,76),Vector2(34,42),feet+Vector2(0,-35),Vector2(face*.8,1),.72)
		else:
			Draw.cell(c,UPPER,clampi(t+3,0,11),Vector2(132,128),Vector2(48,110),feet,Vector2(face,1),.75)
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


static func impact(c: CanvasItem, event: Dictionary,age:int,reduced:bool) -> void:
	if event.get("weapon_guard", false) and not event.get("perfect", false):
		# The weapon-local response is rendered by duelist_guard throughout block stun.
		return
	var q:=Vector2(event.pos)+Vector2(0,280)
	var u:=age/14.0
	var side:=float(event.side)
	var tint:=ICE if event.blocked else HOT
	var source_kind := int(event.get("source_kind", -1))
	var hit_spec: Dictionary = event.get("spec", {}) as Dictionary
	var damage := int(hit_spec.get("damage", 6))
	var heavy_hit := damage >= 12 or bool(hit_spec.get("knockdown", false))
	var multi_light := int(hit_spec.get("hits", 1)) > 1 and int(event.get("move", 0)) != 5
	if source_kind in [4, 5] and not event.blocked:
		var basic := int(event.get("move", 0))
		if basic == 5 and not reduced and age < 9:
			var strike := int(event.get("strike_index",1))
			var last := strike == int(hit_spec.get("hits",5))
			var strength := 1.0-smoothstep(0,9,age)
			var hue := Color("ff6135") if source_kind == 4 else Color("46faff")
			var axis := Vector2(side, -0.62 if strike%2 else 0.62).normalized()
			var width := axis.orthogonal()*strength*(2.4 if last else 1.2)
			var ray := axis*(1.0+age*0.11)*(66 if last else 36)
			Draw.halo(c,q,Vector2(44,36),hue,strength*0.56)
			Draw.facet(c,[q-ray,q+width,q+ray,q-width],WHITE,strength)
			Draw.sparkle(c,q,18 if last else 9,hue,strength)
			for i in 7:
				var dir := axis.rotated((i-3)*0.31)
				var point := q+dir*(8+age*(4+i%3))
				if source_kind == 4:
					Detail.blood_petal(c,point,dir*3.2,strength,i+age*0.45)
				else:
					Detail.jade_shard(c,point-dir*8,point,1.3,strength)
		if basic in [1, 2, 3]:
			Blade.duelist_contact(c, q, side, basic, source_kind == 4, age, reduced)
			return
		if basic in [4, 5, 6, 8]:
			Blade.duelist_contact(c, q, side, 3 if heavy_hit else 1, source_kind == 4, age, reduced or multi_light)
			return
		var impact_clip := &"fan_impact" if source_kind == 4 else &"step_impact"
		var impact_life := 14.0 if heavy_hit else 10.0
		var impact_progress := clampf(float(age + 1) / impact_life, 0.0, 0.9999)
		var impact_opacity := (
			(0.64 if reduced else 0.92)
			* (1.0 - smoothstep(impact_life - 3.0, impact_life, float(age)))
		)
		var impact_scale := 0.68 if multi_light else (1.0 if heavy_hit else 0.80)
		var impact_motion = CharacterMotion.new("xuanyi" if source_kind == 4 else "qingya")
		if Atlas.supplied_effect(
			c,
			impact_motion,
			impact_clip,
			impact_progress,
			q,
			side,
			impact_opacity,
			Vector2.ZERO,
			Rect2(),
			impact_scale
		):
			return
	if event.get("boxer",false) and not event.blocked:
		var size:=0.49 if event.move==7 else 0.64
		Draw.cell(c,SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*size,(0.6 if reduced else 0.93)*(1-u),-0.65*side if event.move in [2,3] else 0.0)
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
		if event.move in [1,2,3,7,8]:
			Fox.fox_hit(c,q,event.move,side,age)
			return
		var factor:=0.52 if event.move==5 else (0.76 if event.move==1 else 1.0)
		var angle:float=-0.88*side if event.move in [2,3] else 0.08*side
		Draw.cell(c,MAGIC if event.move in [3,8] else SPARK,age,Vector2(136,80),Vector2(44,64),q,Vector2(side,1)*factor,1-u*0.6,angle)
		return
	if event.blocked:
		if event.get("perfect",false):
			if event.get("guard_breakback",false):
				for j in (3 if reduced else 7):
					var ray := Vector2(-side,0).rotated((j-(1 if reduced else 3))*.34)
					var tip := q+ray*(24+u*31)
					c.draw_line(q.lerp(tip,u),tip,Color("ffdf80",1-u),2)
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
			Draw.stamp(c,SLASH,clampi(11+age*2,0,34),q,Vector2(57,48),0.68*(1-u),spin)
		if age<4 and not reduced:
			c.draw_circle(q,5-age,WHITE)
	for k in (5 if reduced else 10):
		var dir:=Vector2(side,0).rotated(k*2.399+0.21)
		var distance:float=(14+(k*13)%17)*(1.0-pow(1.0-u,3))
		var tail:=q+dir*(1+distance)
		var tip:=tail+dir*(1-u)*(6+k%4*3)
		Draw.streak(c,tail,tip,(1-u)*1.9,Color(WHITE if k%3==0 else tint,1-u))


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
