extends Node

signal run_changed

const SAVE_PATH := "user://adventure_save.cfg"
const SAVE_VERSION := 1
const MAX_HEALTH := 100
const MAX_ENERGY := 100
const BASE_ENERGY := 50

const HEROES := [
	{
		"id": "zj",
		"name": "ZJ",
		"english": "BALANCE",
		"role": "均衡斗士",
		"blurb": "攻守均衡，适合初次\n踏上试炼的旅者。",
		"kind": 0,
		"spirit": false,
		"accent": "54f5de",
	},
	{
		"id": "boxer",
		"name": "拳术师",
		"english": "RUSH",
		"role": "贴身强攻",
		"blurb": "近身压制，浮空连拳。\n贴身时收益最高。",
		"kind": 1,
		"spirit": false,
		"accent": "ff955e",
	},
	{
		"id": "xuanling",
		"name": "玄铃",
		"english": "SPIRIT",
		"role": "召唤控场",
		"blurb": "红狼追击，远程控场。\n擅长争夺战斗节奏。",
		"kind": 0,
		"spirit": true,
		"accent": "ffd36e",
	},
	{
		"id": "naruto",
		"name": "鸣人",
		"english": "TEMPO",
		"role": "远近切换",
		"blurb": "飞镖与影分身切换距离。\n大招能够直接命中。",
		"kind": 2,
		"spirit": false,
		"accent": "ffb547",
	},
	{
		"id": "yanqiu",
		"name": "砚秋",
		"english": "INK",
		"role": "墨影换位",
		"blurb": "留下残影后换位夹击。\n用位置制造进攻机会。",
		"kind": 3,
		"spirit": false,
		"accent": "ff80a3",
	},
]

const STAGES := [
	{
		"id": "alley",
		"name": "灵脉街口",
		"subtitle": "第一试炼 · 热身",
		"enemy_name": "拳术师",
		"enemy_kind": 1,
		"enemy_spirit": false,
		"difficulty": 0,
		"enemy_health": 82,
		"enemy_energy": 40,
		"shards": 12,
		"seed": 7101,
		"hint": "对手开局能量较低。可跳上低层屋脊，再跃上右侧高楼。",
	},
	{
		"id": "gallery",
		"name": "残像回廊",
		"subtitle": "第二试炼 · 位置",
		"enemy_name": "砚秋",
		"enemy_kind": 3,
		"enemy_spirit": false,
		"difficulty": 1,
		"enemy_health": 88,
		"enemy_energy": 60,
		"shards": 18,
		"seed": 7202,
		"hint": "墨影不能穿防。守住一侧，留意对手换位后的回身横扫。",
	},
	{
		"id": "spire",
		"name": "月下楼台",
		"subtitle": "第三试炼 · 距离",
		"enemy_name": "鸣人",
		"enemy_kind": 2,
		"enemy_spirit": false,
		"difficulty": 1,
		"enemy_health": 92,
		"enemy_energy": 70,
		"shards": 24,
		"seed": 7303,
		"hint": "飞镖能够远程消耗。可跳上青色月脊抢占高处。",
	},
	{
		"id": "shrine",
		"name": "灵瀑祭坛",
		"subtitle": "第四试炼 · 控场",
		"enemy_name": "玄铃",
		"enemy_kind": 0,
		"enemy_spirit": true,
		"difficulty": 2,
		"enemy_health": 100,
		"enemy_energy": 85,
		"shards": 32,
		"seed": 7404,
		"hint": "红狼与远距离飞踢会施压。四根石柱顶均可落脚。",
	},
	{
		"id": "terminal",
		"name": "天穹终端",
		"subtitle": "守关试炼 · 大师初阶",
		"enemy_name": "ZJ",
		"enemy_kind": 0,
		"enemy_spirit": false,
		"difficulty": 3,
		"enemy_health": 100,
		"enemy_energy": 100,
		"shards": 50,
		"seed": 7505,
		"hint": "守关人开局满能量。先登中层桥面，再跃向两侧高台。",
	},
]

