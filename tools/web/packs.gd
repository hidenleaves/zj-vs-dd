extends Node
## Web-only scene gate. Download outside the simulation and mount before any preload.
const Roster = preload("res://scripts/characters/roster.gd")
var mounted := {}
var busy := false
var pending := {}
var bridge

func _ready() -> void:
	bridge = JavaScriptBridge.get_interface("webPacks")

func _input(_event: InputEvent) -> void:
	if busy:
		get_viewport().set_input_as_handled()

func require_pack(id: String) -> bool:
	if mounted.has(id):
		return true
	if pending.has(id):
		while pending.has(id):
			await get_tree().process_frame
		return mounted.has(id)
	pending[id] = true
	bridge.request(id)
	while bridge.status(id) == 0:
		await get_tree().process_frame
	var path := "/" + id + ".pck"
	var ok: bool = bridge.status(id) == 1 and ProjectSettings.load_resource_pack(path, false)
	if ok:
		mounted[id] = true
		print("WEB_MOUNT ",id)
	pending.erase(id)
	return ok

func prepare(ids: Array) -> bool:
	if busy:
		return false
	busy = true
	bridge.begin(JSON.stringify(ids))
	for id in ids:
		if not mounted.has(id) and not pending.has(id):
			require_pack(id)
	for id in ids:
		while pending.has(id):
			await get_tree().process_frame
		if not mounted.has(id):
			bridge.finish(false)
			busy = false
			return false
	bridge.finish(true)
	busy = false
	return true

func open_scene(path: String) -> void:
	if path.ends_with("/history.tscn") or path.ends_with("/tuning.tscn"):
		get_tree().change_scene_to_file(path)
		return
	var packs := ["select"]
	if path.ends_with("/online.tscn"):
		bridge.stopVideo()
		get_tree().change_scene_to_file(path)
		return
	if path.ends_with("/adventure.tscn"):
		packs.append_array(["story","battle"])
	elif path.ends_with("/challenge.tscn"):
		# The board can be opened without mounting all six opponents' motion.
		packs.append("battle")
	elif path.ends_with("/tutorial.tscn"):
		# The tutorial creates both fighters without opening the draft.
		# Follow the same non-versus plan as training so the training partner
		# keeps its own art even when it moves to a separate pack.
		packs.append_array(match_packs(Roster.SPIRIT_SLOT, Roster.IDS.find("zj"), 0))
	if await prepare(packs):
		get_tree().change_scene_to_file(path)

func prepare_adventure() -> bool:
	var hero: Dictionary = AdventureRun.hero()
	var stage: Dictionary = AdventureRun.current_stage()
	return await fight(Roster.slot_for(hero.kind, hero.spirit),
		Roster.slot_for(stage.enemy_kind, stage.enemy_spirit), true)

const Loader=preload("res://scripts/select/match_loader.gd")


# Non-versus routes supply two explicit fighters. No reading old global teams.
func fight(a:int,b:int,adventure:=false) -> bool:
	return await ready_match(a,b,0 if adventure else GameInput.map_id)


func match_packs(a:int,b:int,map_id:int) -> Array:
	return Loader.pack_ids([a,b],map_id,false)


func warm_lineup(config:Dictionary,include_stage:=true) -> void:
	if not Loader.Match.valid(config): return
	for id in Loader.pack_ids(config.slots,config.map_id,true,include_stage):
		if not mounted.has(id) and not pending.has(id):
			require_pack(id)


func ready_lineup(config:Dictionary,versus:=true,include_stage:=true) -> bool:
	if not Loader.Match.valid(config): return false
	return await _ready_ids(Loader.pack_ids(config.slots,config.map_id,versus,include_stage))


func _ready_ids(ids:Array) -> bool:
	if ids.is_empty(): return false
	while busy: await get_tree().process_frame
	var needed:=ids.filter(func(id):return not mounted.has(id))
	if needed.is_empty(): return true
	return await prepare(needed)


func warm_match(a:int,b:int,map_id:int) -> void:
	for id in match_packs(a,b,map_id):
		if not mounted.has(id) and not pending.has(id):
			require_pack(id)


func ready_match(a:int,b:int,map_id:int) -> bool:
	return await _ready_ids(match_packs(a,b,map_id))


func play_background(player: VideoStreamPlayer) -> void:
	await get_tree().create_timer(12.0).timeout
	if not is_instance_valid(player) or busy:
		return
	if await require_pack("video") and is_instance_valid(player):
		player.stream = load("res://assets/ui/main_menu_background.ogv")
		player.play()
