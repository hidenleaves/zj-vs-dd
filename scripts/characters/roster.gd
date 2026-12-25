extends RefCounted
## Persistent identifiers and selection order. Slots are not network kind IDs.
const IDS := ["zj", "boxer", "xuanling", "naruto", "yanqiu", "xuanyi", "qingya", "yanchi"]
const KINDS := [0, 1, 0, 2, 3, 4, 5, 6]
const SPIRIT_SLOT := 2
# Simulation ticks, shared by the headless room, the direct peers and the cards.
const CARD_TICKS := {"yanchi":180, "xuanling":300, "xuanyi":180, "boxer":180, "naruto":180}
const CARD_FILES := {
	"yanchi":["pass.png","bell.wav"],
	"boxer":["landed.webp","words.webp","impact.webp","stunned.webp","punchline.ogg"],
	"xuanling":["ashuang.webp","foley.ogg","bamboo.webp"],
	"xuanyi":["next.webp","fan.webp","next_title.webp","foley.ogg"],
	"naruto":["resolve.webp","underlay.webp"],
}
const COUNT := len(IDS)
const ORDER := [0, 1, 3, 4, 5, 6, 7, SPIRIT_SLOT]
const NETWORK_SLOTS := [SPIRIT_SLOT,0,1,3,4,5,6,7]
const HEADSHOT_ANCHORS := [
	Vector2(.40,.45),Vector2(.65,.44),Vector2(.72,.46),Vector2(.62,.32),
	Vector2(.66,.41),Vector2(.62,.37),Vector2(.69,.43),Vector2(.70,.40),
]
const FINALE_PACK := "solitude"
const RIVER_ROOT := "res://assets/characters/yanqiu/finish/"
const FINALE_ROOT := "res://assets/characters/qingya/finish/"
const FINALE_FILES := ["opening.webp","solitude.ogv","foley.ogg","solitude.ttf"]
const PACKS := {
	"yanchi": [],
	"zj": [], "boxer": ["boxer"], "xuanling": ["fox"], "naruto": ["naruto"],
	"yanqiu": ["ink"], "xuanyi": ["duelists","night"], "qingya": ["duelists",FINALE_PACK],
}
const CHARACTER_NAMES := {
	"yanchi": "燕迟",
	"zj": "ZJ",
	"xuanling": "玄铃",
	"boxer": "拳术师",
	"naruto": "鸣人",
	"yanqiu": "砚秋",
	"xuanyi": "玄一",
	"qingya": "青崖剑使",
}

static func slot_for(kind:int, spirit:bool) -> int:
	return SPIRIT_SLOT if kind == 0 and spirit else KINDS.find(kind)


static func character_id(kind:int, spirit:bool) -> String:
	var slot := slot_for(kind, spirit)
	return IDS[slot] if slot >= 0 else "unknown"


static func display_names() -> Array:
	return IDS.map(func(id): return CHARACTER_NAMES[id])


static func valid_slot(slot:Variant) -> bool:
	return typeof(slot)==TYPE_INT and slot>=0 and slot<COUNT


static func network_slot(id:Variant) -> int:
	return NETWORK_SLOTS[id] if typeof(id)==TYPE_INT and id>=0 and id<NETWORK_SLOTS.size() else -1


static func network_id(slot:Variant) -> int:
	return NETWORK_SLOTS.find(slot) if valid_slot(slot) else -1


static func next(slot:int, direction:int) -> int:
	return ORDER[posmod(ORDER.find(slot)+direction,COUNT)] if valid_slot(slot) else -1


static func distance(from:int,to:int) -> int:
	var steps := posmod(ORDER.find(to)-ORDER.find(from),COUNT)
	return steps if steps<=COUNT/2 else steps-COUNT


static func portraits() -> Array[Texture2D]:
	var art:Array[Texture2D]=[]
	for id in IDS:
		art.append(load("res://assets/ui/headshots/"+id+".png"))
	return art


# Explicit lazy resources that are not fully covered by the arena's static
# dependencies. Keep real paths next to the pack definitions, keyed by roster ID.
const DUELIST := ["characters/combat_green_atlas.png","characters/combat_green_contact.png",
	"characters/combat_green_fx_atlas.png","characters/equipped_weapons.png"]
const BATTLE_ASSETS := {
	"yanchi":["characters/yanchi/spear.png","characters/yanchi/frost.png","characters/yanchi/swallow.png"],
	"zj":["arena/robot.webp","arena/duel/gauntlet.png","arena/duel/ion.png"],
	"boxer":["characters/boxer/Boxer_native.tres","characters/boxer/Boxer_hd.tres",
			"characters/boxer/hd/flow.png","characters/boxer/left/hd/flow.png",
			"vfx/pixelfx/jab.png","vfx/pixelfx/upper.png"],
	"xuanling":["characters/xuanling/XuanlingNative.tres","characters/xuanling/Xuanling.tres","characters/xuanling/pounce.png",
			"vfx/pixelfx/breath.png","vfx/pixelfx/rune.png"],
	"naruto":["characters/naruto/motion.png","characters/naruto/motion_left.png",
			"characters/naruto/combo.png","characters/naruto/combo_left.png","characters/naruto/wave.png"],
	"yanqiu":["characters/yanqiu/Yanqiu.tres","characters/yanqiu/face.png","characters/yanqiu/close.png",
			"characters/yanqiu/strokes.png","characters/yanqiu/scene.png","characters/yanqiu/autumn.png",
			"characters/yanqiu/painted/koi.png","characters/yanqiu/painted/tide.png","characters/yanqiu/painted/river.png",
			"vfx/painted/crest.png"],
	"xuanyi":["vfx/xuanyi_blood_night.png","audio/combat/fan.wav","audio/combat/knife.wav"],
	"qingya":["vfx/painted/sky.png","vfx/painted/sword_arc.png","vfx/painted/needle.png",
			"vfx/painted/fingers.png","vfx/painted/crest.png","audio/combat/sky_blade.wav"],
}
const INK_CUES := ["crane","falls_left","falls_right","guard","koi","point","ranged_brush","ranged_flight",
	"ranged_splash","ranged_stamp","river","seal","silk","step","stroke","sweep","turn","water"]


static func card_resources(id:String) -> Array:
	var paths:=[]
	for file in CARD_FILES.get(id,[]):
		paths.append("res://assets/characters/"+id+"/finish/"+file)
	if id=="naruto":paths.append("res://assets/audio/combat/wind.wav")
	return paths

static func resources(slot:int,versus:=true) -> Array:
	if not valid_slot(slot):
		return []
	var id:String=IDS[slot]
	var out:=["res://assets/ui/headshots/"+id+".png","res://assets/audio/combat/voices/"+id+".wav"]
	for asset in BATTLE_ASSETS[id]:
		out.append("res://assets/"+asset)
	if id in ["xuanyi","qingya"]:
		for asset in DUELIST:
			out.append("res://assets/"+asset)
	if versus:out.append_array(card_resources(id))
	if id=="qingya" and versus:
		for file in FINALE_FILES:
			out.append(FINALE_ROOT+file)
	if id=="yanqiu":
		if versus:
			for file in ["opening.webp","river.ogv","foley.ogg"]:
				out.append(RIVER_ROOT+file)
		for cue in INK_CUES:
			out.append("res://assets/characters/yanqiu/audio/"+cue+".wav")
	return out
