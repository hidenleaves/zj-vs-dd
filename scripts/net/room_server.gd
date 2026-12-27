extends Node

const Match=preload("res://scripts/combat/match_config.gd")
## Dedicated room server for zj vs dd.
##
## Inert on game clients. Started with `-- --server` (headless):
##   godot --headless --path . -- --server --port 24760 --panel 8080 --panel-bind 127.0.0.1
##
## The server runs the same fixed 60 Hz duel simulation as the clients. It commits
## one ordered input pair per frame, broadcasts the pair, and samples a state hash
## every 120 frames so clients can detect divergence. Rendering is never required.

const Protocol = preload("res://scripts/net/protocol.gd")
const Rooms = preload("res://scripts/net/rooms.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const AdminPanel = preload("res://scripts/net/admin_panel.gd")
const AIController = preload("res://scripts/combat/ai_controller.gd")

signal joined(code: int, seat: int, state: Dictionary)
signal room_state(state: Dictionary)
signal begin_round(round_id:int,ticket:Array)
signal round_go(round_id:int,ticket:Array)
signal committed(round_id: int, n: int, a: int, b: int)
signal verified(round_id: int, n: int, digest: int)
signal match_over(round_id: int, result: String, note: String)
signal to_lobby(note: String)
signal ended(note: String)
signal notice(code: int, message: String)
signal welcome(version: int, online: int)
signal lobby_info(online: int, open_rooms: int)

var server_mode := false
var rooms
var panel
var port := Protocol.PORT
var panel_port := Protocol.PANEL_PORT
var panel_bind := "127.0.0.1"
var bind_ip := "::"
var transport := "enet"
var server_name := "zj vs dd 房间服"
var greeted := {}
var connected := {}
var started_at := 0

func _ready() -> void:
	server_mode = "--server" in OS.get_cmdline_user_args()
	if not server_mode:
		return
	started_at = Time.get_ticks_msec()
	port = _arg_int("--port", Protocol.PORT)
	panel_port = _arg_int("--panel", Protocol.PANEL_PORT)
	panel_bind = _arg("--panel-bind", "127.0.0.1")
	bind_ip = _arg("--bind", "::")
	transport = _arg("--transport", "enet").to_lower()
	server_name = _arg("--name", "zj vs dd 房间服")
	# RPC polling runs faster than the 60 Hz simulation so input commits are picked up
	# and flushed with less main-loop wait; the server only advances on real intents.
	Engine.max_fps = 120
	rooms = Rooms.new()
	var peer: MultiplayerPeer
	if transport == "ws":
		# Browser clients cannot use UDP/ENet; they connect with WebSocketMultiplayerPeer.
		var ws_bind := "*" if bind_ip in ["::", "0.0.0.0", ""] else bind_ip
		var ws := WebSocketMultiplayerPeer.new()
		var werr := ws.create_server(port, ws_bind)
		if werr != OK:
			printerr("SERVER_ERROR ws port %d: %s" % [port, error_string(werr)])
			get_tree().quit(1)
			return
		bind_ip = ws_bind
		peer = ws
		# Rooms route every message through the server. Peer announcements can
		# target a second closing socket when two browser tabs exit together.
		(multiplayer as SceneMultiplayer).server_relay = false
	else:
		var enet := ENetMultiplayerPeer.new()
		if bind_ip != "":
			enet.set_bind_ip(bind_ip)
		var err := enet.create_server(port, Protocol.MAX_PLAYERS)
		if err != OK and bind_ip == "::":
			printerr("SERVER_WARN ipv6 bind failed, falling back to ipv4")
			enet = ENetMultiplayerPeer.new()
			bind_ip = "0.0.0.0"
			err = enet.create_server(port, Protocol.MAX_PLAYERS)
		if err != OK:
			printerr("SERVER_ERROR port %d: %s" % [port, error_string(err)])
			get_tree().quit(1)
			return
		peer = enet
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	panel = AdminPanel.new()
	var perr = panel.start(panel_bind, panel_port, Callable(self, "_panel_data"))
	if perr != OK:
		printerr("SERVER_WARN panel %s:%d: %s" % [panel_bind, panel_port, error_string(perr)])
	var ips := PackedStringArray()
	var v6 := PackedStringArray()
	for ip in IP.get_local_addresses():
		if "." in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			ips.append(ip)
		elif ":" in ip and not ip.begins_with("fe80") and ip != "::1" and ip != "0:0:0:0:0:0:0:1" and not ip.begins_with("::ffff:"):
			v6.append(ip)
	print("SERVER_READY name=%s port=%d bind=%s transport=%s panel=%s:%d lan=%s ipv6=%s version=%d" % [
		server_name, port, bind_ip, transport, panel_bind, panel_port, ",".join(ips), ",".join(v6), Protocol.VERSION])

# ---------------------------------------------------------------- client API

func request_hello() -> void:
	_c_hello.rpc_id(1, Protocol.VERSION)

func request_create(token: String, nonce:int) -> void:
	_c_create.rpc_id(1, token, nonce)

func request_join(token: String, code: int, nonce:int) -> void:
	_c_join.rpc_id(1, token, code, nonce)

func request_rejoin(token: String, code: int, nonce:int) -> void:
	_c_rejoin.rpc_id(1, token, code, nonce)

func request_quick(token: String, nonce:int) -> void:
	_c_quick.rpc_id(1, token, nonce)

func request_cpu(token: String, level: int, nonce:int) -> void:
	_c_cpu.rpc_id(1, token, level, nonce)

func request_selection(code:int, cmd:Dictionary) -> void:
	_c_draft.rpc_id(1,code,cmd)


func request_sync(code:int, session:int, round_id:int) -> void:
	_c_sync.rpc_id(1,code,session,round_id)


func request_loaded(code:int,round_id:int,ticket:Array) -> void:
	_c_loaded.rpc_id(1,code,round_id,ticket)

func request_input(code: int, round_id: int, n: int, bits: int) -> void:
	_c_intent.rpc_id(1, code, round_id, n, bits)

func request_rematch(code:int,round_id:int,ticket:Array) -> void:
	_c_again.rpc_id(1,code,round_id,ticket)

func request_leave(code: int) -> void:
	_c_bye.rpc_id(1, code)

func request_list() -> void:
	_c_list.rpc_id(1)

# ------------------------------------------------------- server -> client RPC

@rpc("authority", "call_remote", "reliable")
func _s_welcome(version: int, online: int) -> void:
	if server_mode: return
	welcome.emit(version, online)

@rpc("authority", "call_remote", "reliable")
func _s_joined(code: int, seat: int, state: Dictionary) -> void:
	if server_mode: return
	joined.emit(code, seat, state)

@rpc("authority", "call_remote", "reliable")
func _s_room(state: Dictionary) -> void:
	if server_mode: return
	room_state.emit(state)

@rpc("authority", "call_remote", "reliable")
func _s_begin(round_id:int,ticket:Array) -> void:
	if not server_mode: begin_round.emit(round_id,ticket)

@rpc("authority", "call_remote", "reliable")
func _s_go(round_id:int,ticket:Array) -> void:
	if not server_mode: round_go.emit(round_id,ticket)

@rpc("authority", "call_remote", "reliable")
func _s_commit(round_id: int, n: int, a: int, b: int) -> void:
	if server_mode: return
	committed.emit(round_id, n, a, b)

@rpc("authority", "call_remote", "reliable")
func _s_verify(round_id: int, n: int, digest: int) -> void:
	if server_mode: return
	verified.emit(round_id, n, digest)

@rpc("authority", "call_remote", "reliable")
func _s_over(round_id: int, result: String, note: String) -> void:
	if server_mode: return
	match_over.emit(round_id, result, note)

@rpc("authority", "call_remote", "reliable")
func _s_to_lobby(note: String) -> void:
	if server_mode: return
	to_lobby.emit(note)

@rpc("authority", "call_remote", "reliable")
func _s_end(note: String) -> void:
	if server_mode: return
	ended.emit(note)

@rpc("authority", "call_remote", "reliable")
func _s_error(code: int, message: String) -> void:
	if server_mode: return
	notice.emit(code, message)

@rpc("authority", "call_remote", "reliable")
func _s_lobby(online: int, open_rooms: int) -> void:
	if server_mode: return
	lobby_info.emit(online, open_rooms)

# ------------------------------------------------------- client -> server RPC

@rpc("any_peer", "call_remote", "reliable")
func _c_hello(version: int) -> void:
	if not server_mode: return
	var id := _sender()
	if id <= 0: return
	if version != Protocol.VERSION:
		_fail(id, "版本不一致，请双方使用相同的游戏包")
		return
	if not greeted.has(id):
		greeted[id] = Time.get_ticks_msec()
		connected.erase(id)
		print("PEER_HELLO id=%d" % id)
	_s_welcome.rpc_id(id, Protocol.VERSION, _online())

@rpc("any_peer", "call_remote", "reliable")
func _c_create(token: String, nonce:int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id) or not Protocol.valid_token(token): return
	var res = rooms.create(id, token, Time.get_ticks_msec())
	if not res.ok:
		_fail(id, String(res.message))
		return
	_send_joined(id, res, nonce)
	print("ROOM_CREATE code=%s peer=%d" % [Protocol.code_text(res.room.code), id])

@rpc("any_peer", "call_remote", "reliable")
func _c_join(token: String, code: int, nonce:int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id) or not Protocol.valid_token(token): return
	var res = rooms.join(id, token, code, Time.get_ticks_msec())
	if not res.ok:
		_fail(id, String(res.message))
		return
	_send_joined(id, res, nonce)
	_broadcast(res.room)
	print("ROOM_JOIN code=%s peer=%d seat=%d" % [Protocol.code_text(res.room.code), id, int(res.seat)])

@rpc("any_peer", "call_remote", "reliable")
func _c_rejoin(token: String, code: int, nonce:int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id) or not Protocol.valid_token(token): return
	var before = rooms.get_room(code)
	var was_match = before != null and before.phase in ["loading", "play", "over"]
	var res = rooms.join(id, token, code, Time.get_ticks_msec())
	if not res.ok:
		_fail(id, String(res.message))
		return
	_send_joined(id, res, nonce)
	if was_match:
		for i in 2:
			var p = res.room.seats[i]
			if p != null and p.online and p.peer > 0 and p.peer != id:
				_s_to_lobby.rpc_id(p.peer, "对手已重新连接，请重新选择并准备")
	_broadcast(res.room)
	print("ROOM_REJOIN code=%s peer=%d seat=%d" % [Protocol.code_text(res.room.code), id, int(res.seat)])

@rpc("any_peer", "call_remote", "reliable")
func _c_quick(token: String, nonce:int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id) or not Protocol.valid_token(token): return
	var res = rooms.quick(id, token, Time.get_ticks_msec())
	if not res.ok:
		_fail(id, String(res.message))
		return
	_send_joined(id, res, nonce)
	_broadcast(res.room)
	print("ROOM_QUICK code=%s peer=%d seat=%d" % [Protocol.code_text(res.room.code), id, int(res.seat)])

@rpc("any_peer", "call_remote", "reliable")
func _c_cpu(token: String, level: int, nonce:int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id) or not Protocol.valid_token(token): return
	var res = rooms.create_cpu(id, token, level, Time.get_ticks_msec())
	if not res.ok:
		_fail(id, String(res.message))
		return
	_send_joined(id, res, nonce)
	print("ROOM_CPU code=%s peer=%d level=%d" % [Protocol.code_text(res.room.code), id, int(res.room.ai_level)])

@rpc("any_peer", "call_remote", "reliable")
func _c_draft(code:int,cmd:Dictionary) -> void:
	if not server_mode: return
	var id:=_sender()
	if not _ready_peer(id): return
	var room=rooms.room_of(id)
	if room==null or room.code!=code or room.phase not in ["waiting","room"]: return
	var side:int=room.seat_of(id)
	if side<0: return
	var before:int=room.draft.state.revision
	var accepted:bool=room.draft.accept(side,cmd)
	if not accepted:
		_s_room.rpc_id(id,room.snapshot(side))
		return
	if room.draft.state.revision!=before:
		room.loaded=[false,false]
		room.sealed={}
	room.changed=Time.get_ticks_msec()
	_broadcast(room)
	if room.phase=="room" and room.online_count()==2 and room.draft.state.can_start():
		_start_round(room)


@rpc("any_peer", "call_remote", "reliable")
func _c_sync(code:int,session:int,round_id:int) -> void:
	if not server_mode: return
	var id:=_sender()
	if not _ready_peer(id): return
	var room=rooms.room_of(id)
	if room==null or room.code!=code or room.draft.state.session!=session: return
	if room.phase=="loading" and room.round_id==round_id:
		_return_to_draft(room,"阵容或加载版本不符，已取消本次准备")
	elif room.phase in ["waiting","room","over"]:
		var state:Dictionary=room.snapshot(room.seat_of(id))
		state.refresh=true
		_s_room.rpc_id(id,state)


@rpc("any_peer", "call_remote", "reliable")
func _c_loaded(code:int,round_id:int,ticket:Array) -> void:
	if not server_mode: return
	var id:=_sender()
	if not _ready_peer(id): return
	var room=rooms.room_of(id)
	if room==null or room.code!=code or room.phase!="loading" or round_id!=room.round_id: return
	var seat:int=room.seat_of(id)
	if seat<0 or room.loaded[seat]: return
	if not room.draft.matches(ticket) or ticket!=room.sealed.get("ticket"):
		if ticket.size() in [6,11] and ticket[0]==room.draft.state.session:
			_return_to_draft(room,"加载的阵容已过期，请重新确认")
		return
	room.loaded[seat]=true
	if room.loaded==[true,true]:
		_go_round(room)


@rpc("any_peer", "call_remote", "reliable")
func _c_intent(code: int, round_id: int, n: int, bits: int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id): return
	var room = rooms.room_of(id)
	if room == null or room.code != code: return
	if room.phase != "play" or round_id != room.round_id: return
	var seat = room.seat_of(id)
	if seat < 0: return
	if not Protocol.valid(bits):
		_abort(room, "输入数据异常，本局已中断")
		return
	var queue: Array = room.pending[seat]
	var expected = room.frame + queue.size()
	if n < expected:
		return
	if n > expected:
		_abort(room, "输入序号异常，本局已中断")
		return
	if queue.size() >= Protocol.AHEAD * 2:
		return
	queue.append(bits)
	room.changed = Time.get_ticks_msec()
	_try_commit(room)

@rpc("any_peer", "call_remote", "reliable")
func _c_again(code:int,round_id:int,ticket:Array) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id): return
	var room = rooms.room_of(id)
	if room == null or room.code != code: return
	if room.phase != "over" or round_id != room.round_id: return
	var seat = room.seat_of(id)
	if seat < 0 or room.votes[seat]: return
	if room.seats[0] == null or room.seats[1] == null: return
	if not room.draft.matches(ticket) or not room.draft.state.lock(seat,true): return
	room.changed=Time.get_ticks_msec()
	_broadcast(room)
	if room.draft.state.can_start() and room.online_count()==2:
		_start_round(room)

