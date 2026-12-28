extends Control
const UmbrellaRules=preload("res://scripts/characters/shenbaiye/rules.gd")
const Print=preload("res://scripts/presentation/manga.gd")
const Panels=preload("res://scripts/presentation/duel_panels.gd")
const Finish=preload("res://scripts/presentation/round_finish.gd")
const CameraFrame=preload("res://scripts/presentation/duel_camera.gd")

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
const COLORS := [Print.CYAN, Print.CORAL]
const INK := Color("111328")
const PAPER := Print.PAPER
var keys := [[],[]]
var drill_key_available:=true

func _ready():
	if not adventure_mode and not inn_encounter:texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	GameInput.prompt_device_changed.connect(_read_keys)
	GameInput.bindings_changed.connect(_read_keys)
	_read_keys()

func _read_keys():
	keys=[[],[]]
	drill_key_available=true
	for action in GameInput.REBINDABLE_ACTIONS:
		if not String(action).begins_with("p1_"):continue
		for binding in InputMap.action_get_events(action):
			if binding is InputEventKey and (binding.keycode==KEY_F3 or binding.physical_keycode==KEY_F3):
				drill_key_available=false
	var online := NetDuel.phase >= NetDuel.LOADING or NetRoom.phase >= NetRoom.LOADING
	for i in 2:
		for suffix in SUFFIX:
			keys[i].append(GameInput.prompt_text("p%d_"%(1 if online else i+1)+suffix))
	queue_redraw()

const ACTIONS := ["移动","","跳跃","冲刺","普攻","防御","技能","远攻"]
var duel
var reduced := false
var adventure_mode := false
var training := false
var touch_play:=false
var adventure_result := false
var inn_encounter := false
var adventure_won := false
var counts := [0,0]
var best := [0,0]
var blocks := [0,0]
var perfect := [0,0]
var round_mark:=""
var intro_shutters:=false
var round_status:=""
var outcome_owner:=false
var finisher_pending := false
const SUFFIX=["left","right","jump","dash","attack","guard","skill","ranged"]
var last_hit := [-100,-100]
var chain_damage := [0,0]
var last_parry := [-100,-100]
var last_step := [-100,-100]

func clear_hits() -> void:
	end_slot=Rect2()
	for i in 2:
		trail[i]=float(duel.players[i].health)
		_last_hp[i]=trail[i]
		_hold[i]=0.
	counts = [0,0]
	best=[0,0]
	blocks=[0,0]
	perfect=[0,0]
	last_hit = [-100,-100]
	chain_damage = [0,0]
	last_parry = [-100,-100]
	last_step = [-100,-100]

func register_guard_step(side:int) -> void:
	if not adventure_mode and not inn_encounter and side in [0,1]:
		last_step[side]=duel.tick

func register_hit(event: Dictionary) -> void:
	var i: int = event.source
	if event.blocked:
		counts[i] = 0
		chain_damage[i] = 0
		blocks[1-i]+=1
		if event.get("perfect",false):
			perfect[1-i]+=1
			last_parry[1-i]=duel.tick
		return
	counts[i] = counts[i]+1 if event.continued else 1
	chain_damage[i]=(chain_damage[i] if event.continued else 0)+int(event.get("actual_damage",0))
	best[i]=maxi(best[i],counts[i])
	last_hit[i] = duel.tick

func _impact_readout(i:int,hue:Color) -> void:
	if duel.result or duel.pending_result or finisher_pending or (duel.relay and duel.relay.ready>0):return
	if touch_play and training:return
	var released:int=duel.players[i].break_at
	var defense:int=maxi(released,maxi(last_parry[i],last_step[i]))
	var parry:bool=defense>last_hit[i]
	var age:int=duel.tick-(defense if parry else last_hit[i])
	var duration:=32 if parry else 47
	if age<0 or age>=duration or (not parry and counts[i]<2):return
	# Reserve the two fighters' silhouettes, touch pause and the relay bench.
	var y:=91. if duel.relay or round_mark!="" or (touch_play and MobileDisplay.options.show_fps) else 68.
	var x:float=69. if touch_play else 10.
	for side in 2:
		if portrait_ticks[side]>0 and int(portrait_right[side])==i and not portrait_bottom[side]:return
	if panel_clearance(i,x+110.,y+38.,y)<.88:
		x=149.
		for at in projected:
			var px:float=at.x if i==0 else 640.-at.x
			if px>=x-40 and px<=x+145 and at.y-projected_height<y+42:return
	var opacity:=smoothstep(0.,10.,duration-age)
	var punch:=0. if reduced else 1.-smoothstep(0.,6.,age)
	x-=punch*5.
	if i==1:x=640.-x-106.
	var center:=Vector2(x+53.,y+16.)
	draw_set_transform(center,(-.04 if i==0 else .04),Vector2.ONE*(1.+.06*punch))
	draw_texture_rect(SCROLL,Rect2(-63,-31,126,56),false,Color(1,1,1,opacity))
	if parry:
		var feedback:="爆气脱身" if released==defense else ("借势闪身" if last_step[i]==defense else "完美防御")
		_brushed(feedback,-48,6,96,17,Color(BRASS,opacity))
	else:
		Print.text(self,str(counts[i]),-47,9,25,Color(BRASS if counts[i]>=5 else hue,opacity),39,1,900)
		label("连击",-6,0,13,Color(PAPER,opacity),43)
		label("%d 伤害"%chain_damage[i],-9,11,9,Color(BRASS,opacity),50)
	draw_set_transform(Vector2.ZERO)

func _draw_chain(i: int,hue: Color) -> void:
	if not adventure_mode and not inn_encounter:
		_impact_readout(i,hue)
		return
	var age: int = duel.tick-last_hit[i]
	if counts[i]<2 or age>=42 or duel.result:
		return
	var a:=clampf((42-age)/10.0,0,1)
	var shift:=0 if reduced else maxi(0,6-age)
	var x:float=24-shift if i==0 else 535+shift
	if touch_play:
		# Keep the pause button and relay roster clear. Training already
		# displays the live chain in its own strip.
		if training:return
		var y:=90 if duel.relay or round_mark!="" else 64
		x=78.-shift if i==0 else 485.+shift
		for foot:Vector2 in projected:
			if foot.x>x-30 and foot.x<x+109 and foot.y-projected_height<y+25:
				x=201. if i==0 else 361.
				break
		bar(x,y,78,24,-6,Color(INK,a*.9))
		bar(x,y,4,24,-6,Color(hue,a))
		label(str(counts[i]),x+3,y+19,19,Color(hue,a),30)
		label("连击",x+32,y+17,14,Color(PAPER,a),39)
		bar(x-6,y+24,78*(1-age/42.0),2,0,Color(hue,a))
		return
	bar(x,70,84,25,-7,Color(INK,a*0.88))
	bar(x,70,4,25,-7,Color(hue,a))
	label(str(counts[i]),x+3,90,21,Color(hue,a),27)
	label("连击",x+34,88,14,Color(PAPER,a),38)
	bar(x-7,95,81*(1-age/42.0),2,0,Color(hue,a))
