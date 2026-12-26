extends RefCounted
## Wire format shared by the dedicated room server and its game clients.
## Both sides ship in the same package and must keep VERSION in sync.

# An older peer clears the movement axis while refitting and would diverge.
const VERSION := 40
const DIRECT_VERSION := 42
const Stages = preload("res://scripts/combat/stage_platforms.gd")
const MAP_COUNT := len(Stages.MAP_NAMES)
const LOAD_MS := 60000
const PORT := 24760
const PANEL_PORT := 8080
## Neutral warm-up frames shared by direct and room-server matches. This
## matches BattleIntro.TOTAL_FRAMES so the lock screen counts 3-2-1-FIGHT on
## the committed network clock before the first gameplay input advances.
const COUNT_IN := 245
## Maximum frames a client may queue ahead of the committed frame.
const AHEAD := 12
## Adaptive lookahead bounds: below the old fixed 12-frame (~200 ms) input delay.
const AHEAD_MIN := 5
const AHEAD_MARGIN := 3

## Client lookahead tuned to measured RTT: one round trip plus a small jitter
## margin. Before RTT is known (latency <= 0) keep the safe maximum.
static func lookahead(latency_ms: int) -> int:
	if latency_ms <= 0:
		return AHEAD
	return clampi(int(ceil(latency_ms / 16.667)) + AHEAD_MARGIN, AHEAD_MIN, AHEAD)
const MAX_ROOMS := 32
const MAX_PLAYERS := 64
const GRACE_MS := 30000
const STALL_MS := 12000
const HELLO_MS := 10000

const BUTTONS := ["jump","burst","attack","guard","skill","ranged","ultimate","drop"]
const INPUT_BITS := 2 + len(BUTTONS)
const INPUT_MASK := (1 << INPUT_BITS) - 1

## The local prediction and authoritative peer must run exactly the same
## decision, platform navigation and input quantisation on every physics step.
static func room_cpu_input(controller, duel) -> int:
	if duel.finisher_left>0:return pack_input({})
	return pack_input(controller.fight_input(duel))

static func pack_input(input: Dictionary) -> int:
	var bits := clampi(int(input.get("axis",0)),-1,1)+1
	for i in BUTTONS.size():
		if bool(input.get(BUTTONS[i],false)): bits |= 4 << i
	return bits

static func unpack_input(bits: int) -> Dictionary:
	var intent := {axis=(bits&3)-1}
	for i in BUTTONS.size(): intent[BUTTONS[i]]=bool(bits&(4<<i))
	return intent

static func valid(bits: int) -> bool:
	return bits >= 0 and bits <= INPUT_MASK and (bits&3) != 3 and (not (bits&256) or bool(bits&64))

# RPCs transmit two validated ints. Prediction and both commit queues store a pair.
static func pack_pair(a: int, b: int) -> int:
	return a | (b << INPUT_BITS)

static func unpack_pair(pair: int) -> Array:
	return [unpack_input(pair & INPUT_MASK), unpack_input(pair >> INPUT_BITS)]

## Same state hash as the direct-connect mode, used to compare client and server.
static func digest(d) -> int:
	var data := [d.tick,d.freeze,d.result,d.pending_result,d.ko_slow_clock,d.cinematic,d.ultimate_event,d.ultimate_event_player,d.guard_held]
	if d.finisher_left>0:data.append([d.finisher_side,d.finisher_left])
	for p in d.players:
		var row:=[p.x,p.y,p.vy,p.face,p.state,p.age,p.move,p.health,p.energy,p.lock,p.hits,p.contact,p.command,p.ttl,p.guard_window,p.ink,p.ink_cooldown,p.cooldown,p.sword_intent,p.intent_ttl,p.cast_intent,p.confirmed,p.last_hit]
		if p.drop_held:row.append(true)
		if p.ko_held:row.append(["ultimate_ko",p.fallen,p.juggled])
		if p.kind==6:row.append([p.spear_counter,p.rush_cooldown])
		if p.kind==8:row.append([p.rig,p.rush_cooldown,p.works.snapshot(),p.moves[5].end])
		if p.kind==7:row.append([p.umbrella,p.rush_cooldown])
		if p.kind in [2, 4, 5]:
			row.append(p.rush_cooldown)
		if p.raised_casts and p.spirit and p.state==p.State.ATTACK and p.move in [3,7]:
			row.append_array([p.summon_x,p.summon_y,p.kick_origin,p.kick_origin_y,p.tracking])
		if p.raised_casts and p.kind==1 and p.state==p.State.ATTACK and p.move==4:
			row.append(p.kick_origin_y)
		if p.kind == 5 and p.state == p.State.ATTACK and p.move == 8:
			row.append(p.sword_mark)
			row.append(p.flying_sword)
		row.append_array([p.recoil,p.recoil_speed,p.wave_parried,p.parry_until,p.re_guard_until])
		if not p.fan.is_empty():
			row.append(p.fan)
		data.append(row)
	data.append(d.wolves)
	if d.relay:data.append([d.relay.teams,d.relay.cursor,d.relay.ready,d.relay.remaining,d.relay.rows,d.relay.bouts])
	return hash(data)

static func code_text(code: int) -> String:
	return "%06d" % code

static func valid_token(token: String) -> bool:
	if token.length() < 8 or token.length() > 64: return false
	for i in token.length():
		var c := token.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
		if not ok: return false
	return true