@rpc("any_peer", "call_remote", "reliable")
func _c_bye(code: int) -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id): return
	var room = rooms.room_of(id)
	if room == null or room.code != code: return
	var phase: String = room.phase
	var res = rooms.leave(id, Time.get_ticks_msec())
	if not res.ok: return
	if String(res.message) == "closed":
		print("ROOM_CLOSE code=%s" % Protocol.code_text(room.code))
		return
	var other := _other_online(res.room, id)
	if other >= 0:
		if phase in ["loading", "play", "over"]:
			_s_to_lobby.rpc_id(other, "对手离开了房间，房间继续等待新对手")
		_broadcast(res.room)
	print("ROOM_LEAVE code=%s peer=%d" % [Protocol.code_text(res.room.code), id])

@rpc("any_peer", "call_remote", "reliable")
func _c_list() -> void:
	if not server_mode: return
	var id := _sender()
	if not _ready_peer(id): return
	_s_lobby.rpc_id(id, greeted.size(), _open_rooms())

# ------------------------------------------------------------ server logic

func _return_to_draft(room,note:String) -> void:
	room.phase="room" if room.occupied()==2 else "waiting"
	rooms.reset_match(room)
	room.changed=Time.get_ticks_msec()
	for p in room.seats:
		if _can_notify(p):
			_s_to_lobby.rpc_id(p.peer,note)
	_broadcast(room)


