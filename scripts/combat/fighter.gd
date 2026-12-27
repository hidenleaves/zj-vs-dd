extends "res://scripts/motion.gd"

const Cancel=preload("res://scripts/combat/cancel_rules.gd")
const Moves = preload("res://scripts/combat/moves.gd")
enum State { FREE, DASH, GUARD, ATTACK, STUN, BLOCK, KO, DOWN, RISE }
var kind := 0
var moves := Moves.profile(0)
var fallen := false
var air_used := false
var drop_held := false
var juggled := false

var spirit := false
var confirmed := false
var action_serial := 0
var versus_flow:=false
var flow:Dictionary={}
var control_history := {}
var break_held := false
var break_requested := false
var break_left := 0
var break_stagger := false
var break_at := -100
var break_origin := Vector2i.ZERO
var guard_behind := 0
var spear_counter := false
var umbrella := {}
const Mechanisms=preload("res://scripts/characters/moqianji/works.gd")
var works:Mechanisms
var rig:Dictionary={}
var aim_x := 0
var aim_y := 0
var wave_parried := false
var flying_sword := false
const GUARD_RANGED := 12
const GUARD_STEP_LEFT := 13
const GUARD_STEP_RIGHT := 14
const SWORD_CHORD_FRAMES := 3
const SWORD_BUFFER_FRAMES := 7
var sword_mark := Vector2i.ZERO

func sky_tip() -> int:
	return Moves.RULES.qingya.sky_tip(age, moves)

var summon_x := 0
var summon_y := 0
var tracking := false
var kick_origin := 0
var kick_origin_y := 0
var summon_age := 0
var raised_casts := false

# Ordinary one-way stages use the caster's layer. Scripted encounters
# keep their authored zero-height anchors.
func cast_y() -> int:
	return y if raised_casts else 0

func select(id: int, use_spirit := false) -> void:
	clear_parry()
	break_held=false
	break_requested=false
	break_left=0
	break_stagger=false
	break_at=-100
	break_origin=Vector2i.ZERO
	guard_behind=0
	action_serial=0
	flow.clear()
	versus_flow=false
	control_history.clear()
	fan.clear()
	kind = id
	spirit = use_spirit and id == 0
	moves = Moves.profile(id,spirit)
	umbrella.clear()
	rig.clear()
	works=Mechanisms.new() if kind==8 else null
	if kind == 7: Moves.RULES.shenbaiye.reset(self)

var state := State.FREE
var face := 1:
	set(value):
		face = value
		visual_facing = value
var visual_facing := 1
const BASE_HEALTH := 100
var max_health := BASE_HEALTH
var health := max_health
# At zero HP the victim stays in hit/block reaction until the lethal cast recovers.
var ko_held := false
var energy := 50
var move := 0
var age := 0
var lock := 0
var recoil_speed := 6
var recoil := 0
var hits := 0
var last_hit := 0
var dealt := 0
var contact := false
var command := 0
var ttl := 0
var guard_window := 0
# Inclusive playable ticks. Hitstop cannot consume either window.
const PARRY_GAP := 30
const PARRY_RANGE := 72
const PARRY_STUN := 24
var parry_until := -1
var re_guard_until := -1
var ink := {}
var ink_cooldown := 0
var rush_cooldown := 0
# Only integer flight data is shared by peers. The return curve is visual.
const FAN_RETURN_TICKS := 32
const FAN_RADIUS := 11
const FAN_LOST_TICKS := 180 # Three seconds of playable time at 60 Hz.
var fan := {}

func resolve_fan_contact() -> void:
	Moves.RULES.xuanyi.resolve_fan_contact(self)


func fan_visible_in_flight() -> bool:
	return Moves.RULES.xuanyi.fan_visible_in_flight(self)


func _advance_fan() -> void:
	Moves.RULES.xuanyi._advance_fan(self)

var sword_intent := 0
var intent_ttl := 0
var cast_intent := 0

