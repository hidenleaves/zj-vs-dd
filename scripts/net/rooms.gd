extends RefCounted
## Room registry for the dedicated server. It owns seats, room codes and the
## reconnect grace window; it never touches sockets or nodes, so it is unit-tested headless.

const Protocol = preload("res://scripts/net/protocol.gd")

const Draft = preload("res://scripts/net/selection_sync.gd")

class Room:
	var draft := Draft.new()
	var sealed := {}
	var choices:Array:
		get: return draft.choices()
	var votes:Array:
		get: return draft.state.locks
	var mode:int:
		get: return draft.state.mode
	var map_id:int:
		get: return draft.state.map_id

	func _init() -> void:
		draft.open()

	var code := 0
	var phase := "waiting"          # waiting / room / loading / play / over
	var seats: Array = [null, null] # {peer, token, online, lost, joined}
	var round_id := 0
	var loaded := [false, false]
	var frame := 0
	var countdown := 0
	var pending: Array = [[], []]
	var duel = null
	var result := ""
	var created := 0
	var changed := 0
	## Online-vs-CPU rooms fill seat 1 with a server-driven computer opponent.
	var cpu := [false, false]
	var ai_level := 1
	var cpu_seed := 0
	var ai = null

	func occupied() -> int:
		var n := 0
		for p in seats:
			if p != null: n += 1
		return n

	func online_count() -> int:
		var n := 0
		for p in seats:
			if p != null and p.online: n += 1
		return n

	func human_online() -> int:
		var n := 0
		for p in seats:
			if p != null and p.online and not bool(p.get("cpu", false)): n += 1
		return n

	func seat_of(peer: int) -> int:
		for i in 2:
			if seats[i] != null and seats[i].peer == peer: return i
		return -1

	func snapshot(viewer:=-1) -> Dictionary:
		var on := []
		var occ := []
		for p in seats:
			on.append(p != null and p.online)
			occ.append(p != null)
		var data:=draft.for_seat(viewer)
		data.merge({code=code,phase=phase,online=on,occupied=occ,round=round_id,result=result,
				ai_level=ai_level,cpu_seed=cpu_seed})
		return data

var rooms := {}
var peer_room := {}
var tokens := {}
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()

func _result(ok: bool, room = null, seat: int = -1, message: String = "") -> Dictionary:
	return {ok = ok, room = room, seat = seat, message = message}

func _player(peer: int, token: String, now: int) -> Dictionary:
	return {peer = peer, token = token, online = true, lost = 0, joined = now}

func reset_match(room: Room) -> void:
	room.result = ""
	room.draft.invalidate()
	room.sealed={}
	room.loaded = [false, false]
	room.pending = [[], []]
	room.duel = null
	room.ai = null
	room.frame = 0
	room.countdown = 0

func get_room(code: int):
	return rooms.get(code)

func room_of(peer: int):
	if peer_room.has(peer): return rooms.get(peer_room[peer])
	return null

func seat_of(peer: int) -> int:
	var room = room_of(peer)
	return room.seat_of(peer) if room != null else -1

func _allocate() -> int:
	for i in 64:
		var code := rng.randi_range(100000, 999999)
		if not rooms.has(code): return code
	return 0

func create(peer: int, token: String, now: int) -> Dictionary:
	var existing = room_of(peer)
	if existing != null:
		var seat = existing.seat_of(peer)
		if seat >= 0: return _result(true, existing, seat)
	if rooms.size() >= Protocol.MAX_ROOMS:
		return _result(false, null, -1, "服务器房间已满")
	if tokens.has(token):
		return _result(false, null, -1, "连接标识已占用，请重新连接")
	var code := _allocate()
	if code == 0:
		return _result(false, null, -1, "无法分配房间号")
	var room := Room.new()
	room.code = code
	room.created = now
	room.changed = now
	room.seats[0] = _player(peer, token, now)
	rooms[code] = room
	peer_room[peer] = code
	tokens[token] = {code = code, seat = 0}
	return _result(true, room, 0)

## Create a room whose second seat is a computer opponent. The CPU seat is
## always online and ready; its character is picked at random.
func create_cpu(peer: int, token: String, level: int, now: int) -> Dictionary:
	var existing = room_of(peer)
	if existing != null:
		var seat = existing.seat_of(peer)
		if seat >= 0: return _result(true, existing, seat)
	if rooms.size() >= Protocol.MAX_ROOMS:
		return _result(false, null, -1, "服务器房间已满")
	if tokens.has(token):
		return _result(false, null, -1, "连接标识已占用，请重新连接")
	var code := _allocate()
	if code == 0:
		return _result(false, null, -1, "无法分配房间号")
	var room := Room.new()
	room.code = code
	room.created = now
	room.changed = now
	room.seats[0] = _player(peer, token, now)
	room.seats[1] = {peer = 0, token = "", online = true, lost = 0, joined = now, cpu = true}
	room.cpu = [false, true]
	room.cpu_seed = rng.randi_range(1, 2147483646)
	room.ai_level = clampi(level, 0, 5)
	room.draft.open(true)
	room.phase = "room"
	rooms[code] = room
	peer_room[peer] = code
	tokens[token] = {code = code, seat = 0}
	return _result(true, room, 0)

