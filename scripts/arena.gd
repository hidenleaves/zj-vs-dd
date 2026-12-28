extends Node2D

const XuanlingMotion = preload("res://scripts/characters/xuanling/motion.gd")
const ArenaRenderer = preload("res://scripts/presentation/arena_renderer.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
var match_config:Dictionary={}
var match_resources:Dictionary={}
const Finisher=preload("res://scripts/presentation/qingya_finisher.gd")
const MobileFrame=preload("res://scripts/mobile/finisher_frame.gd")
const CARDS = {
	"zj":preload("res://scripts/presentation/clockwork_finisher.gd"),
	"moqianji":preload("res://scripts/presentation/clockwork_finisher.gd"),
	"shenbaiye":preload("res://scripts/presentation/shenbaiye_finisher.gd"),
	"yanchi":preload("res://scripts/presentation/yanchi_finisher.gd"),
	"xuanling":preload("res://scripts/presentation/ashuang.gd"),
	"xuanyi":preload("res://scripts/presentation/next_fan.gd"),
	"boxer":preload("res://scripts/presentation/boxer_landed.gd"),
	"naruto":preload("res://scripts/presentation/naruto_resolve.gd"),
}
var finale:Finisher
var films:Dictionary={}
const Controls = preload("res://scripts/combat/controls.gd")
const Venues = preload("res://scripts/presentation/venues.gd")
const DuelCamera = preload("res://scripts/presentation/duel_camera.gd")
var impact_art := preload("res://scripts/presentation/duel_contact.gd").new()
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
var touch_pad
var touch_actions
var _lost_focus:=false
var _back_default:=true
var _down_time:=[-1000,-1000,-1000,-1000]
var _drop_once:=[false,false]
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
var actor_layers:ArenaRenderer.Layers
var victory:Control
var intro_active := false
var _opening_sample:=[false,false]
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
		_falls.material.set_shader_parameter("intensity",0.48 if hud.reduced or not GameInput.flash or not MobileDisplay.options.light else 1.0)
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
	if not chapter_duel and not adventure_battle and not OS.get_cmdline_user_args().has("--pixel-art"):
		Engine.set_meta(&"hd_action_sheets",true)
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
			if offset==0 and MobileDisplay.uses_touch():backdrop.add_to_group("wing_source")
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
	var touch_play:=MobileDisplay.uses_touch() and not adventure_battle and not chapter_duel and record_mode_override.is_empty()
	hud.touch_play=touch_play
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Only the cinematic art can extend beyond the playfield. The pause menu
	# and network exit confirmation must remain above it during playback.
	var film_layer := layer
	if not MobileDisplay.wings.is_empty() and (duel.card_finishers or duel.finisher_enabled or duel.river_enabled):
		film_layer = CanvasLayer.new()
		film_layer.layer = MobileDisplay.WING_LAYER + 1
		add_child(film_layer)
	if touch_play:
		touch_pad=preload("res://scripts/mobile/touch_pad.gd").new()
		layer.add_child(touch_pad)
		touch_pad.pause_requested.connect(_mobile_menu)
		_back_default=get_tree().quit_on_go_back
		get_tree().quit_on_go_back=false
		touch_actions=preload("res://scripts/mobile/match_buttons.gd").new()
		var action_layer:=CanvasLayer.new()
		action_layer.layer=MobileDisplay.WING_LAYER + 2 if film_layer != layer else 21
		add_child(action_layer)
		action_layer.add_child(touch_actions)
		var net=NetRoom if NetRoom.phase>=NetRoom.LOADING else NetDuel if NetDuel.phase>=NetDuel.LOADING else null
		touch_actions.setup(self,net)
	for id in ["qingya","yanqiu"]:
		if not (duel.river_enabled if id=="yanqiu" else duel.finisher_enabled):continue
		var clip:=Finisher.new()
		film_layer.add_child(clip)
		if not clip.prepare(match_resources,hud.reduced or not GameInput.flash,id=="yanqiu"):
			clip.queue_free()
			push_warning("终结短片未能打开 "+id)
			continue
		films[id]=clip
		if id=="qingya" or not finale:finale=clip
	if duel.card_finishers:
		for slot in match_config.slots:
			var id:String=Match.Roster.IDS[slot]
			if not CARDS.has(id):continue
			if not Match.Roster.card_resources(id).all(func(path):return match_resources.get(path)!=null):
				push_warning("终结卡资源不全 "+id)
				continue
			var card=CARDS[id].new()
			if card.has_method("select_plate"):card.select_plate(id)
			film_layer.add_child(card)
			if card.setup_card(match_resources,hud.reduced or not GameInput.flash):
				films[id]=card
			else:
				card.queue_free()
				push_warning("终结卡资源缺失 "+id)
	if film_layer != layer:
		for id in films:
			MobileFrame.new().attach(films[id],id)
	menu.hud = hud
	film_layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	if touch_pad:menu.attach_pad(touch_pad)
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
	_sync_touch()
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


func _announce_result() -> void:
	if duel.result != "" and not result_sound_played and not hud.finisher_pending:
		result_sound_played = true
		_finish_ultimate_audio()
		_play_system_sound(FINISH if duel.clock.timed else KO_SOUND,-6.0)
		if duel.relay:_accent(FINISH,1.08 if duel.relay.cursor.min()==0 else 1.,-10.)

func _mobile_menu() -> void:
	if not touch_pad or duel.result!="" or duel.finisher_left>0 or (_entering() and not touch_actions.net):return
	if touch_actions.net:
		touch_actions.request_exit()
	elif paused:_close_menu()
	else:_open_menu("main")
	_sync_touch()

func _notification(what:int) -> void:
	if not is_node_ready():return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_down_time.fill(-1000)
		_drop_once.fill(false)
	if not is_instance_valid(touch_pad):return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if duel.settled() and not hud.finisher_pending:touch_actions._leave()
		else:_mobile_menu()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_lost_focus=true
		touch_pad.clear_input()
		if touch_actions.net:
			touch_actions.net.actions.reset()
		elif not paused and not _entering() and duel.result=="":_open_menu("main")
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_lost_focus=false
		touch_pad.clear_input()

func _sync_touch() -> void:
	if not touch_pad:return
	var done:bool=duel.settled() and not hud.finisher_pending
	touch_actions.update_state(done)
	var live:bool=not touch_actions.net or touch_actions.net.phase==touch_actions.net.PLAY
	var playing:bool=live and not (paused or _lost_focus or touch_actions.visible or hud.finisher_pending or duel.pending_result!="" or duel.result!="")
	if battle_intro and battle_intro.active:
		var remain:int=battle_intro.duration-battle_intro.frame
		touch_pad.modulate.a=1.-smoothstep(6.,31.,remain)
	else:touch_pad.modulate.a=1.
	if touch_pad.visible!=playing:touch_pad.visible=playing
	if playing:
		touch_pad.set_fighters(hud.projected,hud.projected_height)
		var seat:int=touch_actions.net.seat if touch_actions.net else 0
		if seat in [0,1]:
			var p=players[seat]
			touch_pad.show_break(Duel.Defense.eligible(duel,seat))
			if p.kind==7:
				var rules=p.Moves.RULES.shenbaiye
				touch_pad.set_availability(p.can_ranged(),rules.can_start(p,4),rules.can_start(p,5))
			else:
				var busy:bool=p.works!=null and p.works.repairing()
				touch_pad.set_availability(p.can_ranged(),not busy and p.energy>=50,not busy and p.energy>=100,busy)

func _read_player(seat:int) -> Dictionary:
	if battle_intro and battle_intro.active:return {}
	var opening:bool=_opening_sample[seat]
	_opening_sample[seat]=false
	if touch_pad and seat==0:
		return touch_pad.read_intent(opening) if touch_pad.visible and not _lost_focus else {}
	var intent:=Controls.read(seat,opening)
	if _drop_once[seat]:
		intent.drop=true
		_drop_once[seat]=false
	return intent

func _physics_process(_dt: float) -> void:
	_sync_touch()
	# Playback advances once per local tick, including gaps and catch-up bursts.
	if _online_clock():
		_advance_overlay()
		if duel.result != "":
			_announce_result()
		# Do not consume the first KO frame while a slow mixer finishes.
		if _waiting_for_film():return
	if NetRoom.phase>=NetRoom.LOADING:
		NetRoom.step(self,_read_player(0))
		return
	if NetDuel.phase>=NetDuel.LOADING:
		NetDuel.step(self,_read_player(0))
		return
	if paused or _lost_focus:return
	if intro_active:
		_entrance_tick(1)
		return
	if duel.finisher_left>0 or duel.victory_left>0:
		_advance_match([{},{}])
		return
	if duel.result!="":return
	var opponent := {}
	if not training:
		if combat_ai==null:opponent=_read_player(1)
		elif adventure_battle or chapter_duel:opponent=combat_ai.think(duel)
		else:opponent=combat_ai.fight_input(duel)
	_advance_match([_read_player(0),opponent])

# A queued clip belongs to the original caster even if the relay
# changes fighters while the cast voice is still playing.
var _pending_film:Finisher
var _overlay_ticks:=0
var _film_event:=-1
var _film_side:=-1

func _online_clock() -> bool:
	return NetRoom.phase in [NetRoom.PLAY,NetRoom.OVER] or NetDuel.phase in [NetDuel.PLAY,NetDuel.OVER]

func _queue_finisher(side:int) -> void:
	if side<0 or _film_event==duel.ultimate_event:return
	var caster=players[side]
	var id:=Match.Roster.character_id(caster.kind,caster.spirit)
	# A forecast cannot trigger a card. Only the actual lethal contact owns it.
	if CARDS.has(id) and (not duel.card_stop() or side!=duel.finisher_side):return
	var clip:Finisher=films.get(id)
	if not clip:return
	_film_event=duel.ultimate_event
	_film_side=side
	_pending_film=clip
	hud.finisher_pending=true
	hud.queue_redraw()

func _advance_overlay() -> void:
	ultimate_voice.advance_line()
	if duel.card_stop():return
	if _overlay_ticks>0:_sync_overlay(_overlay_ticks-1)
	_play_ready_film()

func _sync_overlay(left:int) -> void:
	_overlay_ticks=left
	finale.sync(left)
	if left==0:
		hud.finisher_pending=false
		hud.queue_redraw()
		_resume_bed()

func _waiting_for_film() -> bool:
	return duel.finisher_left==1 and not duel.card_stop() and hud.finisher_pending

func _play_ready_film() -> void:
	if not _pending_film or duel.finisher_left<=0 or duel.finisher_side!=_film_side:return
	if not duel.card_stop() and not ultimate_voice.spoken():return
	if _overlay_ticks>0:finale.finish()
	finale=_pending_film
	if finale==films.get("xuanyi"):
		finale.set("reverse_sweep",players[_film_side].face<0)
	_pending_film=null
	finale.modulate.a=1.
	_overlay_ticks=finale.duration_ticks
	# Let longer cast lines finish across the cut.
	var caster_id:=Match.Roster.character_id(players[_film_side].kind,players[_film_side].spirit)
	if finale not in [films.get("xuanyi"),films.get("boxer"),films.get("naruto"),films.get("zj")] and not ultimate_voice.continues_into_card(caster_id):
		ultimate_voice.reset()
	_silence_for_film()
	finale.begin()

func _advance_match(inputs: Array) -> void:
	if duel.victory_left>0:
		duel.advance([{},{}])
		if victory and victory.visible:
			victory.sync(self)
			if victory.age==39 and victory.subject>=0:_victory_accent(victory.subject)
		hud.queue_redraw()
		queue_redraw()
		return
	if duel.result!="":return
	if duel.card_stop():
		# A missing packet or a slow display must not spend a KO or card frame.
		if not _online_clock():ultimate_voice.advance_line()
		duel.advance([{},{}])
		if _overlay_ticks>0:_sync_overlay(duel.finisher_left)
		return
	if not _online_clock():
		_advance_overlay()
		if _waiting_for_film():return
	if duel.finisher_left>0:
		# Only the shared stop counter advances. Do not buffer combat input.
		duel.advance([{},{}])
		return
	if duel.relay and duel.relay.ready>0:
		duel.advance([{},{}])
		if battle_intro and battle_intro.active:_entrance_tick(1)
		return
	if battle_intro:
		if battle_intro.armed:_entrance_options()
		battle_intro.playable()
	var relay_before:int=duel.relay.serial if duel.relay else 0
	var before := duel.tick
	var health_before := [int(players[0].health), int(players[1].health)]
	var cpu_hp_before := int(players[1].health)
	var releasing := int(duel.cinematic.player) if duel.cinematic.get("phase") == &"stop" and not duel.cinematic.has("awakening") else -1
	var previous_x := [players[0].x, players[1].x]
	var grounded_before := [players[0].grounded, players[1].grounded]
	duel.advance([inputs[0],players[1].practice_input(before,players[0])] if training else inputs)
	if Engine.has_meta(&"hd_action_sheets"):
		for observer in players:
			preload("res://scripts/presentation/zj_hd.gd").observe(observer,duel.tick)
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
			NetRoom.actions.reset()
		if NetDuel.phase==NetDuel.PLAY:
			NetDuel.actions.reset()
		for voice in hit_voices:
			voice.stop()
		cinematic={}
		sparks.clear()
		impact_art.reset()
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
			_play_system_sound(FINISH if duel.relay.timed else KO_SOUND,-7.)
		if battle_intro and battle_intro.hud:
			var mask:=3 if duel.relay.ended=="DRAW" else (2 if duel.relay.ended=="P1 WINS" else 1)
			_begin_entrance(mask,true)
		else:
			_update_camera()
			queue_redraw()
		return
	if training and players[0].kind!=7 and players[0].state == State.FREE:
		players[0].energy = 100
	if match_capture_active and before != duel.tick:
		capture.record_tick(inputs, health_before)
	if before != duel.tick and duel.matrix_audit and duel.matrix_pre.size() == 2 \
			and combat_ai != null and combat_ai.has_method("record"):
		combat_ai.record(duel, cpu_hp_before)
	cinematic=duel.cinematic
	if duel.finisher_left>0:
		_queue_finisher(duel.finisher_side)
		_play_ready_film()
		kill_forecast.update(duel,_film_event)
		if before!=duel.tick:
			for hit in duel.impacts:
				hud.register_hit(hit)
				# The finisher takes over before the regular impact loop.
				if players[hit.source].kind==6 and not hit.blocked:_contact_audio(hit)
		return
	if not films.is_empty() and before!=duel.tick and _film_event!=duel.ultimate_event:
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
		var duration := 0.0
		if duel.result=="" and (chapter_lead==null or (source_index!=0 and chapter_lead.encounter!="shade")):
			duration=ultimate_voice.start_line(players[source_index] if source_index>=0 else null,venue!=null)
		if source_index>=0 and players[source_index].kind==7:
			_accent(ActionAudio.STEEL,.94,-9.)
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
	elif ultimate_voice.playing and ultimate_voice.ending == null and not ultimate_voice.independent_tail():
		var owner_index: int = duel.ultimate_event_player
		if owner_index >= 0:
			var owner_fighter: Duel.Fighter = players[owner_index]
			if owner_fighter.state != State.ATTACK or owner_fighter.move != 5:
				_finish_ultimate_audio()
	if cinematic.has("awakening"):
		# One sound per shared edge, including a mirror draw. Do not reset
		# the opponent's voice or advance either pose during the hold.
		if cinematic.age==0:
			if cinematic.phase==&"slow":
				_accent(ActionAudio.WIND,.86,-12.)
				var draw_time:=_shift_voice(true) if before!=duel.tick else 0.0
				if draw_time>0.0 or not ultimate_voice.playing:
					_duck_for_ultimate(maxf(draw_time,(Duel.CINEMATIC_SLOW_FRAMES+Duel.CINEMATIC_STOP_FRAMES)/60.))
			else:
				_accent(ActionAudio.STEEL,.94,-9.)
	elif not cinematic.is_empty() and cinematic.phase==&"stop":
		var caster: Duel.Fighter=players[int(cinematic.player)]
		if costumes[int(cinematic.player)]!=null:
			costumes[int(cinematic.player)].advance(caster)
	if duel.result != "" and not duel.victory_left:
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
	if advanced and cinematic.is_empty():
		# Only committed fighter ticks can cross the robe change. A freeze
		# or a network wait may render that same pose many times.
		const Parasol = Duel.Fighter.Moves.RULES.shenbaiye
		for p in players:
			if p.kind==7 and p.umbrella.phase==Parasol.Phase.RETURNING and p.umbrella.shift==Parasol.RETURN_CEL:
				var return_time:=_shift_voice(false)
				if return_time>0.0:_duck_for_ultimate(return_time)
				break
	if venue:
		impact_art.advance(self,advanced,grounded_before,previous_x,GameInput.shake)
		if advanced and duel.guard_step_side>=0:
			hud.register_guard_step(duel.guard_step_side)
			if training and duel.guard_step_side==0:
				players[1].report="借势闪身成功"
				players[1].report_for=56
	if advanced:
		if players[0].break_at==duel.tick or players[1].break_at==duel.tick:
			_accent(ActionAudio.BURST,1.14,-8.)
		if venue:venue.step(duel,grounded_before,hud.reduced or not GameInput.flash)
		_update_debug_hit_boxes()
	_announce_result()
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
		# Suppress the impact sound if the clip begins on this hit.
		# Keep the simulation, poses and HUD running without covering the dialogue.
		var covered := finale != null and finale.visible and finale.modulate.a>0.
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
			if players[i].kind==8:
				for cue in players[i].works.cues:_mechanism_audio(cue)
			if costumes[i] != null and players[i].kind == 3 and (chapter_lead==null or chapter_lead.encounter!="shade"):
				RiverSound.advance(self,players[i],costumes[i],step_voices[i])
		for contact in duel.impacts:
			hud.register_hit(contact)
			if not covered:_contact_audio(contact)
			if contact.get("precise",false):
				_accent(SEAL,1.52,-12.)
			if training:
				var target=players[1]
				if contact.get("precise",false) and contact.source==0:
					target.report="精准衔接 · 回能 +%d"%contact.meter_gain
					target.report_for=42
				elif target.drill==TrainingDummy.Drill.PULSE and contact.source==1:
					target.report="完防 · 可冲刺" if contact.get("close_parry",false) else ("完美防御" if contact.get("perfect",false) else ("普通防御" if contact.blocked else "被击中"))
					target.report_for=48
				elif target.drill==TrainingDummy.Drill.GAP and contact.blocked:
					target.report="有空隙 · 已挡住"
					target.report_for=42
			var source: Duel.Fighter = players[contact.source]
			if contact.blocked or players[contact.source].kind != 2 or contact.move not in [4,5]:
				var spark_event: Dictionary = contact.duplicate()
				if venue:
					spark_event["versus"]=true
					spark_event.pos=impact_art.illustration(contact,players[1-int(contact.source)])
				if Engine.has_meta("hd_action_sheets") and source.kind==5 and contact.move in [1,3] and not contact.blocked:
					var display=costumes[int(contact.source)].drawing_pose(source)
					spark_event.pos=preload("res://scripts/presentation/equipped_weapons.gd").edge_flash(source,display,players[1-int(contact.source)],spark_event.pos)
				spark_event["source_kind"] = int(source.kind)
				if venue and source.kind==0 and not source.spirit and not contact.blocked and not contact.get("precise",false):
					# Keep the electrical snap on the pixel that actually made contact.
					spark_event["conductor"]=contact.pos
				if source.kind==7 and not contact.blocked:
					var target=players[1-int(contact.source)]
					spark_event["plum_at"]=Vector2(clampi(int(contact.pos.x),target.x-9,target.x+9),target.y+250)
					spark_event["night"]=source.umbrella.phase==2
					spark_event["strike_index"]=source.hits
				if source.kind==6 and not contact.blocked:
					# The first overlapping pixel can be a hair tip. Anchor the visual
					# to the weapon lane, keeping the committed contact intact.
					var victim=players[1-int(contact.source)]
					var lane:=24 if contact.move==2 else 30
					var hit_x:=clampi(int(contact.pos.x),victim.x-12,victim.x+12)
					if contact.move==5:
						lane=[31,24,35,24,30,38,36,24][source.hits-1]
					if contact.move==4 or (contact.move==5 and source.hits==contact.spec.hits):
						var pose=duel.poses[contact.source]
						hit_x=XuanlingMotion.pose_x(source)+pose.rig.shift+source.face*Duel.Fighter.Moves.RULES.yanchi.DROP_X
						lane=victim.y-source.y
					spark_event["spear_at"]=Vector2(hit_x,victim.y-lane+280)
					spark_event["strike_index"]=source.hits
				if source.kind in [4,5] and contact.move == 5:
					spark_event["strike_index"] = source.hits
				if contact.blocked and players[1-int(contact.source)].kind==7:
					var guard=players[1-int(contact.source)]
					# Sparks belong on the canopy or crossed sword, never on the trailing skirt.
					var offset:=17 if guard.umbrella.phase==2 else 29
					spark_event.pos=Vector2i(guard.x+guard.face*offset,guard.y-37)
				if Engine.has_meta("hd_action_sheets") and source.kind==1 and contact.move==1 and contact.blocked:
					var defender=players[1-int(contact.source)]
					if defender.kind==7 and absi(source.x-defender.x)<=46:
						duel.poses[contact.source].set_meta(&"_checked_jab",true)
						spark_event.pos=Vector2i(source.x+source.face*20,source.y-35)
				if Engine.has_meta("hd_action_sheets") and source.kind==5 and contact.move==1 and contact.blocked:
					var wrist_owner=players[1-int(contact.source)]
					# On the drawing sample only. Keep the combat skeleton and guard decision unchanged.
					duel.poses[contact.source].set_meta(&"_illustrated_guard",weakref(wrist_owner))
					if wrist_owner.kind in [1,3]:
						spark_event.pos=preload("res://scripts/presentation/equipped_weapons.gd").bracer(wrist_owner,0)
				if contact.blocked and players[1 - int(contact.source)].kind in [4, 5]:
					spark_event["weapon_guard"] = true
				sparks.append({event=spark_event,age=0})
	if duel.victory_left>0 and victory:
		sparks.clear()
		impact_art.reset()
		if touch_pad:touch_pad.clear_input()
		victory.begin(self)
		hud.queue_redraw()
	_update_falls()
	queue_redraw()


func _mechanism_audio(cue:Array):
	var key:String=cue[0]
	var dir:="select/" if key=="lock" else "combat/hits/" if key.ends_with("_1") or key.ends_with("_2") else "combat/"
	var voice:=hit_voices[next_voice]
	next_voice=(next_voice+1)%hit_voices.size()
	voice.stream=load("res://assets/audio/"+dir+key+".wav")
	voice.pitch_scale=cue[2]
	voice.volume_db=cue[1]-2.
	voice.play()

func _contact_audio(contact:Dictionary) -> void:
	if contact.has("tag"):return
	if contact.move==6 and not contact.blocked:_accent(SEAL,1.21,-15.)
	var source: Duel.Fighter = players[contact.source]
	if source.kind == 6 and not contact.blocked:
		ActionAudio.Spear.impact(self, contact.move, source.hits)
		return
	if source.kind == 3 and not contact.blocked and (chapter_lead==null or chapter_lead.encounter!="shade"):
		if contact.move == 8:
			# Keep the harmonic tail independent of the rotating hit pool.
			RiverSound.cue(self,"ranged_splash",0,action_voices[contact.source])
		else:
			RiverSound.cue(self,"sweep" if contact.spec.damage>=12 else "point",-5)
	else:
		var sound_fighter := 5 if source.kind == 4 else 6 if source.kind == 5 else 4 if source.spirit else source.kind
		if source.kind==8:sound_fighter=0
		if source.kind==7:sound_fighter=6 if source.umbrella.phase==2 else 3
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
	if duel.victory_left>0 or duel.finisher_left>0 or duel.pending_result!="":
		if event is InputEventKey or event is InputEventJoypadButton:get_viewport().set_input_as_handled()
		return
	if touch_pad and OS.has_feature("android") and (event is InputEventKey or event is InputEventJoypadButton):return
	if not touch_pad and not paused and not _entering() and event is InputEventKey and event.pressed and not event.echo:
		var down:int=[KEY_S,KEY_DOWN,KEY_X,KEY_END].find(event.physical_keycode if event.physical_keycode else event.keycode)
		if down>=0 and not (adventure_battle or chapter_duel) and record_mode_override.is_empty():
			for action in GameInput.REBINDABLE_ACTIONS:
				if InputMap.event_is_action(event,action,true):return
			var now:=Time.get_ticks_msec()
			var twice:=now-int(_down_time[down])<=300
			if twice:_drop_once[down%2]=true
			_down_time[down]=-1000 if twice else now
	if (duel.relay or not duel.series.is_empty()) and duel.result!="" and NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF:
		var exit_key:=KEY_NONE
		if event is InputEventKey and event.pressed and not event.echo:
			exit_key=event.keycode
		elif event is InputEventJoypadButton and event.pressed:
			exit_key={JOY_BUTTON_X:KEY_C,JOY_BUTTON_BACK:KEY_ESCAPE,JOY_BUTTON_START:KEY_R}.get(event.button_index,KEY_NONE)
		if exit_key in [KEY_C,KEY_ESCAPE,KEY_R]:
			get_viewport().set_input_as_handled()
			if exit_key==KEY_R or (exit_key==KEY_C and not duel.series_complete()):_restart()
			else:get_tree().change_scene_to_file("res://scenes/select.tscn" if exit_key==KEY_C else "res://scenes/main_menu.tscn")
			return
	if match_capture_active and not capture.match_recorded:
		capture.raw_input(event)
	# F2 is local presentation only. A stalled commit must still respond to it.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F2 and not adventure_resolved:
		hud.reduced=not hud.reduced
		menu.queue_redraw()
		if battle_intro:
			_entrance_options()
			if battle_intro.hud and (battle_intro.active or battle_intro.armed):
				_update_camera()
				queue_redraw()
			elif battle_intro.fight_age>=0:
				battle_intro.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if NetRoom.phase>=NetRoom.LOADING:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE: NetRoom.leave_room()
				KEY_R: NetRoom.rematch()
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index==JOY_BUTTON_START: NetRoom.rematch()
			elif event.button_index==JOY_BUTTON_BACK: NetRoom.leave_room()
		return
	if NetDuel.phase>=NetDuel.LOADING:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE: NetDuel.leave()
				KEY_R: NetDuel.rematch()
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index==JOY_BUTTON_START: NetDuel.rematch()
			elif event.button_index==JOY_BUTTON_BACK: NetDuel.leave()
		return
	if _entering():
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
	_down_time.fill(-1000)
	_drop_once.fill(false)
	if touch_pad:
		touch_pad.clear_input()
		touch_pad.hide()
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
	_sync_touch()


func _silence_for_film() -> void:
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
	if battle_intro and battle_intro.active and battle_intro.speech:
		battle_intro.speech.stream_paused=value
	if victory and victory.visible and victory.speech.stream:
		victory.speech.stream_paused=value
	if finale:finale.hold(value)
	if cinematic.has("awakening"):
		for cue in [accent]+action_voices:
			if cue.playing or cue.stream_paused:cue.stream_paused=value
	if ultimate_voice.playing or ultimate_voice.stream_paused:
		ultimate_voice.stream_paused = value
	elif not cinematic.has("awakening"):return
	for fade in [music_fade, ambience.fade, ultimate_voice.ending]:
		if fade != null and fade.is_valid():
			if value: fade.pause()
			else: fade.play()

func stop_audio(keep_bed:=false) -> void:
	if battle_intro and battle_intro.speech:battle_intro.speech.clear()
	if victory:victory.speech.clear()
	kill_forecast.clear()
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
		battle_music,
	]:
		if not keep_bed or player!=battle_music:player.stop()
	next_voice = 0