func _start_round(room) -> void:
	if room.phase not in ["room","over"] or room.online_count()!=2: return
	if not room.draft.state.can_start():
		_return_to_draft(room,"阵容无效，请双方重新确认")
		return
	if room.phase=="over" and not room.draft.state.series.is_empty():
		if room.draft.between_games(room.result):
			_return_to_draft(room,"局间调整 · 胜方保留成员，败方可换人")
			return
		_broadcast(room)
	room.sealed=room.draft.state.config()
	room.round_id+=1
	room.phase="loading"
	room.loaded=room.cpu.duplicate()
	room.pending=[[],[]]
	room.frame=0
	room.countdown=0
	room.result=""
	room.duel=null
	room.ai=null
	room.changed=Time.get_ticks_msec()
	for p in room.seats:
		if p!=null and p.online and p.peer>0:
			_s_begin.rpc_id(p.peer,room.round_id,room.sealed.ticket)
	print("ROOM_BEGIN code=%s round=%d ticket=%s" % [Protocol.code_text(room.code),room.round_id,room.sealed.ticket])


func _go_round(room) -> void:
	if room.phase!="loading" or room.loaded!=[true,true] or room.online_count()!=2:
		return
	if not room.draft.state.can_start() or not room.draft.matches(room.sealed.get("ticket")):
		_return_to_draft(room,"双方阵容已变更，请重新确认")
		return
	room.duel = Duel.new()
	if not Match.apply(room.duel,room.sealed):
		_return_to_draft(room,"阵容验证失败")
		return
	room.phase="play"
	room.frame=0
	room.countdown=Protocol.countdown_for(room.sealed)
	room.pending=[[],[]]
	room.result=""
	room.ai = null
	if room.cpu[1]:
		room.ai = AIController.new(1, int(room.ai_level), room.cpu_seed + room.round_id)
	room.changed = Time.get_ticks_msec()
	for i in 2:
		var p = room.seats[i]
		if p != null and p.online and p.peer > 0:
			_s_go.rpc_id(p.peer,room.round_id,room.sealed.ticket)
	print("ROUND_GO code=%s round=%d%s" % [Protocol.code_text(room.code), room.round_id, " cpu=%d" % int(room.ai_level) if room.cpu[1] else ""])

