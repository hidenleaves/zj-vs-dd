extends Control

const River = preload("res://scripts/presentation/fx/ink.gd")
static var face_ink: Texture2D
static var cut_ink: Texture2D
static func ink_icon(c:CanvasItem,i:int,r:Rect2):
	if not face_ink: face_ink = load("res://assets/characters/yanqiu/face.png")
	if i == 1: r.size.x *= -1
	c.draw_texture_rect(face_ink,r,false)

const NAR=preload("res://scripts/characters/naruto/motion.gd").ART
static func nar_icon(c:CanvasItem,i:int,r:Rect2):
	c.draw_texture_rect_region(NAR[i],r,Rect2(26,6,28,27))
const BOX=preload("res://assets/characters/boxer/Boxer_native.tres")
static func boxer_icon(c:CanvasItem,i:int,r:Rect2):
	c.draw_texture_rect_region(BOX.get_frame_texture("idle" if i==0 else "idle_left",0),r,Rect2(29,6,22,23))
const XUANYI_AVATAR=preload("res://assets/characters/xuanyi/avatar.png")
const QINGYA_AVATAR=preload("res://assets/characters/qingya/avatar.png")
const XUANLING_PORTRAIT=preload("res://assets/ui/headshots/xuanling.png")
const XUANYI_PORTRAIT=preload("res://assets/characters/xuanyi/portrait.png")
const QINGYA_PORTRAIT=preload("res://assets/characters/qingya/portrait.png")
static func xuanyi_icon(c:CanvasItem,i:int,r:Rect2):
	c.draw_texture_rect(XUANYI_AVATAR,r,false)
static func qingya_icon(c:CanvasItem,i:int,r:Rect2):
	c.draw_texture_rect(QINGYA_AVATAR,r,false)
const BOT = preload("res://assets/arena/robot.webp")
const HERO_PORTRAITS := [
	preload("res://assets/characters/xuanling/hd/idle.png"),
	preload("res://assets/characters/xuanling/left/hd/idle.png")
]
var xuanling := [false,false]
const COLORS := [Color("54f5de"), Color("ff955e")]
const INK := Color("111328")
const PAPER := Color("fff5df")
var keys := [[],[]]

func _ready():
	var online := NetDuel.phase >= NetDuel.LOADING or NetRoom.phase >= NetRoom.LOADING
	for i in 2:
		for suffix in ["left","right","jump","dash","attack","guard","skill","ranged"]:
			keys[i].append(GameInput.binding_text("p%d_"%(1 if online else i+1)+suffix))

const ACTIONS := ["移动","","跳跃","冲刺","普攻","防御","技能","远攻"]
var duel
var reduced := false
var adventure_mode := false
var training := false
var adventure_result := false
var inn_encounter := false
var adventure_won := false
var counts := [0,0]
var last_hit := [-100,-100]

func clear_hits() -> void:
	counts = [0,0]
	last_hit = [-100,-100]

func register_hit(event: Dictionary) -> void:
	var i: int = event.source
	if event.blocked:
		counts[i] = 0
		return
	counts[i] = counts[i]+1 if event.continued else 1
	last_hit[i] = duel.tick

func _draw_chain(i: int,hue: Color) -> void:
	var age: int = duel.tick-last_hit[i]
	if counts[i]<2 or age>=42 or duel.result:
		return
	var a:=clampf((42-age)/10.0,0,1)
	var shift:=0 if reduced else maxi(0,6-age)
	var x:float=24-shift if i==0 else 535+shift
	bar(x,70,84,25,-7,Color(INK,a*0.88))
	bar(x,70,4,25,-7,Color(hue,a))
	label(str(counts[i]),x+3,90,21,Color(hue,a),27)
	label("连击",x+34,88,14,Color(PAPER,a),38)
	bar(x-7,95,81*(1-age/42.0),2,0,Color(hue,a))
