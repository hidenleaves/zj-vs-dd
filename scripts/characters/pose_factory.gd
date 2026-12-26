extends RefCounted

const Naruto=preload("res://scripts/characters/naruto/motion.gd")
const Yanqiu = preload("res://scripts/characters/yanqiu/motion.gd")
const CharacterAtlasMotion = preload("res://scripts/characters/shared/character_atlas_motion.gd")

const Boxer=preload("res://scripts/characters/boxer/motion.gd")
const Xuanling = preload("res://scripts/characters/xuanling/motion.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const SAMPLERS := {
	"moqianji": preload("res://scripts/characters/moqianji/motion.gd"),
	"shenbaiye": preload("res://scripts/characters/shenbaiye/motion.gd"),
	"yanchi": preload("res://scripts/characters/yanchi/motion.gd"),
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


# Prime all lazy catalogues before a reserve enters, keeping no mutable poses.
static func warm(slots:Array) -> bool:
	var pixels=load("res://scripts/combat/contact_pixels.gd")
	for slot in slots:
		var id:String=Roster.IDS[slot]
		var motion=create(Roster.KINDS[slot],slot==Roster.SPIRIT_SLOT)
		if id in ["xuanyi","qingya"]:
			if not motion or motion.clips.is_empty() or motion.effects.is_empty():
				return false
			pixels.mask(CharacterAtlasMotion.ATLAS)
		elif id=="zj":
			pixels.mask(pixels.BOT)
		elif not motion:
			return false
		# Decode neutral poses in both directions now. Contact masks are
		# shared by texture, so mirror matches and common atlases cost once.
		if motion:
			var sample=preload("res://scripts/combat/fighter.gd").new(160)
			sample.select(Roster.KINDS[slot],slot==Roster.SPIRIT_SLOT)
			for direction in [1,-1]:
				sample.face=direction
				motion.advance(sample)
				var art:AtlasTexture=motion.texture()
				if not art or not art.atlas or not art.region.has_area():return false
				pixels.mask(art.atlas)
	return true