func _restart() -> void:
	if not duel.series.is_empty() and duel.settled() and match_config.get("session",-1)==0:
		if not duel.series_complete():
			GameInput.intermission={config=match_config,result=duel.result}
			if get_tree().change_scene_to_file("res://scenes/select.tscn")!=OK:
				GameInput.intermission={}
				push_error("无法打开局间选角")
			return
		match_config=Match.create(match_config.mode,match_config.teams,match_config.map_id,
			match_config.revision+1,0,Match.Series.fresh(duel.series[0]))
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
	if not chapter_duel and not adventure_battle and not OS.get_cmdline_user_args().has("--pixel-art"):
		Engine.set_meta(&"hd_action_sheets",true)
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
	impact_art.reset()
	_close_menu()
	_start_round()

func _draw() -> void:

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

var ambience := preload("res://scripts/presentation/stage_ambience.gd").new()
var battle_music := AudioStreamPlayer.new()
var music_fade: Tween

func _shift_voice(drawing:bool) -> float:
	if duel.result!="" or duel.pending_result!="" or duel.closing_ultimate() or hud.finisher_pending:return 0.0
	if chapter_lead!=null or (battle_intro and battle_intro.speech and battle_intro.speech.playing):return 0.0
	return ultimate_voice.start_shift(drawing)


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
	duel.standard_rules=not (adventure_battle or chapter_duel or record_mode_override in ["tutorial","challenge"])
	hud.training = training
	adventure_resolved = false
	adventure_won = false
	duel.platforms = [] if chapter_duel or record_mode_override=="tutorial" else StagePlatforms.for_stage(AdventureRun.stage_index) if adventure_battle else StagePlatforms.for_map(GameInput.map_id)
	if not chapter_duel and not adventure_battle:duel.map_id=GameInput.map_id
	if training:
		# A venue changes the versus spawns. Set the short practice gap only
		# after applying it, including on the 960-pixel map and after retries.
		var width:=StagePlatforms.width_for(duel.map_id)
		players[0] = TrainingDummy.new(width/2-27)
		players[1] = TrainingDummy.new(width/2+27)
		for fighter in players:fighter.right_wall=width-32
		players[0].operator=true
		duel.guard_steps_enabled=true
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
		if training and i==1 and players[i].works:players[i].works.passive=true
		if training and NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF:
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
		if players[0].kind!=7:players[0].energy = 100
		combat_ai = null
		capture.abort()
		return true
	elif GameInput.solo:
		if record_mode_override=="challenge":
			players[0].health=clampi(challenge_health,1,100)
			if players[0].kind!=7:players[0].energy=clampi(challenge_energy,0,100)
			hud.trail[0]=float(players[0].health)
		var cpu_seed := int(Time.get_ticks_usec() % 2147483647)
		_solo_controller(cpu_seed)
	else:
		combat_ai = null
	if not adventure_battle and record_mode_override=="" and not duel.clock.enabled:
		duel.clock.start()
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
	if Engine.has_meta(&"hd_action_sheets"):
		Engine.remove_meta(&"hd_action_sheets")
		preload("res://scripts/presentation/action_sheets.gd").release()
	if touch_pad:get_tree().quit_on_go_back=_back_default
	capture.abort()
	# A rejected ticket exits before the HUD and audio nodes are parented.
	# Attached nodes are managed normally by the scene tree.
	for node in step_voices+action_voices+[hud,menu,ultimate_voice,system_sound,accent,
			ambience,battle_music]:
		if is_instance_valid(node) and not node.get_parent():node.free()