func _mechanism_gauge(i:int,w,show_state:=true)->void:
	if w.passive:return
	var text:="悟巧 %d"%w.health
	var tint:=Color("a7f6dc")
	if not w.health:
		text="悟巧损毁"
		tint=Print.DIM
	elif w.sleep_ticks>0:
		text="重启 %.1f"%(w.sleep_ticks/60.)
		tint=Color("ffbb80")
	elif w.cool>0:
		text="回弦 %.1f"%(w.cool/60.)
		tint=BRASS
	if show_state:label(text,210 if i==0 else 365,55,10,tint,65)
	var bird=w.bird
	var bx:=164 if i==0 else 414
	if bird.state==bird.BROKEN:
		label("远攻修复",bx,24,10,BRASS,62)
	elif w.repairing():
		var remaining:int=bird.REPAIR_TICKS-bird.t
		label("修复 %.1f秒"%(ceili(remaining/6.)*.1),bx,23,10,Color("a7f6dc"),62)
		bar(bx,26,62,2,-1,Color("29443e"))
		var extent:float=62.*bird.t/bird.REPAIR_TICKS
		bar(bx if i==0 else bx+62-extent,26,extent,2,-1,Color("a7f6dc"))
	# Keep the health strip at the automaton's feet and status text in the HUD.
	var foot:Vector2=companion_feet[i]
	if foot.is_finite():
		var x:=foot.x
		var y:=foot.y
		var hp:=clampf(float(w.health)/maxi(1,w.max_health),0.,1.)
		var fill:Color=TEAM_TINT[i]
		if w.sleep_ticks>0:fill=fill.lerp(Print.DIM,.62)
		bar(x-24,y,51,7,-3,INK)
		bar(x-23,y+1,48,5,-2,BRASS)
		bar(x-22,y+2,46,3,-1,Color("342432"))
		var width:=maxf(1.,roundf(46.*hp))
		var start:=x-22 if i==0 else x+24-width
		bar(start,y+2,width,3,-1,fill)
		bar(start,y+2,width,1,-.4,fill.lightened(.44))
		for k in [1,2,3]:
			bar(x-22+11.5*k,y+2,1,2,-.7,Color(INK,.72))
		var cap:=x-24 if i==0 else x+24
		_diamond(cap,y+3.5,4.5,INK)
		_diamond(cap,y+3.5,3.,BRASS if w.sleep_ticks>0 else TEAM_TINT[i])
		_diamond(cap,y+3.5,1.4,INK if w.cool>0 or w.sleep_ticks>0 else PAPER)

	if w.warn_time>0 and (not w.health or w.warn in ["悟巧 · 护主","悟巧 · 空接","快速上弦","悟巧 · 归位"]):
		label(w.warn,40 if i==0 else 397,75,11,tint,203)

func _umbrella_gauge(i:int,p)->void:
	var u:Dictionary=p.umbrella
	var caption:String=["杀意 "+UmbrellaRules.amount_text(u.units),"一伞两生","","归伞"][u.phase]
	var tint:=Color("e2efff")
	if u.phase==UmbrellaRules.Phase.YELAN:
		# Round up so the HUD never shows zero while another attack can start.
		var tenths:=ceili(float(u.ticks)/6.0)
		caption="夜阑 %.1f秒"%(tenths*.1) if tenths>0 else "收势"
		tint=Color("ff9d9b")
		var ready:=UmbrellaRules.can_start(p,5)
		label("奥义" if ready else "已用" if u.finish_damage else "收剑",60 if i==0 else 554,55,10,Print.GOLD if ready else Print.DIM,26)
	label(caption,210 if i==0 else 365,55,11 if touch_play else 10,tint,65)

# The same clock replaces the two energy segments in training and versus.
func _night_bar(p)->void:
	var width:float=118.*p.umbrella.ticks/UmbrellaRules.NIGHT_TICKS
	bar(89,48,118,7,-3,Color("402533"))
	if width>0.:
		bar(89,49,width,5,-2,Color("eb4458"))
		bar(89,49,width,1.5,-.6,Color("ffc6be"))

func _draw_breath(i:int,p) -> void:
	var x:=22 if i==0 else 477
	var spec:Dictionary=p.moves[5]
	var elapsed:int=p.age-spec.start
	var fire:=Color("ff9b45")
	var text:="灵狐 · 焚息" if elapsed>=0 else "灵狐 · 蓄势"
	if elapsed>=spec.active: text="灵狐 · 收势"
	var pct:=clampf(1.0-float(elapsed)/spec.active,0,1)
	if elapsed<0: pct=float(p.age)/spec.start
	if not adventure_mode and not inn_encounter:
		# This move has already spent the meter. Its eight segments can
		# show the remaining breath without covering a high-platform fight.
		var from:=56. if i==0 else 584.
		var cell:=155./float(spec.hits)
		for n in spec.hits:
			var xx:float=from+cell*n if i==0 else from-cell*(n+1)
			var lit:=(cell-2.)*clampf(pct*spec.hits-n,0,1)
			bar(xx,48,cell-2.,5,-2,Color("523944"))
			bar(xx if i==0 else xx+cell-2.-lit,48,lit,5,-2,fire)
		label("%s %d"%[text.right(2),p.dealt],211 if i==0 else 363,55,10,Color("ffdb93"),66)
		return
	bar(x,104,140,26,-6,Color("191329ef"))
	bar(x,104,4,26,-6,fire)
	label(text,x+6,120,12,Color("ffe2a5"),82)
	label("%d 伤害"%p.dealt,x+84,120,10,PAPER,48)
	for n in spec.hits:
		bar(x+3+n*16,124,14,3,-1,Color("493447"))
		bar(x+3+n*16,124,14*clampf(pct*8-n,0,1),3,-1,fire)

