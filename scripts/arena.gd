extends Node2D

const Duel = preload("res://scripts/combat/duel.gd")
const Controls = preload("res://scripts/combat/controls.gd")
const FX = preload("res://scripts/presentation/combat_fx.gd")
const EquippedWeapons = preload("res://scripts/presentation/equipped_weapons.gd")
const Stage = preload("res://scripts/presentation/skyline.gd")
const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const HUD = preload("res://scripts/presentation/duel_hud.gd")
const PauseMenu = preload("res://scripts/presentation/pause_menu.gd")
const SkySword = preload("res://scripts/presentation/qingya_sky_sword.gd")
const XuanlingMotion = preload("res://scripts/presentation/xuanling_motion.gd")
const AIController = preload("res://scripts/combat/ai_controller.gd")
const BoxerGoal6AI = preload("res://scripts/combat/boxer_six_frame_guard_ai.gd")
const AIParams = preload("res://scripts/combat/ai_params.gd")
const PSO_XUANLING_CHAMPION := "res://resources/ai/xuanling_pso_champion.json"
const BattleIntro = preload("res://scripts/presentation/battle_intro.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")
var hit_bank = preload("res://scripts/presentation/hit_audio.gd").new()
const ULTIMATE_CUE = preload("res://assets/audio/combat/ultimate_cue.wav")
const ROUND_START = preload("res://assets/audio/combat/round_start.wav")
const COUNT_3 = preload("res://assets/audio/combat/count_3.wav")
const COUNT_2 = preload("res://assets/audio/combat/count_2.wav")
const COUNT_1 = preload("res://assets/audio/combat/count_1.wav")
const KO_SOUND = preload("res://assets/audio/combat/ko.wav")
const BATTLE_BGM = preload("res://assets/audio/music/battle_bgm_128.wav")
const ADVENTURE_BGM := [
	preload("res://assets/audio/adventure/music/street.wav"),
	preload("res://assets/audio/adventure/music/corridor.wav"),
	preload("res://assets/audio/adventure/music/rooftop.wav"),
	preload("res://assets/audio/adventure/music/altar.wav"),
	preload("res://assets/audio/adventure/music/terminal.wav"),
]
const State = Duel.Fighter.State
const COLORS = HUD.COLORS
const BOT = HUD.BOT
const FIGHTER_STATE_NAMES := ["FREE", "DASH", "GUARD", "ATTACK", "STUN", "BLOCK", "KO", "DOWN", "RISE"]
var duel := Duel.new()
var players := duel.players
var debug_boxes := false
var debug_current_hits: Array = [Rect2(), Rect2()]
var debug_history_hits: Array = [Rect2(), Rect2()]
var debug_history_ttl: Array = [0, 0]
## Test-capture switch only: suppresses combat VFX while leaving fighter
## animation and duel simulation untouched. Never enabled by player input.
var debug_suppress_combat_fx := false
## Test-capture switch only: hides the independent entity weapon rig.
var debug_suppress_weapons := false
var hud := HUD.new()
var menu := PauseMenu.new()
var paused := false
var sparks: Array = []
var costumes: Array = [null,null]
var cinematic := {}
var result_sound_played := false
var last_ultimate_event := 0
var camera_x := 0.0
var camera_y := 0.0
var camera_zoom := 1.0
var combat_ai = null
var battle_intro: Control
var intro_active := false
var force_intro_for_test := false
var adventure_battle := false
var adventure_resolved := false
var adventure_won := false
var record_mode_override := ""
var match_capture_active := false
var match_recorded := false
var match_capture_started_unix := 0
var match_capture_start_health := [100, 100]
var match_capture_stats: Array = []
var match_frame_recorder = null
var match_raw_input_events: Array = []

var _night_layer: ColorRect
var _night_material: ShaderMaterial


func _setup_blood_night() -> void:
	var enabled := false
	for fighter in players:
		if fighter.kind == 4:
			enabled = true
			break
	set_process(enabled)
	if _night_layer != null:
		_night_layer.visible = false
		if not enabled:
			_night_layer.queue_free()
			_night_layer = null
			_night_material = null
		return
	if not enabled:
		return
	_night_material = ShaderMaterial.new()
	_night_material.shader = load("res://scripts/presentation/xuanyi_night.gdshader")
	_night_material.set_shader_parameter("night", load("res://assets/vfx/xuanyi_blood_night.png"))
	_night_layer = ColorRect.new()
	_night_layer.name = "XuanyiBloodNight"
	_night_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night_layer.z_index = -1
	_night_layer.material = _night_material
	_night_layer.position = Vector2(-640, 0)
	_night_layer.size = Vector2(1920, 360)
	_night_material.set_shader_parameter("stage_id", AdventureRun.stage_index + 1 if adventure_battle else GameInput.map_id)
	_night_layer.visible = false
	add_child(_night_layer)


