extends RefCounted

const R = preload("res://scripts/characters/roster.gd")
const F = preload("res://scripts/combat/fighter.gd")
const Clock = preload("res://scripts/combat/bout_clock.gd")
const SINGLE := 1
const TEAM := 3
# Persistent V3 wire format. Changing roster order must never renumber existing teams.
const BASE := 7
const OFFSET := 1000
## Reserve a disjoint, fixed radix for teams including the eighth fighter.
const EXTRA := 2000
const EXT_BASE := 8
# Future bands must not reinterpret a formerly invalid high digit.
const NINE := 3000
const NINE_BASE := 9
const TEN := 4000
const TEN_BASE := 10
const END := TEN + TEN_BASE * TEN_BASE * TEN_BASE
const READY := Clock.SOLO_ENTRANCE
const LIMIT := Clock.LIMIT

var teams:Array
var cursor := [0,0]
var rows := [[],[]]
var clock:Clock
var remaining:int:
	get:return clock.remaining
	set(value):clock.remaining=value
var elapsed:int:
	get:return clock.played
var ready := 0
var serial := 0
var ended := ""
var finish_move := 0
var timed:bool:
	get:return clock.timed
	set(value):clock.timed=value
var outcome := ""
var bouts := []


static func valid(ids:Variant) -> bool:
	return ids is Array and ids.size()==TEAM and valid_draft(ids)


# Only an editor accepts a partial row. The wire team codec and battle never do.
static func valid_draft(ids:Variant) -> bool:
	if not ids is Array or ids.size()>TEAM:
		return false
	var seen := {}
	for id in ids:
		if not R.valid_slot(id) or seen.has(id):
			return false
		seen[id]=true
	return true


static func encode(ids:Variant) -> int:
	if not valid(ids):
		return -1
	if ids.max() >= NINE_BASE:
		return TEN + (ids[0]*TEN_BASE+ids[1])*TEN_BASE+ids[2]
	if ids.max() >= EXT_BASE:
		return NINE + (ids[0]*NINE_BASE+ids[1])*NINE_BASE+ids[2]
	if ids.max() >= BASE:
		return EXTRA + (ids[0]*EXT_BASE+ids[1])*EXT_BASE+ids[2]
	return OFFSET + (ids[0] * BASE + ids[1]) * BASE + ids[2]


static func decode(code:Variant) -> Array:
	if typeof(code)!=TYPE_INT or code<OFFSET or code>=END:
		return []
	var radix := TEN_BASE if code>=TEN else NINE_BASE if code>=NINE else EXT_BASE if code>=EXTRA else BASE
	var v:int = code - (TEN if code>=TEN else NINE if code>=NINE else EXTRA if code>=EXTRA else OFFSET)
	if v>=radix*radix*radix:return []
	var ids := [v/(radix*radix), (v/radix)%radix, v%radix]
	# Reject aliases such as a pre-existing team sent in a newer band.
	return ids if encode(ids)==code else []


static func legal(code:Variant) -> bool:
	return R.network_slot(code)>=0 or not decode(code).is_empty()


# Audio can receive either a single network ID or a complete team code.
# Room format is always explicit, never inferred from this helper.
static func lead(code:Variant) -> int:
	var ids := decode(code)
	if not ids.is_empty():
		return R.network_id(ids.front())
	return code if R.network_slot(code)>=0 else -1


static func valid_pair(pair:Variant, mode:Variant) -> bool:
	if not pair is Array or pair.size()!=2 or typeof(mode)!=TYPE_INT:
		return false
	if mode==TEAM:
		return valid(pair[0]) and valid(pair[1])
	if mode!=SINGLE:
		return false
	for side in pair:
		if not side is Array or side.size()!=1 or not R.valid_slot(side[0]):
			return false
	return true


static func lineup(codes:Variant, mode:Variant) -> Array:
	if not codes is Array or codes.size()!=2 or typeof(mode)!=TYPE_INT:
		return []
	var pair := []
	for code in codes:
		pair.append(decode(code) if mode==TEAM else [R.network_slot(code)])
	return pair if valid_pair(pair,mode) else []


static func codes(pair:Variant,mode:Variant) -> Array:
	if not valid_pair(pair,mode):
		return []
	if mode==TEAM:
		return [encode(pair[0]),encode(pair[1])]
	return [R.network_id(pair[0][0]),R.network_id(pair[1][0])]

