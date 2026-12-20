extends Node
## Single-owner controller. The arena handles all combat until a finished round.
const Board=preload("res://scripts/challenge/board.gd")
const Route=preload("res://scripts/challenge/route.gd")
const Records=preload("res://scripts/challenge/records.gd")
const Roster=Route.Roster
const Sounds=preload("res://scripts/presentation/menu_sounds.gd")
const PAGE_MUSIC=preload("res://assets/audio/duel/ascent.ogg")
const STINGS={
	"clear":preload("res://assets/audio/duel/summit.wav"),
	"lost":preload("res://assets/audio/duel/retreat.wav"),
	"end":preload("res://assets/audio/duel/retreat.wav"),
	"rest":preload("res://assets/audio/duel/seal.wav"),
}
var music:=AudioStreamPlayer.new()
var sting:=AudioStreamPlayer.new()
var music_transition:Tween
var on_board:=false
var route:=Route.new()
var records
var board
var arena
var phase:="choose"
var elapsed:=0
var loading:=false
var _before:={}
var _reduced:=false
var _request_paused:=false
var records_path:=Records.FILE
var notice:=""

func _ready():
	_before={"solo":GameInput.solo,"training":GameInput.training,"roster":GameInput.roster.duplicate(),
		"xuanling":GameInput.xuanling.duplicate(),"map_id":GameInput.map_id,"ai_level":GameInput.ai_level}
	var slot=Roster.slot_for(GameInput.roster[0],GameInput.xuanling[0])
	route.hero_index=maxi(0,Route.HEROES.find(slot))
	records=Records.new(records_path)
	music.bus=&"Music"
	music.stream=PAGE_MUSIC
	music.volume_db=-50.0
	add_child(music)
	sting.bus=&"SFX"
	sting.volume_db=-7.0
	add_child(sting)
	var layer:=CanvasLayer.new()
	layer.layer=41
	add_child(layer)
	board=Board.new()
	board.host=self
	layer.add_child(board)
	board.decision.connect(choose)
	_show("choose")
	Sounds.selection(self,"open")

func _board_music(wanted:bool):
	if wanted==on_board:return
	on_board=wanted
	if music_transition:music_transition.kill()
	music_transition=create_tween()
	if wanted:
		music.stream_paused=false
		if not music.playing:music.play()
		if sting.playing:
			music_transition.tween_property(music,"volume_db",-17.0,0.18)
			music_transition.tween_interval(maxf(0.0,sting.stream.get_length()-0.88))
		music_transition.tween_property(music,"volume_db",-8.0,0.65)
	else:
		music_transition.tween_property(music,"volume_db",-50.0,0.17)
		music_transition.tween_callback(music.set_stream_paused.bind(true))
		if sting.playing:
			music_transition.parallel().tween_property(sting,"volume_db",-50.0,0.1)
			music_transition.tween_callback(sting.stop)

func _show(screen:String):
	phase=screen
	_board_music(screen in ["choose","rest","clear","lost","stop","end"])
	elapsed=0
	board.render_page(screen)
	if screen not in ["fight","finish"]:board.show()
	else:board.hide()
	print("PEAKS ",phase," stage=",mini(route.wins+1,6)," hero=",route.hero()," retries=",route.retries)

func best()->Dictionary:
	return records.read_best(Roster.IDS[route.hero()],route.difficulty)

func choose(action:String):
	if loading or not is_inside_tree():return
	if phase=="choose":
		match action:
			"prev","next":
				route.hero_index=posmod(route.hero_index+(-1 if action=="prev" else 1),Route.HEROES.size())
				Sounds.selection(self,Roster.IDS[route.hero()])
				board.change_hero()
			"style","easy","hard":
				route.difficulty=1-route.difficulty if action=="style" else int(action=="hard")
				Sounds.play(self,"tick")
				board.render_page(phase)
			"play":
				route.reset()
				_start_fight()
			"back":_exit_to_menu()
	elif phase=="rest":
		if action in ["heal","charge"]:
			_start_fight(action)
		elif action=="back":_show("stop")
	elif phase=="lost":
		if action=="retry" and route.retries>0:_start_fight("retry")
		elif action=="back":_show("end")
	elif phase in ["end","clear"]:
		if action=="again":
			route.reset()
			Sounds.play(self,"confirm")
			_show("choose")
		elif action=="back":_exit_to_menu()
	elif phase=="stop":
		if action=="leave":_show("end")
		elif action=="back":_show("rest")
	elif phase in ["leave","retry","empty"]:
		if action=="back":
			_show("fight")
			arena.set_process_input(true)
			if _request_paused:arena.menu.open("main")
			else:arena._close_menu()
		elif action=="leave":
			_release_arena()
			_show("end")
		elif action=="retry" and phase=="retry" and route.retries>0:
			_start_fight("retry")

