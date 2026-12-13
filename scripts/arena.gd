extends Node2D

const Duel = preload("res://scripts/combat/duel.gd")
const Controls = preload("res://scripts/combat/controls.gd")
const FX = preload("res://scripts/presentation/combat_fx.gd")
const Stage = preload("res://scripts/presentation/skyline.gd")
const HUD = preload("res://scripts/presentation/duel_hud.gd")
const PauseMenu = preload("res://scripts/presentation/pause_menu.gd")
const XuanlingMotion = preload("res://scripts/presentation/xuanling_motion.gd")
const State = Duel.Fighter.State
const COLORS = HUD.COLORS
const BOT = HUD.BOT
var duel := Duel.new()
var players := duel.players
var debug_boxes := false
var hud := HUD.new()
var menu := PauseMenu.new()
var paused := false
var sparks: Array = []
var costumes: Array[XuanlingMotion] = [null,null]

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	NetDuel.arena_loaded()
	NetRoom.arena_loaded()
	configure()
	add_child(sound)
	if AudioServer.get_bus_index("SFX") >= 0:
		sound.bus = "SFX"
	var stage := Stage.new()
	stage.z_index = -1
	add_child(stage)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.duel = duel
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.hud = hud
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	menu.resume.connect(_close_menu)
	menu.restart.connect(_restart)
	menu.quit.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))

func _physics_process(_dt: float) -> void:
	if NetRoom.phase>=NetRoom.LOADING:
		NetRoom.step(self,Controls.read(0))
		return
	if NetDuel.phase>=NetDuel.LOADING:
		NetDuel.step(self,Controls.read(0))
		return
	if paused:
		return
	_advance_match([Controls.read(0),Controls.cpu(duel) if GameInput.solo else Controls.read(1)])

func _advance_match(inputs: Array) -> void:
	var before := duel.tick
	duel.advance(inputs)
	position.x = 2 * (1 if duel.freeze%2 else -1) if duel.freeze and GameInput.shake and not hud.reduced else 0
	for spark in sparks:
		spark.age += 1
	while sparks and sparks.front().age > 13:
		sparks.pop_front()
	if before != duel.tick:
		for i in 2:
			if costumes[i] != null:
				costumes[i] = duel.poses[i]
		for contact in duel.impacts:
			hud.register_hit(contact)
			play_hit(contact.blocked,contact.spec.damage)
			if players[contact.source].kind != 2 or contact.move not in [4,5]:
				sparks.append({event=contact,age=0})
	queue_redraw()

func _input(event: InputEvent) -> void:
	if NetRoom.phase>=NetRoom.LOADING:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE: NetRoom.leave_room()
				KEY_R: NetRoom.rematch()
				KEY_F2: hud.reduced = not hud.reduced
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index==JOY_BUTTON_START: NetRoom.rematch()
			elif event.button_index==JOY_BUTTON_BACK: NetRoom.leave_room()
		return
	if NetDuel.phase>=NetDuel.LOADING:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE: NetDuel.leave()
				KEY_R: NetDuel.rematch()
				KEY_F2: hud.reduced = not hud.reduced
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index==JOY_BUTTON_START: NetDuel.rematch()
			elif event.button_index==JOY_BUTTON_BACK: NetDuel.leave()
		return
	# Menu keys run before GUI focus handling, so Esc and Tab cannot be swallowed.
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_TAB:
				if paused and menu.page == "controls":
					_close_menu()
				else:
					_open_menu("controls")
			KEY_ESCAPE:
				if paused:
					_close_menu()
				else:
					_open_menu("main")
			KEY_F1:
				debug_boxes = not debug_boxes
				queue_redraw()
			KEY_F2:
				hud.reduced = not hud.reduced
				menu.queue_redraw()
			KEY_R:
				_restart()
			_:
				return
		get_viewport().set_input_as_handled()
		return
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed and (pad.button_index == JOY_BUTTON_START or (paused and pad.button_index == JOY_BUTTON_B)):
		if paused:
			_close_menu()
		else:
			_open_menu("main")
		get_viewport().set_input_as_handled()


func _open_menu(target: String) -> void:
	for p in players:
		p.command = 0
		p.ttl = 0
	paused = true
	menu.open(target)


func _close_menu() -> void:
	paused = false
	menu.close()


func _restart() -> void:
	sound.stop()
	duel = Duel.new()
	players = duel.players
	configure()
	position.x = 0
	hud.duel = duel
	hud.trail = [100.0,100.0]
	hud.clear_hits()
	sparks.clear()
	_close_menu()

