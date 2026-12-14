extends "res://scripts/motion.gd"

const Moves = preload("res://scripts/combat/moves.gd")
enum State { FREE, DASH, GUARD, ATTACK, STUN, BLOCK, KO, DOWN, RISE }
var kind := 0
var moves := Moves.profile(0)
var fallen := false
var air_used := false
var juggled := false

var spirit := false
var confirmed := false
var aim_x := 0
var aim_y := 0
var summon_x := 0
var tracking := false
var kick_origin := 0
var summon_age := 0

func select(id: int, use_spirit := false) -> void:
	kind = id
	spirit = use_spirit and id == 0
	moves = Moves.profile(id,spirit)

var state := State.FREE
var face := 1
var health := 100
var energy := 50
var move := 0
var age := 0
var lock := 0
var recoil := 0
var hits := 0
var last_hit := 0
var dealt := 0
var contact := false
var command := 0
var ttl := 0
var guard_window := 0
var ink := {}
var ink_cooldown := 0

func can_ranged() -> bool:
	return spirit or kind == 2 or (kind == 3 and (ink_cooldown == 0 or (not ink.is_empty() and not ink.swapped)))

func ink_box() -> Rect2i:
	if ink.is_empty() or ink.hit or ink.age < ink.strike or ink.age >= ink.strike + moves[8].active:
		return Rect2i()
	var width: int = moves[8].reach
	return Rect2i(ink.x if ink.face > 0 else ink.x-width,-36,width,10)


const PERFECT_GUARD_FRAMES := 6
const KO_FALL_FRAMES := 30

func buffer(input: Dictionary) -> void:
	if input.get("skill", false) or input.get("attack", false):
		command = 5 if input.get("ultimate",false) else 4 if input.get("skill", false) else 1
		ttl = 7
		if command==1 and state==State.ATTACK and moves[move].link:
			var window: int = moves[move].start + moves[move].active
			if spirit and move in [2,3]:
				window = 14 if move==2 else 17
			if kind==2:
				ttl = maxi(ttl,int(moves[move].end)-age+3)
			else:
				ttl = maxi(ttl,window-age+1)
	elif can_ranged() and input.get("ranged",false):
		command = 8
		ttl = 7

func begin(id: int) -> void:
	state = State.ATTACK
	move = id
	var connected := confirmed
	confirmed = false
	if spirit and id==3:
		summon_x = aim_x if absi(aim_x-x)<=150 and (aim_x-x)*face>=0 else clampi(x+face*106,32,608)
	if spirit and id==7:
		tracking = connected and aim_y<0
		kick_origin = x
		summon_age = age-1
		if tracking:
			face = 1 if aim_x>=x else -1
	age = 1
	contact = false
	hits = 0
	dealt = 0
	last_hit = 0
	ttl = 0
	command = 0
	if kind == 3 and id == 8:
		if ink.is_empty():
			ink = {x=x,face=face,age=1,hit=false,swapped=false,strike=moves[8].start,again=0,expiry=moves[8].cooldown}
			ink_cooldown = moves[8].cooldown
		else:
			var destination: int = ink.x
			ink.x = x
			ink.face = face
			x = destination
			face = 1 if aim_x >= x else -1
			ink.swapped = true
			# Early exchange accelerates the first sweep. Never stack both hits.
			if ink.age <= ink.strike:
				ink.strike = ink.age
				ink.again = ink.age + 8
			else:
				# Once the base sweep is spent, exchange adds one delayed echo only.
				ink.strike = ink.age + 8
				ink.again = ink.strike
				ink.hit = false
			# A last-frame exchange may finish its one echo after the base window.
			ink.expiry = maxi(int(ink.expiry),int(ink.again) + 1)
	if id == 6:
		air_used = true
	if id == 5:
		energy -= 100
	if id == 4:
		energy -= 50

func advance(input: Dictionary, toward: int, platforms: Array = []) -> void:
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
	if health==0 and state not in [State.KO,State.DOWN]:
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
		x=clampi(x+shift,32,608)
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
		if contact and hits < spec.get("hits",1) and age-last_hit >= spec.get("interval",1):
			contact = false
		if kind == 3 and move == 4 and age <= spec.start:
			x = clampi(x + face * clampi((aim_x-x)*face-40,0,8),32,608)
		if kind==1 and move==4:
			if confirmed:
				begin(9)
				vy=-11
				grounded=false
				spec=moves[9]
			elif not contact and age<=15:
				x=clampi(x+face*mini(12,maxi(0,(aim_x-x)*face-40)),32,608)
				y=-roundi(9*sin(PI*(age-1)/15.0))
				vy=0
				grounded=false
		if kind==1 and move in [1,2,3,7] and age<=moves[move].start:
			x=clampi(x+face*mini(4,maxi(0,(aim_x-x)*face-40)),32,608)
		if spirit and move==2 and confirmed and age>=8 and age<=13:
			x = clampi(x-face*[5,9,13,13,9,5][age-8],32,608)
		if spirit and move==7 and not tracking and age<=15:
			var t := (age-1)/14.0
			x = clampi(kick_origin+face*roundi(80*t*t*(3-2*t)),32,608)
			y = -roundi(22.0*4*t*(1-t))
			vy = 0
			grounded=false
		elif spirit and move==7 and age<=8:
			var t := clampf((age-1)/6.0,0,1)
			var ease := t*t*(3-2*t)
			x = clampi(roundi(lerpf(kick_origin,aim_x-face*42,ease)),32,608)
			y = mini(0,roundi(aim_y*ease))
			vy = 0
			grounded=false
		if kind==2 and spec.link and command==1 \
				and age >= int(spec.get("link_start",spec.end+1)) \
				and age <= int(spec.get("link_end",spec.end+1)):
			begin(spec.link)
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
			elif contact and command == 4 and energy >= 50 and (kind != 3 or move == 2):
				begin(4)
	elif state in [State.STUN, State.BLOCK]:
		var shift := clampi(recoil,-6,6)
		x = clampi(x+shift,32,608)
		recoil -= shift
		lock -= 1
		if lock <= 0 and (not fallen or grounded):
			state = State.DOWN if fallen else State.FREE
			lock = 8 if kind == 2 else 18
			fallen = false
	elif state == State.GUARD:
		if not input.get("guard",false):
			state = State.FREE
			guard_window = 0
	elif state == State.DASH and not dash:
		state = State.FREE
	if state == State.FREE:
		face = toward
		if grounded:
			if input.get("guard",false):
				if not was_guard and input.get("guard_pressed",false):
					guard_window=PERFECT_GUARD_FRAMES
				state = State.GUARD
			elif command == 5 and energy == 100:
				begin(5)
			elif (command == 8 and can_ranged()) or command == 1 or (command == 4 and energy >= 50):
				begin(command)
		elif command == 1 and not air_used:
			begin(6)
	var free := state == State.FREE
	step(input.get("axis",0) if free else 0, free and input.get("jump",false),
		free and input.get("burst",false), face, platforms)
	if dash:
		state = State.DASH
	if state==State.GUARD and was_guard and not input.get("guard_pressed",false):
		guard_window=maxi(0,guard_window-1)
	ttl = maxi(0, ttl-1)
	if ttl == 0:
		command = 0