func _process(_delta: float) -> void:
	var level := 0.0
	var progress := 0.0
	if not debug_suppress_combat_fx:
		for caster in players:
			if caster.kind != 4 or caster.state != State.ATTACK or caster.move != 5:
				continue
			var spec: Dictionary = caster.moves[5]
			var age := float(caster.age)
			var fade := smoothstep(0.0, 10.0, age) * (1.0 - smoothstep(float(spec.start + spec.active - 2), float(spec.end), age))
			if fade > level:
				level = fade
				progress = age / float(spec.end)
	_night_layer.visible = level > 0.0
	if not _night_layer.visible:
		return
	_night_material.set_shader_parameter("strength", level)
	_night_material.set_shader_parameter("progress", progress)

	_night_material.set_shader_parameter("motion_scale", 0.0 if hud.reduced or not GameInput.flash else 1.0)


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	NetDuel.arena_loaded()
	NetRoom.arena_loaded()
	configure()
	_setup_audio()
	for offset in [-640,0,640]:
		if adventure_battle or GameInput.map_id > 0:
			var backdrop := AdventureBackdrop.new()
			backdrop.position.x = offset
			backdrop.z_index = -1
			backdrop.configure(AdventureRun.stage_index if adventure_battle else GameInput.map_id - 1)
			add_child(backdrop)
		else:
			var stage := Stage.new()
			stage.position.x = offset
			stage.z_index = -1
			add_child(stage)
	_setup_blood_night()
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
	menu.quit.connect(func():
		if adventure_battle and not adventure_resolved:
			AdventureRun.cancel_battle()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	_setup_battle_intro()
	_start_round()

func _physics_process(_dt: float) -> void:
	if NetRoom.phase>=NetRoom.LOADING:
		NetRoom.step(self,Controls.read(0))
		return
	if NetDuel.phase>=NetDuel.LOADING:
		NetDuel.step(self,Controls.read(0))
		return
	if intro_active:
		battle_intro.tick()
		return
	if paused:
		return
	_advance_match([Controls.read(0),combat_ai.think(duel) if combat_ai != null else Controls.read(1)])

func _advance_match(inputs: Array) -> void:
	var before := duel.tick
	var health_before := [int(players[0].health), int(players[1].health)]
	var cpu_hp_before := int(players[1].health)
	duel.advance(inputs)
	if match_capture_active and before != duel.tick:
		_capture_match_tick(health_before)
		_write_match_frame(inputs, health_before)
	if before != duel.tick and duel.matrix_audit and duel.matrix_pre.size() == 2 \
			and combat_ai != null and combat_ai.has_method("record"):
		combat_ai.record(duel, cpu_hp_before)
	cinematic=duel.cinematic
	hud.advance_portraits(duel.ultimate_event!=last_ultimate_event)
	if duel.ultimate_event!=last_ultimate_event:
		last_ultimate_event=duel.ultimate_event
		ultimate_sound.stream=ULTIMATE_CUE
		ultimate_sound.volume_db=-2.0
		ultimate_sound.play()
	if not cinematic.is_empty() and cinematic.phase==&"stop":
		var caster: Duel.Fighter=players[int(cinematic.player)]
		if costumes[int(cinematic.player)]!=null:
			costumes[int(cinematic.player)].advance(caster)
	var advanced := before != duel.tick
	if advanced:
		_update_debug_hit_boxes()
	if advanced and duel.result != "" and not result_sound_played:
		result_sound_played = true
		_play_system_sound(KO_SOUND,-1.0)
		if adventure_battle and not adventure_resolved:
			adventure_resolved = true
			adventure_won = duel.result == "P1 WINS"
			AdventureRun.resolve_battle(adventure_won, players[0].health)
			hud.adventure_result = true
			hud.adventure_won = adventure_won
		if match_capture_active and not match_recorded:
			_record_completed_match()
	_update_camera()
	hud.rightmost_x=maxf(players[0].x,players[1].x)*camera_zoom+position.x
	if advanced:
		for spark in sparks:
			spark.age += 1
		while sparks and sparks.front().age > 13:
			sparks.pop_front()
		for i in 2:
			if costumes[i] != null:
				costumes[i] = duel.poses[i]
		for contact in duel.impacts:
			hud.register_hit(contact)
			var source: Duel.Fighter = players[contact.source]
			var sound_fighter := 5 if source.kind == 4 else 6 if source.kind == 5 else 4 if source.spirit else source.kind
			play_hit(contact.blocked,contact.spec.damage,contact.get("perfect",false),sound_fighter,contact.move==5)
			if contact.blocked or players[contact.source].kind != 2 or contact.move not in [4,5]:
				var spark_event: Dictionary = contact.duplicate()
				spark_event["source_kind"] = int(source.kind)
				if source.kind in [4,5] and contact.move == 5:
					spark_event["strike_index"] = source.hits
				if contact.blocked and players[1 - int(contact.source)].kind in [4, 5]:
					spark_event["weapon_guard"] = true
				sparks.append({event=spark_event,age=0})
	queue_redraw()


func _update_debug_hit_boxes() -> void:
	for i in 2:
		var live := Rect2(players[i].strike())
		if live.has_area():
			live.position.y += 280.0
			if debug_current_hits[i].has_area() and debug_current_hits[i] != live:
				debug_history_hits[i] = debug_current_hits[i]
				debug_history_ttl[i] = 6
			debug_current_hits[i] = live
		else:
			if debug_current_hits[i].has_area():
				debug_history_hits[i] = debug_current_hits[i]
				debug_history_ttl[i] = 6
			debug_current_hits[i] = Rect2()
			debug_history_ttl[i] = maxi(0, debug_history_ttl[i] - 1)


func _draw_dashed_rect(
	rect: Rect2,
	color: Color,
	dash: float = 5.0,
	gap: float = 4.0,
	width: float = 1.0
) -> void:
	if not rect.has_area():
		return
	var corners := [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.position,
	]
	for edge in 4:
		var start: Vector2 = corners[edge]
		var finish: Vector2 = corners[edge + 1]
		var length := start.distance_to(finish)
		if length <= 0.0:
			continue
		var offset := 0.0
		while offset < length:
			var end_offset := minf(length, offset + dash)
			draw_line(
				start.lerp(finish, offset / length),
				start.lerp(finish, end_offset / length),
				color,
				width
			)
			offset += dash + gap

func _input(event: InputEvent) -> void:
	if match_capture_active and not match_recorded:
		_capture_raw_input(event)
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
	if intro_active:
		return
	if adventure_resolved:
		var result_key := event as InputEventKey
		var result_pad := event as InputEventJoypadButton
		var accept := result_key != null and result_key.pressed and not result_key.echo \
			and result_key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_R]
		accept = accept or (result_pad != null and result_pad.pressed \
			and result_pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_START])
		if accept:
			get_tree().change_scene_to_file("res://scenes/adventure.tscn")
			get_viewport().set_input_as_handled()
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


