extends RefCounted
## Time is debited after all contacts on a playable tick have settled.
## Cache neither display seconds nor rounded health percentages in the sim.
const HZ := 60
const LIMIT := HZ * 60
# One spotlight per arriving fighter. A double KO replaces both seats.
const SOLO_ENTRANCE := HZ * 5 / 2
const ENTRANCE := 2 * SOLO_ENTRANCE
const BOND_TICKS := HZ * 2
const Roster=preload("res://scripts/characters/roster.gd")
const VICTORY := HZ * 7 / 2
const DRAW_HOLD := HZ * 3 / 2
var enabled := false
var remaining := LIMIT
var timed := false
var played := 0

## Only narrative bonds get an encore. The clock depends on the two
## participants, never a client-side setting, a voice file or a random roll.
static func bond_for(a:String,b:String)->String:
	if a!="xuanyi" and b!="xuanyi":return ""
	match b if a=="xuanyi" else a:
		"xuanling":return "tea"
		"qingya":return "sword"
	return ""


static func entrance_for(mask:int,bond:="")->int:
	if mask in [1,2]:return SOLO_ENTRANCE
	return ENTRANCE+(BOND_TICKS if mask==3 and not bond.is_empty() else 0)


static func paired(a:int,b:int)->int:
	return entrance_for(3,bond_for(Roster.IDS[a],Roster.IDS[b]))

func start() -> void:
	enabled = true
	remaining = LIMIT
	timed = false

func consume(d) -> void:
	if not enabled or remaining <= 0:
		return
	remaining -= 1
	played += 1
	if remaining or d.pending_result != "" or d.result != "" or d.closing_ultimate():
		return
	var left = d.players[0]
	var right = d.players[1]
	var difference:int = left.health * right.max_health - right.health * left.max_health
	timed = true
	d.result = "DRAW" if difference == 0 else "P1 WINS" if difference > 0 else "P2 WINS"

func seconds() -> int:
	return (remaining + HZ - 1) / HZ

func snapshot() -> Array:
	return [enabled, remaining, timed, played]