func _setup_audio() -> void:
	# Independent voices keep simultaneous hits from replacing each other's streams.
	for i in 4:
		hit_voices.append(AudioStreamPlayer.new())
	hit_sound = hit_voices[0]
	for player in hit_voices + action_voices + step_voices + [
		system_sound,accent,
	]:
		add_child(player)
		if AudioServer.get_bus_index("SFX") >= 0:
			player.bus = "SFX"
	add_child(ultimate_voice)
	for player in hit_voices + action_voices + step_voices:
		player.bus = ultimate_voice.effects_bus
	system_sound.max_polyphony = 2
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
	if not adventure_battle and not chapter_duel:
		actor_layers=ArenaRenderer.Layers.new()
	var intro_layer := CanvasLayer.new()
	intro_layer.layer = 20
	add_child(intro_layer)
	if not chapter_duel and not adventure_battle and not training and record_mode_override.is_empty():
		victory=preload("res://scripts/presentation/victory_shot.gd").new()
		intro_layer.add_child(victory)
	battle_intro = BattleIntro.new()
	intro_layer.add_child(battle_intro)
	battle_intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not chapter_duel and not adventure_battle and not training and record_mode_override!="tutorial":
		battle_intro.roster(hud)
	battle_intro.finished.connect(_on_battle_intro_finished)
	battle_intro.unlocked.connect(_announce_start)