func _draw() -> void:
	var tick := duel.tick
	var font := ThemeDB.fallback_font
	# Ground sigils sit behind both fighters, including during the chase.
	for caster in players:
		if caster.spirit and caster.state==State.ATTACK and caster.move==5:
			FX.summon_fire(self,caster,hud.reduced or not GameInput.flash)
		if caster.spirit and caster.state==State.ATTACK and caster.move in [3,7]:
			FX.rune(self,caster.summon_x,caster.age+(caster.summon_age if caster.move==7 else 0),hud.reduced)
	for i in 2:
		var p: Duel.Fighter = players[i]
		var motion := costumes[i]
		var screen_x := XuanlingMotion.pose_x(p) if motion != null else p.x
		draw_set_transform(Vector2(screen_x,280),0,Vector2(1,0.18))
		draw_circle(Vector2.ZERO,24,Color("17203999"))
		if motion == null:
			_draw_robot(i,p,tick)
		else:
			draw_set_transform(Vector2.ZERO)
			var feet := Vector2(screen_x, XuanlingMotion.Y_GROUND + p.y)
			var tint := Color.WHITE
			if p.state == State.STUN and GameInput.flash and not hud.reduced and motion.time < 4:
				tint = Color(1.22,0.76,0.76)
			if p.kind==1 and p.state==State.ATTACK and p.move==9:
				var angle:=p.face*TAU*minf(1,(p.age-1)/12.0)
				draw_set_transform(feet-Vector2(0,30),angle)
				draw_texture(motion.texture(),Vector2(-40,-28),tint)
			else:
				var pivot := Vector2(120,96) if p.kind==2 and motion.using_sheet else XuanlingMotion.PIVOT
				draw_texture(motion.texture(),feet-pivot,tint)
		draw_set_transform(Vector2.ZERO)
		var center := Vector2(p.x,p.y+250)
		var angle := 0.0 if p.face > 0 else PI
		if p.state == State.DASH and not hud.reduced:
			for k in 5:
				var origin := center + Vector2(0,k*8-15)
				draw_line(origin,origin-Vector2(p.direction*(35+8*(k%3)),0),Color(COLORS[i],0.55),2)
		if p.state in [State.GUARD,State.BLOCK]:
			for k in 3:
				draw_arc(center,34-k*3,angle-1.3,angle+1.3,18,Color(COLORS[i],1.0-k*0.36),2)
		var hit := p.strike()
		if p.kind == 2 and p.state == State.ATTACK and p.move in [4,5]:
			if p.move == 5 and hit.has_area():
				draw_texture(Duel.Pixels.RASEN[p.age % 2], Vector2(hit.position) + Vector2(0,280))
		elif p.state==State.ATTACK and not duel.result and not (p.kind==1 and p.move==7) and not (p.spirit and p.move in [3,5,8]):
			FX.swing(self,p,COLORS[i],hud.reduced or not GameInput.flash)
		if debug_boxes:
			draw_rect(Rect2(p.x-20,228+p.y,40,52),Color.CYAN,false,1)
			var hurt := p.hurt()
			hurt.position.y += 280
			hit.position.y += 280
			draw_rect(hurt,Color.GREEN,false,1)
			draw_rect(hit,Color.RED,false,2)
	for i in 2:
		var caster: Duel.Fighter = players[i]
		if caster.kind==1 and caster.state==State.ATTACK and caster.move==7:
			FX.swing(self,caster,COLORS[i],hud.reduced or not GameInput.flash)
		if caster.spirit and caster.state==State.ATTACK and caster.move in [3,5,7,8]:
			FX.spirit(self,caster,costumes[i],hud.reduced or not GameInput.flash)
	for w in duel.wolves:
		if not w.is_empty(): FX.wolf(self,w)
	for spark in sparks:
		FX.impact(self,spark.event,spark.age,hud.reduced or not GameInput.flash)

	# Player tags stay readable above flame, smoke and hit sparks.
	for i in 2:
		var p:Duel.Fighter=players[i]
		var screen_x:=XuanlingMotion.pose_x(p) if p.spirit else p.x
		var tag_y:int=196+p.y
		if p.kind == 2 and p.state == State.ATTACK and p.move == 5:
			tag_y -= roundi(22 * smoothstep(1,7,p.age) * (1 - smoothstep(11,17,p.age)))
		if p.spirit and p.state==State.ATTACK and p.move==5:
			tag_y-=roundi(21*smoothstep(1,15,p.age)*(1-smoothstep(88,103,p.age)))
		var other=players[1-i]
		if other.spirit and other.state==State.ATTACK and other.move==5 and absi(other.x-p.x)<260:
			tag_y-=roundi(22*smoothstep(10,22,other.age)*(1-smoothstep(87,99,other.age)))
		var offset:=roundi(11*(1-smoothstep(42,64,absi(other.x-p.x)))*(1-smoothstep(6,28,absi(other.y-p.y))))
		screen_x=clampi(screen_x+offset*(-1 if p.x<other.x else 1),17,623)
		draw_rect(Rect2(screen_x-16,tag_y,32,17),Color("172039"))
		draw_string(font,Vector2(screen_x-8,tag_y+13),"P%d"%(i+1),0,-1,11,COLORS[i])
		draw_rect(Rect2(screen_x-16,tag_y+17,32*(1-p.cooldown/30.0),2),COLORS[i])
	if NetRoom.phase == NetRoom.OVER and duel.result == "":
		draw_rect(Rect2(0,140,640,72),Color("0a0a20d8"))
		draw_rect(Rect2(0,140,640,1),Color("ffda9199"))
		draw_string(font,Vector2(0,168),NetRoom.note,HORIZONTAL_ALIGNMENT_CENTER,640,14,Color("ffda91"))
		draw_string(font,Vector2(0,194),"ESC 返回大厅     R 申请再战",HORIZONTAL_ALIGNMENT_CENTER,640,10,Color("f5eee6"))