func can_ranged() -> bool:
	if works: return not works.passive and works.bird.can_order()
	if kind == 7: return Moves.RULES.shenbaiye.can_start(self,8)
	return spirit \
		or (kind in [2, 4, 5, 6] and rush_cooldown == 0 and fan.is_empty()) \
		or (kind == 3 and (ink_cooldown == 0 or (not ink.is_empty() and not ink.swapped)))

func ink_box() -> Rect2i:
	return Moves.RULES.yanqiu.ink_box(ink, moves)


const PERFECT_GUARD_FRAMES := 6
const KO_FALL_FRAMES := 30

func perfect_guard_frames() -> int:
	return PERFECT_GUARD_FRAMES * 3 / 2 if kind==7 and umbrella.phase==0 else PERFECT_GUARD_FRAMES

func _stride(axis: int) -> int:
	if kind!=7 or umbrella.phase!=2 or (not dash and not axis): return super._stride(axis)
	# 3.75 px walk and 12.5 px dash, deterministic on a whole-pixel grid.
	umbrella.walk=(umbrella.walk+1)%4
	if dash: return direction * (12+int(umbrella.walk%2))
	return axis * (3+int(umbrella.walk!=0))

func buffer(input: Dictionary) -> void:
	if works and works.buffer(input):
		command=0
		ttl=0
		return
	if kind==7 and Moves.RULES.shenbaiye.changing(self):return
	if input.get("skill", false) or (input.get("attack", false) and (fan.is_empty() or input.get("ultimate", false))):
		command = 5 if input.get("ultimate",false) else 4 if input.get("skill", false) else 1
		ttl = 7
		if versus_flow and command in [4,5] and spirit and state==State.ATTACK and move==2 and confirmed:
			# The fox caster's retreat has eight steps between contact and the link.
			ttl=maxi(ttl,Cancel.interval(self,moves[move]).x-age)
		if command==1 and state==State.ATTACK and moves[move].link:
			var window: int = moves[move].start + moves[move].active
			if kind==7:window=moves[move].link_start
			if spirit and move in [2,3]:
				window = 14 if move==2 else 17
			if kind in [2,8]:
				ttl = maxi(ttl,int(moves[move].end)-age+3)
			else:
				ttl = maxi(ttl,window-age+1)
	elif kind in [5,6] and input.get("ranged",false) and (input.get("guard",false) or state == State.GUARD) and rush_cooldown < SWORD_BUFFER_FRAMES:
		# A release on the ranged press still belongs to the guard stance.
		command = GUARD_RANGED
		ttl = SWORD_BUFFER_FRAMES
	elif can_ranged() and input.get("ranged",false):
		command = 8
		ttl = 7

	# Both variants share startup. Accept the second key without restarting it.
	if kind == 5 and input.get("guard",false) and not input.get("skill",false):
		if command == 8 and ttl >= 7 - SWORD_CHORD_FRAMES:
			command = GUARD_RANGED
		if state == State.ATTACK and move == 8 and age <= SWORD_CHORD_FRAMES:
			flying_sword = true

	if state==State.ATTACK and move==6 and command!=0:
		ttl=mini(ttl,4)

func clear_parry() -> void:
	parry_until = -1
	re_guard_until = -1


func can_guard_step(now: int) -> bool:
	if kind==7 and Moves.RULES.shenbaiye.changing(self):return false
	# Only the first close perfect block leaves a live parry streak.
	# Motion.step decrements the ordinary dash cooldown before checking it.
	return state == State.BLOCK and lock > 0 and parry_until >= now \
		and grounded and health > 0 and dash == 0 and cooldown <= 1


func buffer_guard_step(input: Dictionary, now: int) -> void:
	if command != 0 or not can_guard_step(now):
		return
	# Hit stop retains both the tap and the direction, including a released stick.
	var axis := int(input.get("axis", 0))
	if not axis:
		axis = face
	command = GUARD_STEP_LEFT if axis < 0 else GUARD_STEP_RIGHT
	ttl = 1


