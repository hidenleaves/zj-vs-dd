extends Node
## Opt-in Android debug QA only. The single-use marker contains no commands.
const Match = preload("res://scripts/combat/match_config.gd")
const Loader = preload("res://scripts/select/match_loader.gd")
var arena
var rounds := 0
var steps := 0
var elapsed := 0
var last := 0
var post := 0
var held := {}
var loading := false

func _ready():
	set_physics_process(false)
	NetRoom.block_auto=true
	VersionClient.checked=true
	MatchLog.recording_enabled=false
	GameInput.solo=true
	GameInput.training=false
	_next.call_deferred()

func _next():
	loading=true
	held.clear()
	var slot:=rounds%Match.Roster.COUNT
	var config:=Match.create(1,[[slot],[(slot+1)%Match.Roster.COUNT]],rounds%6,rounds+1)
	var resources:={}
	for path in Loader.paths(config,true):
		resources[path]=load(path)
	if not GameInput.submit_match(config,resources,false) or get_tree().change_scene_to_file("res://scenes/arena.tscn")!=OK:
		push_error("SOAK ticket failure")
		return
	await get_tree().scene_changed
	arena=get_tree().current_scene
	if not arena.touch_pad or not arena.combat_ai:
		push_error("SOAK missing controls or CPU")
		return
	arena.touch_pad.set_mode(0,false)
	post=0
	rounds+=1
	print("SOAK match=",rounds," ticket=",config.ticket," elapsed_ms=",elapsed)
	last=Time.get_ticks_msec()
	loading=false
	set_physics_process(true)

func _hold(id:int,down:bool,pos:Vector2):
	if held.has(id)==down:return
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.pressed=down
	e.position=pos if down else held[id]
	if down:held[id]=pos
	else:held.erase(id)
	get_tree().root.push_input(e,true)

func _physics_process(_dt:float):
	if loading:return
	if not is_instance_valid(arena) or get_tree().current_scene!=arena:
		queue_free()
		return
	var now:=Time.get_ticks_msec()
	var dt:=now-last
	last=now
	if arena.paused or arena._lost_focus:return
	if arena.duel.result!="":
		post+=1
		if post>=150 and not arena.hud.finisher_pending:
			loading=true
			_next.call_deferred()
		return
	if arena.intro_active:return
	elapsed+=mini(dt,100)
	steps+=1
	var a=arena.players[0]
	var b=arena.players[1]
	if steps%600==1:
		print("SOAK elapsed_ms=",elapsed," steps=",steps," fps=",Engine.get_frames_per_second()," hp=",a.health,",",b.health," nodes=",get_tree().get_node_count()," resources=",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	if elapsed>=1800000:
		print("SOAK COMPLETE ms=",elapsed," steps=",steps," matches=",rounds)
		get_tree().quit()
		set_physics_process(false)
		return
	var pad=arena.touch_pad
	var side:=signf(float(b.x-a.x))
	var center:Vector2=pad.layout.center("stick")
	_hold(8,steps%90<76,center+Vector2(36*side,0))
	var keys:=["attack","attack","attack","skill","guard","ranged","burst","ultimate"]
	var action:String=keys[int(steps/24.0)%keys.size()]
	_hold(9,steps%24<(14 if action=="guard" else 4),pad.button_center(action))
