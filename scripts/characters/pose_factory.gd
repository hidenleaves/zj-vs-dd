extends RefCounted

const Naruto=preload("res://scripts/characters/naruto/motion.gd")
const Yanqiu = preload("res://scripts/characters/yanqiu/motion.gd")
const CharacterAtlasMotion = preload("res://scripts/characters/shared/character_atlas_motion.gd")

const Boxer=preload("res://scripts/characters/boxer/motion.gd")
const Xuanling = preload("res://scripts/characters/xuanling/motion.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const SAMPLERS := {
	"naruto": Naruto,
	"yanqiu": Yanqiu,
	"boxer": Boxer,
	"xuanling": Xuanling,
}

static func create(kind: int, spirit: bool):
	var id := Roster.character_id(kind, spirit)
	if id in ["xuanyi", "qingya"]:
		return CharacterAtlasMotion.new(id)
	return SAMPLERS[id].new() if SAMPLERS.has(id) else null