func consume_guard_step(input: Dictionary, now: int) -> bool:
	if command != GUARD_STEP_LEFT and command != GUARD_STEP_RIGHT:
		return false
	var axis := -1 if command == GUARD_STEP_LEFT else 1
	command = 0
	ttl = 0
	if not can_guard_step(now):
		return false
	# Trade the second-parry interrupt for positioning. Normal dash rules
	# still apply, including vulnerability to melee and platform edges.
	clear_parry()
	lock = 0
	state = State.FREE
	input.axis = axis
	input.burst = true
	input.jump = false
	input.guard = false
	return true


func interrupt_basic() -> void:
	# A riposte interrupts the attack without a second damage or meter event.
	clear_parry()
	state = State.STUN
	lock = PARRY_STUN
	recoil = 0
	command = 0
	ttl = 0
	confirmed = false
	guard_window = 0
	moving = false


func begin(id: int) -> void:
	# Repair is not an attack. Damage may change the fighter state without resetting the bird.
	if id==8 and works and works.bird.state==Mechanisms.Bird.BROKEN:
		clear_parry()
		command=0
		ttl=0
		guard_window=0
		works.order=0
		works.bird.refit()
		return
	if kind==7 and not Moves.RULES.shenbaiye.can_start(self,id):return
	if not fan.is_empty() and id in [1, 2, 3, 6]:
		return
	clear_parry()
	state = State.ATTACK
	action_serial += 1
	flow.clear()
	move = id
	wave_parried = false
	flying_sword = kind == 5 and id == 8 and command == GUARD_RANGED
	var connected := confirmed
	confirmed = false
	cast_intent = 0
	Moves.rules_for(kind, spirit).on_begin(self, id, connected)
	age = 1
	contact = false
	hits = 0
	dealt = 0
	last_hit = 0
	ttl = 0
	command = 0
	if id == 6:
		air_used = true
	if kind == 7:return
	if id == 5:
		if kind == 4:
			fan.clear()
		energy -= 100
	if id == 4:
		energy -= 50
	if kind in [2, 4, 5, 6, 8] and id == 8:
		rush_cooldown = int(moves[8].cooldown)

