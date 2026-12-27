extends "res://scripts/net/selection_peer.gd"

## Client side of the dedicated room server. Uses NetServer's RPC surface and
## keeps the same fixed 60 Hz delay-lockstep design as the direct-connect mode:
## the server commits one ordered input pair per frame and every client advances
## the same duel simulation from that stream.

const Protocol = preload("res://scripts/net/protocol.gd")
const LOBBY_SCENE := "res://scenes/online.tscn"
const ARENA := "res://scenes/arena.tscn"
const CONFIG_PATH := "user://server.cfg"
## Browser builds cannot open UDP sockets; they reach the room server over a
## WebSocket on the same origin as the web page (`wss://<host>/ws`).
const WEB_WS_PATH := "/ws"
# Both JD HTTP listeners forward /ws to one room registry. The ENet listener
# at the same IP is a separate lobby with a different set of room codes.
const JD_HOST := "117.72.147.114"
const CROSS_MAIN := "ws://" + JD_HOST + ":8443" + WEB_WS_PATH
const CROSS_ALT := "ws://" + JD_HOST + WEB_WS_PATH
var legacy_jd := false

static func fixed_port(url:String)->int:
	if url==CROSS_MAIN:return 8443
	if url==CROSS_ALT or url=="ws://"+JD_HOST+":80"+WEB_WS_PATH:return 80
	return 0

static func web_endpoint(origin:String,requested:String)->String:
	# Never send a local preview, HTTPS page or third-party deployment to JD.
	if fixed_port(origin) and fixed_port(requested):return requested
	return origin

func default_route()->String:
	if is_web_client():return web_endpoint(_web_socket_url(),address)
	if legacy_jd or address.is_empty():return CROSS_MAIN
	return address if fixed_port(address) else ""

func lobby_title()->String:
	var number:=fixed_port(address)
	if number:return "手机网页互通  ·  京东云  ·  "+("主线" if number==8443 else "备线")
	if is_web_client():return "本站网页大厅"
	if address.begins_with("ws://") or address.begins_with("wss://"):
		return "自定义  ·  "+address
	return "客户端专用  ·  UDP  %s:%d"%[address,port]

enum { OFF, CONNECTING, LOBBY, WAITING, ROOM, LOADING, PLAY, OVER }

var phase := OFF
var code := 0
var join_nonce:=0
var token := ""
var address := ""
var port := Protocol.PORT
var note := "输入服务器地址，或直接用房间号加入。"
var online := [false, false]
var occupied := [false, false]
var cpu := [false, false]
var ai_level := 1
# Only server-seeded single-human rooms simulate ahead of the echo.
var cpu_seed := 0
var local_cpu = null
var attack_held := false
var predicted := {}
var predicted_hashes := {}
const CPU_MAX_IN_FLIGHT := 60
var online_players := 0
var open_rooms := 0
var latency := 0
var round_id := 0
var frame := 0
var countdown := 0
var loaded := false
var received := 0
var sent := 0
var actions := preload("res://scripts/net/input_queue.gd").new()
var stream: Array[int] = []
var checks := {}
var stall := 0
var deadline := 0
var retry_at := 0
var close_at := 0
var retries := 0
var rejoin_pending := false
var recover_until := 0
var ending := false
var block_auto := false
var world = null
var peer_ref: MultiplayerPeer = null

func _ready() -> void:
	NetServer.welcome.connect(_on_welcome)
	NetServer.joined.connect(_on_joined)
	NetServer.room_state.connect(_on_room)
	NetServer.begin_round.connect(_on_begin)
	NetServer.round_go.connect(_on_go)
	NetServer.committed.connect(_on_commit)
	NetServer.verified.connect(_on_verify)
	NetServer.match_over.connect(_on_over)
	NetServer.to_lobby.connect(_on_to_lobby)
	NetServer.ended.connect(_on_ended)
	NetServer.notice.connect(_on_notice)
	NetServer.lobby_info.connect(_on_lobby_info)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_on_lost)
	_load_config()

# ------------------------------------------------------------------ connection

func is_web_client() -> bool:
	return OS.has_feature("web")

func connection_text() -> String:
	# WebSocketMultiplayerPeer does not report round-trip time. A zero used
	# by lookahead() must not appear to players as a measured ping.
	if is_web_client() or peer_ref is WebSocketMultiplayerPeer or address.begins_with("ws://") or address.begins_with("wss://"):
		return "WebSocket"
	return "%d ms" % latency if latency>0 else "UDP"