var trail := [100.0,100.0]
var _last_hp := [100.,100.]
var _hold := [0.,0.]

func label(s: String,x: float,y: float,size_px: int,c: Color=PAPER,span: int=-1) -> void:
	Print.text(self,s,x,y,size_px,c,span,1 if span>0 else 0,760 if size_px>=13 else 620)

func bar(x: float,y: float,w: float,h: float,slant: float,c: Color) -> void:
	if w<=0:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),
		Vector2(x+w+slant,y+h),Vector2(x+slant,y+h)]),c)

func _process(delta: float) -> void:
	for i in 2:
		var hp:=float(duel.players[i].health)
		if adventure_mode or inn_encounter:
			trail[i]=move_toward(trail[i],hp,delta*27.)
			continue
		if hp>_last_hp[i] or duel.result:
			trail[i]=hp
			_hold[i]=0.
		elif hp<_last_hp[i]:
			_hold[i]=.11 if not reduced else 0.
		_last_hp[i]=hp
		_hold[i]=maxf(0.,_hold[i]-delta)
		if _hold[i]<=0.:
			trail[i]=move_toward(trail[i],hp,delta*maxf(38.,4.*absf(trail[i]-hp)))
	queue_redraw()

const PORTRAITS = preload("res://assets/arena/cutins.png")
var portrait_ticks := [0,0]
var rightmost_x := 0.0
var leftmost_x:=640.0
var projected:=[Vector2(160,280),Vector2(480,280)]
var projected_height:=65.
var companion_feet:Array[Vector2]=[Vector2.INF,Vector2.INF]
var end_slot:=Rect2()
var portrait_right:=[true,false]
var portrait_compact:=[false,false]
var portrait_bottom:=[false,false]

func track_actors(a):
	for i in 2:
		projected[i]=a.position+Vector2(CameraFrame.pose(a,i),280.+a.players[i].y)*a.camera_zoom
		companion_feet[i]=Vector2.INF
		var actor=a.players[i]
		if actor.kind!=8 or actor.health<=0:continue
		var w=actor.works
		if w.passive or w.health<=0 or (w.cast and w.seq.confirmed):continue
		var at:=Vector2(w.x,280+w.y)
		if w.seat<0:at=Vector2(clampi(actor.x-55*actor.face,23,actor.right_wall+9),280+actor.y)
		if Engine.has_meta(&"hd_action_sheets") and w.action=="追击":
			# Project below the lower pair of feet rather than across a face.
			at.y=280.+maxf(w.y,actor.y)
		var foot:Vector2=(a.position+at*a.camera_zoom).round()
		if foot.x>=0 and foot.x<=640 and foot.y>=58 and foot.y<=348:
			companion_feet[i]=Vector2(clampf(foot.x,30.,610.),foot.y+6.)
	if companion_feet[0].is_finite() and companion_feet[1].is_finite():
		var gap:Vector2=(companion_feet[0]-companion_feet[1]).abs()
		if gap.x<58. and gap.y<10.:
			var lower:=1 if companion_feet[1].y>=companion_feet[0].y else 0
			companion_feet[lower].y=companion_feet[1-lower].y+10.

	projected_height=66.*a.camera_zoom
	if not adventure_mode and not inn_encounter and not training and duel.pending_result!="" and not end_slot.has_area():
		end_slot=Finish.dock(projected,projected_height,round_mark!="")
	leftmost_x=minf(projected[0].x,projected[1].x)
	rightmost_x=maxf(projected[0].x,projected[1].x)
	# The resting close-up lasts longer than the approach. Reserve the
	# empty side of that shot before the card is revealed.
	var gaps:=Vector2(leftmost_x,640.-rightmost_x)
	var tight:bool=not reduced and not a.cinematic.is_empty() and a.cinematic.get("awakening",0)!=3 and not adventure_mode and not inn_encounter
	if tight and (portrait_ticks[0]==36 or portrait_ticks[1]==36):
		var z:=CameraFrame.CAST_ZOOM
		var origin:=CameraFrame.cast_x(CameraFrame.pose(a,int(a.cinematic.player)),z,a.players[0].right_wall)
		var x0:=origin+CameraFrame.pose(a,0)*z
		var x1:=origin+CameraFrame.pose(a,1)*z
		# A distant opponent outside the close-up cannot obscure a panel.
		if x0 < -36. or x0 > 676.:x0=x1
		if x1 < -36. or x1 > 676.:x1=x0
		gaps=Vector2(minf(x0,x1),640.-maxf(x0,x1))
	for i in 2:
		if portrait_ticks[i]==0:portrait_compact[i]=false
		if portrait_ticks[i]==36:
			if portrait_ticks[1-i]==36:portrait_right[i]=i==1
			elif portrait_ticks[1-i]>0:portrait_right[i]=not portrait_right[1-i]
			else:portrait_right[i]=gaps.y>=gaps.x
			portrait_compact[i]=maxf(gaps.x,gaps.y)<268.
		# Keep the narrow panel through fade-out even after the other move
		# is interrupted. Expanding here would briefly hide the survivor.
		if portrait_ticks[i]>0 and portrait_ticks[1-i]>0:
			portrait_compact[i]=true
			if a.players[0].right_wall>608 and maxf(projected[0].y,projected[1].y)<200.:
				portrait_bottom[i]=true
				continue
		if portrait_ticks[i]==36:
			var edge:=int(portrait_right[i])
			var wide:=184. if portrait_compact[i] else 232.
			portrait_bottom[i]=(not tight or portrait_ticks[1-i]>0) and panel_clearance(edge,wide,169. if portrait_compact[i] else 210.)<.7 and panel_clearance(edge,184.,300.,202.)>.74

func panel_clearance(right:int,w:float,end_y:float,start_y:=0.)->float:
	var clear:=1.
	for at in projected:
		var x:float=640.-at.x if right else at.x
		if x< -36 or x>w+41:continue
		var vertical:=maxf(smoothstep(end_y-6,end_y+10,at.y-projected_height),1.-smoothstep(start_y-15,start_y,at.y))
		clear=minf(clear,maxf(smoothstep(w-2,w+38,x),vertical))
	return clear