func advance(input: Dictionary, toward: int, platforms: Array = []) -> void:
	# Consume the edge even during hit/recovery frames. Never carry it across landing.
	var dropping := bool(input.get("drop",false)) and not drop_held and state == State.FREE
	drop_held = bool(input.get("drop",false))
	visual_facing = face
	if kind == 4:
		_advance_fan()
	if kind == 5 and sword_intent > 0:
		intent_ttl -= 1
		if intent_ttl <= 0:
			sword_intent = 0
	ink_cooldown = maxi(0,ink_cooldown-1)
	if not ink.is_empty():
		ink.age += 1
		if ink.age == ink.again:
			ink.strike = ink.age
			ink.hit = false
		if ink.age > int(ink.expiry):
			ink.clear()
			if command == 8: command = 0
	var was_guard := state==State.GUARD
	if kind==7 and health>0:Moves.RULES.shenbaiye.tick(self)
	if health==0 and not ko_held and state not in [State.KO,State.DOWN]:
		_enter_ko()
	if grounded:
		air_used = false
		juggled = false
	if health == 0 and state == State.DOWN:
		return
	if state in [State.DOWN,State.RISE]:
		lock -= 1
		if lock <= 0:
			state = State.RISE if state == State.DOWN else State.FREE
			lock = 5 if kind == 2 else 10
		return
	if state==State.KO:
		var shift:=clampi(recoil,-6,6)
		x=clampi(x+shift,32,right_wall)
		recoil-=shift
		if not grounded:
			step(0,false,false,face,platforms)
		lock=maxi(0,lock-1)
		if lock==0 and grounded:
			state=State.DOWN
			lock=8
		return
	if state == State.ATTACK:
		age += 1
		var spec: Dictionary = moves[move]
		if contact and not wave_parried and hits < spec.get("hits",1) and age-last_hit >= spec.get("interval",1):
			contact = false
		Moves.rules_for(kind, spirit).on_attack(self, spec)
		# A confirmed launcher may transition to its follow-up during this tick.
		spec = moves[move]
		if Cancel.consume(self,spec):
			pass
		elif kind==2 and spec.link and command==1 \
				and age >= int(spec.get("link_start",spec.end+1)) \
				and age <= int(spec.get("link_end",spec.end+1)):
			begin(spec.link)
		elif kind == 4 and move == 8 and not fan.is_empty() and command == 5 and energy == 100 and grounded:
			# A successful ultimate may recall the fan even during throw recovery.
			begin(5)
		elif age > spec.end:
			state = State.FREE
		elif spirit and move in [2,3]:
			var earliest := 14 if move==2 else 17
			if (confirmed or not contact) and command==1 and age>=earliest and age<=earliest+5:
				begin(spec.link)
		elif (not spirit or confirmed or not contact) and spec.link \
				and age >= int(spec.get("link_start",spec.start+spec.active)) \
				and age <= int(spec.get("link_end",spec.start+7)):
			if command == 1:
				begin(spec.link)
			elif not versus_flow and confirmed and command == 4 and (kind == 7 or energy >= 50) and (kind != 3 or move == 2):
				begin(4)
	elif state in [State.STUN, State.BLOCK]:
		var shift := clampi(recoil,-recoil_speed,recoil_speed)
		x = clampi(x+shift,32,right_wall)
		recoil -= shift
		lock -= 1
		if ko_held:
			lock = maxi(1, lock)
		elif lock <= 0 and (not fallen or grounded):
			state = State.DOWN if fallen else State.FREE
			lock = 8 if kind == 2 else 18
			fallen = false
	elif state == State.GUARD:
		if (command == GUARD_RANGED and can_ranged()) or not input.get("guard",false):
			state = State.FREE
			guard_window = 0
	elif state == State.DASH and not dash:
		state = State.FREE
	if kind==7 and state in [State.FREE, State.GUARD] and Moves.RULES.shenbaiye.hold_shift(self):
		step(0,false,false,face,platforms)
		return
	var repairing := works != null and works.repairing()
	if state == State.FREE and not repairing:
		face = toward
		if grounded:
			if command == GUARD_RANGED and can_ranged():
				guard_window = 0
				begin(8)
			elif input.get("guard",false) and fan.is_empty():
				if not was_guard and input.get("guard_pressed",false):
					guard_window=perfect_guard_frames()
				state = State.GUARD
			elif kind==7 and command in [1,4,5,8]:
				begin(command)
			elif command == 5 and energy == 100:
				begin(5)
			elif (command == 8 and can_ranged()) or command == 1 or (command == 4 and energy >= 50):
				begin(command)
		elif command == 1 and not air_used:
			begin(6)
	# A refit starts in begin(8) above. Allow the axis on that same tick,
	# but keep jump, dash and platform drop gated until the bird is ready.
	var can_walk := state == State.FREE
	var free := can_walk and not (works and works.repairing())
	rush_cooldown = maxi(0, rush_cooldown - 1)
	var before_step_x := x
	step(input.get("axis",0) if can_walk else 0, free and input.get("jump",false),
		free and input.get("burst",false), face, platforms, free and dropping)
	if dash:
		state = State.DASH
	if state == State.DASH:
		visual_facing = direction
	elif state == State.FREE and moving and x != before_step_x:
		visual_facing = 1 if x > before_step_x else -1
	if state==State.GUARD and was_guard and not input.get("guard_pressed",false):
		guard_window=maxi(0,guard_window-1)
	ttl = maxi(0, ttl-1)
	if ttl == 0:
		command = 0