func _start_round() -> void:
	if victory:victory.reset()
	if actor_layers:actor_layers.install(self,ArenaRenderer.paint)
	_opening_sample.fill(false)
	_down_time.fill(-1000)
	_drop_once.fill(false)
	if touch_pad:touch_pad.clear_input()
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
	# Presentation samples a separate set of poses until the input barrier.
	ambience.silence()
	battle_music.stop()
	var local_match := NetRoom.phase==NetRoom.OFF and NetDuel.phase==NetDuel.OFF
	if not local_match or DisplayServer.get_name()!="headless" or force_intro_for_test:
		intro_active = true
		_begin_entrance()
		return
	intro_active = false
	if battle_intro != null:
		battle_intro.visible = false
	_announce_start()
	_play_round_start()

## Only committed frames can move a network intro. No wall-clock animation
## can release one client before its opponent.
func sync_online_intro(elapsed_frames:int)->void:
	if intro_active and battle_intro:
		_entrance_tick(maxi(0,elapsed_frames-battle_intro.frame))


func _entering()->bool:
	# The relay must continue consuming its own ready counter.
	return intro_active or (battle_intro!=null and battle_intro.active)


func _entrance_options()->void:
	battle_intro.shake_enabled=GameInput.shake and not hud.reduced
	battle_intro.flash_enabled=GameInput.flash and not hud.reduced


