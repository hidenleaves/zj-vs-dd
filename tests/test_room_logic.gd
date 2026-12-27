extends SceneTree
## Headless unit checks for the room registry and the wire format.
## Run: godot --headless --path . --script res://tests/test_room_logic.gd

const Protocol = preload("res://scripts/net/protocol.gd")
const Rooms = preload("res://scripts/net/rooms.gd")
const Duel = preload("res://scripts/combat/duel.gd")

var checks := 0
var failures := 0
var nd

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	nd = root.get_node("NetDuel")
	check(nd != null, "direct net autoload present")
	protocol()
	registry()
	cpu_rooms()
	print("ROOM_LOGIC checks=", checks, " failures=", failures)
	quit(failures)

func protocol() -> void:
	check(Protocol.VERSION == 42 and Protocol.MAP_COUNT == 6, "V2 room synchronizes the relationship clock")
	check(nd.VERSION == 44 and nd.VERSION == Protocol.DIRECT_VERSION, "V2 direct synchronizes the relationship clock")
	check(Protocol.COUNT_IN == Duel.BoutClock.ENTRANCE and Protocol.COUNT_IN == nd.COUNT_IN, "online and direct use the shared entrance")
	check(Protocol.COUNT_IN == 2*Duel.BoutClock.SOLO_ENTRANCE, "countdown allows both players to enter")
	check(Protocol.lookahead(0) == Protocol.AHEAD, "lookahead unknown uses max")
	check(Protocol.lookahead(20) == 5, "lookahead 20ms bounded")
	check(Protocol.lookahead(40) == 6, "lookahead 40ms adaptive")
	check(Protocol.lookahead(73) == 8, "lookahead 73ms adaptive")
	check(Protocol.lookahead(500) == Protocol.AHEAD, "lookahead cap")
	for bits in Protocol.INPUT_MASK+1:
		if (bits & 3) == 3:
			continue
		check(Protocol.valid(bits) == nd.valid(bits), "valid parity %d" % bits)
		var intent := Protocol.unpack_input(bits)
		check(Protocol.pack_input(intent) == bits, "roundtrip %d" % bits)
		check(nd.pack_input(intent) == bits, "direct pack parity %d" % bits)
	var d = Duel.new()
	for remaining in range(Protocol.COUNT_IN,0,-1):
		check(Protocol.locked(d,remaining)==remaining and Protocol.may_send(remaining,remaining-1) and not Protocol.may_send(remaining,remaining),"no input across the opening lock at %d"%remaining)
	check(Protocol.locked(d,0)==0 and Protocol.may_send(0,0),"first playable input released")
	for i in 30:
		d.advance([{axis = 1}, {axis = -1}])
	check(Protocol.digest(d) == nd._digest(d), "digest parity")
	var digest_before: int = Protocol.digest(d)
	d.pending_result = "P1 WINS"
	check(Protocol.digest(d) != digest_before, "digest includes pending KO result")
	digest_before = Protocol.digest(d)
	d.ko_slow_clock = 2
	check(Protocol.digest(d) != digest_before, "digest includes KO slow clock")
	check(Protocol.code_text(826391) == "826391", "code width")
	check(Protocol.code_text(42) == "000042", "code padding")
	check(Protocol.valid_token("0123456789abcdef"), "token hex")
	check(Protocol.valid_token("AbCd1234"), "token mixed")
	check(not Protocol.valid_token("short"), "token too short")
	check(not Protocol.valid_token("bad token!"), "token symbols")
	check(not Protocol.valid_token(""), "token empty")