func advance_portraits(started: bool):
	for i in 2:
		var p = duel.players[i]
		if p.kind==7 and (duel.awakening_mask() & (1 << i)):
			var elapsed:int=duel.cinematic.age
			if duel.cinematic.phase==&"stop":elapsed+=duel.CINEMATIC_SLOW_FRAMES
			portrait_ticks[i]=maxi(0,36-elapsed)
		elif p.state!=p.State.ATTACK or p.move!=5:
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
		6: return "燕迟"
		7: return "沈白夜"
		8: return "墨千机"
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
	if not adventure_mode and not inn_encounter and p.kind!=2:
		Panels.strip(self,i)
		return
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

const TEAM_TINT := [Print.CYAN,Print.CORAL]
const BRASS := Print.GOLD
const WASH := Color("0b1b21f5")

func _diamond(x:float,y:float,r:float,tint:Color):
	draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x,y-r),
		Vector2(x+r,y),Vector2(x,y+r)]),tint)

func _round_face(i:int,p):
	var center:=Vector2(32,32)
	draw_circle(center,24.,WASH)
	var rim:=PackedVector2Array()
	for j in 40:
		rim.append(center+Vector2.from_angle(TAU*j/40.)*20.)
	if p.kind==2:
		# This fighter uses its original directional atlas.
		var uv:=PackedVector2Array()
		for point in rim:
			var local:Vector2=(point-center)/40.
			if i==1:local.x*=-1.
			uv.append((Vector2(40,19.5)+local*Vector2(28,27))/NAR[i].get_size())
		draw_polygon(rim,PackedColorArray([Color.WHITE]),uv,NAR[i])
	else:
		var slot:=Panels.slot(p)
		Panels._paint(self,slot,rim,center,40./Panels.SCALE[slot],1.,p.kind==7 and p.umbrella.phase==2)
	draw_arc(center,20.5,0.,TAU,48,BRASS,1.,true)
	draw_arc(center,22.6,.48,TAU-.48,48,COLORS[i],1.6,true)

func _side_name(i:int) -> String:
	if training:return "陪练" if i==1 else "我方"
	if NetRoom.phase>=NetRoom.LOADING:
		if NetRoom.cpu_battle() and i==1:return "电脑"
		return "我方" if NetRoom.seat==i else "对手"
	if NetDuel.phase>=NetDuel.LOADING:return "我方" if NetDuel.seat==i else "对手"
	if GameInput.solo:return "我方" if i==0 else "电脑"
	return "P%d"%(i+1)

func _ink_gauge(i:int,p):
	# Both sides paint from the portrait inwards. The transform only mirrors art.
	var maximum:=maxf(1.,float(p.max_health))
	var hp:=clampf(float(p.health),0.,maximum)
	var critical:=hp<=maximum*.25 and hp>0.
	var color:Color=TEAM_TINT[i]
	draw_texture_rect(SCROLL,Rect2(-9,-17,310,110),false)
	if p.kind==3:
		draw_texture_rect(SCROLL,Rect2(143,4,100,34),false)
	bar(64,14,31,13,-4,color)
	# Gilded outline, buffered damage, then the actual health and its bright tip.
	var border:=PackedVector2Array([Vector2(62,31),Vector2(279,31),Vector2(284,38),
		Vector2(277,45),Vector2(60,45),Vector2(56,38),Vector2(62,31)])
	draw_colored_polygon(border.slice(0,6),Color("212635"))
	draw_polyline(border,BRASS,1.,true)
	for x in [56,284]:_diamond(x,38,1.9,BRASS)
	var width:=215.*hp/maximum
	if not duel.result and hp>0.:
		bar(63,32.5,215.*clampf(trail[i],hp,maximum)/maximum,11,-3,Color("ffcf8c"))
	bar(63,32.5,width,11,-3,color)
	bar(63,32.5,width,1.5,-.4,Color("ffffff89"))
	bar(61.1,39.5,width,4,-1.1,Color("091a373d"))
	bar(60.4,42,width,1.5,-.4,Color("0715264a"))
	if hp>0.:bar(63+width-1.4,32.5,1.4,11,-3,PAPER)
	for pos in [115.25,169.,222.75]:
		var mid:bool=pos==169.
		_diamond(pos,31,1.9 if mid else 1.3,BRASS)
		_diamond(pos,45,1.9 if mid else 1.3,BRASS)
	# The gold damage trail carries the hit. Keep the side colour at low HP.
	if critical:
		var glow:=.9 if reduced or not GameInput.flash else .65+.25*cos(duel.tick*.13)
		draw_polyline(border,Color("ff855a",glow),1.4,true)
	if p.kind==7 and p.umbrella.phase==UmbrellaRules.Phase.YELAN:
		_night_bar(p)
	elif not (p.spirit and p.state==p.State.ATTACK and p.move==5 and not duel.result):
		for j in 2:
			var fill:=clampf((p.energy-j*50)/50.,0.,1.)
			bar(60+j*76,48,74,7,-3,BRASS if fill==1. else Color("84684c"))
			bar(61+j*76,49,72,5,-2,Color("322f36"))
			var energy_ink:=Color("edb451") if fill==1. else Color("ac7848")
			if p.kind==7:energy_ink=Color("c1dbfa")
			bar(61+j*76,49,72*fill,5,-2,energy_ink)
			bar(61+j*76,49,72*fill,1.5,-.6,PAPER if fill==1. else BRASS)
	_round_face(i,p)
	draw_set_transform(Vector2.ZERO)
	Print.text(self,_side_name(i),62 if i==0 else 548,24,10,INK,30,1,900)
	_brushed(_fighter_title(i,p),98 if i==0 else 478,26,64,16,PAPER)
	Print.text(self,str(int(hp)),230 if i==0 else 359,27,20,Color("ff907d") if critical else PAPER,51,1,900)

const SCROLL=preload("res://assets/ui/duel_scroll.png")
const BRUSH=preload("res://assets/fonts/DuelBrush.ttf")

func _brushed(text:String,x:int,y:int,w:int,px:int,tint:Color):
	for k in text.length():
		if not BRUSH.has_char(text.unicode_at(k)):
			label(text,x,y,px,tint,w)
			return
	draw_string(BRUSH,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER,w,px,tint)

func _seal():
	Paint.stamp(self,BANNERS,Vector2i(1,3),0,Rect2(278,1,84,64))
	if duel.clock.enabled:
		var seconds:int=duel.clock.seconds()
		var warning:=seconds<=10
		Print.text(self,"%02d"%seconds,295,40,24,Print.CORAL if warning else BRASS,50,1,900)
	else:
		_brushed("训练" if training else "战",296,38 if training else 42,48,16 if training else 26,BRASS)