func local_web_preview() -> bool:
	if not is_web_client():return false
	var url:=_web_socket_url()
	return url.begins_with("ws://127.0.0.1:18761/") or url.begins_with("ws://localhost:18761/")

func cpu_battle() -> bool:
	return phase >= LOADING and cpu[1]

func connect_server(host: String, number: int) -> bool:
	if not VersionClient.can_connect():
		note=VersionClient.status_text
		return false
	if phase != OFF:
		return true
	var text := web_endpoint(_web_socket_url(),host) if is_web_client() else host.strip_edges()
	if text.is_empty():
		note = "请输入服务器地址"
		return false
	var fixed:=fixed_port(text)
	if fixed:number=fixed
	if number < 1 or number > 65535:
		note = "端口应为 1 至 65535"
		return false
	# A new manual connection owns a new ticket. Rejoin uses _open_peer
	# directly and keeps its original ticket and destination.
	token = ""
	block_auto = false
	address = text
	port = number
	rejoin_pending = false
	retries = 0
	_open_peer()
	return true

func auto_connect() -> bool:
	if block_auto or phase != OFF:
		return false
	if is_web_client():
		return connect_server(default_route(),port)
	# Let players with an old JD UDP address choose explicitly once.
	if legacy_jd or address.strip_edges().is_empty():
		return false
	return connect_server(address, port)

func _open_peer() -> void:
	latency = 0
	close_at = 0
	_close_peer()
	phase = CONNECTING
	deadline = Time.get_ticks_msec() + 8000
	var peer: MultiplayerPeer
	if is_web_client() or address.begins_with("ws://") or address.begins_with("wss://"):
		var url := web_endpoint(_web_socket_url(),address) if is_web_client() else address
		if not is_web_client() and not _url_has_port(url):
			url = "%s:%d" % [url, port]
		note = "正在连接 %s…" % (lobby_title() if fixed_port(url) else url)
		var ws := WebSocketMultiplayerPeer.new()
		var err := ws.create_client(url)
		if err != OK:
			_failed()
			return
		peer = ws
	else:
		note = "正在连接 %s:%d…" % [address, port]
		var enet := ENetMultiplayerPeer.new()
		var err := enet.create_client(address, port)
		if err != OK:
			_failed()
			return
		peer = enet
	peer_ref = peer
	multiplayer.multiplayer_peer = peer

func _web_socket_url() -> String:
	var page := ""
	if Engine.has_singleton("JavaScriptBridge"):
		page = String(JavaScriptBridge.eval("location.protocol + '//' + location.host", true))
	var host := page.trim_prefix("https://").trim_prefix("http://")
	if host.is_empty():
		return "ws://127.0.0.1:24762" + WEB_WS_PATH
	var scheme := "wss://" if page.begins_with("https://") else "ws://"
	return scheme + host + WEB_WS_PATH

func _url_has_port(url: String) -> bool:
	# A ws/wss URL is complete if the authority already carries a port or a path.
	var rest := url
	for prefix in ["wss://", "ws://"]:
		if rest.begins_with(prefix):
			rest = rest.substr(prefix.length())
			break
	return rest.contains("/") or rest.contains(":")

func _close_peer() -> void:
	if peer_ref == null:
		return
	if multiplayer.multiplayer_peer == peer_ref:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer_ref.close()
	peer_ref = null

func _has_peer() -> bool:
	return peer_ref != null and multiplayer.multiplayer_peer == peer_ref and phase != OFF

## Stop using the room server immediately, e.g. when switching to direct connect.
func stop(reason: String = "已取消") -> void:
	if phase == OFF:
		return
	if code > 0 and _has_peer():
		NetServer.request_leave(code)
	block_auto = true
	_reset_state(reason)
	_close_peer()

func _connected() -> void:
	if phase != CONNECTING:
		return
	NetServer.request_hello()
	note = "已连接，正在验证版本…"
	deadline = Time.get_ticks_msec() + 5000

func _failed() -> void:
	if phase != CONNECTING:
		return
	if rejoin_pending:
		_begin_retry("连接失败，正在重试…")
	else:
		_close_peer()
		_reset_state("未能连接网页房间服，启动后可重新连接" if is_web_client() else "无法连接服务器，请检查地址与端口")