const BOONS := {
	"heal": {
		"title": "回春露",
		"tag": "恢复",
		"description": "立即回复 25 点生命。血量会带入下一场战斗。",
		"color": "54f5de",
	},
	"damage": {
		"title": "赤焰契",
		"tag": "攻击",
		"description": "本次旅程中所有攻击伤害 +1，可叠加。",
		"color": "ff955e",
	},
	"energy": {
		"title": "聚灵环",
		"tag": "能量",
		"description": "每场开局能量 +25，最多叠加两次。",
		"color": "ffd36e",
	},
}

# One-way surfaces follow the reference map rule: the foot point lands only
# while falling, and the interval is open at both ends. Heights are relative to
# the main fighting floor (screen y=280 in the 640x360 arena).
const STAGE_PLATFORMS := [
	[
		{"x_from": 8, "x_to": 190, "y": -72, "kind": "awning"},
		{"x_from": 288, "x_to": 426, "y": -92, "kind": "stall_roof"},
		{"x_from": 430, "x_to": 622, "y": -73, "kind": "lower_roof"},
		{"x_from": 474, "x_to": 595, "y": -135, "kind": "tower_roof"},
	],
	[],
	[
		{"x_from": 72, "x_to": 570, "y": -94, "kind": "moon_ridge"},
	],
	[
		{"x_from": 216, "x_to": 250, "y": -59, "kind": "stone_pillar"},
		{"x_from": 268, "x_to": 296, "y": -51, "kind": "stone_pillar"},
		{"x_from": 352, "x_to": 383, "y": -44, "kind": "stone_pillar"},
		{"x_from": 392, "x_to": 429, "y": -84, "kind": "stone_pillar"},
	],
	[
		{"x_from": 112, "x_to": 522, "y": -31, "kind": "middle_deck"},
		{"x_from": 55, "x_to": 216, "y": -129, "kind": "upper_deck"},
		{"x_from": 400, "x_to": 576, "y": -129, "kind": "upper_deck"},
	],
]

var save_path := SAVE_PATH
var active := false
var battle_active := false
var phase := "idle"
var hero_index := 0
var stage_index := 0
var health := MAX_HEALTH
var damage_bonus := 0
var energy_stacks := 0
var heals_used := 0
var shards := 0
var best_cleared := 0
var runs := 0
var last_won := false


func _ready() -> void:
	load_state()


func hero() -> Dictionary:
	return HEROES[clampi(hero_index, 0, HEROES.size() - 1)]


func current_stage() -> Dictionary:
	return STAGES[clampi(stage_index, 0, STAGES.size() - 1)]


func current_platforms() -> Array:
	return STAGE_PLATFORMS[clampi(stage_index, 0, STAGE_PLATFORMS.size() - 1)].duplicate(true)


func cleared_count() -> int:
	return clampi(stage_index, 0, STAGES.size())


func starting_energy() -> int:
	return mini(MAX_ENERGY, BASE_ENERGY + 25 * energy_stacks)


func boon_options() -> Array[String]:
	return ["heal", "damage", "energy"]


func boon_available(id: String) -> bool:
	if not BOONS.has(id):
		return false
	if id == "energy":
		return energy_stacks < 2
	return true


func new_run(p_hero_index: int) -> void:
	hero_index = clampi(p_hero_index, 0, HEROES.size() - 1)
	active = true
	battle_active = false
	phase = "map"
	stage_index = 0
	health = MAX_HEALTH
	damage_bonus = 0
	energy_stacks = 0
	heals_used = 0
	shards = 0
	last_won = false
	runs += 1
	save_state()
	run_changed.emit()


func prepare_for_selection() -> void:
	active = false
	battle_active = false
	phase = "idle"
	last_won = false
	save_state()
	run_changed.emit()


func abandon_run() -> void:
	if active:
		best_cleared = maxi(best_cleared, cleared_count())
	active = false
	battle_active = false
	phase = "idle"
	last_won = false
	save_state()
	run_changed.emit()


