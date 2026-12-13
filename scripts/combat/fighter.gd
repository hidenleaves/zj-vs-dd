extends "res://scripts/motion.gd"

const Moves = preload("res://scripts/combat/moves.gd")
enum State { FREE, DASH, GUARD, ATTACK, STUN, BLOCK, KO, DOWN, RISE }
var kind := 0
var moves := Moves.profile(0)
var fallen := false
var air_used := false
var juggled := false

func select(id: int) -> void:
	kind = id
	moves = Moves.profile(id)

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
var contact := false
var command := 0
var ttl := 0

func buffer(input: Dictionary) -> void:
	if input.get("skill", false) or input.get("attack", false):
		command = 5 if input.get("ultimate",false) else 4 if input.get("skill", false) else 1
		ttl = 7

func begin(id: int) -> void:
	state = State.ATTACK
	move = id
	age = 1
	contact = false
	hits = 0
	last_hit = 0
	ttl = 0
	command = 0
	if id == 6:
		air_used = true
	if id == 5:
		energy -= 100
	if id == 4:
		energy -= 50

func advance(input: Dictionary, toward: int) -> void:
	if y == 0:
		air_used = false
		juggled = false
	if state in [State.DOWN,State.RISE]:
		lock -= 1
		if lock <= 0:
			state = State.RISE if state == State.DOWN else State.FREE
			lock = 10
		return
	if state == State.ATTACK:
		age += 1
		var spec: Dictionary = moves[move]
		if contact and hits < spec.get("hits",1) and age-last_hit >= spec.get("interval",1):
			contact = false
		if age > spec.end:
			state = State.FREE
		elif contact and spec.link and age >= spec.start + spec.active and age <= spec.start + 7:
			if command == 1:
				begin(spec.link)
			elif command == 4 and energy >= 50:
				begin(4)
	elif state in [State.STUN, State.BLOCK]:
		var shift := clampi(recoil,-6,6)
		x = clampi(x+shift,32,608)
		recoil -= shift
		lock -= 1
		if lock <= 0 and (not fallen or y == 0):
			state = State.DOWN if fallen else State.FREE
			lock = 18
			fallen = false
	elif state == State.GUARD or (state == State.DASH and not dash):
		state = State.FREE
	if state == State.FREE:
		face = toward
		if y == 0:
			if input.get("guard",false):
				state = State.GUARD
			elif command == 5 and energy == 100:
				begin(5)
			elif command == 1 or (command == 4 and energy >= 50):
				begin(command)
		elif command == 1 and not air_used:
			begin(6)
	var free := state == State.FREE
	step(input.get("axis",0) if free else 0, free and input.get("jump",false),
		free and input.get("burst",false), face)
	if dash:
		state = State.DASH
	ttl = maxi(0, ttl-1)
	if ttl == 0:
		command = 0

func hurt() -> Rect2i:
	if state in [State.DOWN,State.RISE] or (juggled and y < 0):
		return Rect2i()
	return Rect2i(x-17, y-56, 34, 56)

func strike() -> Rect2i:
	if state != State.ATTACK:
		return Rect2i()
	var spec: Dictionary = moves[move]
	if age < spec.start or age >= spec.start + spec.active:
		return Rect2i()
	return Rect2i(x if face > 0 else x-spec.reach, y-49, spec.reach, 64 if move == 6 else 37)

func receive(spec: Dictionary, side: int, blocked: bool) -> void:
	dash = 0
	moving = false
	state = State.BLOCK if blocked else State.STUN
	lock = 9 if blocked else spec.stun
	recoil = side * (6 if blocked else spec.push)
	if not blocked:
		if y < 0:
			juggled = true
		elif spec.has("launch"):
			vy = spec.launch
		fallen = spec.get("knockdown",false) or spec.has("launch") or juggled
		health = maxi(0,health-spec.damage)
		energy = mini(100,energy+5)
		if health == 0:
			state = State.KO
