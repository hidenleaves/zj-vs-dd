extends Node2D

const Duel = preload("res://scripts/combat/duel.gd")
const Controls = preload("res://scripts/combat/controls.gd")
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
				costumes[i].advance(players[i])
		for contact in duel.impacts:
			play_hit(contact.blocked,contact.spec.damage)
			sparks.append({event=contact,age=0})
	queue_redraw()

func _input(event: InputEvent) -> void:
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
	sparks.clear()
	_close_menu()

func _draw() -> void:
	var tick := duel.tick
	var font := ThemeDB.fallback_font
	for i in 2:
		var p: Duel.Fighter = players[i]
		var motion := costumes[i]
		var screen_x := XuanlingMotion.display_x(p.x) if motion != null else p.x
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
			draw_texture(motion.texture(),feet-XuanlingMotion.PIVOT,tint)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(screen_x-16,196+p.y,32,17),Color("172039"))
		draw_string(font,Vector2(screen_x-8,209+p.y),"P%d"%(i+1),0,-1,11,COLORS[i])
		draw_rect(Rect2(screen_x-16,213+p.y,32*(1-p.cooldown/30.0),2),COLORS[i])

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
		if hit.has_area() and not duel.result:
			var reach := hit.size.x
			var half := atan2(25.0,reach)
			for n in 5:
				draw_arc(center,reach-3*n,angle-half,angle+half,24,Color(COLORS[i],1.0-n*0.2),3)
			for j in range(-2,3):
				var end := center+Vector2(p.face*(reach-6),j*7)
				draw_line(end-Vector2(p.face*(reach-20-abs(j)*12),-j*3),end,Color(COLORS[i],0.78),3)
			draw_arc(center,reach,angle-half,angle+half,24,Color.WHITE,2)
		if debug_boxes:
			draw_rect(Rect2(p.x-20,228+p.y,40,52),Color.CYAN,false,1)
			var hurt := p.hurt()
			hurt.position.y += 280
			hit.position.y += 280
			draw_rect(hurt,Color.GREEN,false,1)
			draw_rect(hit,Color.RED,false,2)
	for spark in sparks:
		impact_fx(spark.event,spark.age)

func _draw_robot(i: int,p: Duel.Fighter,tick: int) -> void:
	var frame := 30 + (tick / 10) % 4
	if p.y < 0:
		frame = 45 if p.vy < 0 else 48
	elif p.moving:
		frame = (tick / 4) % 10
	draw_set_transform(Vector2(p.x,280+p.y),0,Vector2(p.face,1))
	if p.state in [State.GUARD,State.BLOCK,State.KO]:
		frame = 42
	elif p.state == State.ATTACK:
		frame = 2 if p.strike().has_area() else 7
	var tint: Color = Color(2,1,1) if p.state == State.STUN and GameInput.flash and not hud.reduced else COLORS[i]
	var lean := 0.0
	if p.state == State.ATTACK:
		lean = -0.18 if p.age < p.moves[p.move].start else (0.28 if p.strike().has_area() else 0.06)
	elif p.state == State.STUN:
		lean = -0.32
	elif p.state in [State.DOWN,State.KO,State.RISE]:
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
		var spec: Dictionary = p.moves[p.move]
		var wind := clampf(float(p.age)/spec.start,0,1)
		var release := clampf(float(p.age-spec.start+2)/2.0,0,1)
		var recover := clampf(float(p.age-spec.start-spec.active)/8.0,0,1)
		var ext := lerpf(13.0-18*wind,39.0,release*(1-recover))
		var h := lerpf(-25.0,[-25,-38,-23,-47,-28,-34,-9][p.move],release*(1-recover))
		if p.move == 3 or p.move == 6:
			draw_line(Vector2(0,-14),Vector2(ext+3,h+8),Color("242337"),11)
			draw_rect(Rect2(ext-3,h+4,14,9),COLORS[i])
		draw_line(Vector2(2,-30),Vector2(ext,h),Color("242337"),12)
		draw_rect(Rect2(ext-6,h-6,13,12),COLORS[i])
		if p.move == 5:
			draw_arc(Vector2(12,-30),12+p.age%12,0,TAU,20,Color.GOLD,3)

func impact_fx(event: Dictionary,age: int) -> void:
	var pos := Vector2(event.pos)+Vector2(0,280)
	var hue := Color("89faff") if event.blocked else Color("ffcd60")
	var power: float = 0.6 if hud.reduced or event.blocked else 0.72+event.spec.damage*0.014
	var t := age/14.0
	draw_arc(pos,(12+25*t)*power,0,TAU,28,Color(hue,1-t),2)
	for k in (6 if hud.reduced else 12):
		var ray := Vector2.RIGHT.rotated(k*2.4+0.25)
		var base := pos+ray*(3+t*40)*power
		var wing := ray.orthogonal()*(3-t*3)*power
		var tip := base+ray*(14+k%4*8)*(1-t)*power
		draw_colored_polygon(PackedVector2Array([base-wing,base+wing,tip]),Color(hue if k%2 else Color.WHITE,1-t))
	draw_circle(pos,7*power*(1-t),Color("fffde0"))


var clips := {}
var sound := AudioStreamPlayer.new()

func configure():
	for i in 2:
		players[i].select(GameInput.roster[i])
		var chosen: bool = bool(GameInput.xuanling[i]) and players[i].kind == 0
		hud.xuanling[i] = chosen
		costumes[i] = XuanlingMotion.new() if chosen else null
		if chosen:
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