func begin_battle() -> bool:
	if not active or battle_active or phase != "map" or stage_index >= STAGES.size():
		return false
	battle_active = true
	last_won = false
	return true


func cancel_battle() -> void:
	battle_active = false


func resolve_battle(won: bool, remaining_health: int) -> bool:
	if not battle_active:
		return false
	battle_active = false
	last_won = won
	if won:
		health = clampi(remaining_health, 1, MAX_HEALTH)
		shards += int(current_stage().get("shards", 0))
		stage_index += 1
		best_cleared = maxi(best_cleared, cleared_count())
		if stage_index >= STAGES.size():
			active = false
			phase = "complete"
		else:
			active = true
			phase = "reward"
	else:
		health = 0
		best_cleared = maxi(best_cleared, cleared_count())
		active = false
		phase = "defeat"
	save_state()
	run_changed.emit()
	return won


func choose_boon(id: String) -> bool:
	if not active or phase != "reward" or not boon_available(id):
		return false
	match id:
		"heal":
			health = mini(MAX_HEALTH, health + 25)
			heals_used += 1
		"damage":
			damage_bonus += 1
		"energy":
			energy_stacks += 1
		_:
			return false
	phase = "map"
	save_state()
	run_changed.emit()
	return true


func prepare_fighter(fighter: Variant) -> void:
	fighter.health = clampi(health, 1, MAX_HEALTH)
	fighter.energy = starting_energy()
	if damage_bonus <= 0:
		return
	var upgraded: Dictionary = fighter.moves.duplicate(true)
	for move_id: Variant in upgraded:
		var spec: Dictionary = upgraded[move_id]
		if spec.has("damage"):
			spec["damage"] = int(spec["damage"]) + damage_bonus
	fighter.moves = upgraded


func summary_lines() -> Array[String]:
	return [
		"已通过  %d / %d" % [cleared_count(), STAGES.size()],
		"本次灵晶  %d" % shards,
		"历史最佳  %d / %d" % [best_cleared, STAGES.size()],
	]


func save_state() -> void:
	var config := ConfigFile.new()
	config.set_value("save", "version", SAVE_VERSION)
	config.set_value("records", "best_cleared", best_cleared)
	config.set_value("records", "runs", runs)
	config.set_value("run", "active", active)
	if active:
		config.set_value("run", "phase", phase)
		config.set_value("run", "hero_index", hero_index)
		config.set_value("run", "stage_index", stage_index)
		config.set_value("run", "health", health)
		config.set_value("run", "damage_bonus", damage_bonus)
		config.set_value("run", "energy_stacks", energy_stacks)
		config.set_value("run", "heals_used", heals_used)
		config.set_value("run", "shards", shards)
	config.save(save_path)


func load_state() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	best_cleared = clampi(int(config.get_value("records", "best_cleared", 0)), 0, STAGES.size())
	runs = maxi(0, int(config.get_value("records", "runs", 0)))
	active = bool(config.get_value("run", "active", false))
	if not active:
		phase = "idle"
		battle_active = false
		return
	hero_index = clampi(int(config.get_value("run", "hero_index", 0)), 0, HEROES.size() - 1)
	stage_index = clampi(int(config.get_value("run", "stage_index", 0)), 0, STAGES.size() - 1)
	health = clampi(int(config.get_value("run", "health", MAX_HEALTH)), 1, MAX_HEALTH)
	damage_bonus = maxi(0, int(config.get_value("run", "damage_bonus", 0)))
	energy_stacks = clampi(int(config.get_value("run", "energy_stacks", 0)), 0, 2)
	heals_used = maxi(0, int(config.get_value("run", "heals_used", 0)))
	shards = maxi(0, int(config.get_value("run", "shards", 0)))
	phase = str(config.get_value("run", "phase", "map"))
	if phase not in ["map", "reward"]:
		phase = "map"
	battle_active = false
	last_won = false