func _try_commit(room) -> void:
	while room.phase == "play" and room.pending[0].size() > 0 and (room.cpu[1] or room.pending[1].size() > 0):
		var a: int = room.pending[0].pop_front()
		var b: int = 1
		if room.cpu[1]:
			# The server drives the CPU seat and commits its inputs like a human peer.
			if room.countdown <= 0 and room.ai != null:
				b = Protocol.room_cpu_input(room.ai, room.duel)
		else:
			b = room.pending[1].pop_front()
		var n: int = room.frame
		room.frame += 1
		for i in 2:
			var p = room.seats[i]
			if p != null and p.online and p.peer > 0:
				_s_commit.rpc_id(p.peer, room.round_id, n, a, b)
		if room.countdown > 0:
			room.countdown -= 1
		else:
			room.duel.advance([Protocol.unpack_input(a), Protocol.unpack_input(b)])
			if room.duel.settled():
				_finish(room, String(room.duel.result), "对局结束")
				return
			if room.frame % 120 == 0:
				var h := Protocol.digest(room.duel)
				for i in 2:
					var p = room.seats[i]
					if p != null and p.online and p.peer > 0:
						_s_verify.rpc_id(p.peer, room.round_id, room.frame, h)
	room.changed = Time.get_ticks_msec()

func _finish(room, result: String, note: String) -> void:
	room.phase = "over"
	room.result = result
	room.draft.state.reset_locks()
	room.draft.state.version+=1
	room.loaded = [false, false]
	room.changed = Time.get_ticks_msec()
	for i in 2:
		var p = room.seats[i]
		if p != null and p.online and p.peer > 0:
			_s_over.rpc_id(p.peer, room.round_id, result, note)
	_broadcast(room)
	print("ROUND_OVER code=%s round=%d result=%s" % [Protocol.code_text(room.code), room.round_id, result])