func _stage_title(online:bool):
	var y:=318 if online else 336
	var fade:=1.-smoothstep(136.,165.,duel.tick)
	var accent:=Color(BRASS,fade)
	draw_set_transform(Vector2(320,y))
	draw_texture_rect(SCROLL,Rect2(-82,-26,164,54),false,Color(1,1,1,.8*fade))
	for i in 2:
		draw_set_transform(Vector2(320,y),0.,Vector2(1-2*i,1))
		draw_line(Vector2(41,5),Vector2(63,-6),accent,.8,true)
		for j in 3:
			var stem:=Vector2(45+j*5,3-j*2.5)
			var tip:=stem+Vector2(5,-8) if j!=1 else stem+Vector2(10,1)
			var dir:=(tip-stem).orthogonal().normalized()*1.6
			draw_colored_polygon(PackedVector2Array([stem,stem.lerp(tip,.5)+dir,tip,stem.lerp(tip,.6)-dir]),accent)
	draw_set_transform(Vector2.ZERO)
	_brushed(GameInput.map_name() if round_status=="" else "六境连战",273,y+6,94,16,Color(Print.GOLD,fade))

func _action_label(p,j:int)->String:
	var action: String = ACTIONS[j]
	if j==7 and p.kind==3 and not p.ink.is_empty() and p.can_ranged():
		action="换位"
	elif j==7 and p.kind==3: action="落款"
	elif j==6 and p.kind==3: action="泼墨"
	elif j==6 and p.kind==4: action="扇阵"
	elif j==7 and p.kind==4: action="血步"
	elif j==6 and p.kind==6: action="坠雪"
	elif j==7 and p.kind==6: action="化龙"
	elif j==6 and p.kind==8: action="千络"
	elif j==7 and p.kind==8: action="修复" if p.works.bird.state==p.works.Bird.BROKEN else "青鸢"
	elif j==6 and p.kind==7: action="绝影" if p.umbrella.phase==2 else "花舞"
	elif j==7 and p.kind==7: action="剑气" if p.umbrella.phase==2 else "杀意"
	elif j==6 and p.kind==5: action="风斩"
	elif j==7 and p.kind==5: action="云突"
	return action