func _draw_breath(i:int,p) -> void:
	var x:=22 if i==0 else 477
	var spec:Dictionary=p.moves[5]
	var elapsed:int=p.age-spec.start
	var fire:=Color("ff9b45")
	var text:="灵狐 · 焚息" if elapsed>=0 else "灵狐 · 蓄势"
	if elapsed>=spec.active: text="灵狐 · 收势"
	bar(x,104,140,26,-6,Color("191329ef"))
	bar(x,104,4,26,-6,fire)
	label(text,x+6,120,12,Color("ffe2a5"),82)
	label("%d 伤害"%p.dealt,x+84,120,10,PAPER,48)
	var pct:=clampf(1.0-float(elapsed)/spec.active,0,1)
	if elapsed<0: pct=float(p.age)/spec.start
	for n in spec.hits:
		bar(x+3+n*16,124,14,3,-1,Color("493447"))
		bar(x+3+n*16,124,14*clampf(pct*8-n,0,1),3,-1,fire)

var trail := [100.0,100.0]

func label(s: String,x: float,y: float,size_px: int,c: Color=PAPER,span: int=-1) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if span>0 else HORIZONTAL_ALIGNMENT_LEFT,span,size_px,c)

func bar(x: float,y: float,w: float,h: float,slant: float,c: Color) -> void:
	if w<=0:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),
		Vector2(x+w+slant,y+h),Vector2(x+slant,y+h)]),c)

func _process(delta: float) -> void:
	for i in 2:
		trail[i] = move_toward(trail[i],duel.players[i].health,delta*27)
	queue_redraw()

const PORTRAITS = preload("res://assets/arena/cutins.png")
var portrait_ticks := [0,0]
var rightmost_x := 0.0

func advance_portraits(started: bool):
	for i in 2:
		var p = duel.players[i]
		if p.state!=p.State.ATTACK or p.move!=5:
			portrait_ticks[i]=0
		elif started and p.age==1:
			portrait_ticks[i]=36
		else:
			portrait_ticks[i]=maxi(0,portrait_ticks[i]-1)

func _fighter_title(i:int,p) -> String:
	if xuanling[i] and p.kind==0:
		return "玄铃"
	match int(p.kind):
		0: return "ZJ"
		1: return "拳术师"
		2: return "鸣人"
		3: return "砚秋"
		4: return "玄一"
		_: return "青崖剑使"

# The original portraits are opaque squares. Build a soft, irregular outline once,
# leaving the avatar textures and all other fighters' cut-ins untouched.
var _cutin_meshes := {}