func _begin_entrance(mask:=3,relay:=false)->void:
	_entrance_options()
	battle_intro.start(mask,relay)
	if not relay and battle_intro.hud:ambience.begin(duel.map_id)
	_update_camera()
	queue_redraw()


func _entrance_tick(frames:int)->void:
	if frames<=0:return
	_entrance_options()
	battle_intro.tick(frames)
	if battle_intro.active:
		var side:int=battle_intro.cast.active_side()
		if side>=0 and frames<=4:
			var t:int=battle_intro.cast.local_tick(side)
			var id:=Duel.Roster.character_id(players[side].kind,players[side].spirit)
			# Catch-up drops missed foley. Never pile up both performers' sounds.
			if battle_intro.cast.bond!="sword":
				var cue:int=battle_intro.cast.ACCENT-ActionAudio.LEAD.get(id,0)
				if t-frames<cue and t>=cue:_entrance_foley(side,id)
				ActionAudio.gesture_detail(step_voices[side],id,t-frames,t)
		if frames<=4 and battle_intro.cast.bond=="sword":
			# The sword clears the throat or the fan snaps shut exactly once.
			for i in 2:
				var page=battle_intro.cast.pages[i]
				if not page or page.age<0:continue
				var beat:int
				if page.relay_pair:
					beat=(97 if page.id=="qingya" else 96) if page.answer else (47 if page.id=="qingya" else 13)
				elif page.echo=="sword":
					if not page.answer or page.id!="qingya":continue
					beat=77
				else:
					beat=(55 if page.answer else 83) if page.id=="qingya" else (90 if page.answer else 23)
				if page.age>=beat and page.age-frames<beat:_entrance_foley(i,page.id,true)
		_update_camera()
		queue_redraw()


