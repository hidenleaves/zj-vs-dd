extends RefCounted
## Hold one verified resource set until the exact match consumes it. Nothing
## here preloads a battle scene or a fighter texture into the Web boot pack.
const Match = preload("res://scripts/combat/match_config.gd")
const Roster = Match.Roster
const Stages = Match.Stages
const ARENA := "res://scenes/arena.tscn"
const ROOT := "res://assets/"
var ticket := []
var generation := 0
var resources := {}
var failure := ""
var preparing := false
var arena_path := ARENA
var _versus:bool


func _init(versus:=true) -> void:
	_versus=versus


static func pack_ids(slots:Array,map_id:int,versus:=true,include_stage:=true) -> Array:
	if not Stages.valid(map_id) or slots.is_empty():
		return []
	var plan:=["battle"]
	if include_stage and map_id>0:
		plan.append("map"+str(map_id))
	for slot in slots:
		if not Roster.valid_slot(slot):
			return []
		for group in Roster.PACKS[Roster.IDS[slot]]:
			if not versus and group in Roster.VERSUS_ONLY_PACKS:
				continue
			if group not in plan:
				plan.append(group)
	return plan


static func paths(config:Dictionary,versus:=true) -> Array:
	if not Match.valid(config):
		return []
	var unique:={}
	for slot in config.slots:
		for path in Roster.resources(slot,versus):
			unique[path]=true
	var stage:int=config.map_id
	unique[ROOT+"arena/painted/"+Stages.SCENERY[stage]+".webp"]=true
	unique[ROOT+"arena/painted/ledge_%d.webp"%stage]=true
	var post:int=Stages.POSTS[stage]
	if post>=0:
		unique[ROOT+"arena/painted/post_%d.webp"%post]=true
	unique[ROOT+"audio/ambience/"+Stages.MUSIC[stage]+".ogg"]=true
	if stage>0:
		unique[ROOT+"audio/adventure/music/"+Stages.MUSIC[stage]+".wav"]=true
	return unique.keys()


func invalidate() -> void:
	generation+=1
	ticket=[]
	preparing=false
	resources={}
	failure=""


func ready_for(config:Dictionary) -> bool:
	return not preparing and Match.valid(config) and ticket==config.ticket and resources.get(arena_path) is PackedScene


func _fail(path:String) -> bool:
	failure=path
	preparing=false
	resources={}
	ticket=[]
	print("MATCH_ASSETS_FAILED ",path)
	return false


# Keep dependencies one-way. Simulation poses have no references to VFX,
# and none of these rendering scripts load before the Web packs are ready.
static func _warm_presentation(slots:Array) -> bool:
	for slot in slots:
		var id:String=Roster.IDS[slot]
		if id in ["xuanyi","qingya"]:
			var weapon=load("res://scripts/presentation/equipped_weapons.gd")
			var art=load("res://scripts/characters/shared/duelist_art.gd")
			if not weapon or not art or not weapon.warm(id) or not art.warm(id):
				return false
		elif id=="yanqiu":
			var seal=load("res://scripts/presentation/fx/yanqiu_seal.gd")
			if not seal:return false
			seal.warm()
	return true


func prepare(tree:SceneTree,config:Dictionary) -> bool:
	if ready_for(config):
		return true
	invalidate()
	if not Match.valid(config):
		return _fail("阵容校验失败")
	preparing=true
	var attempt:=generation
	var packs:=tree.root.get_node_or_null("WebPacks")
	if packs!=null:
		var mounted:bool=await packs.ready_lineup(config,_versus)
		if attempt!=generation:
			return false
		if not mounted:
			return _fail("资源包下载失败")
	var queue:=paths(config,_versus)
	queue.push_front(arena_path)
	var loaded:={}
	var since:=Time.get_ticks_usec()
	for path in queue:
		if attempt!=generation:
			return false
		if not ResourceLoader.exists(path):
			return _fail(path)
		var item=ResourceLoader.load(path)
		if item==null or (item is SpriteFrames and item.get_animation_names().is_empty()):
			return _fail(path)
		loaded[path]=item
		# Yield between bursts so animated loading indicators and RPCs can advance.
		if Time.get_ticks_usec()-since>5500:
			await tree.process_frame
			since=Time.get_ticks_usec()
	if attempt!=generation:
		return false
	var scene=loaded[arena_path]
	if not scene is PackedScene or not scene.can_instantiate():
		return _fail(arena_path)
	# These scripts are accessible only after the relevant Web packs mount.
	var factory=load("res://scripts/characters/pose_factory.gd")
	if not factory or not factory.warm(config.slots) or not _warm_presentation(config.slots):
		return _fail("角色动作与武器数据")
	resources=loaded
	ticket=config.ticket.duplicate()
	preparing=false
	print("MATCH_ASSETS_READY ticket=",ticket," slots=",config.slots," paths=",resources.size(),
			" packs=",pack_ids(config.slots,config.map_id,_versus))
	return true


func start(tree:SceneTree,config:Dictionary,online:bool) -> Error:
	if not ready_for(config) or online!=(config.session>0):
		return ERR_INVALID_DATA
	var settings=tree.root.get_node("GameInput")
	if _versus!=(online or not settings.training) or (not _versus and config.mode!=Match.Relay.SINGLE):
		return ERR_INVALID_DATA
	if settings.has_queued_match():
		return ERR_BUSY
	var scene:PackedScene=resources[arena_path]
	var error:=tree.change_scene_to_packed(scene)
	if error==OK:
		# change_scene removes the old root now. The new scene enters at frame end.
		# Commit only after the transition has been accepted.
		settings.submit_match(config,resources,online)
		invalidate()
	return error