func hurt() -> Rect2i:
	if state in [State.KO,State.DOWN,State.RISE] or (juggled and not grounded):
		return Rect2i()
	return Rect2i(x-17, y-56, 34, 56)

func strike() -> Rect2i:
	if state != State.ATTACK:
		return Rect2i()
	var spec: Dictionary = moves[move]
	if age < spec.start or age >= spec.start + spec.active:
		return Rect2i()
	# An exchange is resolved by the ink echo, not a second body attack.
	if kind == 3 and move == 8 and not ink.is_empty() and ink.swapped:
		return Rect2i()
	if kind == 3 and move == 5 and age >= spec.start + 3 and not confirmed:
		return Rect2i()
	if spirit and move==4: return Rect2i()
	if kind == 2 and move == 8:
		if contact: return Rect2i()
		var distance: int = 24 + (age - spec.start) * 16
		return Rect2i(x + face * distance - 17, y - 47, 35, 20)
	if kind == 2 and move == 5:
		if contact: return Rect2i()
		var distance: int = 40 + (age - spec.start) * 25
		return Rect2i(x + face * distance - 30, y - 70, 60, 70)
	if kind==1 and move==5:
		return Rect2i(x+face*(29+(age-61)*22)-29,y-61,58,58)
	if kind==1 and move in [4,9]:
		return Rect2i(x if face>0 else x-54,y-58,54,55)
	if kind==1 and move==3:
		return Rect2i(x if face>0 else x-spec.reach,y-60,spec.reach,57)
	if spirit and move==3:
		return Rect2i(summon_x-42,-132,84,132)
	if spirit and move==5:
		return Rect2i(x if face>0 else x-spec.reach,-108,spec.reach,108)
	if spirit and move==8:
		return Rect2i(x+14 if face>0 else x-spec.reach,-51,spec.reach-14,10)
	return Rect2i(x if face > 0 else x-spec.reach, y-49, spec.reach, 64 if move == 6 else 37)

func receive(spec: Dictionary, side: int, blocked: bool, perfect_block := false) -> void:
	if state in [State.KO,State.DOWN,State.RISE]:
		return
	if not blocked:
		ink.clear()
	if kind==2 and state==State.ATTACK and move in [1,2,3] \
			and moves[move].get("armor",false) and (hits>0 or move>1):
		dash=0
		moving=false
		recoil=0
		if not blocked:
			health=maxi(0,health-spec.damage)
			energy=mini(100,energy+5)
			if health==0:
				_enter_ko()
		return
	dash = 0
	moving = false
	guard_window = 0
	state = State.BLOCK if blocked else State.STUN
	lock = (6 if perfect_block else 9) if blocked else spec.stun
	if kind == 2 and not blocked:
		# Leave enough time for multi-hit intervals and full knockback.
		var recovery := ceili(lock * 0.65)
		if not spec.get("link", 0):
			recovery = mini(14, recovery)
		lock = mini(lock, maxi(recovery, maxi(spec.get("interval", 0) + 1, ceili(absf(spec.push) / 6.0))))
	recoil = 0 if perfect_block else side * (6 if blocked else spec.push)
	if not blocked:
		if not grounded:
			juggled = true
		elif spec.has("launch"):
			vy = spec.launch
			grounded = false
		fallen = spec.get("knockdown",false) or spec.has("launch") or juggled
		health = maxi(0,health-spec.damage)
		energy = mini(100,energy+5)
		if health == 0:
			_enter_ko()
	elif not perfect_block:
		var guarded_damage:=maxi(1,ceili(float(spec.damage)*0.1))
		health=maxi(0,health-guarded_damage)
		if health==0:
			_enter_ko()

func _enter_ko() -> void:
	state=State.KO
	lock=KO_FALL_FRAMES
	fallen=true
	dash=0
	moving=false
	guard_window=0
	command=0
	ttl=0