func _init(pair:Array, match_clock:Clock=null):
	clock = match_clock if match_clock else Clock.new()
	if not clock.enabled:clock.start()
	teams=pair.duplicate(true)
	for i in 2:
		for id in teams[i]:
			rows[i].append({slot=id,hp=F.BASE_HEALTH,max_hp=F.BASE_HEALTH,kills=0,
					time_wins=0,damage=0,skills={},perfect=0,chain=0,best=0})


func current(i:int) -> Dictionary:
	return rows[i][mini(TEAM-1,cursor[i])]


func observe(d, follow_through:=false) -> void:
	# The remaining contacts still count toward the combo shown in the HUD.
	# They have zero actual damage and cannot spend a tick of the round timer.
	for i in 2:
		current(i).hp=d.players[i].health
	for e in d.impacts:
		var r:=current(e.source)
		if e.get("perfect",false):
			current(1-e.source).perfect+=1
		var dealt:int=e.get("actual_damage",0)
		r.damage+=dealt
		r.skills[e.move]=int(r.skills.get(e.move,0))+dealt
		if not e.blocked and (dealt>0 or follow_through):
			r.chain=r.chain+1 if e.get("continued",false) else 1
			r.best=maxi(r.best,r.chain)
		if dealt>0 and not d.players[1-e.source].health:
			finish_move=e.move


static func recovered_hp(hp:int, ceiling:int) -> int:
	# Nearest whole HP. The only possible remainders are 0, .2, .4, .6, .8.
	return clampi(hp + (ceiling - hp + 2) / 5, 0, ceiling)


static func _carry(winner:F, next:F, seat:int) -> void:
	next.max_health=winner.max_health
	next.health=recovered_hp(winner.health,winner.max_health)
	next.energy=winner.energy
	next.sword_intent=winner.sword_intent
	next.intent_ttl=winner.intent_ttl
	if winner.kind==7:
		# Preserve the original tenths, not the rounded HUD percentage.
		F.Moves.RULES.shenbaiye.inherit_intent(next,winner.umbrella)
	if winner.works:
		next.works.inherit_companion(next,seat,winner.works)


func settle(d) -> void:
	if d.result=="" or cursor.max()>=TEAM or ready>0:
		return
	ended=d.result
	var tied:=ended=="DRAW"
	outcome=("time_draw" if tied else "time") if timed else ("double_ko" if tied else "ko")
	bouts.append({result=ended,reason=outcome,move=finish_move,
			order=cursor.duplicate(),hp=[d.players[0].health,d.players[1].health]})
	var retired := [false,false]
	for i in 2:
		var row:=current(i)
		row.hp=d.players[i].health
		row.max_hp=d.players[i].max_health
		retired[i]=tied or ended=="P%d WINS"%[2-i]
		if retired[i]:
			cursor[i]+=1
		elif timed:
			row.time_wins+=1
		elif d.players[1-i].health<=0:
			row.kills+=1
	if cursor.max()>=TEAM:
		d.result="DRAW" if cursor.min()==TEAM else "P1 WINS" if cursor[1]==TEAM else "P2 WINS"
		return

	# Keep the match clock monotonic for lockstep. Clear only the bout timeline.
	d.result=""
	d.pending_result=""
	d.ko_slow_clock=0
	d.finisher_side=-1
	d.finisher_left=0
	d.cinematic={}
	d.ultimate_event=0
	d.filmed_event=-1
	d.ultimate_event_player=-1
	d.cast_age=0
	d.finisher_lead=0
	d.proof_tick=-1
	d.proof_side=-1
	d.proof_success=false
	d.freeze=0
	d.guard_held=[false,false]
	d.guard_step_side=-1
	d.wolves=[{},{}]
	d.impacts.clear()
	d.matrix_pre.clear()
	serial+=1
	ready=Clock.paired(current(0).slot,current(1).slot) if tied else READY
	remaining=LIMIT
	finish_move=0
	for i in 2:
		var r:=current(i)
		var width:int=d.players[i].right_wall+32
		var p:=F.new(width/4*(1+2*i))
		p.select(R.KINDS[r.slot],r.slot==R.SPIRIT_SLOT)
		p.right_wall=width-32
		p.face=1-2*i
		p.energy=0
		# New objects discard contact, inputs, flight, cooldowns and temporary locks.
		if not retired[i]:
			_carry(d.players[i],p,i)
		r.hp=p.health
		r.max_hp=p.max_health
		r.chain=0
		d.players[i]=p
		d.poses[i]=d.motion_for(p)
		if d.poses[i]!=null:
			d.poses[i].advance(p)