func _soft_portrait(kind: int) -> ArrayMesh:
	if _cutin_meshes.has(kind):
		return _cutin_meshes[kind]
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var coords := PackedVector2Array()
	var indices := PackedInt32Array()
	const N := 44
	for row in range(N+1):
		for col in range(N+1):
			var uv := Vector2(col,row)/float(N)
			var pos := uv - Vector2(0.52,0.44)
			var distance_to_edge := minf(minf(uv.x,1.0-uv.x),minf(uv.y,1.0-uv.y))
			var noise := 0.036*sin(uv.y*34.0+uv.x*13.0)+0.026*sin(uv.x*28.0-uv.y*17.0)
			var alpha := 1.0-smoothstep(0.28,0.53,pos.length()+noise)
			alpha *= smoothstep(0.035,0.155,distance_to_edge)
			alpha *= 1.0-smoothstep(0.64,0.96,uv.y+noise)
			vertices.append(Vector3(uv.x*176,(uv.y-1)*176,0))
			colors.append(Color(1,1,1,alpha))
			coords.append(uv)
			if row<N and col<N:
				var k := row*(N+1)+col
				indices.append_array(PackedInt32Array([k,k+1,k+N+1,k+1,k+N+2,k+N+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cutin_meshes[kind] = mesh
	return mesh



func _portrait(i:int):
	var t:int = portrait_ticks[i]
	if t<=0: return
	var p=duel.players[i]
	var cell:int = -1
	if p.kind < 4 and not p.spirit:
		cell = [3,1,-1,0][p.kind]
	if cell<0 and not p.spirit and p.kind not in [4,5]: return
	var dual:bool = portrait_ticks[1-i]>0
	if p.kind == 3:
		if not cut_ink: cut_ink = load("res://assets/characters/yanqiu/close.png")
		var w := 256.0 if dual else 326.0
		var drift := 0.0 if reduced else 36.0*smoothstep(23,36,t)
		var origin := Vector2(-drift if i == 0 else 640+drift,209)
		var transform := Transform2D(0.0,Vector2(w if i==0 else -w,w*.5625)/176,0.0,origin)
		draw_mesh(_soft_portrait(3),cut_ink,transform,Color(1,1,1,smoothstep(0,8,t)*smoothstep(0,6,37-t)))
		return
	if p.spirit:
		# The selection portrait is widescreen. Keep the fox beside the face.
		var width := 174.0 if dual else 264.0
		var height := width * XUANLING_PORTRAIT.get_height() / float(XUANLING_PORTRAIT.get_width())
		var drift := 0.0 if reduced else 26.0 * smoothstep(24,36,t)
		var origin := Vector2(640.0+width*0.075+drift-(145.0 if dual and i==0 else 0.0),304)
		var blend := smoothstep(0,7,37-t)*smoothstep(0,7,t)
		blend *= 1.0-0.62*smoothstep(origin.x-width*0.80,origin.x-width*0.49,rightmost_x)
		var transform := Transform2D(0.0,Vector2(-width,height)/176.0,0.0,origin)
		draw_mesh(_soft_portrait(p.kind),XUANLING_PORTRAIT,transform,Color(1,1,1,blend))
		return
	var size:=112.0 if dual else 160.0
	var opacity:=minf(1.0,t/7.0)
	# Leave fighters near the right wall visible through the cut-in.
	opacity *= 1.0-0.68*smoothstep(600.0-size*(2 if dual else 1),650.0-size*(2 if dual else 1),rightmost_x)
	var slide:=0.0 if reduced else pow(maxf(0.0,(t-30)/6.0),2)*size
	var x:=640.0+slide-(size if dual and i==0 else 0.0)
	if p.kind in [4,5]:
		var texture := XUANYI_PORTRAIT if p.kind == 4 else QINGYA_PORTRAIT
		var extent := 152.0 if dual else 224.0
		var inset := 14.0 + (extent*0.86 if dual and i==0 else 0.0)
		var drift := 0.0 if reduced else 26.0 * smoothstep(24,36,t)
		var origin := Vector2(640.0 - inset + drift, 302.0)
		var blend := opacity * smoothstep(0,7,37-t)
		var transform := Transform2D(0.0,Vector2(-1,1)*extent/176.0,0.0,origin)
		draw_mesh(_soft_portrait(p.kind),texture,transform,Color(1,1,1,blend))
		return
	draw_set_transform(Vector2(x,304),0,Vector2(-1,1)*size/176)
	bar(0,-100,180,94,-43,Color(INK,opacity*0.85))
	bar(0,-104,187,4,-3,Color(COLORS[i],opacity))
	var extent:=PORTRAITS.get_size()*0.5
	var region:=Rect2(Vector2(cell%2,cell>>1)*extent+Vector2(4,4),extent-Vector2(8,8))
	draw_texture_rect_region(PORTRAITS,Rect2(0,-176,176,176),region,Color(1,1,1,opacity))
	bar(0,-4,183,5,-5,Color(COLORS[i],opacity))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	for slot in 2: _portrait(slot)
	for i in 2:
		var p = duel.players[i]
		var hue: Color = COLORS[i]
		draw_set_transform(Vector2(i*640,0),0,Vector2(1-2*i,1))
		bar(14,12,282,34,-8,INK)
		bar(11,45,205,11,-4,INK)
		bar(62,30,223,12,-4,Color("3c3550"))
		bar(62,30,2.23*(p.health if duel.result else trail[i]),12,-4,Color("fff3bf"))
		bar(62,30,2.23*p.health,12,-4,hue)
		bar(62,30,2.23*p.health,3,-1,Color("ffffff70"))
		for j in range(1,10):
			bar(62+22.3*j,30,1,12,-4,Color("17142f70"))
		for j in 2:
			bar(56+j*79,48,76,5,-2,Color("39334f"))
			bar(56+j*79,48,76*clampf((p.energy-j*50)/50.0,0,1),5,-2,Color("ffdc75"))
		bar(17,15,43,38,-9,hue)
		bar(20,18,36,32,-8,INK.lightened(0.1))
		if p.kind==3:
			draw_set_transform(Vector2.ZERO)
			ink_icon(self,i,Rect2(16 if i==0 else 586,16,38,36))
		elif p.kind==2:
			draw_set_transform(Vector2.ZERO)
			nar_icon(self,i,Rect2(16 if i==0 else 586,16,38,36))
		elif p.kind==1:
			draw_set_transform(Vector2.ZERO)
			boxer_icon(self,i,Rect2(16 if i==0 else 586,16,38,36))
		elif p.kind==4:
			draw_set_transform(Vector2.ZERO)
			xuanyi_icon(self,i,Rect2(16 if i==0 else 586,16,38,36))
		elif p.kind==5:
			draw_set_transform(Vector2.ZERO)
			qingya_icon(self,i,Rect2(16 if i==0 else 586,16,38,36))
		elif xuanling[i]:
			draw_set_transform(Vector2.ZERO)
			draw_texture_rect_region(HERO_PORTRAITS[i],Rect2(16 if i==0 else 586,16,38,36),
				Rect2(130 if i==0 else 114,31,76,72))
		else:
			draw_texture_rect_region(BOT,Rect2(17,17,35,34),Rect2(397,195,32,31),hue)
			draw_set_transform(Vector2.ZERO)
		if p.kind == 5:
			var intent_x := 214 if i == 0 else 362
			label("剑意",intent_x,55,8,PAPER,22)
			for j in 2:
				bar(intent_x+23+j*10,50,7,5,-1,Color("ffe08a") if j<p.sword_intent else Color("39334f"))
		var title := _fighter_title(i,p)
		label(title,65 if i==0 else 520,26,12 if p.kind or title.length()>2 else 15,hue,60)
		label("P1" if i==0 else ("陪练" if training else "敌方" if adventure_mode else ("CPU" if GameInput.solo else "P2")),(125 if i==0 else 487) if training else (108 if i==0 else 503),25,10,PAPER,30)
		_draw_chain(i,hue)
		label("%3d HP"%p.health,241 if i==0 else 354,26,11)
		if p.spirit and p.state==p.State.ATTACK and p.move==5 and not duel.result:
			_draw_breath(i,p)
		elif p.spirit and p.energy==100 and not duel.result:
			label("焚息可用",216 if i==0 else 366,55,10,Color("ffbd64"),58)
		elif p.energy>=50 and p.kind != 5 and not duel.result:
			label("MAX" if p.energy==100 else "READY",220 if i==0 else 381,55,9,Color("ffea91"))
	draw_colored_polygon(PackedVector2Array([Vector2(320,5),Vector2(349,30),Vector2(320,58),Vector2(291,30)]),Color("ffda91"))
	draw_colored_polygon(PackedVector2Array([Vector2(320,8),Vector2(346,30),Vector2(320,55),Vector2(294,30)]),INK)
	label("训练" if training else "VS",290,36,14 if training else 17,PAPER,60)
	for i in 2:
		if training and i == 1: continue
		var ranged: bool = xuanling[i] or duel.players[i].kind in [2,3,4,5]
		if duel.players[i].kind == 3:
			var painter = duel.players[i]
			var icon_x := 77 if i==0 else 562
			for k in 3:
				var at := Vector2(icon_x+(1-2*i)*23*k,61)
				var ready: bool = [painter.can_ranged(),painter.energy>=50,painter.energy>=100][k]
				River.stamp(self,[12,6,11][k],at,Vector2(21,21),1,1.0 if ready else .35)
		if duel.players[i].kind == 3 and duel.players[i].ink_cooldown > 0:
			var width: float = 22.0 * (1.0-duel.players[i].ink_cooldown/float(duel.players[i].moves[8].cooldown))
			bar(201+i*405,347,width,2,0,COLORS[i])
		for j in (8 if ranged else 7):
			var x := 10+i*(405 if ranged else 431)+j*26+(9 if j>=4 else 0)
			bar(x,324,21,20,-3,Color("2a2943"))
			bar(x-3,344,21,1,0,Color(COLORS[i],0.6))
			var key := String(keys[i][j]).trim_prefix("手柄 ").trim_prefix("左摇杆")
			label(key,x-2,339,13 if key.length() == 1 else 9,COLORS[i],21)
			if ACTIONS[j] != "":
				var action: String = ACTIONS[j]
				if j==7 and duel.players[i].kind==3 and not duel.players[i].ink.is_empty() and duel.players[i].can_ranged():
					action="换位"
				elif j==7 and duel.players[i].kind==3: action="落款"
				elif j==6 and duel.players[i].kind==3: action="泼墨"
				elif j==6 and duel.players[i].kind==4: action="扇阵"
				elif j==7 and duel.players[i].kind==4: action="血步"
				elif j==6 and duel.players[i].kind==5: action="风斩"
				elif j==7 and duel.players[i].kind==5: action="云突"
				label(action,(x+10) if j == 0 else x-5,320,10,Color(COLORS[i],0.94),27)
	var hint:="Esc 暂歇   /   满气 防御 + 技能" if inn_encounter else "Tab 帮助   /   满能量 防御 + 技能"
	if adventure_mode:
		hint="↑ 可登屋脊、石柱与廊桥  /  Tab"
	for i in 2:
		if xuanling[i] and duel.players[i].energy==100:
			hint="焚息  /  按住 %s 再按 %s"%[keys[i][5],keys[i][6]]
			break
	if NetDuel.phase>=NetDuel.LOADING:
		hint="你是 P%d   ·   %d ms   ·   Esc 离开"%[NetDuel.seat+1,NetDuel.latency]
		if not duel.result and (NetDuel.countdown>0 or NetDuel.stall>24):
			var prompt:="等待对方" if NetDuel.stall>24 or NetDuel.phase==NetDuel.LOADING else ("开战" if NetDuel.countdown<=24 else str(ceili((NetDuel.countdown-24)/42.0)))
			bar(250,110,150,49,-10,INK)
			label(prompt,245,144,26,Color("ffda91"),150)
	if training:
		var dummy = duel.players[1]
		bar(240,307,391,39,-5,Color("10192cf2"))
		bar(240,307,4,39,-5,COLORS[0])
		var stats := [dummy.chain_hits,dummy.last_damage,dummy.chain_damage,dummy.best_damage]
		for j in 4:
			var sx := 250 + 95*j
			label(["连击","本次伤害","连招伤害","最高伤害"][j],sx,323,10,PAPER,48)
			label(str(stats[j]),sx+48,324,14,COLORS[0] if j<3 else Color("ffd478"),36)
		label("R  复位     收招回满能量     防御 + 技能  大招     Esc  菜单",246,340,10,COLORS[0],378)
		if dummy.idle_ticks > 0:
			bar(235,345,391.0*dummy.idle_ticks/dummy.REFILL_TICKS,2,0,COLORS[1])
	else:
		label(hint,233,339,10,PAPER,174)
	if duel.result:
		draw_rect(Rect2(0,0,640,360),Color("0a0a204d"))
		var hue: Color = PAPER if duel.result=="DRAW" else COLORS[0 if duel.players[0].health else 1]
		bar(138,111,404,110,-44,hue)
		bar(125,115,434,102,-40,INK)
		var kicker: String = "MATCH   /   END"
		var headline: String = str(duel.result)
		if adventure_result:
			kicker = "TRIAL   /   CLEAR" if adventure_won else "TRIAL   /   FAILED"
			headline = "试炼通过" if adventure_won else "试炼中止"
		if inn_encounter:
			kicker="浮 生 劫    /    客 栈 惊 梦"
			headline="胜" if duel.result=="P1 WINS" else "惜败"
		label(kicker,0,139,12,hue,640)
		label(headline,0,177,36,PAPER,640)
		var line:="R   REMATCH      •      ESC   MENU"
		if adventure_result:
			line="ENTER   返回冒险地图"
		elif NetDuel.phase==NetDuel.OVER:
			line="R  再战     /     Esc  离开"
			if NetDuel.votes[NetDuel.seat]: line="等待对手同意再战    /    Esc 离开"
			elif NetDuel.votes[1-NetDuel.seat]: line="对手邀请再战    /    R 同意    /    Esc 离开"
		if inn_encounter:line="归 入 画 卷"
		label(line,0,202,11,hue,640)