func _draw() -> void:
	if intro_shutters or duel==null or duel.victory_left>0:return
	var versus:=not adventure_mode and not inn_encounter
	if versus and duel.result and not adventure_result and not outcome_owner and not finisher_pending:
		if duel.relay:_team_result()
		else:_result_panel()
		return
	if versus and not reduced and not finisher_pending and GameInput.flash and MobileDisplay.options.particles:
		Finish.edge_ink(self)
	for slot in 2:
		_portrait(slot)
		var caster=duel.players[slot]
		if caster.kind==8 and caster.works.cast and caster.works.seq.confirmed and not reduced and GameInput.flash:
			var m=duel.poses[slot]
			if m!=null and m.drawing!=null:m.drawing.panel(self,caster)
	for i in 2:
		var p = duel.players[i]
		var hue: Color = COLORS[i]
		draw_set_transform(Vector2(i*640,0),0,Vector2(1-2*i,1))
		if versus:
			_ink_gauge(i,p)
		else:
			bar(14,12,282,34,-8,INK)
			bar(11,45,205,11,-4,INK)
			bar(210,45,65,13,-4,Color(INK,.94))
			bar(62,30,223,12,-4,Color("3c3550"))
			bar(62,30,2.23*(p.health if duel.result else trail[i]),12,-4,Color("fff3bf"))
			bar(62,30,2.23*p.health,12,-4,hue)
			bar(62,30,2.23*p.health,3,-1,Color("ffffff70"))
			for j in range(1,10):
				bar(62+22.3*j,30,1,12,-4,Color("17142f70"))
			if p.kind==7 and p.umbrella.phase==UmbrellaRules.Phase.YELAN:
				_night_bar(p)
			else:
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
			elif p.kind in [6,7,8]:
				draw_set_transform(Vector2.ZERO)
				_roster_card(Panels.slot(p),16 if i==0 else 586,16,38,36,hue)
			elif xuanling[i]:
				draw_set_transform(Vector2.ZERO)
				draw_texture_rect_region(HERO_PORTRAITS[i],Rect2(16 if i==0 else 586,16,38,36),
					Rect2(130 if i==0 else 114,31,76,72))
			else:
				draw_texture_rect_region(BOT,Rect2(17,17,35,34),Rect2(397,195,32,31),hue)
				draw_set_transform(Vector2.ZERO)
		var can_break:bool=duel.Defense.eligible(duel,i)
		if p.kind == 5 and not can_break:
			var intent_x := 214 if i == 0 else 362
			label("剑意",intent_x+4,55,10 if touch_play else 9,PAPER,22)
			for j in 2:
				var tint:=Color("ffe08a") if j<p.sword_intent else Color("554e65")
				if versus:
					_diamond(intent_x+33+j*11,52,4.5,BRASS)
					_diamond(intent_x+33+j*11,52,3.5,tint)
				else:bar(intent_x+30+j*10,49,7,6,-1,tint)
		if not versus:
			var title := _fighter_title(i,p)
			label(title,65 if i==0 else 515,26,12 if p.kind or title.length()>2 else 14,hue,60)
			label("P1" if i==0 else ("陪练" if training else "敌方" if adventure_mode else ("CPU" if GameInput.solo or NetRoom.cpu_battle() else "P2")),126 if i==0 else 484,25,10,PAPER,30)
			label("%3d HP"%p.health,241 if i==0 else 354,26,11)
		_draw_chain(i,hue)
		if can_break:
			label("爆气 ×%d"%duel.Defense.charges(p),213 if i==0 else 369,55,11,Color("86fff7"),57)
			if p.kind==8:_mechanism_gauge(i,p.works,false)
		elif p.kind==8 and not duel.result:
			_mechanism_gauge(i,p.works)
		elif p.kind==7 and not duel.result:
			_umbrella_gauge(i,p)
		elif p.spirit and p.state==p.State.ATTACK and p.move==5 and not duel.result:
			_draw_breath(i,p)
		elif versus and p.kind==4 and not p.fan.is_empty() and not duel.result:
			var fan_hint:String="回扇" if p.fan.back>=0 else "离手"
			if p.fan.lost>0:fan_hint="失扇 %.1f"%(ceilf(float(p.fan.lost)/6.)*.1)
			label(fan_hint,213 if i==0 else 369,55,10 if touch_play else 9,Color("ffb393"),57)
		elif versus and p.kind==3 and not p.ink.is_empty() and not p.ink.swapped and not duel.result:
			label("可换位",213 if i==0 else 369,55,10 if touch_play else 9,Color("81ffe2"),57)
		elif p.spirit and p.energy==100 and not duel.result:
			label("焚息可用",214 if i==0 else 367,55,11 if touch_play else 9,Color("ffcf7c"),58)
		elif p.energy>=50 and p.kind != 5 and not duel.result:
			label("满气" if p.energy==100 else "可用",213 if i==0 else 369,55,11 if touch_play else 9,Color("ffea91"),57)
		elif p.kind!=5 and not duel.result:
			label("%d 气"%p.energy,213 if i==0 else 369,55,11 if touch_play else 9,Print.DIM,57)
	if versus:
		_seal()
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(320,5),Vector2(349,30),Vector2(320,58),Vector2(291,30)]),Color("ffda91"))
		draw_colored_polygon(PackedVector2Array([Vector2(320,8),Vector2(346,30),Vector2(320,55),Vector2(294,30)]),INK)
		label("训练" if training else "VS",290,36,14 if training else 17,PAPER,60)
	if not versus and not inn_encounter:
		draw_rect(Rect2(0,304,640,56),Color("091326ec"))
		draw_rect(Rect2(0,304,640,1),Color("415570"))
		for i in 2:bar(12+i*407,304,206,2,-1,COLORS[i])
	if round_mark!="" and not intro_shutters:
		bar(266,60,116,19,-6,Color(INK,.95))
		label(round_mark,263,74,11,Print.GOLD,116)
	for i in 2:
		if training and i == 1: continue
		var ranged: bool = xuanling[i] or duel.players[i].kind in [2,3,4,5,6,8] or (duel.players[i].kind==7 and duel.players[i].umbrella.phase==2)
		if duel.players[i].kind == 3:
			var painter = duel.players[i]
			var icon_x := (174 if i==0 else 466) if versus else (169 if i==0 else 471)
			for k in 3:
				var at := Vector2(icon_x+(1-2*i)*20*k,20 if versus else 21)
				var ready: bool = [painter.can_ranged(),painter.energy>=50,painter.energy>=100][k]
				River.stamp(self,[12,6,11][k],at,Vector2(17,17),1,1.0 if ready else .35)
		if duel.players[i].kind == 3 and duel.players[i].ink_cooldown > 0:
			var width: float = 22.0 * (1.0-duel.players[i].ink_cooldown/float(duel.players[i].moves[8].cooldown))
			if versus:
				bar(163 if i==0 else 477-width,28,width,1.5,0,COLORS[i])
			else:
				bar(201+i*405,347,width,2,0,COLORS[i])
		if touch_play or versus:continue
		var net=NetDuel.phase>=NetDuel.LOADING or NetRoom.phase>=NetRoom.LOADING
		for j in (8 if ranged else 7):
			var x := 10+i*(405 if ranged else 431)+j*26+(9 if j>=4 else 0)
			var key := String(keys[i][j]).trim_prefix("手柄 ").trim_prefix("左摇杆")
			var held=Input.is_action_pressed("p%d_"%(1 if net else i+1)+SUFFIX[j])
			Print.key(self,key,Rect2(x-2,326,22,20),COLORS[i],held)
			if ACTIONS[j] != "":
				var action:=_action_label(duel.players[i],j)
				label(action,(x+10) if j == 0 else x-5,321,10,COLORS[i],27)
	var hint:=""
	var pad_hint:bool=GameInput.prompt_devices[0]==1
	if not versus:
		hint="↑ 可登屋脊、石柱与廊桥  /  Tab" if adventure_mode else "Esc 暂歇   /   满气 防御 + 技能"
		for i in 2:
			if xuanling[i] and duel.players[i].energy==100 and (i==0 or not GameInput.solo):
				hint="焚息  /  按住 [%s] 再按 [%s]"%[keys[i][5],keys[i][6]]
				break
	if NetDuel.phase>=NetDuel.LOADING:
		hint="你是 P%d   ·   %s   ·   Esc 离开"%[NetDuel.seat+1,NetDuel.connection_text()]
	if NetRoom.phase>=NetRoom.LOADING:
		hint="你是 P%d   ·   %s   ·   Esc 离开"%[NetRoom.seat+1,NetRoom.connection_text()]
	# Entrance owns the opening frame. Warn immediately if play stalls.
	if not duel.result and ((NetDuel.phase==NetDuel.PLAY and NetDuel.stall>24) or (NetRoom.phase==NetRoom.PLAY and NetRoom.stall>24)):
		var sync_y:=87 if touch_play and (duel.relay or round_mark!="") else 67
		bar(261,sync_y,122,22,-6,INK)
		label("等待同步…",260,sync_y+15,12,Print.GOLD,120)
	if pad_hint and (NetRoom.phase>=NetRoom.LOADING or NetDuel.phase>=NetDuel.LOADING):hint=hint.replace("Esc 离开","Back 离开")
	if touch_play and hint!="":
		var network=NetRoom if NetRoom.phase>=NetRoom.LOADING else NetDuel
		hint="联机  ·  "+network.connection_text() if MobileDisplay.options.show_link else ""
	if touch_play and MobileDisplay.options.show_fps:
		bar(14,60,64,18,-3,Color("10192ccd"))
		label("%d 帧"%Engine.get_frames_per_second(),14,73,11,PAPER,64)
	if training and touch_play:
		var dummy=duel.players[1]
		var tip:String=dummy.cue(duel.tick)
		if duel.players[0].kind==8 and dummy.drill==0:tip="守远召回 守攻上弦" if touch_play else "守＋远 召回　守＋攻 上弦"
		if duel.players[0].kind==7 and dummy.drill==0:tip="杀意满20觉醒" if duel.players[0].umbrella.phase==0 else "夜阑持续12秒"
		bar(107,58,426,22,-3,Color("10192ccd"))
		label(dummy.NAMES[dummy.drill],111,73,11,Print.CYAN,65)
		var values:=[dummy.chain_hits,dummy.last_damage,dummy.chain_damage,dummy.best_damage]
		for j in 4:
			var sx:=178+j*66
			label(["连击","伤害","总伤","最高"][j],sx,73,10,PAPER,26)
			label(str(values[j]),sx+25,74,13,Print.GOLD if j==3 else Print.CYAN,38)
		label(tip,443,73,10,PAPER,85)
		if dummy.idle_ticks>0:
			bar(105,80,426.*dummy.idle_ticks/dummy.REFILL_TICKS,2,0,COLORS[1])
		elif dummy.drill==dummy.Drill.PULSE:
			var wait:=posmod(dummy.STRIKE-duel.tick,dummy.TEMPO)
			bar(105,80,426.*(1.-float(wait)/dummy.TEMPO),2,0,Print.GOLD)
	elif training:
		var dummy = duel.players[1]
		bar(240,307,391,39,-5,Color("10192cf2"))
		bar(240,307,4,39,-5,COLORS[0])
		var stats := [dummy.chain_hits,dummy.last_damage,dummy.chain_damage,dummy.best_damage]
		for j in 4:
			var sx := 250 + 95*j
			label(["连击","本次伤害","连招伤害","最高伤害"][j],sx,323,10,PAPER,48)
			label(str(stats[j]),sx+48,324,14,COLORS[0] if j<3 else Color("ffd478"),36)
		var prefix: String="Start" if pad_hint else "F3" if drill_key_available else "Esc"
		var tip: String=dummy.cue(duel.tick)
		if duel.players[0].kind==8 and dummy.drill==0:tip="守远召回 守攻上弦" if touch_play else "守＋远 召回　守＋攻 上弦"
		if duel.players[0].kind==7 and dummy.drill==0:tip="命中+0.6 被挡+0.4 满20觉醒" if duel.players[0].umbrella.phase==0 else "夜阑12秒 · 招式不耗杀意"
		label(prefix+"  "+dummy.NAMES[dummy.drill],247,341,11,Print.CYAN,101)
		label(tip,352,341,11,Print.GOLD if dummy.report_for>0 or tip=="出拳" else PAPER,158)
		label("Start  训练菜单" if pad_hint else "R  复位    Esc  菜单",513,341,10,Print.DIM,110)
		if dummy.drill==dummy.Drill.PULSE:
			var wait:=posmod(dummy.STRIKE-duel.tick,dummy.TEMPO)
			bar(358,345,144,2,0,Color("344259"))
			bar(358,345,144*(1.-float(wait)/dummy.TEMPO),2,0,COLORS[0] if wait>12 else Print.GOLD)
		if dummy.idle_ticks > 0:
			bar(238,348,391.0*dummy.idle_ticks/dummy.REFILL_TICKS,2,0,COLORS[1])
	elif versus:
		var opening:bool=duel.tick<165 and not duel.result and not duel.pending_result
		if round_status!="":hint=round_status
		elif opening and hint=="" and GameInput.solo:hint="电脑   ·   "+GameInput.ai_level_name()
		elif not opening and hint!="":
			var network=NetRoom if NetRoom.phase>=NetRoom.LOADING else NetDuel
			# Keep real latency readings and the optional phone overlay. A bare
			# transport name has already been shown during the opening.
			var link:String=network.connection_text()
			hint=link if touch_play or link.ends_with(" ms") else ""
		if opening:_stage_title(hint!="")
		if hint!="" and not duel.result:
			var span:=218 if round_status!="" or opening else 94
			draw_texture_rect(SCROLL,Rect2(320-span*.5,319,span,40),false,Color(1,1,1,.9))
			label(hint,332-span*.5,343,12 if touch_play else 11,PAPER,span-24)
	else:
		if not inn_encounter:
			label(GameInput.map_name() if round_status=="" else "六境连战",233,323,11,Print.GOLD,174)
		label(hint,233,341,10,PAPER,174)
	if duel.relay and not duel.result:_team_status()
	if finisher_pending:return
	if duel.pending_result!="" and not inn_encounter and not adventure_mode and not training:
		Finish.mark(self)
	if duel.result and outcome_owner:return
	if duel.result and not inn_encounter and not adventure_result and not versus:
		if duel.relay:_team_result()
		else:_result_panel()
		return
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