func join(peer: int, token: String, code: int, now: int) -> Dictionary:
	var room = rooms.get(code)
	if room == null:
		return _result(false, null, -1, "房间不存在，请检查房间号")
	var current = room_of(peer)
	if current != null and current != room:
		return _result(false, null, -1, "请先离开当前房间")
	var old = room.seat_of(peer)
	if old >= 0:
		room.seats[old].online = true
		room.seats[old].lost = 0
		room.changed = now
		return _result(true, room, old)
	# A reconnecting client keeps its token; the old peer id is already gone.
	for i in 2:
		var p = room.seats[i]
		if p != null and p.token == token:
			if p.online:
				return _result(false, null, -1, "该身份已在房间中")
			p.peer = peer
			p.online = true
			p.lost = 0
			peer_room[peer] = code
			tokens[token] = {code = code, seat = i}
			if room.phase in ["loading", "play", "over"]:
				room.phase = "room"
				reset_match(room)
			else:
				room.draft.invalidate()
			room.changed = now
			return _result(true, room, i)
	var free := -1
	for i in 2:
		if room.seats[i] == null:
			free = i
			break
	if free < 0:
		return _result(false, null, -1, "房间已满")
	if tokens.has(token):
		var bound: Dictionary = tokens[token]
		if int(bound.get("code", 0)) != code:
			return _result(false, null, -1, "连接标识已绑定其他房间")
	room.seats[free] = _player(peer, token, now)
	room.draft.invalidate()
	peer_room[peer] = code
	tokens[token] = {code = code, seat = free}
	if room.occupied() >= 2 and room.phase == "waiting":
		room.phase = "room"
	room.changed = now
	return _result(true, room, free)

func quick(peer: int, token: String, now: int) -> Dictionary:
	var current = room_of(peer)
	if current != null:
		return _result(true, current, current.seat_of(peer))
	# Pick a random waiting room instead of always the first inserted room,
	# otherwise quick match reuses the same bot room every time.
	var candidates: Array = []
	for code in rooms:
		var room = rooms[code]
		if room.phase == "waiting" and room.occupied() == 1 and room.online_count() == 1:
			candidates.append(code)
	if not candidates.is_empty():
		var picked: int = int(candidates[rng.randi_range(0, candidates.size() - 1)])
		return join(peer, token, picked, now)
	return create(peer, token, now)

## Explicit leave: frees the seat and its token. keep=false.
func leave(peer: int, now: int) -> Dictionary:
	var room = room_of(peer)
	if room == null:
		return _result(false, null, -1, "不在房间中")
	var seat = room.seat_of(peer)
	var player: Dictionary = room.seats[seat]
	var token := String(player.token)
	peer_room.erase(peer)
	room.seats[seat] = null
	room.draft.invalidate(seat)
	tokens.erase(token)
	if room.phase in ["loading", "play", "over"]:
		room.phase = "room" if room.occupied() >= 2 else "waiting"
		reset_match(room)
	elif room.occupied() < 2:
		room.phase = "waiting"
		room.loaded = [false,false]
	room.changed = now
	if room.human_online() == 0:
		_close(room)
		return _result(true, room, seat, "closed")
	return _result(true, room, seat)

## Network loss: keep the seat and token for Protocol.GRACE_MS.
func drop_peer(peer: int, now: int) -> Dictionary:
	var room = room_of(peer)
	if room == null:
		return _result(false, null, -1, "不在房间中")
	var seat = room.seat_of(peer)
	peer_room.erase(peer)
	var player: Dictionary = room.seats[seat]
	room.draft.invalidate()
	room.loaded=[false,false]
	player.online = false
	player.lost = now
	room.changed = now
	return _result(true, room, seat)

## Free seats whose grace window expired. Returns events for the server to announce.
func expire(now: int) -> Array:
	var events := []
	for code in rooms.keys():
		var room = rooms[code]
		for i in 2:
			var p = room.seats[i]
			if p == null or p.online or p.lost <= 0: continue
			if now - int(p.lost) < Protocol.GRACE_MS: continue
			room.seats[i] = null
			room.draft.invalidate(i)
			tokens.erase(p.token)
			if room.phase in ["loading", "play", "over"]:
				room.phase = "room" if room.occupied() >= 2 else "waiting"
				reset_match(room)
			elif room.occupied() < 2:
				room.phase = "waiting"
				room.loaded = [false,false]
			room.changed = now
			events.append({room = room, kind = "freed", seat = i})
		# Even a lone host (including vs CPU) may reconnect during grace.
		if room.human_online() == 0 and not room.seats.any(func(p):return p!=null and not p.online):
			_close(room)
			events.append({room = room, kind = "closed"})
	return events

func _close(room: Room) -> void:
	rooms.erase(room.code)
	for p in room.seats:
		if p != null:
			peer_room.erase(p.peer)
			tokens.erase(p.token)
	room.seats = [null, null]