func stop_audio() -> void:
	for player in hit_voices + [
		ultimate_sound,
		system_sound,
		count_3_sound,
		count_2_sound,
		count_1_sound,
		battle_music,
	]:
		player.stop()
	next_voice = 0

func _restart() -> void:
	stop_audio()
	cinematic = {}
	result_sound_played = false
	adventure_resolved = false
	adventure_won = false
	last_ultimate_event = 0
	hud.portrait_ticks = [0,0]
	duel = Duel.new()
	players = duel.players
	configure()
	_setup_blood_night()
	camera_x = 0.0
	camera_y = 0.0
	camera_zoom = 1.0
	position = Vector2.ZERO
	scale = Vector2.ONE
	hud.duel = duel
	hud.trail = [100.0,100.0]
	hud.clear_hits()
	sparks.clear()
	_close_menu()
	_start_round()

func _draw() -> void:
	var tick := duel.tick
	var font := ThemeDB.fallback_font
	# Ground sigils sit behind both fighters, including during the chase.
	if not debug_suppress_combat_fx:
		for caster in players:
			if caster.spirit and caster.state==State.ATTACK and caster.move==5:
				FX.summon_fire(self,caster,hud.reduced or not GameInput.flash)
			if caster.spirit and caster.state==State.ATTACK and caster.move in [3,7]:
				FX.rune(self,caster.summon_x,caster.age+(caster.summon_age if caster.move==7 else 0),hud.reduced)
		for i in 2:
			var caster: Duel.Fighter = players[i]
			if caster.kind in [4,5] and caster.state==State.ATTACK and caster.move==5 and costumes[i]!=null:
				FX.character_ultimate(self,caster,costumes[i].drawing_pose(caster),hud.reduced or not GameInput.flash)
	for i in 2:
		var p: Duel.Fighter = players[i]
		var motion: Variant = costumes[i]
		var screen_x := XuanlingMotion.pose_x(p) if motion != null else p.x
		draw_set_transform(Vector2(screen_x,280+p.y),0,Vector2(1,0.18))
		draw_circle(Vector2.ZERO,24,Color("17203999"))
		if motion == null:
			_draw_robot(i,p,tick)
		else:
			draw_set_transform(Vector2.ZERO)
			var feet := Vector2(screen_x, XuanlingMotion.Y_GROUND + p.y)
			var tint := Color.WHITE
			if p.state == State.STUN and GameInput.flash and not hud.reduced and motion.time < 4:
				tint = Color(1.22,0.76,0.76)
			if motion.get("is_atlas_motion"):
				if p.kind in [4, 5]:
					motion = motion.drawing_pose(p)
				if p.kind in [4,5] and p.state == State.DASH and not debug_suppress_combat_fx:
					FX.character_dash(self,p,motion,hud.reduced or not GameInput.flash)
				var character_scale := float(motion.pose_scale)
				var draw_feet: Vector2 = feet + motion.visual_offset
				var draw_angle: float = 0.0
				var weapon_face := float(motion.facing_scale(int(motion.facing)))
				if not debug_suppress_weapons:
					EquippedWeapons.draw_behind(
						self,
						p,
						motion,
						draw_feet,
						draw_angle,
						weapon_face,
						character_scale,
						tint
					)
				draw_set_transform(
					draw_feet,
					draw_angle,
					Vector2(weapon_face * character_scale, character_scale)
				)
				if p.kind == 5 and p.state == State.ATTACK and p.move == 8:
					SkySword.draw_seal(self, motion, p.age, tint, not debug_suppress_combat_fx)
				else:
					draw_texture(motion.texture(),-motion.anchor,tint)
				draw_set_transform(Vector2.ZERO)
				if not debug_suppress_weapons:
					EquippedWeapons.draw_front(
						self,
						p,
						motion,
						draw_feet,
						draw_angle,
						weapon_face,
						character_scale,
						tint
					)
				if p.kind in [4, 5] and p.state in [State.GUARD, State.BLOCK] and not debug_suppress_combat_fx:
					FX.duelist_guard(self, p, motion, draw_feet, hud.reduced or not GameInput.flash)
			elif p.kind==1 and p.state==State.ATTACK and p.move==9:
				var angle:=p.face*TAU*minf(1,(p.age-1)/12.0)
				draw_set_transform(feet-Vector2(0,30),angle)
				draw_texture(motion.texture(),Vector2(-40,-28),tint)
			else:
				var pivot := Vector2(48,66) if p.kind==3 else Vector2(120,96) if p.kind==2 and motion.using_sheet else XuanlingMotion.PIVOT
				draw_texture(motion.texture(),feet-pivot,tint)
		draw_set_transform(Vector2.ZERO)
		var center := Vector2(p.x,p.y+250)
		var angle := 0.0 if p.face > 0 else PI
		if p.state == State.DASH and not hud.reduced and p.kind not in [4,5]:
			for k in 5:
				var origin := center + Vector2(0,k*8-15)
				draw_line(origin,origin-Vector2(p.direction*(35+8*(k%3)),0),Color(COLORS[i],0.55),2)
		# Imported fighters already carry their own guard pose; keep the arc only for base ZJ.
		if p.state in [State.GUARD,State.BLOCK] and p.kind==0 and not p.spirit:
			for k in 3:
				draw_arc(center,34-k*3,angle-1.3,angle+1.3,18,Color(COLORS[i],1.0-k*0.36),2)
		var hit := p.strike()
		if p.kind == 3:
			FX.ink(self,p,debug_boxes)
		elif p.kind == 2 and p.state == State.ATTACK and p.move in [4,5]:
			if p.move == 5 and hit.has_area():
				draw_texture(Duel.Pixels.RASEN[p.age % 2], Vector2(hit.position) + Vector2(0,280))
		elif p.state==State.ATTACK and not duel.result and not debug_suppress_combat_fx and not (p.kind==1 and p.move==7) and not (p.spirit and p.move in [3,5,8]) and not (p.kind==2 and p.move in [1,2,3]):
			FX.swing(self,p,COLORS[i],hud.reduced or not GameInput.flash,motion)
		if debug_boxes:
			draw_rect(Rect2(p.x-20,228+p.y,40,52),Color.CYAN,false,1)
			var hurt := p.hurt()
			if hurt.has_area():
				hurt.position.y += 280
				draw_rect(hurt,Color.GREEN,false,1)
			var live_hit: Rect2 = debug_current_hits[i]
			if live_hit.has_area():
				draw_rect(live_hit,Color.RED,false,2)
			elif debug_history_ttl[i] > 0 and debug_history_hits[i].has_area():
				_draw_dashed_rect(debug_history_hits[i],Color(0.78,0.80,0.84,0.95),5.0,4.0,1.5)
			elif p.state == State.ATTACK and p.move > 0 and p.age < int(p.moves[p.move].start):
				var configured: Rect2 = FX.attack_bounds(p)
				if configured.has_area():
					_draw_dashed_rect(configured,Color(0.56,0.58,0.62,0.38),3.0,3.0,1.0)
	if not debug_suppress_weapons:
		for i in 2:
			var owner: Duel.Fighter = players[i]
			if owner.fan.is_empty() or costumes[i] == null:
				continue
			var petals: bool = not debug_suppress_combat_fx and not hud.reduced
			if owner.fan_visible_in_flight():
				EquippedWeapons.draw_flying_fan(self, owner, costumes[i].drawing_pose(owner), petals)
			elif petals and owner.fan.lost > owner.FAN_LOST_TICKS - 16:
				var art = costumes[i].drawing_pose(owner)
				FX.settle_fan_petals(self, art.fan_path, owner.fan, owner.FAN_LOST_TICKS - owner.fan.lost)
	if not debug_suppress_combat_fx:
		for i in 2:
			var caster: Duel.Fighter = players[i]
			if caster.kind == 5 and caster.state == State.ATTACK and caster.move == 8:
				SkySword.draw(self, caster, hud.reduced or not GameInput.flash)
			if caster.kind==1 and caster.state==State.ATTACK and caster.move==7:
				FX.swing(self,caster,COLORS[i],hud.reduced or not GameInput.flash,costumes[i])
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
		draw_rect(Rect2(screen_x-16,tag_y+17,32*(1-p.cooldown/float(p.DASH_COOLDOWN)),2),COLORS[i])
	_draw_ultimate_cinematic(font)
	if NetRoom.phase == NetRoom.OVER and duel.result == "":
		draw_rect(Rect2(0,140,640,72),Color("0a0a20d8"))
		draw_rect(Rect2(0,140,640,1),Color("ffda9199"))
		draw_string(font,Vector2(0,168),NetRoom.note,HORIZONTAL_ALIGNMENT_CENTER,640,14,Color("ffda91"))
		draw_string(font,Vector2(0,194),"ESC 返回大厅     R 申请再战",HORIZONTAL_ALIGNMENT_CENTER,640,10,Color("f5eee6"))