const Paint = preload("res://scripts/presentation/fx/painted.gd")
const BANNERS = preload("res://assets/vfx/painted/banners.png")
const HEADLINES = preload("res://assets/vfx/painted/titles.png")
enum Banner { BREAK, FIGHT, TIME, DOUBLE, FINISH, DRAW, CYAN, RED }

func _headline(id:int, center:Vector2) -> void:
	var size:Vector2 = [Vector2(92,41),Vector2(88,41),Vector2(109,42),Vector2(134,44),
		Vector2(134,43),Vector2(85,37),Vector2(124,38),Vector2(124,38)][id]
	Paint.pose(self,HEADLINES,Vector2i(2,4),id,center,size)

const TeamRoster=preload("res://scripts/characters/roster.gd")
var team_heads:Dictionary={}
func _head(slot:int)->Texture2D:
	if not team_heads.has(slot):
		team_heads[slot]=load(TeamRoster.headshot(slot))
	return team_heads[slot]

func _roster_card(slot:int,x:float,y:float,w:float,h:float,frame:Color,dim:bool=false):
	var tex:=_head(slot)
	var ratio:=w/h
	var span:=Vector2(minf(tex.get_width(),tex.get_height()*ratio),minf(tex.get_height(),tex.get_width()/ratio))
	var src:=Rect2((tex.get_size()-span)*TeamRoster.HEADSHOT_ANCHORS[slot],span)
	var q:=PackedVector2Array([Vector2(x+3,y),Vector2(x+w,y),Vector2(x+w-3,y+h),Vector2(x,y+h)])
	var uv:=PackedVector2Array()
	for p in q:uv.append((src.position+(p-Vector2(x,y))*span/Vector2(w,h))/tex.get_size())
	draw_colored_polygon(q,INK)
	draw_colored_polygon(q,Color("63657b") if dim else Color.WHITE,uv,tex)
	q.append(q[0])
	draw_polyline(q,frame,1.,true)