func _on_battle_intro_finished()->void:
	intro_active=false
	_update_camera()
	queue_redraw()
	_opening_sample.fill(true)
	_drop_once.fill(false)
	if NetRoom.phase==NetRoom.PLAY:NetRoom.actions.reset()
	if NetDuel.phase==NetDuel.PLAY:NetDuel.actions.reset()
	if not battle_intro.substitute:_play_round_start()


func _entrance_foley(i:int,id:String,echo:=false)->void:
	var cue:=action_voices[i]
	cue.stream=load(Duel.Roster.gesture_sound(id))
	cue.pitch_scale=1.04 if i==battle_intro.cast.left else .96
	cue.volume_db=-13.
	if echo:
		cue.stream=ActionAudio.BLADE if id=="qingya" else ActionAudio.CATCH_FAN
		cue.volume_db=-16.
		cue.pitch_scale*=1.14
		cue.play()
		return
	match id:
		"moqianji":
			# Only the small clockwork call. Skip the ultimate's heavy latch.
			cue.volume_db=-8.
			cue.pitch_scale=1.19
			cue.play(.79)
			return
		"shenbaiye":cue.volume_db=-17.
		"qingya":cue.volume_db=-16.
		"xuanling":cue.volume_db=-11.
		"yanchi","boxer":cue.pitch_scale*=.86
	cue.play()