func _draw_ultimate_cinematic(font: Font) -> void:
	if cinematic.is_empty():
		return
	var index: int = int(cinematic.player)
	var age: int = int(cinematic.age)
	var total: int = maxi(1,int(cinematic.total))
	var u := clampf(float(age)/total,0.0,1.0)
	var fade := 1.0-smoothstep(0.72,1.0,u)
	if players[index].kind in [4, 5]:
		# These two portraits feather into the arena without the rectangular cut-in.
		return
	var hue: Color = COLORS[index]
	draw_rect(Rect2(0,0,640,360),Color(0.02,0.025,0.07,0.16*fade))
	var focus := Vector2(320,250)
	var rays := 8 if hud.reduced else 16
	for ray in rays:
		var angle := TAU*ray/rays+age*0.025*(1 if ray%2 else -1)
		var near := focus+Vector2.from_angle(angle)*(104+(ray%3)*9)
		var far := focus+Vector2.from_angle(angle)*(230+(ray%5)*22)
		draw_line(near,far,Color(hue,0.10*fade),1)
	draw_circle(focus,88,Color(hue,0.05*fade))
	draw_rect(Rect2(0,34,640,2),Color(hue,0.82*fade))
	draw_rect(Rect2(0,322,640,2),Color(hue,0.82*fade))
	var title := "奥义"
	draw_string(font,Vector2(32,70),title,0,-1,20,Color(hue,0.86*fade))
	draw_string(font,Vector2(0,344),"ULTIMATE",HORIZONTAL_ALIGNMENT_CENTER,640,10,Color("fff5df",0.62*fade))
	if age<2 and GameInput.flash and not hud.reduced:
		draw_rect(Rect2(0,0,640,360),Color(1,1,1,0.08))

func _draw_robot(i: int,p: Duel.Fighter,tick: int) -> void:
	var frame := Duel.Pixels.robot_frame(p,tick)
	var tint: Color = Color(2,1,1) if p.state == State.STUN and GameInput.flash and not hud.reduced else COLORS[i]
	var lean := Duel.Pixels.lean(p)
	if p.state in [State.DOWN,State.KO,State.RISE]:
		lean = -1.48 * (p.lock/10.0 if p.state == State.RISE else 1.0)
	var base := Vector2(p.x,280+p.y)
	var visual_face := int(p.visual_facing)
	if lean < -0.4:
		base += Vector2(28*visual_face,-16)*absf(lean)/1.48
	draw_set_transform(base,lean*visual_face,Vector2(visual_face,1))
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

var hit_voices: Array[AudioStreamPlayer] = []
var hit_sound: AudioStreamPlayer
var next_voice := 0
var ultimate_sound := AudioStreamPlayer.new()
var system_sound := AudioStreamPlayer.new()
var count_3_sound := AudioStreamPlayer.new()
var count_2_sound := AudioStreamPlayer.new()
var count_1_sound := AudioStreamPlayer.new()
var battle_music := AudioStreamPlayer.new()
var battle_bgm_stream: AudioStreamWAV
var selected_bgm: AudioStreamWAV = BATTLE_BGM

