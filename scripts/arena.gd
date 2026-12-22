extends Node2D

const XuanlingMotion = preload("res://scripts/characters/xuanling/motion.gd")
const ArenaRenderer = preload("res://scripts/presentation/arena_renderer.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
var match_config:Dictionary={}
var match_resources:Dictionary={}
const Finisher=preload("res://scripts/presentation/qingya_finisher.gd")
var finale:Finisher
var films:Dictionary={}
const Controls = preload("res://scripts/combat/controls.gd")
const Venues = preload("res://scripts/presentation/venues.gd")
const DuelCamera = preload("res://scripts/presentation/duel_camera.gd")
const VenueEdges = preload("res://scripts/presentation/venue_edges.gd")
var venue: Venues
var painted_bays: Array[Node2D] = []
const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const HUD = preload("res://scripts/presentation/duel_hud.gd")
const PauseMenu = preload("res://scripts/presentation/pause_menu.gd")
const AIController = preload("res://scripts/combat/ai_controller.gd")
const BoxerGoal6AI = preload("res://scripts/combat/boxer_six_frame_guard_ai.gd")
const AIParams = preload("res://scripts/combat/ai_params.gd")
const PSO_XUANLING_CHAMPION := "res://resources/ai/xuanling_pso_champion.json"
const BattleIntro = preload("res://scripts/presentation/battle_intro.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")
const RiverSound = preload("res://scripts/characters/yanqiu/sound.gd")
var hit_bank = preload("res://scripts/presentation/hit_audio.gd").new()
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
const MatchCapture = preload("res://scripts/recording/match_capture.gd")
const TrainingDummy = preload("res://scripts/combat/training_dummy.gd")
var training := false
var drill:=TrainingDummy.Drill.IDLE
var duel := Duel.new()
var kill_forecast := Duel.KillForecast.new()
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
var chapter_duel := false
var chapter_lead
var chapter_boss := false
var chapter_exit := 0.0
var chapter_pulse := 0.0
var chapter_night := 0.0
var adventure_battle := false
var adventure_resolved := false
var adventure_won := false
var record_mode_override := ""
signal challenge_action(request:String)
var challenge_health:=100
var challenge_energy:=50
var capture := MatchCapture.new()
var match_capture_active: bool:
	get: return capture.match_capture_active

var _falls: ColorRect

func _update_falls() -> void:
	if _falls != null:
		_falls.visible = false
	if chapter_lead!=null and chapter_lead.encounter=="shade":return
	if debug_suppress_combat_fx:
		return
	for painter in players:
		if painter.kind != 3 or painter.state != State.ATTACK or painter.move != 5:
			continue
		if _falls == null:
			_falls = ColorRect.new()
			_falls.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_falls.z_index = -1
			_falls.position = Vector2(-80,-30)
			_falls.size = Vector2(800,420)
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/presentation/fx/ink_falls.gdshader")
			mat.set_shader_parameter("painting",load("res://assets/characters/yanqiu/scene.png"))
			mat.set_shader_parameter("strokes",load("res://assets/characters/yanqiu/strokes.png"))
			_falls.material = mat
			add_child(_falls)
		_falls.material.set_shader_parameter("age",float(painter.age))
		_falls.material.set_shader_parameter("facing",float(painter.face))
		_falls.material.set_shader_parameter("intensity",0.48 if hud.reduced or not GameInput.flash else 1.0)
		# A full-screen ink wash must cover the whole viewport when either
		# fighter takes a high platform or the camera pushes into a corner.
		if not chapter_duel and not adventure_battle:
			_falls.scale=Vector2.ONE/scale
			_falls.position=(Vector2(-80,-30)-position)/scale
		_falls.visible = true
		break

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
	if not adventure_battle and not chapter_duel:
		_night_layer.position.y=-280.
		_night_layer.size.y+=560.
		_night_material.set_shader_parameter("height_pad",280.)
	_night_material.set_shader_parameter("painted_versus",not adventure_battle and not chapter_duel)
	_night_material.set_shader_parameter("stage_id", AdventureRun.stage_index + 1 if adventure_battle else GameInput.map_id)
	_night_layer.visible = false
	add_child(_night_layer)


func _process(_delta: float) -> void:
	if chapter_duel:return
	var level := chapter_night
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
	var payload:=GameInput.take_match()
	match_config=payload.get("config",{})
	match_resources=payload.get("resources",{})
	if not _valid_start(payload):
		_abort_start()
		return
	if not configure():return
	_setup_audio()
	for offset in [-640,0,640]:
		if chapter_duel:break
		var backdrop := AdventureBackdrop.new()
		backdrop.position.x = offset
		backdrop.z_index = -1
		if adventure_battle:
			backdrop.configure(AdventureRun.stage_index)
		else:
			backdrop.configure_versus(GameInput.map_id)
			painted_bays.append(backdrop)
			if offset:
				backdrop.position.x=0 if offset<0 else 2*StagePlatforms.width_for(GameInput.map_id)
				backdrop.scale.x=-1
		add_child(backdrop)
	if not adventure_battle and not chapter_duel:
		var border:=VenueEdges.new()
		border.map=GameInput.map_id
		border.z_index=-1
		add_child(border)
		venue=Venues.new()
		venue.setup(GameInput.map_id,duel.platforms)
		add_child(venue)
	if not chapter_duel:_setup_blood_night()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.duel = duel
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for id in ["qingya","yanqiu"]:
		if not (duel.river_enabled if id=="yanqiu" else duel.finisher_enabled):continue
		var clip:=Finisher.new()
		clip.network_clock=not duel.early_films
		layer.add_child(clip)
		if not clip.prepare(match_resources,hud.reduced or not GameInput.flash,id=="yanqiu"):
			clip.queue_free()
			if id=="yanqiu":duel.river_enabled=false
			push_warning("终结短片未能打开 "+id)
			continue
		films[id]=clip
		if id=="qingya" or not finale:finale=clip
	menu.hud = hud
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	menu.resume.connect(_close_menu)
	menu.restart.connect(_restart)
	menu.next_drill.connect(_cycle_drill)
	menu.quit.connect(func():
		if record_mode_override=="challenge":
			challenge_action.emit("leave")
			return
		if adventure_battle and not adventure_resolved:
			AdventureRun.cancel_battle()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	_setup_battle_intro()
	_start_round()
	# The loaded acknowledgement is sent after fighters, stage and audio exist.
	NetDuel.arena_loaded()
	NetRoom.arena_loaded()


func _valid_start(payload:Dictionary) -> bool:
	var network=NetRoom if NetRoom.phase>=NetRoom.LOADING else NetDuel if NetDuel.phase>=NetDuel.LOADING else null
	if payload.is_empty():
		# Dedicated tutorial, chapter, challenge and isolated scene previews
		# still build their own single fighters. Never infer a relay from them.
		return network==null
	if not Match.valid(match_config) or GameInput.map_id!=match_config.map_id:
		return false
	if network!=null:
		return network.phase==network.LOADING and network.sealed==match_config and network.draft.matches(match_config.ticket)
	return match_config.session==0 and (not GameInput.training or match_config.mode==Match.Relay.SINGLE)


func _abort_start() -> void:
	# This scene can remain current until the host replies. It has no layers
	# or audio graph yet, so it must neither draw nor handle input or ticks.
	hide()
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	_reject_start.call_deferred()


func _reject_start() -> void:
	if NetRoom.phase>=NetRoom.LOADING:
		NetRoom.resync(NetRoom.round_id)
	elif NetDuel.phase>=NetDuel.LOADING:
		NetDuel.resync(NetDuel.round_id)
	else:
		get_tree().change_scene_to_file("res://scenes/select.tscn")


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
	if not duel.early_films and duel.finisher_left>0:
		_advance_match([{},{}])
		return
	var opponent := {}
	if not training:
		if combat_ai==null:opponent=Controls.read(1)
		elif adventure_battle or chapter_duel:opponent=combat_ai.think(duel)
		else:opponent=combat_ai.fight_input(duel)
	_advance_match([Controls.read(0),opponent])

# A queued clip belongs to the original caster even if the relay
# changes fighters while the cast voice is still playing.
var _pending_film:Finisher
var _overlay_ticks:=0
var _film_event:=-1
var _slow_side := -1
var _slow_actor: Duel.Fighter
var _slow_pose
var _slow_ticks := 0

func _clear_slow_fall() -> void:
	_slow_side = -1
	_slow_actor = null
	_slow_pose = null
	_slow_ticks = 0

func _slow_fall() -> void:
	# The duel already slows a knockout. Stretch only the visible fall
	# while the last syllable is playing, never the voice or match clock.
	if _pending_film == null or duel.pending_result == "":return
	if _slow_side < 0:
		var side := 0 if players[0].health == 0 else 1
		var actor: Duel.Fighter = players[side]
		if actor.state != State.KO:return
		_slow_side = side
		_slow_actor = Duel.Fighter.new(actor.x)
		Duel._copy_motion(actor,_slow_actor)
		_slow_pose = Duel.motion_for(actor)
		if _slow_pose != null and duel.poses[side] != null:
			Duel._copy_motion(duel.poses[side],_slow_pose)
		return
	_slow_ticks += 1
	if _slow_ticks % 2 == 0:
		_slow_actor.advance({},_slow_actor.face,duel.platforms)
		if _slow_pose != null:_slow_pose.advance(_slow_actor)

func _queue_finisher(side:int) -> void:
	if side<0 or _film_event==duel.ultimate_event:return
	var caster=players[side]
	var clip:Finisher=films.get(Match.Roster.character_id(caster.kind,caster.spirit))
	if not clip:return
	_film_event=duel.ultimate_event
	_pending_film=clip
	hud.finisher_pending=true
	hud.queue_redraw()
	# A late hit (for example, dropping guard on sword five) can be the
	# first proof of a KO after the line ended. Cut on that same hit.
	# A prediction on the cast frame must wait for start_line() below.
	if last_ultimate_event==duel.ultimate_event:_play_ready_film()

func _advance_overlay() -> void:
	ultimate_voice.advance_line()
	if _overlay_ticks>0:
		_overlay_ticks-=1
		finale.sync(_overlay_ticks)
		if _overlay_ticks==0:
			hud.finisher_pending=false
			hud.queue_redraw()
			_resume_bed()
	_play_ready_film()

func _play_ready_film() -> void:
	if not _pending_film or not ultimate_voice.spoken():return
	if _overlay_ticks>0:finale.finish()
	finale=_pending_film
	_clear_slow_fall()
	_pending_film=null
	finale.modulate.a=1.
	_overlay_ticks=finale.duration_ticks
	_silence_for_film()
	finale.begin()

func _advance_match(inputs: Array) -> void:
	_advance_overlay()
	if not duel.early_films and duel.finisher_left>0:
		# Keep the existing server clock. A late word can run into its
		# reserved window and the movie can finish over the KO motion.
		duel.advance([{},{}])
		return
	var relay_before:int=duel.relay.serial if duel.relay else 0
	var before := duel.tick
	var health_before := [int(players[0].health), int(players[1].health)]
	var cpu_hp_before := int(players[1].health)
	var releasing := int(duel.cinematic.player) if duel.cinematic.get("phase") == &"stop" else -1
	var previous_x := [players[0].x, players[1].x]
	var grounded_before := [players[0].grounded, players[1].grounded]
	duel.advance([inputs[0],players[1].practice_input(before,players[0])] if training else inputs)
	# Reveal the incoming fighter before controls unlock. Let the audio tail finish.
	if duel.relay and duel.relay.ready>0:
		if _overlay_ticks>0:
			finale.modulate.a=smoothstep(6.,18.,float(duel.relay.ready))
		if duel.relay.ready<=18:
			if _slow_side>=0:_clear_slow_fall()
			_pending_film=null
			hud.finisher_pending=false
	if duel.relay and relay_before!=duel.relay.serial:
		kill_forecast.clear()
		_film_event=-1
		last_ultimate_event=0
		_finish_ultimate_audio()
		debug_current_hits=[Rect2(),Rect2()]
		debug_history_hits=[Rect2(),Rect2()]
		debug_history_ttl=[0,0]
		_setup_blood_night()
		_update_falls()
		if NetRoom.phase==NetRoom.PLAY:
			NetRoom.buffered=0
			NetRoom.attack_edge=false
		if NetDuel.phase==NetDuel.PLAY:
			NetDuel.buffered=0
		for voice in hit_voices:
			voice.stop()
		cinematic={}
		sparks.clear()
		hud.clear_hits()
		hud.portrait_ticks=[0,0]
		if venue:venue.reset()
		for i in 2:
			action_voices[i].stop()
			step_voices[i].stop()
			step_voices[i].set_meta("stride",0)
			costumes[i]=duel.poses[i]
			hud.xuanling[i]=players[i].spirit
			hud.trail[i]=players[i].health
		ultimate_voice.prepare(players)
		if combat_ai:_solo_controller(731+duel.relay.serial)
		if not hud.finisher_pending:
			_play_system_sound(ROUND_START if duel.relay.timed else KO_SOUND,-7.)
		_update_camera()
		queue_redraw()
		return
	if duel.relay and duel.relay.ready==42 and not hud.finisher_pending:
		_accent(ENTRANCE,1.1 if duel.relay.cursor.max()==2 else .96,-11.)
	if duel.relay and duel.relay.ready==18 and _overlay_ticks==0:_play_system_sound(ROUND_START,-8.)
	if training and players[0].state == State.FREE:
		players[0].energy = 100
	if match_capture_active and before != duel.tick:
		capture.record_tick(inputs, health_before)
	if before != duel.tick and duel.matrix_audit and duel.matrix_pre.size() == 2 \
			and combat_ai != null and combat_ai.has_method("record"):
		combat_ai.record(duel, cpu_hp_before)
	cinematic=duel.cinematic
	if duel.finisher_left>0:
		_queue_finisher(duel.finisher_side)
		if not duel.early_films:
			kill_forecast.update(duel,_film_event)
			for hit in duel.impacts:hud.register_hit(hit)
			return
	elif not duel.early_films and duel.finisher_enabled and before!=duel.tick and duel.ultimate_event>0 and _film_event!=duel.ultimate_event:
		_queue_finisher(duel.confirmed_finisher())
	if before!=duel.tick and (duel.ultimate_event!=last_ultimate_event or kill_forecast.event>=0):
		kill_forecast.update(duel,_film_event)
		if kill_forecast.status==Duel.KillForecast.Status.GUARANTEED and not duel.impacts.is_empty():
			_queue_finisher(kill_forecast.side)
	hud.advance_portraits(duel.ultimate_event!=last_ultimate_event)
	if debug_suppress_combat_fx:
		for i in 2:
			if players[i].kind == 3: hud.portrait_ticks[i] = 0
	if duel.ultimate_event!=last_ultimate_event:
		last_ultimate_event=duel.ultimate_event
		var source_index: int = duel.ultimate_event_player
		var duration := 0.0 if chapter_lead!=null and (source_index==0 or chapter_lead.encounter=="shade") else ultimate_voice.start_line(players[source_index] if source_index >= 0 else null)
		if source_index < 0:
			# A simultaneous cast has no cut-in. Keep both identities without talking over one another.
			for side in 2:
				if chapter_lead!=null and (side==0 or chapter_lead.encounter=="shade"):continue
				var cue := action_voices[side]
				cue.stream = ActionAudio.cast_accent(players[side])
				cue.volume_db = -12.0
				cue.pitch_scale = 1.0
				cue.play()
		_duck_for_ultimate(duration)
	elif ultimate_voice.playing and ultimate_voice.ending == null:
		var owner_index: int = duel.ultimate_event_player
		if owner_index >= 0:
			var owner_fighter: Duel.Fighter = players[owner_index]
			if owner_fighter.state != State.ATTACK or owner_fighter.move != 5:
				_finish_ultimate_audio()
	if not cinematic.is_empty() and cinematic.phase==&"stop":
		var caster: Duel.Fighter=players[int(cinematic.player)]
		if costumes[int(cinematic.player)]!=null:
			costumes[int(cinematic.player)].advance(caster)
	if duel.result != "":
		for i in 2:
			if players[i].kind == 3 and players[i].health > 0:
				costumes[i].play_pose(&"victory",players[i].face)
	# The last cinematic frame advances attack age without advancing the combat clock.
	if releasing >= 0 and cinematic.is_empty() and before == duel.tick:
		var released: Duel.Fighter = players[releasing]
		if released.state == released.State.ATTACK and released.move == 5 and released.age == released.moves[5].start:
			if released.kind == 3 and (chapter_lead==null or chapter_lead.encounter!="shade"):
				RiverSound.cue(self,"crane",-10)
			else:
				ActionAudio.advance(action_voices[releasing],released,released.grounded)
	var advanced := before != duel.tick
	if advanced:_slow_fall()
	if advanced:
		if venue:venue.step(duel,grounded_before,hud.reduced or not GameInput.flash)
		_update_debug_hit_boxes()
	if duel.result != "" and not result_sound_played and not hud.finisher_pending:
		result_sound_played = true
		_finish_ultimate_audio()
		_play_system_sound(ROUND_START if duel.relay and duel.relay.timed else KO_SOUND,-6.0)
		if duel.relay:_accent(FINISH,1.08 if duel.relay.cursor.min()==0 else 1.,-10.)
	if advanced and duel.result != "":
		if adventure_battle and not adventure_resolved:
			adventure_resolved = true
			adventure_won = duel.result == "P1 WINS"
			AdventureRun.resolve_battle(adventure_won, players[0].health)
			hud.adventure_result = true
			hud.adventure_won = adventure_won
		if match_capture_active and not capture.match_recorded:
			capture.finish()
	_update_camera()
	hud.track_actors(self)
	if advanced:
		# A guaranteed combo can still land its last hit underneath the film.
		# Keep the simulation, poses and HUD running without covering the dialogue.
		var covered := _overlay_ticks>0 and finale.modulate.a>0.
		for spark in sparks:
			spark.age += 1
		while sparks and sparks.front().age > 13:
			sparks.pop_front()
		for i in 2:
			if chapter_lead!=null and i==0:continue
			if costumes[i] != null:
				costumes[i] = duel.poses[i]
			if covered:continue
			ActionAudio.footstep(step_voices[i], players[i], previous_x[i])
			ActionAudio.advance(action_voices[i], players[i], grounded_before[i])
			if costumes[i] != null and players[i].kind == 3 and (chapter_lead==null or chapter_lead.encounter!="shade"):
				RiverSound.advance(self,players[i],costumes[i],step_voices[i])
		for contact in duel.impacts:
			hud.register_hit(contact)
			if not covered:_contact_audio(contact)
			if training:
				var target=players[1]
				if target.drill==TrainingDummy.Drill.PULSE and contact.source==1:
					target.report="完美防御" if contact.get("perfect",false) else ("普通防御" if contact.blocked else "被击中")
					target.report_for=48
				elif target.drill==TrainingDummy.Drill.GAP and contact.blocked:
					target.report="有空隙 · 已挡住"
					target.report_for=42
			var source: Duel.Fighter = players[contact.source]
			if contact.blocked or players[contact.source].kind != 2 or contact.move not in [4,5]:
				var spark_event: Dictionary = contact.duplicate()
				spark_event["source_kind"] = int(source.kind)
				if source.kind in [4,5] and contact.move == 5:
					spark_event["strike_index"] = source.hits
				if contact.blocked and players[1 - int(contact.source)].kind in [4, 5]:
					spark_event["weapon_guard"] = true
				sparks.append({event=spark_event,age=0})
	_update_falls()
	queue_redraw()


func _contact_audio(contact:Dictionary) -> void:
	if contact.move==6 and not contact.blocked:_accent(SEAL,1.21,-15.)
	var source: Duel.Fighter = players[contact.source]
	if source.kind == 3 and not contact.blocked and (chapter_lead==null or chapter_lead.encounter!="shade"):
		if contact.move == 8:
			# Keep the harmonic tail independent of the rotating hit pool.
			RiverSound.cue(self,"ranged_splash",0,action_voices[contact.source])
		else:
			RiverSound.cue(self,"sweep" if contact.spec.damage>=12 else "point",-5)
	else:
		var sound_fighter := 5 if source.kind == 4 else 6 if source.kind == 5 else 4 if source.spirit else source.kind
		play_hit(contact.blocked,contact.spec.damage,contact.get("perfect",false),sound_fighter,contact.move==5)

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


func _input(event: InputEvent) -> void:
	if duel.relay and duel.result!="" and NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF:
		var exit_key:=KEY_NONE
		if event is InputEventKey and event.pressed and not event.echo:
			exit_key=event.keycode
		elif event is InputEventJoypadButton and event.pressed:
			exit_key={JOY_BUTTON_X:KEY_C,JOY_BUTTON_BACK:KEY_ESCAPE,JOY_BUTTON_START:KEY_R}.get(event.button_index,KEY_NONE)
		if exit_key in [KEY_C,KEY_ESCAPE,KEY_R]:
			get_viewport().set_input_as_handled()
			if exit_key==KEY_R:_restart()
			else:get_tree().change_scene_to_file("res://scenes/select.tscn" if exit_key==KEY_C else "res://scenes/main_menu.tscn")
			return
	if match_capture_active and not capture.match_recorded:
		capture.raw_input(event)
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
			KEY_F3:
				if not training or not hud.drill_key_available:return
				_cycle_drill()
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


func _cycle_drill():
	if not training:return
	var keep_menu:=paused
	drill=(drill+1)%TrainingDummy.NAMES.size()
	_restart()
	_play_system_sound(preload("res://assets/audio/duel/stance.wav"),-8.0)
	if keep_menu:
		_open_menu("main")
		menu.drill_button.grab_focus()

func _open_menu(target: String) -> void:
	for p in players:
		p.command = 0
		p.ttl = 0
	paused = true
	_pause_ultimate(true)
	menu.open(target)


func _close_menu() -> void:
	paused = false
	_pause_ultimate(false)
	menu.close()


func _silence_for_film() -> void:
	ultimate_voice.reset()
	for player in hit_voices+action_voices+step_voices+[system_sound,accent]:
		player.stop()
	if music_fade!=null:music_fade.kill()
	if ambience.fade!=null:ambience.fade.kill()
	music_fade=create_tween().set_parallel(true)
	music_fade.tween_property(battle_music,"volume_db",-80.,.10)
	music_fade.tween_property(ambience,"volume_db",-80.,.10)


func _resume_bed() -> void:
	ambience.recover()
	if music_fade!=null:music_fade.kill()
	music_fade=create_tween()
	music_fade.tween_property(battle_music,"volume_db",0.,.85).set_trans(Tween.TRANS_SINE)


func _pause_ultimate(value: bool) -> void:
	if finale:finale.hold(value)
	if not ultimate_voice.playing and not ultimate_voice.stream_paused: return
	ultimate_voice.stream_paused = value
	for fade in [music_fade, ambience.fade, ultimate_voice.ending]:
		if fade != null and fade.is_valid():
			if value: fade.pause()
			else: fade.play()

func stop_audio(keep_bed:=false) -> void:
	kill_forecast.clear()
	_clear_slow_fall()
	_pending_film=null
	_overlay_ticks=0
	_film_event=-1
	hud.finisher_pending=false
	if finale:finale.finish()
	ultimate_voice.reset()
	if keep_bed:ambience.recover()
	else:ambience.silence()
	if music_fade != null: music_fade.kill()
	battle_music.volume_db = 0.0
	for player in hit_voices + action_voices + step_voices + [
		system_sound,accent,
		count_3_sound,
		count_2_sound,
		count_1_sound,
		battle_music,
	]:
		if not keep_bed or player!=battle_music:player.stop()
	next_voice = 0

func _restart() -> void:
	if record_mode_override=="challenge":
		challenge_action.emit("retry")
		return
	stop_audio(training or record_mode_override=="tutorial")
	for voice in step_voices:
		voice.set_meta("stride", 0)
	cinematic = {}
	result_sound_played = false
	adventure_resolved = false
	adventure_won = false
	last_ultimate_event = 0
	hud.portrait_ticks = [0,0]
	duel = Duel.new()
	players = duel.players
	if not configure():return
	if venue:venue.reset()
	if not chapter_duel:_setup_blood_night()
	_update_falls()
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
	if _slow_side >= 0:
		# Use separate arrays so tags, shadows and sprites share the same pose.
		var actual := players
		var motions := costumes
		players = actual.duplicate()
		costumes = motions.duplicate()
		players[_slow_side] = _slow_actor
		costumes[_slow_side] = _slow_pose
		ArenaRenderer.draw(self)
		players = actual
		costumes = motions
		return
	ArenaRenderer.draw(self)


var step_voices: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var action_voices: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
const ActionAudio = preload("res://scripts/presentation/action_audio.gd")
var hit_voices: Array[AudioStreamPlayer] = []
var hit_sound: AudioStreamPlayer
var next_voice := 0
var ultimate_voice := preload("res://scripts/presentation/ultimate_voice.gd").new()
var system_sound := AudioStreamPlayer.new()
var accent:=AudioStreamPlayer.new()
const ENTRANCE=preload("res://assets/audio/duel/stance.wav")
const FINISH=preload("res://assets/audio/duel/summit.wav")
const SEAL=preload("res://assets/audio/duel/seal.wav")
func _accent(stream:AudioStream,pitch:float,db:float):
	accent.stream=stream
	accent.pitch_scale=pitch
	accent.volume_db=db
	accent.play()

var count_3_sound := AudioStreamPlayer.new()
var count_2_sound := AudioStreamPlayer.new()
var count_1_sound := AudioStreamPlayer.new()
var ambience := preload("res://scripts/presentation/stage_ambience.gd").new()
var battle_music := AudioStreamPlayer.new()
var music_fade: Tween

func _finish_ultimate_audio() -> void:
	if _pending_film:return
	if not ultimate_voice.playing or ultimate_voice.ending != null: return
	ultimate_voice.finish_round()
	ambience.recover()
	if music_fade != null: music_fade.kill()
	music_fade = create_tween()
	music_fade.tween_property(battle_music, "volume_db", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


func _duck_for_ultimate(duration := 0.0) -> void:
	ambience.duck(duration)
	if not battle_music.playing: return
	if music_fade != null: music_fade.kill()
	music_fade = create_tween()
	music_fade.tween_property(battle_music,"volume_db",-11.0 if duration > 0 else -8.0,0.045)
	music_fade.tween_interval(maxf(0.32, duration - 0.045))
	music_fade.tween_property(battle_music,"volume_db",0.0,0.48).set_trans(Tween.TRANS_SINE)

var battle_bgm_stream: AudioStreamWAV
var selected_bgm: AudioStreamWAV = BATTLE_BGM

func configure() -> bool:
	var online_match := NetRoom.phase >= NetRoom.LOADING or NetDuel.phase >= NetDuel.LOADING
	if online_match:
		AdventureRun.cancel_battle()
	adventure_battle = not chapter_duel and AdventureRun.battle_active and not online_match
	training = GameInput.training and not online_match and not adventure_battle and record_mode_override.is_empty()
	hud.training = training
	adventure_resolved = false
	adventure_won = false
	duel.platforms = [] if chapter_duel else StagePlatforms.for_stage(AdventureRun.stage_index) if adventure_battle else StagePlatforms.for_map(GameInput.map_id)
	if not chapter_duel and not adventure_battle:duel.map_id=GameInput.map_id
	if training:
		# A venue changes the versus spawns. Set the short practice gap only
		# after applying it, including on the 960-pixel map and after retries.
		var width:=StagePlatforms.width_for(duel.map_id)
		players[0] = TrainingDummy.new(width/2-27)
		players[1] = TrainingDummy.new(width/2+27)
		for fighter in players:fighter.right_wall=width-32
		players[0].operator=true
		players[1].drill=drill
		players[1].face=-1
	if adventure_battle:
		selected_bgm = ADVENTURE_BGM[clampi(AdventureRun.stage_index, 0, ADVENTURE_BGM.size() - 1)]
	elif GameInput.map_id > 0:
		selected_bgm = ADVENTURE_BGM[clampi(GameInput.map_id - 1, 0, ADVENTURE_BGM.size() - 1)]
	else:
		selected_bgm = BATTLE_BGM
	if not match_config.is_empty() and not training and not chapter_duel and not adventure_battle and record_mode_override=="":
		if not Match.apply(duel,match_config):
			_abort_start()
			return false
		duel.early_films=not online_match
		duel.river_enabled=not online_match and Match.Roster.IDS.find("yanqiu") in match_config.slots
	var adventure_stage: Dictionary = AdventureRun.current_stage() if adventure_battle else {}
	for i in 2:
		if adventure_battle:
			if i == 0:
				var hero: Dictionary = AdventureRun.hero()
				players[i].select(int(hero.kind), bool(hero.spirit))
			else:
				players[i].select(int(adventure_stage.enemy_kind), bool(adventure_stage.enemy_spirit))
		else:
			if match_config.is_empty() or training or chapter_duel or not record_mode_override.is_empty():
				players[i].select(GameInput.roster[i],GameInput.xuanling[i])
		if not chapter_duel and not adventure_battle and record_mode_override not in ["tutorial","challenge"] and NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF:
			preload("res://scripts/menu/tuning.gd").apply_local(players[i])
		var chosen: bool = players[i].spirit
		if adventure_battle:
			chosen = players[i].spirit
		hud.xuanling[i] = chosen
		costumes[i] = chapter_lead if chapter_lead!=null and i==0 else duel.poses[i] if duel.relay else Duel.motion_for(players[i])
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
	elif chapter_duel:
		combat_ai = null
		return true
	elif record_mode_override=="tutorial":
		# The tutorial owns its last sparring opponent. Short instruction drills
		# and the welcome card must not open match recordings on every restart.
		combat_ai=null
		capture.abort()
		return true
	elif training:
		players[0].energy = 100
		combat_ai = null
		capture.abort()
		return true
	elif GameInput.solo:
		if record_mode_override=="challenge":
			players[0].health=clampi(challenge_health,1,100)
			players[0].energy=clampi(challenge_energy,0,100)
			hud.trail[0]=float(players[0].health)
		var cpu_seed := int(Time.get_ticks_usec() % 2147483647)
		_solo_controller(cpu_seed)
	else:
		combat_ai = null
	capture.begin(duel, combat_ai, _recording_mode())
	return true


func _user_arg_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.substr(prefix.length())
	return ""


func _solo_controller(cpu_seed:int):
	duel.matrix_audit=false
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


func _fighter_character_id(fighter: Duel.Fighter) -> String:
	return MatchCapture.character_id(fighter)


func _exit_tree() -> void:
	capture.abort()
	# A rejected ticket exits before the HUD and audio nodes are parented.
	# Attached nodes are managed normally by the scene tree.
	for node in step_voices+action_voices+[hud,menu,ultimate_voice,system_sound,accent,
			count_3_sound,count_2_sound,count_1_sound,ambience,battle_music]:
		if is_instance_valid(node) and not node.get_parent():node.free()


func _setup_audio() -> void:
	# Independent voices keep simultaneous hits from replacing each other's streams.
	for i in 4:
		hit_voices.append(AudioStreamPlayer.new())
	hit_sound = hit_voices[0]
	for player in hit_voices + action_voices + step_voices + [
		system_sound,accent,
		count_3_sound,
		count_2_sound,
		count_1_sound,
	]:
		add_child(player)
		if AudioServer.get_bus_index("SFX") >= 0:
			player.bus = "SFX"
	add_child(ultimate_voice)
	for player in hit_voices + action_voices + step_voices:
		player.bus = ultimate_voice.effects_bus
	system_sound.max_polyphony = 2
	count_3_sound.stream = COUNT_3
	count_2_sound.stream = COUNT_2
	count_1_sound.stream = COUNT_1
	for player in [count_3_sound,count_2_sound,count_1_sound]:
		player.max_polyphony = 1
	count_3_sound.volume_db = -4.0
	count_2_sound.volume_db = -4.0
	count_1_sound.volume_db = -4.0
	add_child(ambience)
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
	if not chapter_duel and not adventure_battle and not training and record_mode_override!="tutorial":
		battle_intro.roster(hud)
	battle_intro.finished.connect(_on_battle_intro_finished)
	battle_intro.countdown_changed.connect(_on_intro_countdown_changed)
	battle_intro.unlocked.connect(_announce_start)

func _start_round() -> void:
	if duel.map_id==5:
		camera_x=320.-StagePlatforms.width_for(duel.map_id)*.5
		position.x=camera_x
	ultimate_voice.prepare(players)
	if chapter_duel:
		intro_active = false
		battle_intro.hide()
		return
	var warm:=training or record_mode_override=="tutorial"
	if warm:
		intro_active = false
		battle_intro.hide()
		if not ambience.playing:ambience.begin(GameInput.map_id)
		if not battle_music.playing:battle_music.play()
		if training:print("TRAINING_READY")
		return
	# The 3-2-1 and FIGHT announcements own the intro, including on rematch.
	ambience.silence()
	battle_music.stop()
	var local_match := NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF
	if not local_match or DisplayServer.get_name()!="headless" or force_intro_for_test:
		intro_active = true
		battle_intro.shake_enabled = GameInput.shake and not hud.reduced
		battle_intro.flash_enabled = GameInput.flash and not hud.reduced
		battle_intro.start()
		return
	intro_active = false
	if battle_intro != null:
		battle_intro.visible = false
	_announce_start()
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

func _announce_start() -> void:
	_play_system_sound(ROUND_START,-4.0)

func _play_round_start() -> void:
	ambience.begin(AdventureRun.stage_index+1 if adventure_battle else GameInput.map_id)
	if not battle_music.playing:
		battle_music.volume_db = -15.0
		battle_music.play()
		music_fade = create_tween()
		music_fade.tween_property(battle_music,"volume_db",0.0,0.28)

func _play_system_sound(stream: AudioStream, volume_db: float) -> void:
	system_sound.stream = stream
	system_sound.volume_db = volume_db
	system_sound.play()

# Exploration and fighters share a single 640 x 360 crop. Solve both axes
# against visible bounds after easing, including the moment a dash changes sides.
func _chapter_camera() -> void:
	var left := minf(players[0].x,players[1].x)
	var right := maxf(players[0].x,players[1].x)
	var peak := 280.+minf(players[0].y,players[1].y)-72.
	var low := 280.+maxf(players[0].y,players[1].y)+6.
	var safe := maxf(1.,minf(640./(right-left+92.),298./maxf(low-peak,1.)))
	var aim := (1.66 if chapter_boss else 1.54)+chapter_pulse*.055
	if cinematic: aim+=.10
	var blend := smoothstep(0,36,duel.tick)*(1.-chapter_exit)
	var wanted := lerpf(1.,minf(safe,aim),blend)
	camera_zoom=clampf(lerpf(camera_zoom,wanted,.20 if wanted>camera_zoom else .28),1.,safe)
	var z := camera_zoom
	var focus := 320.-(left+right)*.5*z
	var baseline := 280.+blend*15.-280.*z
	var bounds_x := ceilf(640.*(1.-z))
	var bounds_y := ceilf(360.*(1.-z))
	var xmin := clampf((33.-left)*z,bounds_x,0.)
	var xmax := clampf(640.-(right+33.)*z,xmin,0.)
	var ymin := clampf(54.-peak*z,bounds_y,0.)
	var ymax := clampf(326.-low*z,ymin,0.)
	var tx := clampf(focus,xmin,xmax)
	var ty := clampf(baseline,ymin,ymax)
	camera_x=clampf(lerpf(camera_x,tx,.16),xmin,xmax)
	camera_y=clampf(lerpf(camera_y,ty,.21),ymin,ymax)
	var dx := 0.
	var dy := 0.
	if duel.freeze>0 and not cinematic and GameInput.shake and not hud.reduced:
		dx=2. if duel.freeze%2 else -2.
		dy=1. if duel.freeze%3 else -1.
	position=Vector2(roundf(clampf(camera_x+dx,xmin,xmax)),roundf(clampf(camera_y+dy,ymin,ymax)))
	scale=Vector2.ONE*z

func _update_camera() -> void:
	if chapter_duel:
		_chapter_camera()
		return
	if adventure_battle:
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
	if not adventure_battle:
		DuelCamera.frame(self,Vector2(shake_x,shake_y))
		for bay in painted_bays:
			bay.follow_vertical(position.y,scale.y)
		return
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
