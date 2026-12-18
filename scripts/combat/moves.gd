extends RefCounted

const Roster = preload("res://scripts/characters/roster.gd")
const RULES := {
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


static func profile(kind: int, spirit := false) -> Dictionary:
	var data := TABLE.duplicate(true)
	var rules = rules_for(kind, spirit)
	rules.configure(data)
	return data