func registry() -> void:
	var r = Rooms.new()
	r.rng.seed = 20261213
	var now := 1000
	var res = r.create(10, "aaaaaaaa1111", now)
	check(res.ok, "create")
	var room = res.room
	check(room.code >= 100000 and room.code <= 999999, "code range")
	check(room.phase == "waiting", "phase waiting")
	check(r.seat_of(10) == 0, "seat 0")
	var again = r.create(10, "aaaaaaaa1111", now)
	check(again.ok and again.room == room and again.seat == 0, "create idempotent")

	var j = r.join(11, "bbbbbbbb2222", room.code, now)
	check(j.ok and j.seat == 1, "join seat 1")
	check(room.phase == "room", "phase room")
	var snap: Dictionary = room.snapshot()
	check(snap.online == [true, true] and snap.occupied == [true, true], "snapshot online")
	check(snap.choices.size() == 2 and snap.votes.size() == 2, "snapshot picks")
	check(int(snap.map_id) == 0, "snapshot default map")
	check(room.draft.state.set_map(4),"change stage via editor")
	check(int(room.snapshot().map_id) == 4, "snapshot carries host map")

	var missing = r.join(12, "cccccccc3333", 123456, now)
	check(not missing.ok and missing.message.find("不存在") >= 0, "missing room")
	var full = r.join(12, "cccccccc3333", room.code, now)
	check(not full.ok and full.message.find("已满") >= 0, "room full")

	var other = r.create(13, "dddddddd4444", now)
	check(other.ok, "second room")

	var lv = r.leave(11, now + 1)
	check(lv.ok and room.phase == "waiting", "leave frees seat")
	check(room.seats[1] == null and not r.tokens.has("bbbbbbbb2222"), "seat and token freed")

	var steal = r.join(14, "dddddddd4444", room.code, now + 1)
	check(not steal.ok and steal.message.find("标识") >= 0, "token bound elsewhere")

	var j2 = r.join(15, "eeeeeeee5555", room.code, now + 2)
	check(j2.ok and j2.seat == 1, "new opponent")
	var dp = r.drop_peer(15, now + 3)
	check(dp.ok and not room.seats[1].online, "network loss keeps seat")
	check(r.room_of(15) == null, "peer mapping removed")
	var re = r.join(16, "eeeeeeee5555", room.code, now + 4)
	check(re.ok and re.seat == 1 and room.seats[1].online, "reconnect by token")
	check(room.seats[1].peer == 16, "reconnect new peer id")

	r.drop_peer(16, now + 10)
	r.expire(now + 10 + Protocol.GRACE_MS - 1)
	check(room.seats[1] != null, "grace not expired")
	var events = r.expire(now + 10 + Protocol.GRACE_MS + 1)
	check(room.seats[1] == null and room.phase == "waiting", "expired seat freed")
	check(not events.is_empty(), "expire reports event")

	var close = r.leave(10, now + 40)
	check(close.ok and String(close.message) == "closed", "last leave closes")
	check(not r.rooms.has(room.code), "room removed")
	r.leave(13, now + 41)

	var q1 = r.quick(20, "ffffffff6666", now + 50)
	check(q1.ok, "quick creates")
	var q2 = r.quick(21, "gggggggg7777", now + 51)
	check(q2.ok and q2.room == q1.room and q2.seat == 1, "quick joins open room")
	var q3 = r.quick(22, "hhhhhhhh8888", now + 52)
	check(q3.ok and q3.room != q1.room, "quick creates when rooms are full")

	var cap = Rooms.new()
	cap.rng.seed = 7
	var made := 0
	for i in 64:
		var rr = cap.create(100 + i, "tok%06d" % i, now)
		if rr.ok:
			made += 1
	check(made == Protocol.MAX_ROOMS, "room cap %d" % Protocol.MAX_ROOMS)
	var over = cap.create(999, "overflow0001", now)
	check(not over.ok and over.message.find("已满") >= 0, "cap rejects")

func cpu_rooms() -> void:
	var r = Rooms.new()
	r.rng.seed = 4242
	var now := 2000
	var res = r.create_cpu(30, "cpu000001111", 3, now)
	check(res.ok and res.seat == 0, "cpu room create")
	var room = res.room
	check(room.phase == "room", "cpu room starts in room phase")
	check(room.cpu == [false, true], "cpu room marks seat 1")
	check(room.votes == [false, true], "cpu seat always ready")
	check(room.ai_level == 3, "cpu room keeps ai level")
	check(room.mode==3 and Duel.Relay.decode(room.choices[1])==room.draft.state.teams[1], "announced CPU lineup")
	check(room.online_count() == 2 and room.human_online() == 1, "cpu counts online but not human")
	var snap: Dictionary = room.snapshot()
	check(snap.cpu == [false, true] and int(snap.ai_level) == 3, "cpu snapshot fields")
	var full = r.join(31, "cpu000002222", room.code, now)
	check(not full.ok and full.message.find("已满") >= 0, "cpu room rejects humans")
	var q = r.quick(32, "cpu000003333", now + 1)
	check(q.ok and q.room != room, "quick match skips cpu rooms")
	r.leave(32, now + 2)
	var lv = r.leave(30, now + 3)
	check(lv.ok and String(lv.message) == "closed" and not r.rooms.has(room.code), "cpu host leave closes room")

	var res2 = r.create_cpu(40, "cpu000004444", 99, now + 10)
	check(res2.ok and res2.room.ai_level == 5, "cpu level clamped")
	var lost = r.drop_peer(40, now + 11)
	check(lost.ok and not res2.room.seats[0].online, "cpu host drop keeps seat")
	r.expire(now + 12)
	check(r.rooms.has(res2.room.code),"disconnected host survives server poll")
	var back=r.join(41,"cpu000004444",res2.room.code,now+13)
	check(back.ok and back.seat==0 and back.room.cpu[1],"cpu host returns to original seat")
	r.drop_peer(41,now+14)
	r.expire(now + 14 + Protocol.GRACE_MS + 1)
	check(not r.rooms.has(res2.room.code), "cpu room closes after host grace expires")