func _victory_accent(i:int)->void:
	var cue:=action_voices[i]
	var p=players[i]
	cue.stream=ActionAudio.THUNDER if p.spirit else {
		0:ENTRANCE,1:ActionAudio.CHARGED,3:ActionAudio.VORTEX,4:ActionAudio.FAN_EDGE,
		5:ActionAudio.BLADE,6:ActionAudio.STEEL,7:ActionAudio.CATCH_FAN,8:ENTRANCE
	}.get(p.kind,ActionAudio.WIND)
	cue.pitch_scale=1.04 if i==0 else .93
	cue.volume_db=-17. if victory.speech.stream else -11.
	cue.play()

func _announce_start() -> void:
	_play_system_sound(ROUND_START,-4.0)

func _play_round_start() -> void:
	if not ambience.playing:ambience.begin(AdventureRun.stage_index+1 if adventure_battle else GameInput.map_id)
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
	if not adventure_battle:
		var steady:bool=hud.reduced or not GameInput.shake or not cinematic.is_empty()
		DuelCamera.frame(self,Vector2.ZERO if steady else impact_art.recoil(),0. if steady else impact_art.zoom)
		var art_tick:=duel.tick
		var focus:=0.
		if battle_intro and battle_intro.hud and (battle_intro.active or battle_intro.armed):
			var remain:int=battle_intro.duration-battle_intro.frame
			if not hud.reduced and MobileDisplay.options.motion:art_tick-=remain
			focus=smoothstep(1.2,2.15,camera_zoom) if remain>0 else 0.
			if venue:venue.entrance(art_tick,remain,focus)
		for bay in painted_bays:
			bay.follow_vertical(position.y,scale.y)
			bay.set_battle_light(art_tick,hud.reduced or not GameInput.flash)
			bay.self_modulate=Color.WHITE.lerp(Color("c7c9da"),focus)
		return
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
	if venue:
		# Distinct attacks, with headroom when multiple contacts share a frame.
		hit_sound.pitch_scale = 1.07 if perfect else .93 if heavy else .98 if blocked else 1.+.013*(next_voice%4)
		hit_sound.volume_db -= (2.5 if blocked and not perfect else 0.) + (3. if duel.impacts.size()>1 else 0.)
	hit_sound.play()