func _draw_robot(i: int,p: Duel.Fighter,tick: int) -> void:
	var frame := Duel.Pixels.robot_frame(p,tick)
	var tint: Color = Color(2,1,1) if p.state == State.STUN and GameInput.flash and not hud.reduced else COLORS[i]
	var lean := Duel.Pixels.lean(p)
	if p.state in [State.DOWN,State.KO,State.RISE]:
		lean = -1.48 * (p.lock/10.0 if p.state == State.RISE else 1.0)
	var base := Vector2(p.x,280+p.y)
	if lean < -0.4:
		base += Vector2(28*p.face,-16)*absf(lean)/1.48
	draw_set_transform(base,lean*p.face,Vector2(p.face,1))
	draw_texture_rect_region(BOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),tint)
	if p.kind:
		draw_rect(Rect2(-13,-53,25,8),Color("211b34"))
		draw_rect(Rect2(-10,-51,20,3),COLORS[i])
	if p.state == State.ATTACK:
		var hand := Duel.Pixels.robot_hand(p)
		var ext := hand.x
		var h := hand.y
		if p.move == 3 or p.move == 6:
			draw_line(Vector2(0,-14),Vector2(ext+3,h+8),Color("242337"),11)
			draw_rect(Rect2(ext-3,h+4,14,9),COLORS[i])
		draw_line(Vector2(2,-30),Vector2(ext,h),Color("242337"),12)
		draw_rect(Rect2(ext-6,h-6,13,12),COLORS[i])
		if p.move == 5:
			draw_arc(Vector2(12,-30),12+p.age%12,0,TAU,20,Color.GOLD,3)

var clips := {}
var sound := AudioStreamPlayer.new()

func configure():
	for i in 2:
		players[i].select(GameInput.roster[i],GameInput.xuanling[i])
		if NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF:
			preload("res://scripts/menu/tuning.gd").apply_local(players[i])
		var chosen: bool = bool(GameInput.xuanling[i]) and players[i].kind == 0
		hud.xuanling[i] = chosen
		costumes[i] = XuanlingMotion.new() if chosen else (Duel.Boxer.new() if players[i].kind==1 else Duel.Naruto.new() if players[i].kind==2 else null)
		duel.poses[i] = costumes[i]
		if costumes[i]!=null:
			costumes[i].advance(players[i])

func play_hit(blocked: bool, damage: int):
	if DisplayServer.get_name() == "headless":
		return
	var key := 0 if blocked else damage
	if clips.has(key):
		sound.stream = clips[key]
		sound.play()
		return
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_8_BITS
	var samples := PackedByteArray()
	for n in 2600:
		var t := n/22050.0
		var freq := 780.0 if blocked else 240.0-damage*3
		samples.append(int(90*sin(TAU*t*freq*(1-3*t))*exp(-32*t)) & 255)
	clip.data = samples
	clips[key] = clip
	sound.stream = clip
	sound.play()
