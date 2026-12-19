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
		if not await require_pack(id):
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
	if path.ends_with("/select.tscn"):
		if GameInput.map_id > 0:
			packs.append("map" + str(GameInput.map_id))
	else:
		packs.append_array(["map1","map2","map3","map4","map5"])
		if path.ends_with("/adventure.tscn"):
			packs.append_array(["story","battle","duelists","night","ink","fox","boxer","naruto"])
		else:
			# Network and tutorial scenes can switch fighters without a selector.
			packs.append_array(["battle","duelists","night","ink","fox","boxer","naruto"])
	if await prepare(packs):
		get_tree().change_scene_to_file(path)

func prepare_adventure() -> bool:
	var hero: Dictionary = AdventureRun.hero()
	var stage: Dictionary = AdventureRun.current_stage()
	return await fight(Roster.slot_for(hero.kind, hero.spirit),
		Roster.slot_for(stage.enemy_kind, stage.enemy_spirit), true)

func fight(a: int,b: int, adventure := false) -> bool:
	var ids := ["battle"]
	if not adventure and GameInput.map_id > 0:
		ids.append("map" + str(GameInput.map_id))
	for slot in [a,b]:
		for id in {1:["boxer"],3:["naruto"],2:["fox"],4:["ink"],5:["duelists","night"],6:["duelists"]}.get(slot,[]):
			if not id in ids:
				ids.append(id)
	return await prepare(ids)

func play_background(player: VideoStreamPlayer) -> void:
	await get_tree().create_timer(12.0).timeout
	if not is_instance_valid(player) or busy:
		return
	if await require_pack("video") and is_instance_valid(player):
		player.stream = load("res://assets/ui/main_menu_background.ogv")
		player.play()