func _abort(room, note: String) -> void:
	if room.phase != "play": return
	_return_to_draft(room,note)
	print("ROUND_ABORT code=%s %s" % [Protocol.code_text(room.code), note])

func _send_joined(id: int, res: Dictionary, nonce:int) -> void:
	var packet:Dictionary=res.room.snapshot(res.seat)
	packet.join_nonce=nonce
	_s_joined.rpc_id(id,res.room.code,int(res.seat),packet)

func _fail(id: int, message: String) -> void:
	_s_error.rpc_id(id, 0, message)

func _can_notify(seat) -> bool:
	if seat==null or not seat.online or seat.peer<=0:return false
	var ws:=multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	if not ws:return true
	# A seat can remain online until the other disconnect callback runs.
	if seat.peer not in multiplayer.get_peers():return false
	var socket:=ws.get_peer(seat.peer)
	return socket!=null and socket.get_ready_state()==WebSocketPeer.STATE_OPEN

func _broadcast(room) -> void:
	for i in 2:
		var p = room.seats[i]
		if _can_notify(p):
			_s_room.rpc_id(p.peer, room.snapshot(i))

func _other_online(room, id: int) -> int:
	for i in 2:
		var p = room.seats[i]
		if p != null and p.online and p.peer > 0 and p.peer != id:
			return p.peer
	return -1

func _ready_peer(id: int) -> bool:
	return id > 0 and greeted.has(id)

func _sender() -> int:
	return multiplayer.get_remote_sender_id()