func _on_lost() -> void:
	if phase == CONNECTING and rejoin_pending:
		_begin_retry("正在重新连接…")
		return
	if phase == OFF:
		return
	var was_match := phase >= LOADING
	if code > 0 and phase >= WAITING:
		_restore_input()
		rejoin_pending = true
		recover_until = Time.get_ticks_msec() + Protocol.GRACE_MS
		_reset_match()
		retries = 0
		_begin_retry("连接中断，正在重连…")
		if was_match:
			_go_lobby_scene()
	else:
		_close_peer()
		_reset_state("与服务器断开")
		if was_match:
			_go_lobby_scene()

func _begin_retry(reason: String) -> void:
	retries += 1
	var now := Time.get_ticks_msec()
	if now >= recover_until:
		_give_up("重连失败，已离开房间")
		return
	phase = CONNECTING
	note = "%s（第 %d 次）" % [reason, retries]
	deadline = 0
	_close_peer()
	retry_at = mini(now + mini(3000, retries * 700), recover_until)

func _give_up(reason: String) -> void:
	var was_arena := _in_arena()
	_close_peer()
	_reset_state(reason)
	rejoin_pending = false
	if was_arena:
		_go_lobby_scene()

func _reset_state(reason: String) -> void:
	clear_room()
	phase = OFF
	code = 0
	seat = -1
	cpu = [false, false]
	_reset_match()
	note = reason
	rejoin_pending = false
	retry_at = 0
	close_at = 0

# --------------------------------------------------------------------- actions

func create_room() -> void:
	if phase != LOBBY or not _has_peer():
		return
	_ensure_token()
	join_nonce+=1
	NetServer.request_create(token, join_nonce)
	note = "正在创建房间…"

func join_room(room_code: int) -> void:
	if phase != LOBBY or not _has_peer():
		return
	if room_code < 100000 or room_code > 999999:
		note = "房间号应为 6 位数字"
		return
	_ensure_token()
	join_nonce+=1
	NetServer.request_join(token, room_code, join_nonce)
	note = "正在加入房间 %s…" % Protocol.code_text(room_code)

func quick_match() -> void:
	if phase != LOBBY or not _has_peer():
		return
	_ensure_token()
	join_nonce+=1
	NetServer.request_quick(token, join_nonce)
	note = "正在匹配…"

## Create a room where seat 1 is a server-driven computer opponent.
func create_cpu_room(level: int = -1) -> void:
	if phase != LOBBY or not _has_peer():
		return
	_ensure_token()
	var chosen := GameInput.ai_level if level < 0 else level
	chosen = clampi(chosen, 0, GameInput.AI_LEVEL_NAMES.size() - 1)
	join_nonce+=1
	NetServer.request_cpu(token, chosen, join_nonce)
	note = "正在创建人机房间…"

func refresh_lobby() -> void:
	if phase == LOBBY and _has_peer():
		NetServer.request_list()

func _may_edit() -> bool:
	return phase in [WAITING,ROOM] and seat in [0,1] and _has_peer()


func _send_edit(cmd:Dictionary) -> void:
	NetServer.request_selection(code,cmd)


func _request_sync(number:int) -> void:
	if code>0 and _has_peer():
		NetServer.request_sync(code,draft.state.session,number)


func rematch() -> void:
	if phase == OVER and code > 0 and _has_peer() and seat in [0,1] and not votes[seat]:
		NetServer.request_rematch(code,round_id,draft.state.config().ticket)
		note = "正在准备下一局" if cpu_battle() else "已申请再战，等待对手"

func arena_loaded() -> void:
	if phase != LOADING or loaded or not _has_peer():
		return
	if not draft.matches(sealed.get("ticket")):
		resync(round_id)
		return
	loaded=true
	NetServer.request_loaded(code,round_id,sealed.ticket)

func leave_room(reason: String = "已离开房间") -> void:
	join_nonce+=1
	var was_match := phase >= LOADING
	if code > 0 and _has_peer():
		NetServer.request_leave(code)
	code = 0
	seat = -1
	cpu = [false, false]
	_reset_match()
	clear_room()
	note = reason
	phase = LOBBY if _has_peer() else OFF
	if was_match:
		_go_lobby_scene()

func disconnect_server(reason: String = "已断开服务器") -> void:
	if phase == OFF:
		return
	block_auto = true
	if code > 0 and _has_peer():
		NetServer.request_leave(code)
		close_at = Time.get_ticks_msec() + 150
	else:
		_close_peer()
	code = 0
	seat = -1
	cpu = [false, false]
	_reset_match()
	clear_room()
	phase = OFF
	note = reason
	rejoin_pending = false
	deadline = 0
	retry_at = 0

