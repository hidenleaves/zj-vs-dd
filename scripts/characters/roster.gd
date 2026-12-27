extends RefCounted
## Persistent identifiers and selection order. Slots are not network kind IDs.
const IDS := ["zj", "boxer", "xuanling", "naruto", "yanqiu", "xuanyi", "qingya", "yanchi", "shenbaiye", "moqianji"]
const KINDS := [0, 1, 0, 2, 3, 4, 5, 6, 7, 8]
const SPIRIT_SLOT := 2
# Simulation ticks, shared by the headless room, the direct peers and the cards.
const CARD_TICKS := {"zj":180, "moqianji":180, "shenbaiye":180, "yanchi":180, "xuanling":300, "xuanyi":180, "boxer":180, "naruto":180}
const CARD_FILES := {
	"zj":["arc.webp","lock.ogg"],
	"moqianji":["wing.webp","songbird.ogg"],
	"shenbaiye":["duet.webp","rain.wav"],
	"yanchi":["pass.png","bell.wav"],
	"boxer":["landed.webp","words.webp","impact.webp","stunned.webp","punchline.ogg"],
	"xuanling":["ashuang.webp","foley.ogg","bamboo.webp"],
	"xuanyi":["next.webp","fan.webp","next_title.webp","foley.ogg"],
	"naruto":["resolve.webp","underlay.webp"],
}
const COUNT := len(IDS)
# Only original fighters own a dedicated entrance sheet. No headshot,
# combat move or selection portrait is a fallback for a missing drawing.
const ENTRY := ["zj","boxer","xuanling","yanqiu","xuanyi","qingya","yanchi","shenbaiye","moqianji"]
const ENTRY_ROOT := "res://assets/characters/%s/entry/"
const ORDER := [0, 1, 3, 4, 5, 6, 7, 8, 9, SPIRIT_SLOT]
const LOBBY_ORDER := [SPIRIT_SLOT, 5, 6, 4, 1, 0, 3, 7, 8, 9]
const NETWORK_SLOTS := [SPIRIT_SLOT,0,1,3,4,5,6,7,8,9]
const HEADSHOT_ANCHORS := [
	Vector2(.40,.45),Vector2(.65,.44),Vector2(.72,.46),Vector2(.62,.32),
	Vector2(.66,.41),Vector2(.62,.37),Vector2(.69,.43),Vector2(.70,.40),
	Vector2(.54,.46),Vector2(.50,.45),
]
const FINALE_PACK := "solitude"
const VERSUS_ONLY_PACKS := [FINALE_PACK,"pass","arc"]
const RIVER_ROOT := "res://assets/characters/yanqiu/finish/"
const FINALE_ROOT := "res://assets/characters/qingya/finish/"
const FINALE_FILES := ["opening.webp","solitude.ogv","foley.ogg","solitude.ttf"]
const PACKS := {
	"moqianji": ["workshop"],
	"shenbaiye": ["umbrella"],
	"yanchi": ["spear","pass"],
	"zj": ["alloy","arc"], "boxer": ["boxer"], "xuanling": ["fox"], "naruto": ["naruto"],
	"yanqiu": ["ink"], "xuanyi": ["duelists","night"], "qingya": ["duelists",FINALE_PACK],
}
const CHARACTER_NAMES := {
	"moqianji": "墨千机",
	"shenbaiye": "沈白夜",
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


static func headshot(slot:int) -> String:
	if IDS[slot]=="shenbaiye":
		return "res://assets/characters/shenbaiye/face.png"
	return "res://assets/ui/headshots/"+IDS[slot]+".png"


static func portraits() -> Array[Texture2D]:
	var art:Array[Texture2D]=[]
	for slot in COUNT:
		art.append(load(headshot(slot)))
	return art


# Explicit lazy resources that are not fully covered by the arena's static
# dependencies. Keep real paths next to the pack definitions, keyed by roster ID.
const DUELIST := ["characters/combat_green_atlas.png","characters/combat_green_contact.png",
	"characters/combat_green_fx_atlas.png","characters/equipped_weapons.png",
	"characters/fall_study.png"]
const BATTLE_ASSETS := {
	"moqianji":["characters/moqianji/arm.png",
			"characters/moqianji/movement.png",
			"characters/moqianji/gesture.png",
			"characters/moqianji/wuqiao.png",
			"characters/moqianji/kite.png",
			"characters/moqianji/feather.png",
			"characters/moqianji/guard.png",
			"characters/moqianji/cannon.png",
			"characters/moqianji/parts.png",
			"characters/moqianji/energy.png",
			"characters/moqianji/eyes.png",
			"audio/combat/attack_heavy.wav",
			"audio/combat/charged.wav",
			"audio/combat/steel.wav",
			"audio/combat/knife.wav",
			"audio/combat/leap.wav",
			"audio/combat/land.wav",
			"audio/combat/swing.wav",
			"audio/combat/catch_fan.wav",
			"audio/combat/dash_air.wav",
			"audio/combat/finisher.wav",
			"audio/combat/flurry.wav",
			"audio/combat/burst.wav",
			"audio/combat/fury.wav",
			"audio/combat/vortex.wav",
			"audio/combat/wind.wav",
			"audio/select/lock.wav",
			"audio/combat/hits/boxer_heavy_2.wav",
			"audio/combat/hits/guard_light_1.wav",
			"audio/combat/hits/zj_light_1.wav",
			"audio/combat/hits/zj_light_2.wav",
			"audio/combat/hits/zj_heavy_1.wav"],
	"shenbaiye":["characters/shenbaiye/body.png","characters/shenbaiye/weapons.png",
			"characters/shenbaiye/petals.png","characters/shenbaiye/blossom.png",
			"characters/shenbaiye/silk.png","characters/shenbaiye/night.webp"],
	"yanchi":["characters/yanchi/recovery.png","characters/yanchi/roll.png",
			"characters/yanchi/spear.png","characters/yanchi/frost.png","characters/yanchi/swallow.png",
			"characters/yanchi/forms.png","characters/yanchi/lance.png","characters/yanchi/blizzard.png",
			"characters/yanchi/plume.webp","characters/yanchi/squall.webp",
			"characters/yanchi/audio/thrust.wav","characters/yanchi/audio/wheel.wav",
			"characters/yanchi/audio/whorl.wav","characters/yanchi/audio/dive.wav",
			"characters/yanchi/audio/nick.wav","characters/yanchi/audio/pierce.wav",
			"characters/yanchi/audio/strike.wav","characters/yanchi/audio/avalanche.wav"],
	"zj":["characters/zj/collapse.png","arena/robot.webp","characters/zj/chassis.png","characters/zj/volts.png"],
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
	"xuanyi":["characters/xuanyi/ground_art.png","vfx/xuanyi_blood_night.png","audio/combat/fan.wav","audio/combat/knife.wav"],
	"qingya":["characters/qingya/ground_art.png","characters/qingya/wrist_study.png",
			"vfx/painted/sky.png","vfx/painted/sword_arc.png","vfx/painted/needle.png",
			"vfx/painted/fingers.png","vfx/painted/crest.png","audio/combat/sky_blade.wav"],
}
const INK_CUES := ["crane","falls_left","falls_right","guard","koi","point","ranged_brush","ranged_flight",
	"ranged_splash","ranged_stamp","river","seal","silk","step","stroke","sweep","turn","water"]

# Short non-vocal accents. The optional speech lane has its own files.
# No cinematic portrait is required just to draw the on-stage greeting.
static func gesture_sound(id:String)->String:
	match id:
		"xuanling":return ENTRY_ROOT%id+"bell.ogg"
		"zj":return ENTRY_ROOT%id+"lock.ogg"
		"boxer":return ENTRY_ROOT%id+"salute.ogg"
		"shenbaiye":return ENTRY_ROOT%id+"wings.ogg"
		"yanqiu":return "res://assets/audio/select/yanqiu.wav"
		"moqianji":return "res://assets/characters/moqianji/finish/songbird.ogg"
		"yanchi":return "res://assets/characters/yanchi/audio/nick.wav"
		"qingya":return ENTRY_ROOT%id+"sheath.ogg"
		"xuanyi":return "res://assets/audio/combat/fan.wav"
	return "res://assets/audio/combat/wind.wav"


static func card_resources(id:String) -> Array:
	var paths:=[]
	for file in CARD_FILES.get(id,[]):
		paths.append("res://assets/characters/"+id+"/finish/"+file)
	if id=="naruto":paths.append("res://assets/audio/combat/wind.wav")
	return paths

# MatchLoader retains these streams for every reserve. Intro and victory
# takes share the same per-fighter Web pack, including alternate results.
static func dialogue_resources(id:String) -> Array:
	if id not in ENTRY:
		return []
	var takes:=["reply", "relay", "victory"]
	if id!="xuanling":
		takes.append("open")
	match id:
		"qingya","xuanyi":
			takes.append_array(["sword_open","sword_reply","meet_open"])
			if id=="xuanyi":takes.append("meet_reply")
		"shenbaiye": takes.append("victory_night")
		"moqianji": takes.append("victory_broken")
	var paths:=[]
	for take in takes:
		paths.append(ENTRY_ROOT%id+take+".ogg")
	return paths


static func resources(slot:int,versus:=true) -> Array:
	if not valid_slot(slot):
		return []
	var id:String=IDS[slot]
	var out:=[headshot(slot)]
	if id!="moqianji":
		out.append("res://assets/audio/combat/voices/"+id+".wav")
	if id=="shenbaiye":
		out.append("res://assets/audio/combat/voices/shenbaiye_draw.wav")
		out.append("res://assets/audio/combat/voices/shenbaiye_return.wav")
	for asset in BATTLE_ASSETS[id]:
		out.append("res://assets/"+asset)
	if id in ["xuanyi","qingya"]:
		for asset in DUELIST:
			out.append("res://assets/"+asset)
	if versus:
		out.append_array(card_resources(id))
		out.append_array(dialogue_resources(id))
		if id in ENTRY:out.append(ENTRY_ROOT%id+"arrival.png")
		if id=="xuanling":
			out.append(ENTRY_ROOT%id+"ashuang.png")
			out.append(ENTRY_ROOT%id+"vow.png")
		var gesture:=gesture_sound(id)
		if not out.has(gesture):out.append(gesture)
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