func _online() -> int:
	return multiplayer.get_peers().size()

func _open_rooms() -> int:
	var n := 0
	for code in rooms.rooms:
		var room = rooms.rooms[code]
		if room.phase == "waiting" and room.occupied() < 2:
			n += 1
	return n

func _enet_peer(id: int):
	var p := multiplayer.multiplayer_peer
	if p is ENetMultiplayerPeer:
		return (p as ENetMultiplayerPeer).get_peer(id)
	return null

# ----------------------------------------------------------- signals & loop

func _peer_connected(id: int) -> void:
	if multiplayer.get_peers().size() > Protocol.MAX_PLAYERS:
		_kick(id)
		return
	connected[id] = Time.get_ticks_msec()
	print("PEER_CONNECT id=%d" % id)

func _peer_disconnected(id: int) -> void:
	greeted.erase(id)
	connected.erase(id)
	if not server_mode or rooms == null: return
	var res = rooms.drop_peer(id, Time.get_ticks_msec())
	if not res.ok: return
	var room = res.room
	# A lost peer has no winning result. Never strand the other client
	# in an arena waiting for a KO or for the loading barrier to open.
	if room.phase in ["loading", "play", "over"]:
		_return_to_draft(room,"对手离线，保留席位 30 秒")
	else:
		_broadcast(room)
	print("PEER_LOST id=%d room=%s seat=%d" % [id, Protocol.code_text(room.code), int(res.seat)])

func _process(_dt: float) -> void:
	if not server_mode or rooms == null: return
	var now := Time.get_ticks_msec()
	if panel != null:
		panel.poll(now)
	var late := []
	for id in connected:
		if now - int(connected[id]) > Protocol.HELLO_MS:
			late.append(id)
	for id in late:
		connected.erase(id)
		_kick(id)
	for code in rooms.rooms.keys():
		var room = rooms.rooms[code]
		if room.phase=="loading" and now-int(room.changed)>Protocol.LOAD_MS:
			_return_to_draft(room,"对局资源加载超时，请重新确认")
		if room.phase == "play" and now - int(room.changed) > Protocol.STALL_MS:
			_abort(room, "同步超时，等待双方重新准备")
	for ev in rooms.expire(now):
		var room = ev.room
		if String(ev.kind) == "closed":
			print("ROOM_CLOSE code=%s" % Protocol.code_text(room.code))
			continue
		for i in 2:
			var p = room.seats[i]
			if p != null and p.online and p.peer > 0:
				_s_to_lobby.rpc_id(p.peer, "对手离线超时，房间继续等待新对手")
				_s_room.rpc_id(p.peer, room.snapshot(i))
		print("SEAT_EXPIRE code=%s seat=%d" % [Protocol.code_text(room.code), int(ev.seat)])

func _kick(id: int) -> void:
	var p := multiplayer.multiplayer_peer
	if p is ENetMultiplayerPeer and p.has_method("disconnect_peer"):
		(p as ENetMultiplayerPeer).disconnect_peer(id)
	elif p is WebSocketMultiplayerPeer:
		(p as WebSocketMultiplayerPeer).disconnect_peer(id)

# --------------------------------------------------------------- admin panel

func _panel_data() -> Dictionary:
	var now := Time.get_ticks_msec()
	var list := []
	for code in rooms.rooms:
		var room = rooms.rooms[code]
		var players := []
		for i in 2:
			var p = room.seats[i]
			var rtt := -1
			if p != null and p.online:
				var ep = _enet_peer(p.peer)
				if ep != null:
					rtt = roundi(ep.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			players.append({
				seat = i,
				online = p != null and p.online,
				choice = int(room.choices[i]) if p != null else -1,
				rtt = rtt,
			})
		list.append({
			code = room.code, phase = room.phase, round = room.round_id,
			frame = room.frame, result = room.result, map_id = room.map_id, players = players,
		})
	return {
		name = server_name,
		uptime = int((now - started_at) / 1000),
		version = String(Engine.get_version_info().get("string", "")),
		os = OS.get_name(),
		fps = Engine.get_frames_per_second(),
		process_ms = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		memory_mb = float(OS.get_static_memory_usage()) / 1048576.0,
		online = _online(),
		room_count = rooms.rooms.size(),
		open_rooms = _open_rooms(),
		rooms = list,
	}

func _arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(name)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return fallback

func _arg_int(name: String, fallback: int) -> int:
	var value := _arg(name, "")
	return int(value) if value.is_valid_int() else fallback