# ------------------------------------------------------------------- game loop

func _input(event: InputEvent) -> void:
	# A quick press and release can both arrive between Web physics callbacks.
	if phase == PLAY and not OS.has_feature("android") and event.is_action_pressed("p1_attack"):
		actions.attack_edge = true

func _step_cpu(arena, input: Dictionary) -> void:
	# Never advance beyond a predicted KO. Wait for the server's match_over.
	if arena.duel.settled() or ending:
		return
	var held := not OS.has_feature("android") and Input.is_action_pressed("p1_attack")
	input.attack = input.get("attack", false) or (held and not attack_held)
	attack_held = held
	var barrier:=Protocol.locked(arena.duel,countdown)
	if barrier>0:
		actions.reset()
	else:
		actions.sample(input)
	if sent - received >= CPU_MAX_IN_FLIGHT:
		return
	var a := actions.take()
	var b := 1
	if countdown > 0:
		actions.reset()
		a = 1
	else:
		b = Protocol.room_cpu_input(local_cpu, arena.duel)
	predicted[sent] = Protocol.pack_pair(a, b)
	NetServer.request_input(code, round_id, sent, a)
	sent += 1
	frame += 1
	if countdown > 0:
		countdown -= 1
		if arena.intro_active: arena.sync_online_intro(frame)
	else:
		arena._advance_match([Protocol.unpack_input(a), Protocol.unpack_input(b)])
		if frame % 120 == 0:
			predicted_hashes[frame] = Protocol.digest(arena.duel)

func step(arena, input: Dictionary) -> void:
	if phase != PLAY:
		return
	world = arena
	if local_cpu != null:
		_step_cpu(arena, input)
		return
	if not ending:
		var barrier:=Protocol.locked(arena.duel,countdown)
		if barrier==0:
			actions.sample(input)
		else:
			actions.reset()
		if sent < frame + Protocol.lookahead(latency) and Protocol.may_send(barrier,sent-frame):
			NetServer.request_input(code, round_id, sent, actions.take())
			sent += 1
	if stream.is_empty():
		if ending:
			phase = OVER
			return
		stall += 1
		if stall > 600:
			leave_room("同步超时，已离开房间")
		return
	stall = 0
	deadline = Time.get_ticks_msec() + Protocol.STALL_MS
	for k in (2 if stream.size() > 2 else 1):
		if k>0 and (arena.duel.finisher_left>0 or arena.duel.victory_left>0):break
		var pair:int=stream.pop_front()
		frame += 1
		if countdown > 0:
			countdown -= 1
			if arena.intro_active:
				arena.sync_online_intro(frame)
		else:
			arena._advance_match(Protocol.unpack_pair(pair))
			if checks.has(frame):
				if int(checks[frame]) != Protocol.digest(arena.duel):
					leave_room("双方状态不同步，已离开房间")
					return
				checks.erase(frame)
		if arena.duel.settled():
			phase = OVER
			deadline = 0
			break
	if ending and stream.is_empty():
		phase = OVER

func _notification(what:int) -> void:
	if not OS.has_feature("android") or phase<WAITING:return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_RESUMED]:
		actions.reset()
		attack_held=false
		# Allow reliable messages queued during Android suspension to arrive
		# before treating a stale local deadline as a voluntary departure.
		if what==NOTIFICATION_APPLICATION_RESUMED and deadline>0:
			deadline=maxi(deadline,Time.get_ticks_msec()+2000)
			stall=0