func configure():
	var online_match := NetRoom.phase >= NetRoom.LOADING or NetDuel.phase >= NetDuel.LOADING
	if online_match:
		AdventureRun.cancel_battle()
	adventure_battle = AdventureRun.battle_active and not online_match
	adventure_resolved = false
	adventure_won = false
	duel.platforms = StagePlatforms.for_stage(AdventureRun.stage_index) if adventure_battle else StagePlatforms.for_map(GameInput.map_id)
	if adventure_battle:
		selected_bgm = ADVENTURE_BGM[clampi(AdventureRun.stage_index, 0, ADVENTURE_BGM.size() - 1)]
	elif GameInput.map_id > 0:
		selected_bgm = ADVENTURE_BGM[clampi(GameInput.map_id - 1, 0, ADVENTURE_BGM.size() - 1)]
	else:
		selected_bgm = BATTLE_BGM
	var adventure_stage: Dictionary = AdventureRun.current_stage() if adventure_battle else {}
	for i in 2:
		if adventure_battle:
			if i == 0:
				var hero: Dictionary = AdventureRun.hero()
				players[i].select(int(hero.kind), bool(hero.spirit))
			else:
				players[i].select(int(adventure_stage.enemy_kind), bool(adventure_stage.enemy_spirit))
		else:
			players[i].select(GameInput.roster[i],GameInput.xuanling[i])
		if not adventure_battle and NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF:
			preload("res://scripts/menu/tuning.gd").apply_local(players[i])
		var chosen: bool = bool(GameInput.xuanling[i]) and players[i].kind == 0
		if adventure_battle:
			chosen = players[i].spirit
		hud.xuanling[i] = chosen
		costumes[i] = Duel.motion_for(players[i])
		duel.poses[i] = costumes[i]
		if costumes[i]!=null:
			costumes[i].advance(players[i])
	hud.adventure_mode = adventure_battle
	hud.adventure_result = false
	hud.adventure_won = false
	if adventure_battle:
		AdventureRun.prepare_fighter(players[0])
		players[1].health = int(adventure_stage.enemy_health)
		players[1].energy = int(adventure_stage.enemy_energy)
		combat_ai = AIController.new(
			1,
			int(adventure_stage.difficulty),
			int(adventure_stage.get("seed", 1)) + AdventureRun.runs * 97 + AdventureRun.stage_index
		)
	elif GameInput.solo:
		var cpu_seed := int(Time.get_ticks_usec() % 2147483647)
		var hell_boxer: bool = int(GameInput.ai_level) == 5 and players[1].kind == 1 and not players[1].spirit
		if hell_boxer:
			var boxer = BoxerGoal6AI.new(1, GameInput.ai_level, cpu_seed)
			boxer.six_frame_guard_enabled = true
			boxer.pressure_enabled = true
			boxer.pressure_reaction_frames = 1
			boxer.block_reply = true
			boxer.ultimate_policy = &"reward"
			boxer.jump_projectile = false
			boxer.collect_attempts = false
			duel.matrix_audit = true
			combat_ai = boxer
		else:
			combat_ai = AIController.new(1, GameInput.ai_level, cpu_seed)
		var params_path := _user_arg_value("--ai-params=")
		var automatic_pso: bool = params_path.is_empty() and int(GameInput.ai_level) == 5 \
			and players[1].kind == 0 and players[1].spirit
		if automatic_pso:
			params_path = PSO_XUANLING_CHAMPION
		if not params_path.is_empty():
			var overrides: Dictionary = AIParams.load_file(params_path)
			if overrides.is_empty():
				push_warning("PSO AI params missing or invalid: %s" % params_path)
			else:
				combat_ai.configure_params(overrides)
				print("PSO_AI_PARAMS_LOADED path=%s keys=%d source=%s" % [
					params_path, overrides.size(), "hell_auto" if automatic_pso else "command_line",
				])
	else:
		combat_ai = null
	_begin_match_capture()


func _user_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.substr(prefix.length())
	return ""


func _begin_match_capture() -> void:
	if not MatchLog.recording_enabled:
		match_capture_active = false
		match_recorded = true
		return
	if match_frame_recorder != null:
		match_frame_recorder.abort()
		match_frame_recorder = null
	match_raw_input_events.clear()
	match_recorded = false
	match_capture_active = true
	match_capture_started_unix = int(Time.get_unix_time_from_system())
	match_capture_start_health = [int(players[0].health), int(players[1].health)]
	match_capture_stats = [
		{"damage_dealt": 0, "hits": 0, "blocks": 0, "perfect_blocks": 0},
		{"damage_dealt": 0, "hits": 0, "blocks": 0, "perfect_blocks": 0},
	]
	if combat_ai != null and "collect_telemetry" in combat_ai:
		combat_ai.collect_telemetry = true
	var mode := _recording_mode()
	var header := {
		"created_unix": match_capture_started_unix,
		"physics_fps": Engine.physics_ticks_per_second,
		"mode": mode,
		"map_id": clampi(GameInput.map_id, 0, GameInput.MAP_NAMES.size() - 1),
		"players": [
			{
				"side": 0,
				"player_id": _recording_player_id(0, mode),
				"character_id": _fighter_character_id(players[0]),
				"kind": int(players[0].kind),
				"spirit": bool(players[0].spirit),
			},
			{
				"side": 1,
				"player_id": _recording_player_id(1, mode),
				"character_id": _fighter_character_id(players[1]),
				"kind": int(players[1].kind),
				"spirit": bool(players[1].spirit),
			},
		],
	}
	match_frame_recorder = MatchLog.create_frame_recorder(header)


