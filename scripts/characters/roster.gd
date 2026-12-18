extends RefCounted
## Persistent identifiers and selection order. Slots are not network kind IDs.
const IDS := ["zj", "boxer", "xuanling", "naruto", "yanqiu", "xuanyi", "qingya"]
const KINDS := [0, 1, 0, 2, 3, 4, 5]
const SPIRIT_SLOT := 2
const CHARACTER_NAMES := {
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
