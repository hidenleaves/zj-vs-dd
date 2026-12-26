extends RefCounted

const Roster = preload("res://scripts/characters/roster.gd")
const RULES := {
	"moqianji": preload("res://scripts/characters/moqianji/rules.gd"),
	"shenbaiye": preload("res://scripts/characters/shenbaiye/rules.gd"),
	"yanchi": preload("res://scripts/characters/yanchi/rules.gd"),
	"zj": preload("res://scripts/characters/zj/rules.gd"),
	"boxer": preload("res://scripts/characters/boxer/rules.gd"),
	"xuanling": preload("res://scripts/characters/xuanling/rules.gd"),
	"naruto": preload("res://scripts/characters/naruto/rules.gd"),
	"yanqiu": preload("res://scripts/characters/yanqiu/rules.gd"),
	"xuanyi": preload("res://scripts/characters/xuanyi/rules.gd"),
	"qingya": preload("res://scripts/characters/qingya/rules.gd"),
}
const TABLE = preload("res://scripts/characters/base_rules.gd").TABLE

static func rules_for(kind: int, spirit: bool):
	return RULES.get("xuanling" if spirit else Roster.character_id(kind, false), RULES.zj)


# Ground chain in link order, then aerial. Multi-hit values are per contact.
const NORMALS := {
	"moqianji": [3,4,4,5,6,7],
	"shenbaiye": RULES.shenbaiye.DAY_DAMAGE,
	"yanchi": [4,5,5,8,7],
	"zj": [5, 7, 10, 8],
	"boxer": [4, 5, 7, 2, 9],
	"xuanling": [4, 5, 6, 8, 8],
	"naruto": [5, 6, 9, 7],
	"yanqiu": [4, 6, 3, 3, 4, 7],
	"xuanyi": [5, 6, 9, 7],
	"qingya": [5, 6, 9, 7]
}


static func profile(kind: int, spirit := false) -> Dictionary:
	var data := TABLE.duplicate(true)
	var rules = rules_for(kind, spirit)
	rules.configure(data)
	var values: Array = NORMALS["xuanling" if spirit else Roster.character_id(kind, false)]
	var id := 1
	for i in range(values.size() - 1):
		data[id].damage = values[i]
		id = data[id].link
	data[6].damage = values.back()
	return data