func _team_status():
	var match_state=duel.relay
	var names:=TeamRoster.display_names()
	for i in 2:
		var active:int=match_state.cursor[i]
		var offset:=68 if i==0 and touch_play and MobileDisplay.options.show_fps else 0
		draw_texture_rect(SCROLL,Rect2(offset-5 if i==0 else 416,46,229,50),false,Color(1,1,1,.86))
		for j in 3:
			var x:=offset+15+31*j if i==0 else 595-31*j
			var tint:Color=Color("595668") if j<active else COLORS[i] if j==active else BRASS
			var slot:int=match_state.teams[i][j]
			_roster_card(slot,x,61,30,18,tint,j<active)
			if j<active:draw_line(Vector2(x,79),Vector2(x+30,61),Print.CORAL,1.6,true)
			if j==active:bar(x,79,27,2,-2,COLORS[i])
		var text:String="接力   "+names[match_state.teams[i][active+1]] if active<2 else "背水一战"
		label(text,offset+110 if i==0 else 430,75,12 if touch_play else 11,PAPER if active<2 else BRASS,100)


func _team_result():
	var m=duel.relay
	var names:=TeamRoster.display_names()
	var best:=-1
	var star:=""
	var sweep:=false
	var timed:bool=m.bouts.any(func(b):return b.reason in ["time","time_draw"])
	draw_rect(Rect2(0,0,640,360),Color("080d2160"))
	Paint.stamp(self,BANNERS,Vector2i(1,3),2,Rect2(18,23,604,294))
	var id:=Banner.DRAW if duel.result=="DRAW" else Banner.CYAN if duel.result=="P1 WINS" else Banner.RED
	_headline(id,Vector2(320,79))
	label("出战角色",71,109,11,BRASS,102)
	for k in 5:label(["击倒/判胜" if timed else "击倒","伤害","余血","完防","最长连击"][k],182+55*k,109,10,BRASS,48)
	label("主力招式",468,109,11,BRASS,94)
	for i in 2:
		for j in 3:
			var r:Dictionary=m.rows[i][j]
			var y:=113+i*72+j*22
			var played:bool=j<=m.cursor[i]
			var score:int=r.damage+r.kills*30+r.perfect*3
			if played and score>best:
				best=score
				sweep=r.kills==3
				star=("青队 " if i==0 else "赤队 ")+names[r.slot]
			bar(66,y,504,20,-4,Color(COLORS[i],.12 if played else .05))
			_roster_card(r.slot,70,y+1,32,18,COLORS[i] if played else Print.DIM,not played)
			label(names[r.slot],108,y+14,11,COLORS[i],80)
			if not played:
				label("未登场",182,y+14,10,Print.DIM,48)
				continue
			var top:=0
			for k in r.skills:
				if r.skills[k]>r.skills.get(top,0):top=k
			var attack={4:"技能",5:"大招",6:"空袭",8:"远攻"}.get(top,"普攻")
			var vals=["%d / %d"%[r.kills,r.time_wins] if timed else r.kills,r.damage,r.hp,r.perfect,r.best]
			for k in 5:label(str(vals[k]),182+55*k,y+15,11,PAPER,48)
			label(str(attack)+" "+str(r.skills[top]) if top else "—",468,y+15,10,PAPER,94)
	var last:String=m.bouts.back().reason if not m.bouts.is_empty() else ""
	var ending:String={"time":"时间判胜","time_draw":"同血出局","double_ko":"双双击倒"}.get(last,"")
	label("最佳  "+star+("   一穿三" if sweep else "")+"     "+ending+"     用时 %d 秒"%(m.elapsed/60),78,259,11,Print.GOLD,480)
	var net=NetRoom if NetRoom.phase>=NetRoom.LOADING else NetDuel if NetDuel.phase>=NetDuel.LOADING else null
	var hint:="R  再战     C  更换阵容     Esc  主菜单"
	if net!=null:
		hint="R  再战     Esc  离开房间"
		if net.seat in [0,1]:
			if net.votes[net.seat]:hint="等待对手同意再战     Esc  离开房间"
			elif net.votes[1-net.seat] and not (net==NetRoom and net.cpu_battle()):
				hint="对手邀请再战     R  同意     Esc  离开房间"
	if not duel.series.is_empty():
		label(_series_line(),95,285,12,Print.GOLD,450)
		if not duel.series_complete():hint=_next_hint(net)
	if not touch_play:label(hint,74,327,12,PAPER,492)

func _series_line()->String:
	var after:Array=duel.series_after()
	if after.is_empty():return ""
	var line:String=duel.Series.caption(after)
	if duel.series_complete():return line+"   ·   P%d 赢得比赛"%(1+duel.winner())
	return line+("   ·   平局续赛" if duel.winner()<0 else "   ·   败方可换人")

func _next_hint(net)->String:
	if not net:return "R  局间调整     Esc  主菜单"
	if net.seat in [0,1] and net.votes[net.seat]:return "等待对手同意     Esc  离开房间"
	return "R  进入下一局     Esc  离开房间"

func _result_panel():
	var winner=-1 if duel.result=="DRAW" else 0 if duel.result=="P1 WINS" else 1
	var hue=PAPER if winner<0 else COLORS[winner]
	var net=NetRoom if NetRoom.phase>=NetRoom.LOADING else NetDuel if NetDuel.phase>=NetDuel.LOADING else null
	var caption="平局" if winner<0 else _fighter_title(winner,duel.players[winner])+"  胜"
	var tag="势均力敌" if winner<0 else "P%d   获胜"%(winner+1)
	if winner>=0 and (net or GameInput.solo):
		var me=net.seat if net else 0
		tag="本局胜利" if winner==me else "本局惜败"
	if duel.clock.timed:
		tag="时间到 · 同比例" if winner<0 else "时间到 · 生命比例判胜"
	var hint="R  再战      ·      Esc  菜单"
	if net:
		hint="R  再战      ·      Esc  离开"
		if NetRoom.cpu_battle():hint="R  再战      ·      Esc 离开"
		elif net.votes[net.seat]:hint="等待对手同意再战    /    Esc 离开"
		elif net.votes[1-net.seat]:hint="对手邀请再战    /    R 同意    /    Esc 离开"
	if GameInput.prompt_devices[0]==1 or (not net and not GameInput.solo and GameInput.prompt_devices[1]==1):
		hint=hint.replace("R  再战","Start 再战").replace("R 同意","Start 同意").replace("Esc 离开","Back 离开") if net else "Start  菜单    /    选择「重新开始」"
	if not duel.series.is_empty():
		tag=_series_line()
		if not duel.series_complete():hint=_next_hint(net)
	Finish.plaque(self,winner,hue,caption,tag,"" if touch_play else hint)