func _start_fight(supply:=""):
	if loading:return
	loading=true
	notice=""
	var me:=route.hero()
	var rival:=route.opponent()
	var packs=get_node_or_null("/root/WebPacks")
	if packs!=null and not await packs.ready_match(me,rival,route.wins):
		loading=false
		notice="场地加载失败，按确认可重试"
		board.render_page(phase)
		return
	if not is_inside_tree():return
	var scene=load("res://scenes/arena.tscn")
	if not scene:
		loading=false
		notice="对战场景加载失败，请重试"
		board.render_page(phase)
		return
	if supply in ["heal","charge"]:route.provision(supply=="heal")
	elif supply=="retry":
		route.retry(arena.duel.tick if is_instance_valid(arena) else 0)
		_release_arena()
	Sounds.selection(self,"lock")
	GameInput.solo=true
	GameInput.training=false
	GameInput.roster=[Roster.KINDS[me],Roster.KINDS[rival]]
	GameInput.xuanling=[me==Roster.SPIRIT_SLOT,rival==Roster.SPIRIT_SLOT]
	GameInput.map_id=route.wins
	GameInput.ai_level=route.level()
	arena=scene.instantiate()
	arena.record_mode_override="challenge"
	arena.challenge_health=route.hp
	arena.challenge_energy=route.energy
	arena.hud.outcome_owner=true
	arena.hud.reduced=_reduced
	arena.hud.round_mark="第 %02d 境   /   06"%(route.wins+1)
	arena.hud.round_status="%s   ·   %s   /   重试 %d 次"%[GameInput.map_name(),GameInput.ai_level_name(),route.retries]
	arena.challenge_action.connect(_on_arena_action)
	_show("fight")
	add_child(arena)
	loading=false

func _on_arena_action(request:String):
	if phase!="fight" or arena==null or arena.duel.result!="" or arena.duel.pending_result!="":return
	_request_paused=arena.paused
	if not arena.paused:arena._open_menu("main")
	arena.menu.close()
	arena.set_process_input(false)
	_show("empty" if request=="retry" and route.retries==0 else request)

func _physics_process(_delta:float):
	if phase=="fight" and arena!=null and arena.duel.result!="":
		arena.set_process_input(false)
		arena.set_physics_process(false)
		_show("finish")
	elif phase=="finish":
		elapsed+=1
		if elapsed>=48:_resolve_round()

func _resolve_round():
	if phase!="finish" or not is_instance_valid(arena):return
	var page:=route.finish(arena.duel.result,arena.players[0].health,arena.duel.tick,arena.hud.best[0])
	_release_arena()
	if page in ["rest","clear"]:
		route.has_record=records.keep(Roster.IDS[route.hero()],route.difficulty,route.summary())
	sting.stream=STINGS[page]
	sting.volume_db=-7.0
	sting.play()
	_show(page)

func _release_arena():
	if is_instance_valid(arena):
		_reduced=arena.hud.reduced
		arena.set_process_input(false)
		arena.set_physics_process(false)
		arena.stop_audio()
		arena.capture.abort()
		arena.queue_free()
	arena=null

func _exit_to_menu():
	Sounds.play(self,"back")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _exit_tree():
	if is_instance_valid(arena):arena.stop_audio()
	if _before.is_empty():return
	var prefs=get_node_or_null("/root/GameInput")
	if prefs:
		for key in _before:prefs.set(key,_before[key])
	_before.clear()