func hurt() -> Rect2i:
	if break_left>0:return Rect2i()
	if kind==6 and state==State.ATTACK and move==8 and spear_counter and age in range(2,8):
		return Rect2i()
	if state in [State.KO,State.DOWN,State.RISE] or (juggled and not grounded):
		return Rect2i()
	return Rect2i(x-17, y-56, 34, 56)

func strike() -> Rect2i:
	if state != State.ATTACK or wave_parried:
		return Rect2i()
	var spec: Dictionary = moves[move]
	var active: int = Moves.RULES.qingya.BLADE_FRAMES if flying_sword and move == 8 else int(spec.active)
	if age < spec.start or age >= spec.start + active:
		return Rect2i()
	return Moves.rules_for(kind, spirit).strike(self, spec)

func receive(spec: Dictionary, side: int, blocked: bool, perfect_block := false, ultimate := false) -> void:
	if break_left>0:return
	break_stagger=false
	if state in [State.KO,State.DOWN,State.RISE]:
		return
	clear_parry()
	if not blocked:
		ink.clear()
		if kind == 5:
			sword_intent = 0
			intent_ttl = 0
	# A fatal ultimate must break startup armor so its target cannot attack at zero HP.
	if not (ultimate and health <= spec.damage) and not spec.get("silk",false) and not spec.get("pull",false) and not spec.get("wave",false) and kind==2 and state==State.ATTACK and move in [1,2,3] \
			and moves[move].get("armor",false) and move == 3 and age < moves[move].start:
		dash=0
		moving=false
		recoil=0
		if not blocked:
			health=maxi(0,health-spec.damage)
			energy=mini(100,energy+int(spec.get("victim_meter",5)))
			if health==0:
				_enter_ko()
		return
	dash = 0
	moving = false
	guard_window = 0
	command=0
	ttl=0
	state = State.BLOCK if blocked else State.STUN
	lock = (6 if perfect_block else 9) if blocked else spec.stun
	if kind == 2 and not blocked and not spec.get("fixed_stun", false) and not spec.get("wave",false):
		# Leave enough time for multi-hit intervals and full knockback.
		var recovery := ceili(lock * 0.90)
		if not spec.get("link", 0):
			recovery = mini(21, recovery)
		lock = mini(lock, maxi(recovery, maxi(spec.get("interval", 0) + 1, ceili(absf(spec.push) / 6.0))))
	recoil = 0 if perfect_block else side * (6 if blocked else spec.push)
	recoil_speed = 6
	if spec.get("wave",false):
		if blocked:
			if not perfect_block: lock = spec.get("block_lock",lock)
			recoil = side * (spec.perfect_push if perfect_block else spec.guard_push)
		recoil_speed = ceili(absf(recoil)/maxi(1,lock))
		if not blocked and spec.has("launch"):
			vy = spec.launch
			grounded = false
	if spec.get("pull",false):
		recoil = 0
	if not blocked:
		if spec.get("pull",false):
			juggled = false
			vy = 0
		elif not grounded:
			juggled = true
		elif spec.has("launch"):
			vy = spec.launch
			grounded = false
		fallen = spec.get("knockdown",false) or spec.has("launch") or juggled
		if health > 0:
			health = maxi(0,health-spec.damage)
			if kind!=7:energy = mini(100,energy+int(spec.get("victim_meter",5)))
	elif not perfect_block:
		var guarded_damage:=maxi(1,ceili(float(spec.damage)*0.1))
		health=maxi(0,health-guarded_damage)
	if kind==7 and (blocked or spec.damage>0):
		Moves.RULES.shenbaiye.on_defense(self,blocked and perfect_block)
	if health == 0:
		if ultimate:
			ko_held = true
			fallen = false
		else:
			_enter_ko()

func _enter_ko() -> void:
	ko_held=false
	state=State.KO
	lock=KO_FALL_FRAMES
	fallen=true
	dash=0
	moving=false
	guard_window=0
	command=0
	ttl=0