func _capture_raw_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		match_raw_input_events.append({
			"device": "keyboard",
			"physical": OS.get_keycode_string(key.physical_keycode),
			"key": OS.get_keycode_string(key.keycode),
			"pressed": key.pressed,
			"echo": key.echo,
		})
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		match_raw_input_events.append({
			"device": "gamepad_button",
			"button": int(button.button_index),
			"pressed": button.pressed,
			"pressure": snappedf(button.pressure, 0.01),
		})
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		match_raw_input_events.append({
			"device": "gamepad_axis",
			"axis": int(motion.axis),
			"value": snappedf(motion.axis_value, 0.01),
		})


func _canonical_input(value: Variant) -> Dictionary:
	var input: Dictionary = value as Dictionary if typeof(value) == TYPE_DICTIONARY else {}
	return {
		"axis": int(input.get("axis", 0)),
		"jump": bool(input.get("jump", false)),
		"burst": bool(input.get("burst", false)),
		"attack": bool(input.get("attack", false)),
		"guard": bool(input.get("guard", false)),
		"skill": bool(input.get("skill", false)),
		"ranged": bool(input.get("ranged", false)),
		"ultimate": bool(input.get("ultimate", false)),
	}


func _fighter_frame_record(fighter: Duel.Fighter) -> Dictionary:
	var state_index := clampi(int(fighter.state), 0, FIGHTER_STATE_NAMES.size() - 1)
	return {
		"x": int(fighter.x),
		"y": int(fighter.y),
		"vy": int(fighter.vy),
		"grounded": bool(fighter.grounded),
		"state": FIGHTER_STATE_NAMES[state_index],
		"state_id": int(fighter.state),
		"move": int(fighter.move),
		"age": int(fighter.age),
		"lock": int(fighter.lock),
		"health": int(fighter.health),
		"energy": int(fighter.energy),
		"command": int(fighter.command),
		"ttl": int(fighter.ttl),
		"cooldown": int(fighter.cooldown),
		"rush_cooldown": int(fighter.rush_cooldown),
		"dash": int(fighter.dash),
		"face": int(fighter.face),
		"guard_window": int(fighter.guard_window),
		"sword_intent": int(fighter.sword_intent),
		"intent_ttl": int(fighter.intent_ttl),
		"cast_intent": int(fighter.cast_intent),
		"confirmed": bool(fighter.confirmed),
		"contact": bool(fighter.contact),
		"fallen": bool(fighter.fallen),
		"hits": int(fighter.hits),
	}


func _impact_frame_record(event: Dictionary) -> Dictionary:
	var spec: Dictionary = event.get("spec", {})
	var point: Variant = event.get("pos", Vector2i.ZERO)
	return {
		"source": int(event.get("source", -1)),
		"target": 1 - int(event.get("source", -1)),
		"move": int(event.get("move", 0)),
		"blocked": bool(event.get("blocked", false)),
		"perfect": bool(event.get("perfect", false)),
		"continued": bool(event.get("continued", false)),
		"spirit": bool(event.get("spirit", false)),
		"echo": bool(event.get("echo", false)),
		"nominal_damage": int(spec.get("damage", 0)),
		"nominal_stun": int(spec.get("stun", 0)),
		"nominal_push": int(spec.get("push", 0)),
		"pos_x": int(point.x) if point is Vector2i else 0,
		"pos_y": int(point.y) if point is Vector2i else 0,
	}