func _process(_dt: float) -> void:
	if not rejoin_pending:_check_pending()
	var now := Time.get_ticks_msec()
	if close_at > 0 and now >= close_at:
		close_at = 0
		_close_peer()
	if phase == OFF:
		return
	if rejoin_pending and now >= recover_until:
		_give_up("房间重连超时，请重新加入")
		return
	if retry_at > 0 and now >= retry_at:
		retry_at = 0
		_open_peer()
		return
	if deadline > 0 and now > deadline:
		if phase == CONNECTING:
			if rejoin_pending:
				_begin_retry("连接超时，正在重试…")
			else:
				_close_peer()
				_reset_state("连接超时，请检查服务器地址")
		elif phase==LOADING:
			leave_room("加载超时，请重新加入")
		elif phase == PLAY:
			leave_room("同步超时，已离开房间")
		return
	if phase >= WAITING and _has_peer():
		if peer_ref is ENetMultiplayerPeer:
			var ep := (peer_ref as ENetMultiplayerPeer).get_peer(1)
			if ep != null:
				latency = roundi(ep.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		else:
			# WebSocket has no RTT statistic; 0 keeps the safe maximum lookahead.
			latency = 0

# ------------------------------------------------------------------- callbacks

func _on_welcome(version: int, count: int) -> void:
	if phase != CONNECTING:
		return
	if version != Protocol.VERSION:
		_give_up("服务器版本不一致，请使用相同的游戏包")
		return
	online_players = count
	legacy_jd = false
	_save_config()
	if rejoin_pending:
		join_nonce+=1
		NetServer.request_rejoin(token, code, join_nonce)
		note = "正在恢复房间 %s…" % Protocol.code_text(code)
		deadline = Time.get_ticks_msec() + 5000
	else:
		phase = LOBBY
		deadline = 0
		retries = 0
		note = "已连接服务器"

func _on_joined(room_code:int,room_seat:int,data:Dictionary) -> void:
	if phase not in [LOBBY,CONNECTING] or data.get("join_nonce")!=join_nonce:
		return
	if phase==CONNECTING and (not rejoin_pending or room_code!=code):
		return
	if room_seat not in [0,1] or room_code!=data.get("code") or not _valid_room(data):
		_give_up("房间信息无效，请重新加入")
		return
	_restore_input()
	_reset_match()
	if receive(data,true)<0:
		_give_up("房间阵容无效，请重新加入")
		return
	code=room_code
	seat=room_seat
	rejoin_pending=false
	retries=0
	retry_at=0
	deadline=0
	_apply_room(data)
	note="房间号 %s" % Protocol.code_text(code)
	if OS.is_debug_build():print("ROOM_SEATED seat=",seat," mode=",mode," round=",round_id)


func _valid_room(data:Dictionary) -> bool:
	return data.get("phase") in ["waiting","room","over"] and Draft.flags(data.get("online")) \
		and Draft.flags(data.get("occupied")) and typeof(data.get("round"))==TYPE_INT and data.round>=0 \
		and typeof(data.get("ai_level"))==TYPE_INT and typeof(data.get("cpu_seed"))==TYPE_INT


func _on_room(data:Dictionary) -> void:
	if phase not in [WAITING,ROOM,PLAY,OVER] or code<=0 or data.get("code")!=code:
		return
	if data.get("session")!=draft.state.session:
		return
	if not _valid_room(data):
		resync()
		return
	if data.round<round_id or (phase==PLAY and data.phase!="over"):
		return
	var result:=receive(data)
	if result!=Draft.Result.UPDATED:
		return
	_apply_room(data)


func _apply_room(data:Dictionary) -> void:
	online=data.online.duplicate()
	occupied=data.occupied.duplicate()
	cpu=data.cpu.duplicate()
	ai_level=data.ai_level
	cpu_seed=data.cpu_seed
	round_id=data.round
	if data.phase=="waiting":
		phase=WAITING
	elif data.phase=="room":
		phase=ROOM
	elif phase!=PLAY:
		phase=OVER


func _on_begin(round_number:int,ticket:Array) -> void:
	if phase not in [ROOM,OVER] or round_number<=round_id:
		return
	if round_number!=round_id+1 or not draft.matches(ticket) or not draft.state.can_start() or online!=[true,true]:
		resync(round_number)
		return
	_reset_match()
	round_id=round_number
	sealed=draft.state.config()
	phase=LOADING
	deadline=Time.get_ticks_msec()+Protocol.LOAD_MS
	note="正在载入双方阵容…"
	_load_round.call_deferred(round_number,sealed)


func _load_round(round_number:int,config:Dictionary) -> void:
	if phase!=LOADING or round_id!=round_number or sealed!=config:
		return
	await get_tree().create_timer(.22).timeout
	if phase!=LOADING or round_id!=round_number or sealed!=config: return
	var success:=await assets.prepare(get_tree(),config)
	if phase!=LOADING or round_id!=round_number or sealed!=config:
		return
	if not success or not draft.matches(config.ticket) or enter_arena(config)!=OK:
		note="加载未完成，正在重新同步阵容"
		resync(round_number)


func _on_go(round_number:int,ticket:Array) -> void:
	if phase!=LOADING or round_number!=round_id or not loaded:
		return
	if not draft.matches(ticket) or sealed.get("ticket")!=ticket:
		leave_room("开战阵容不符，已停止本局")
		return
	phase = PLAY
	if OS.is_debug_build():print("ROOM_PLAY seat=",seat," round=",round_id," mode=",mode," ticket=",ticket)
	if seat == 0 and cpu[1] and cpu_seed > 0:
		local_cpu = preload("res://scripts/combat/ai_controller.gd").new(1, ai_level, cpu_seed + round_id)
	countdown = Protocol.countdown_for(sealed)
	stall = 0
	deadline = Time.get_ticks_msec() + Protocol.STALL_MS

func _on_commit(round: int, n: int, a: int, b: int) -> void:
	if phase != PLAY or round != round_id:
		return
	if n != received:
		leave_room("同步序号异常，已离开房间")
		return
	received += 1
	if local_cpu != null:
		if predicted.get(n, -1) != Protocol.pack_pair(a, b):
			leave_room("人机输入校验不一致，已离开房间")
			return
		predicted.erase(n)
		deadline = Time.get_ticks_msec() + Protocol.STALL_MS
		return
	stream.append(Protocol.pack_pair(a, b))
	if stream.size() > 90:
		leave_room("同步缓冲溢出，已离开房间")

func _on_verify(round: int, n: int, digest: int) -> void:
	if phase != PLAY or round != round_id:
		return
	if local_cpu != null:
		if not predicted_hashes.has(n) or predicted_hashes[n] != digest:
			leave_room("人机状态校验不一致，已离开房间")
		else:
			predicted_hashes.erase(n)
		return
	if n < frame:
		return
	checks[n] = digest
	if n == frame and world != null:
		if int(checks[n]) != Protocol.digest(world.duel):
			leave_room("双方状态不同步，已离开房间")
		else:
			checks.erase(n)

func _on_over(round: int, result: String, reason: String) -> void:
	if round!=round_id or phase not in [PLAY,LOADING]:
		return
	if OS.is_debug_build():print("ROOM_RESULT round=",round," result=",result," received=",received)
	note = reason if not reason.is_empty() else result
	ending = true
	deadline = 0
	stall = 0
	if phase != PLAY or stream.is_empty():
		phase = OVER

func _on_to_lobby(reason: String) -> void:
	if code<=0: return
	var was_match := phase >= LOADING
	_reset_match()
	var count := 0
	for o in occupied:
		if bool(o):
			count += 1
	phase = WAITING if count < 2 else ROOM
	note = reason
	_restore_input()
	if was_match:
		_go_lobby_scene()

func _on_ended(reason: String) -> void:
	join_nonce+=1
	var was_match := phase >= LOADING
	_reset_match()
	code = 0
	seat = -1
	clear_room()
	phase = LOBBY if _has_peer() else OFF
	note = reason
	if was_match:
		_go_lobby_scene()

func _on_notice(_code: int, message: String) -> void:
	note = message
	if phase == CONNECTING:
		_give_up(message)

func _on_lobby_info(count: int, open: int) -> void:
	online_players = count
	open_rooms = open

# --------------------------------------------------------------------- helpers

func _reset_match() -> void:
	local_cpu = null
	attack_held = false
	predicted.clear()
	predicted_hashes.clear()
	round_id = 0
	frame = 0
	countdown = 0
	received = 0
	sent = 0
	actions.reset()
	stream.clear()
	checks.clear()
	loaded = false
	stall = 0
	deadline = 0
	world = null
	ending = false

func _restore_input() -> void:
	restore_local()


func _ensure_token() -> void:
	if not token.is_empty():
		return
	var bytes := Crypto.new().generate_random_bytes(8)
	token = bytes.hex_encode()

func _in_arena() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == ARENA

func _go_lobby_scene() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path != LOBBY_SCENE:
		get_tree().call_deferred("change_scene_to_file", LOBBY_SCENE)

func _load_config() -> void:
	if is_web_client():
		return
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	address = String(cfg.get_value("server", "address", address))
	var value := int(cfg.get_value("server", "port", port))
	if value >= 1 and value <= 65535:
		port = value
	legacy_jd = address==JD_HOST and port==Protocol.PORT and not cfg.has_section_key("server","route_chosen")

func _save_config() -> void:
	# CI peers must not replace the last interactive server with a loopback port.
	if is_web_client() or DisplayServer.get_name()=="headless" or "--loopback-test" in OS.get_cmdline_user_args():
		return
	if address.strip_edges().is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("server", "address", address)
	cfg.set_value("server", "port", port)
	cfg.set_value("server", "route_chosen",true)
	cfg.save(CONFIG_PATH)