func _json_safe(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var output: Dictionary = {}
			for key: Variant in value as Dictionary:
				output[str(key)] = _json_safe((value as Dictionary)[key])
			return output
		TYPE_ARRAY:
			var output: Array = []
			for item: Variant in value as Array:
				output.append(_json_safe(item))
			return output
		TYPE_STRING_NAME:
			return String(value)
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_COLOR:
			return str(value)
		TYPE_FLOAT:
			var number := float(value)
			return number if is_finite(number) else str(number)
		_:
			return value


func _ai_frame_record() -> Dictionary:
	if combat_ai == null or not ("last_reaction" in combat_ai):
		return {}
	return {
		"side": 1,
		"reaction": _json_safe(combat_ai.last_reaction),
		"last_action": String(combat_ai._last_action),
		"queue_size": combat_ai._queue.size(),
		"next_decision_tick": int(combat_ai._next_decision_tick),
		"intent_until": int(combat_ai._intent_until),
		"perfect_guard_attempt": bool(combat_ai._pg_attempt),
		"decision_counts": _json_safe(combat_ai.decision_counts),
		"trace_counts": _json_safe(combat_ai.trace_counts),
	}


func _write_match_frame(inputs: Array, health_before: Array) -> void:
	if match_frame_recorder == null or not match_frame_recorder.is_open():
		return
	var impacts: Array = []
	for event: Variant in duel.impacts:
		if typeof(event) == TYPE_DICTIONARY:
			impacts.append(_impact_frame_record(event as Dictionary))
	var cinematic_phase := ""
	var cinematic_player := -1
	if not duel.cinematic.is_empty():
		cinematic_phase = String(duel.cinematic.get("phase", ""))
		cinematic_player = int(duel.cinematic.get("player", -1))
	var frame := {
		"type": "frame",
		"frame": int(duel.tick),
		"inputs": {
			"p1": _canonical_input(inputs[0] if inputs.size() > 0 else {}),
			"p2": _canonical_input(inputs[1] if inputs.size() > 1 else {}),
		},
		"raw_input_events": match_raw_input_events.duplicate(true),
		"players": [
			_fighter_frame_record(players[0]),
			_fighter_frame_record(players[1]),
		],
		"damage_taken": [
			maxi(0, int(health_before[0]) - int(players[0].health)),
			maxi(0, int(health_before[1]) - int(players[1].health)),
		],
		"impacts": impacts,
		"duel": {
			"tick": int(duel.tick),
			"freeze": int(duel.freeze),
			"pending_result": String(duel.pending_result),
			"result": String(duel.result),
			"cinematic_phase": cinematic_phase,
			"cinematic_player": cinematic_player,
		},
		"ai": _ai_frame_record(),
	}
	if not match_frame_recorder.write_frame(frame):
		push_warning("MATCH_LOG 逐帧写入失败：" + String(match_frame_recorder.last_error))
	match_raw_input_events.clear()


func _capture_match_tick(health_before: Array) -> void:
	for side in 2:
		var damage := maxi(0, int(health_before[1 - side]) - int(players[1 - side].health))
		var own: Dictionary = match_capture_stats[side]
		own["damage_dealt"] = int(own["damage_dealt"]) + damage
	for event_value: Variant in duel.impacts:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value as Dictionary
		if bool(event.get("echo", false)):
			continue
		var source := int(event.get("source", -1))
		if source not in [0, 1]:
			continue
		if bool(event.get("blocked", false)):
			var defender: Dictionary = match_capture_stats[1 - source]
			defender["blocks"] = int(defender["blocks"]) + 1
			if bool(event.get("perfect", false)):
				defender["perfect_blocks"] = int(defender["perfect_blocks"]) + 1
		else:
			var attacker: Dictionary = match_capture_stats[source]
			attacker["hits"] = int(attacker["hits"]) + 1


func _recording_mode() -> String:
	if not record_mode_override.is_empty():
		return record_mode_override
	if NetDuel.phase >= NetDuel.LOADING:
		return "online_direct"
	if NetRoom.phase >= NetRoom.LOADING:
		return "online_room"
	if adventure_battle:
		return "adventure"
	if GameInput.solo:
		return "solo"
	return "local"


func _recording_player_id(side: int, mode: String) -> String:
	if mode in ["online_direct", "online_room"]:
		var local_seat := NetDuel.seat if mode == "online_direct" else NetRoom.seat
		return "local_p1" if side == local_seat else "remote"
	if mode == "local":
		return "local_p2" if side == 1 else "local_p1"
	if mode == "tutorial":
		return "tutorial" if side == 1 else "local_p1"
	return "cpu" if side == 1 else "local_p1"


func _fighter_character_id(fighter: Duel.Fighter) -> String:
	if fighter.kind == 0:
		return "xuanling" if fighter.spirit else "zj"
	if fighter.kind == 1:
		return "boxer"
	if fighter.kind == 2:
		return "naruto"
	if fighter.kind == 3:
		return "yanqiu"
	if fighter.kind == 4:
		return "xuanyi"
	return "qingya"


func _participant_record(side: int, mode: String, winner_side: int) -> Dictionary:
	var fighter: Duel.Fighter = players[side]
	var player_id := "local_p1"
	var player_label := "本地玩家"
	var control := "human"
	player_id = _recording_player_id(side, mode)
	if player_id == "remote":
		player_label = "联网对手"
		control = "remote"
	elif player_id == "local_p2":
		player_label = "本地玩家 P2"
	elif player_id == "tutorial":
		player_label = "教程对手"
		control = "tutorial"
	elif player_id == "cpu":
		player_label = "电脑"
		control = "cpu"
	var character_id := _fighter_character_id(fighter)
	var combat: Dictionary = match_capture_stats[side]
	var outcome := "draw"
	if winner_side >= 0:
		outcome = "win" if winner_side == side else "loss"
	return {
		"side": side,
		"player_id": player_id,
		"player_label": player_label,
		"control": control,
		"character_id": character_id,
		"character_name": String(MatchLog.CHARACTER_NAMES.get(character_id, character_id)),
		"kind": int(fighter.kind),
		"spirit": bool(fighter.spirit),
		"ai_level": int(GameInput.ai_level) if control == "cpu" else -1,
		"outcome": outcome,
		"health_start": int(match_capture_start_health[side]),
		"health_remaining": int(fighter.health),
		"energy_remaining": int(fighter.energy),
		"damage_dealt": int(combat["damage_dealt"]),
		"damage_taken": int(match_capture_stats[1 - side]["damage_dealt"]),
		"hits": int(combat["hits"]),
		"blocks": int(combat["blocks"]),
		"perfect_blocks": int(combat["perfect_blocks"]),
	}


func _record_completed_match() -> void:
	match_recorded = true
	var frame_temp_path := ""
	var frame_count := 0
	if match_frame_recorder != null:
		frame_temp_path = String(match_frame_recorder.path)
		frame_count = int(match_frame_recorder.frame_count)
		if not match_frame_recorder.finish():
			push_warning("MATCH_LOG 逐帧文件收尾失败：" + String(match_frame_recorder.last_error))
			frame_temp_path = ""
		match_frame_recorder = null
	var mode := _recording_mode()
	var winner_side := -1
	if duel.result == "P1 WINS":
		winner_side = 0
	elif duel.result == "P2 WINS":
		winner_side = 1
	var map_id := clampi(GameInput.map_id, 0, GameInput.MAP_NAMES.size() - 1)
	var finished_at := maxi(match_capture_started_unix, int(Time.get_unix_time_from_system()))
	var payload := {
		"timestamp_unix": finished_at,
		"started_unix": match_capture_started_unix,
		"mode": mode,
		"map_id": map_id,
		"map_name": GameInput.map_name(map_id),
		"duration_frames": int(duel.tick),
		"duration_seconds": float(duel.tick) / 60.0,
		"result": String(duel.result),
		"winner_side": winner_side,
		"participants": [
			_participant_record(0, mode, winner_side),
			_participant_record(1, mode, winner_side),
		],
	}
	if MatchLog.record_match(payload, frame_temp_path, frame_count).is_empty():
		push_warning("MATCH_LOG 对局已结束，但未能保存：" + MatchLog.last_error)


func _exit_tree() -> void:
	if match_frame_recorder != null:
		match_frame_recorder.abort()
		match_frame_recorder = null

func _setup_audio() -> void:
	# Independent voices keep simultaneous hits from replacing each other's streams.
	for i in 4:
		hit_voices.append(AudioStreamPlayer.new())
	hit_sound = hit_voices[0]
	for player in hit_voices + [
		ultimate_sound,
		system_sound,
		count_3_sound,
		count_2_sound,
		count_1_sound,
	]:
		add_child(player)
		if AudioServer.get_bus_index("SFX") >= 0:
			player.bus = "SFX"
	ultimate_sound.max_polyphony = 1
	system_sound.max_polyphony = 2
	count_3_sound.stream = COUNT_3
	count_2_sound.stream = COUNT_2
	count_1_sound.stream = COUNT_1
	for player in [count_3_sound,count_2_sound,count_1_sound]:
		player.max_polyphony = 1
	# The supplied "three" is about 3.5 dB louder than "two" and "one".
	count_3_sound.volume_db = -7.5
	count_2_sound.volume_db = -4.0
	count_1_sound.volume_db = -4.0
	add_child(battle_music)
	battle_bgm_stream = selected_bgm.duplicate() as AudioStreamWAV
	battle_bgm_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	battle_bgm_stream.loop_begin = 0
	battle_bgm_stream.loop_end = roundi(battle_bgm_stream.get_length() * battle_bgm_stream.mix_rate)
	battle_music.stream = battle_bgm_stream
	battle_music.bus = "Music"
	battle_music.volume_db = 0.0
	battle_music.max_polyphony = 1

func _setup_battle_intro() -> void:
	var intro_layer := CanvasLayer.new()
	intro_layer.layer = 20
	add_child(intro_layer)
	battle_intro = BattleIntro.new()
	intro_layer.add_child(battle_intro)
	battle_intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_intro.finished.connect(_on_battle_intro_finished)
	battle_intro.countdown_changed.connect(_on_intro_countdown_changed)

func _start_round() -> void:
	var local_match := NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF
	if not local_match:
		intro_active = true
		battle_intro.shake_enabled = GameInput.shake and not hud.reduced
		battle_intro.flash_enabled = GameInput.flash and not hud.reduced
		battle_intro.start()
		return
	if local_match and (DisplayServer.get_name()!="headless" or force_intro_for_test):
		intro_active = true
		battle_intro.shake_enabled = GameInput.shake and not hud.reduced
		battle_intro.flash_enabled = GameInput.flash and not hud.reduced
		battle_intro.start()
		return
	intro_active = false
	if battle_intro != null:
		battle_intro.visible = false
	_play_round_start()

## Online intros advance from committed network frames. The countdown value and
## visible 3-2-1-FIGHT frame therefore stay identical on both peers even when
## one client drains two buffered commits during a single physics tick.
func sync_online_intro(elapsed_frames: int) -> void:
	if not intro_active or battle_intro == null:
		return
	var delta := clampi(elapsed_frames - battle_intro.frame, 0, BattleIntro.TOTAL_FRAMES)
	if delta > 0:
		battle_intro.tick(delta)

func _on_battle_intro_finished() -> void:
	intro_active = false
	_play_round_start()

func _on_intro_countdown_changed(value: String) -> void:
	match value:
		"3":
			count_3_sound.play()
		"2":
			count_2_sound.play()
		"1":
			count_1_sound.play()

func _play_round_start() -> void:
	if not battle_music.playing:
		battle_music.volume_db = -15.0
		battle_music.play()
		create_tween().tween_property(battle_music,"volume_db",0.0,0.28)
	_play_system_sound(ROUND_START,-4.0)

func _play_system_sound(stream: AudioStream, volume_db: float) -> void:
	system_sound.stream = stream
	system_sound.volume_db = volume_db
	system_sound.play()

func _update_camera() -> void:
	var target_zoom := 1.55 if not cinematic.is_empty() else 1.0
	var zoom_speed := 0.045 if not cinematic.is_empty() else 0.055
	camera_zoom = move_toward(camera_zoom,target_zoom,zoom_speed)
	var target_x := 0.0
	var target_y := 0.0
	if not cinematic.is_empty():
		var index: int = int(cinematic.player)
		var p: Duel.Fighter = players[index]
		var visual_x := XuanlingMotion.pose_x(p) if costumes[index] != null else p.x
		target_x = 320.0-float(visual_x)*camera_zoom
		target_y = 180.0-float(250+p.y)*camera_zoom
	var speed := 24.0 if not cinematic.is_empty() else 16.0
	camera_x = move_toward(camera_x,target_x,speed)
	camera_y = move_toward(camera_y,target_y,speed)
	var shake := duel.freeze > 0 and cinematic.is_empty() and GameInput.shake and not hud.reduced
	var shake_scale := 1.0
	if shake and not sparks.is_empty():
		var event: Dictionary = sparks.back().get("event", {}) as Dictionary
		var spec: Dictionary = event.get("spec", {}) as Dictionary
		var source := int(event.get("source", -1))
		if source >= 0 and int(players[source].kind) in [4, 5]:
			if bool(event.get("blocked", false)):
				shake_scale = 1.2 if bool(event.get("perfect", false)) else 0.65
			elif int(spec.get("damage", 0)) >= 12 or bool(spec.get("knockdown", false)):
				shake_scale = 1.45
			else:
				shake_scale = 0.9
	var shake_x := 2.0*shake_scale*(1 if duel.freeze%2 else -1) if shake else 0.0
	var shake_y := 1.0*shake_scale*(1 if duel.freeze%3 else -1) if shake else 0.0
	position = Vector2(roundi(camera_x+shake_x),roundi(camera_y+shake_y))
	scale = Vector2.ONE*camera_zoom

func play_hit(blocked: bool, damage: int, perfect := false, fighter := 0, ultimate := false):
	hit_sound = hit_voices[next_voice]
	next_voice = (next_voice + 1) % hit_voices.size()
	var heavy := not blocked and (damage >= 12 or ultimate)
	hit_sound.stream = hit_bank.pick(fighter,heavy,blocked,perfect)
	hit_sound.pitch_scale = randf_range(0.98,1.02)
	hit_sound.volume_db = -5.0 if perfect or heavy else -8.0
	hit_sound.play()
