extends "res://scripts/net/selection_peer.gd"

## Two-player ENet room. Only the host commits an ordered pair of inputs.
const Protocol=preload("res://scripts/net/protocol.gd")
const LOBBY="res://scenes/online.tscn"
const ARENA="res://scenes/arena.tscn"
const VERSION=Protocol.DIRECT_VERSION
const PORT=Protocol.PORT
const RECONNECT_MS:=7500
var _key:=""
var _reconnecting:=false
var _retry_at:=0
enum {OFF,CONNECTING,WAITING,ROOM,LOADING,PLAY,OVER}
var phase:=OFF
var code:=0
var rival:=0
var peer:ENetMultiplayerPeer
var note:="房主创建房间，另一位玩家输入房主的 IP 加入。"
var address:=""
var port:=PORT
var deadline:=0
var round_id:=0
var _last_set_result:=""
var countdown:=0
var frame:=0
var latency:=0
var stall:=0
var loaded:=false
var remote_loaded:=false
var pending:Array[int]=[]
var stream:Array[int]=[]
var sent:=0
var received:=0
var checks:={}
var actions := preload("res://scripts/net/input_queue.gd").new()
var local_frames:Array[int]=[]
const COUNT_IN=Protocol.COUNT_IN

func _ready():
	multiplayer.peer_connected.connect(_connected)
	multiplayer.peer_disconnected.connect(_lost)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_failed)

func connection_text() -> String:
	return "%d ms" % latency if latency>0 else "UDP"

func open(host:bool,ip:String,number:int):
	if not VersionClient.can_connect():
		note=VersionClient.status_text
		return
	if phase!=OFF: return
	if number<1 or number>65535:
		note="端口应为 1 至 65535"
		return
	if not host and not ip.is_valid_ip_address():
		note="请输入有效的房主 IP 地址"
		return
	seat=0 if host else 1
	address=ip
	port=number
	peer=ENetMultiplayerPeer.new()
	if host and "--loopback-test" in OS.get_cmdline_user_args():peer.set_bind_ip("127.0.0.1")
	var err:=peer.create_server(port,1) if host else peer.create_client(ip,port)
	if err!=OK:
		note="创建失败，请检查端口是否被占用" if host else "无法加入，请检查地址与端口"
		peer=null
		return
	clear_room()
	_reconnecting=false
	_retry_at=0
	_key="" if host else Crypto.new().generate_random_bytes(16).hex_encode()
	if host: draft.open()
	multiplayer.multiplayer_peer=peer
	phase=WAITING if host else CONNECTING
	note="等待对手加入" if host else "正在连接房主…"
	deadline=0 if host else Time.get_ticks_msec()+9000

func leave(reason:String="已离开房间",notify:=true):
	var back:=phase>=LOADING
	if notify and phase>=ROOM and peer and rival in multiplayer.get_peers():
		_depart.rpc_id(rival,draft.state.session)
		peer.host.flush()
	_reconnecting=false
	_retry_at=0
	_key=""
	phase=OFF
	deadline=0
	rival=0
	round_id=0
	latency=0
	note=reason
	if peer:
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
		peer.close()
		peer=null
	clear_room()
	if back: get_tree().call_deferred("change_scene_to_file",LOBBY)

func _process(_dt):
	_check_pending()
	if phase==OFF: return
	if deadline and Time.get_ticks_msec()>deadline:
		if _reconnecting:
			leave("未能恢复连接，房主可能已离开" if seat == 1 else "对手未能重新连接", false)
		elif phase == LOADING:
			leave("等待双方加载对战资源超时")
		else:
			leave("连接超时，请检查 IP、端口和网络")
		return
	if _retry_at and Time.get_ticks_msec()>=_retry_at:
		_retry_at=0
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
		peer.close()
		peer=ENetMultiplayerPeer.new()
		if peer.create_client(address,port)!=OK:
			_retry_at=Time.get_ticks_msec()+700
			return
		multiplayer.multiplayer_peer=peer
	if rival and peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED and rival in multiplayer.get_peers():
		var remote:=peer.get_peer(rival)
		if remote: latency=roundi(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func _connected(id:int):
	if phase not in [WAITING,CONNECTING] or rival!=0: return
	rival=id
	if not _reconnecting:deadline=Time.get_ticks_msec()+9000
	print("NET connected seat=",seat," rejoin=",_reconnecting)
	if seat==1:_hello.rpc_id(1,VERSION,_key,draft.state.session if _reconnecting else 0)


@rpc("any_peer","call_remote","reliable")
func _depart(session:int):
	if multiplayer.get_remote_sender_id()==rival and session==draft.state.session:
		leave("对手已主动离开房间",false)


func _connection_lost() -> void:
	if phase==OFF:return
	if not _reconnecting:
		if phase<ROOM or _key.is_empty():
			leave("连接中断，请检查游戏版本、地址与网络",false)
			return
		var back:=phase>=LOADING
		_reconnecting=true
		deadline=Time.get_ticks_msec()+RECONNECT_MS
		restore_local()
		loaded=false
		remote_loaded=false
		draft.invalidate()
		draft.needs_sync=false
		if back:get_tree().call_deferred("change_scene_to_file",LOBBY)
	rival=0
	latency=0
	if seat==0:
		phase=WAITING
		peer.refuse_new_connections=false
		note="对手掉线，正在等待重新连接…"
	else:
		phase=CONNECTING
		_retry_at=Time.get_ticks_msec()+650
		note="连接中断，正在恢复本次选角…"


func _lost(id:int):
	if rival==id:_connection_lost()


func _failed():
	if phase!=OFF and seat==1:_connection_lost()


func _guest() -> bool:
	return seat==0 and rival>1 and multiplayer.get_remote_sender_id()==rival

@rpc("any_peer","call_remote","reliable")
func _hello(version:int,key:String,session:int):
	if not _guest() or phase!=WAITING:return
	if _reconnecting and (session!=draft.state.session or key!=_key or version!=VERSION):
		# Keep the reserved seat available for the original peer.
		peer.disconnect_peer(rival)
		return
	if version!=VERSION or not Protocol.valid_token(key) or (not _reconnecting and session!=0):
		leave("连接信息无效，请使用相同版本并重新加入",false)
		return
	_key=key
	_reconnecting=false
	phase=ROOM
	deadline=0
	peer.refuse_new_connections=true
	_publish()


func _may_edit() -> bool:
	return phase==ROOM and rival>0


func _send_edit(cmd:Dictionary) -> void:
	if seat==1:
		_pick.rpc_id(1,cmd)
		return
	_accept_edit(0,cmd)


func _accept_edit(side:int,cmd:Dictionary) -> void:
	var before:=revision
	draft.accept(side,cmd)
	if revision!=before:
		assets.invalidate()
		loaded=false
		remote_loaded=false
	_publish()


@rpc("any_peer","call_remote","reliable")
func _pick(cmd:Dictionary) -> void:
	if _guest() and phase==ROOM:
		_accept_edit(1,cmd)


func _publish() -> void:
	if seat!=0 or rival<=1: return
	if phase==OVER and draft.state.can_start() and draft.between_games(_last_set_result):
		_reopen.rpc_id(rival,round_id,draft.for_seat(1))
		_reopen(round_id,draft.packet())
		return
	var snapshot:=draft.for_seat(1)
	snapshot.round=round_id
	_room.rpc_id(rival,snapshot)
	if phase in [ROOM,OVER] and draft.state.can_start():
		var ticket:Array=draft.state.config().ticket
		_begin.rpc_id(rival,round_id+1,ticket)
		_begin(round_id+1,ticket)


@rpc("authority","call_remote","reliable")
func _room(data:Dictionary) -> void:
	if seat!=1 or phase not in [CONNECTING,ROOM,PLAY,OVER]: return
	var first:=phase==CONNECTING
	if first and (_reconnecting and data.get("session")!=draft.state.session or typeof(data.get("round"))!=TYPE_INT or data.round<round_id):
		leave("直连房间已变更，请重新加入",false)
		return
	var accepted:=receive(data,first)
	if first:
		if accepted!=Draft.Result.UPDATED:
			leave("房主阵容无效，请重新连接")
			return
		round_id=data.round
		_reconnecting=false
		_retry_at=0
		phase=ROOM
		deadline=0


func _request_sync(number:int) -> void:
	if seat==1 and rival>0:
		_refresh.rpc_id(1,draft.state.session,number)
	elif seat==0:
		if phase==LOADING and number==round_id:
			_cancel_load()
		elif phase==ROOM:
			draft.needs_sync=false
			draft.outgoing.clear()
			_publish()


@rpc("any_peer","call_remote","reliable")
func _refresh(session:int,number:int) -> void:
	if not _guest() or session!=draft.state.session: return
	if phase==LOADING and number==round_id:
		_cancel_load()
	elif phase==ROOM:
		var data:=draft.for_seat(1)
		data.refresh=true
		_room.rpc_id(rival,data)


func _cancel_load() -> void:
	draft.invalidate()
	draft.needs_sync=false
	_reopen.rpc_id(rival,round_id,draft.for_seat(1))
	_reopen(round_id,draft.packet())


@rpc("authority","call_remote","reliable")
func _reopen(number:int,data:Dictionary) -> void:
	if phase not in [LOADING,ROOM,OVER] or number<round_id or data.get("session")!=draft.state.session:
		return
	if seat==1 and receive(data)<0: return
	var was_match:=phase!=ROOM
	round_id=number
	phase=ROOM
	deadline=0
	loaded=false
	remote_loaded=false
	restore_local()
	note="局间调整 · 重新准备" if Match.Series.active(draft.state.series) else "加载或阵容校验失败，请重新准备"
	if was_match:
		get_tree().call_deferred("change_scene_to_file",LOBBY)


@rpc("authority","call_remote","reliable")
func _begin(id:int,ticket:Array) -> void:
	if phase not in [ROOM,OVER] or id<=round_id: return
	if id!=round_id+1 or not draft.matches(ticket) or not draft.state.can_start():
		resync(id)
		return
	round_id=id
	sealed=draft.state.config()
	phase=LOADING
	deadline=Time.get_ticks_msec()+Protocol.LOAD_MS
	loaded=false
	remote_loaded=false
	checks.clear()
	pending.clear()
	stream.clear()
	frame=0
	sent=0
	received=0
	stall=0
	actions.reset()
	local_frames.clear()
	countdown=Protocol.countdown_for(sealed)
	_load_round.call_deferred(id,sealed)


func _load_round(id:int,config:Dictionary) -> void:
	if phase!=LOADING or round_id!=id or sealed!=config: return
	await get_tree().create_timer(.22).timeout
	if phase!=LOADING or round_id!=id or sealed!=config: return
	var success:=await assets.prepare(get_tree(),config)
	if phase!=LOADING or round_id!=id or sealed!=config: return
	if not success or not draft.matches(config.ticket) or enter_arena(config)!=OK:
		resync(id)


func arena_loaded() -> void:
	if phase!=LOADING or loaded: return
	if not draft.matches(sealed.get("ticket")):
		resync(round_id)
		return
	loaded=true
	if seat==1:
		_loaded.rpc_id(1,round_id,sealed.ticket)
	else:
		_start_if_ready()


@rpc("any_peer","call_remote","reliable")
func _loaded(id:int,ticket:Array) -> void:
	if not _guest() or phase!=LOADING or id!=round_id or remote_loaded: return
	if not draft.matches(ticket) or ticket!=sealed.get("ticket"):
		_cancel_load()
		return
	remote_loaded=true
	_start_if_ready()


func _start_if_ready() -> void:
	if phase==LOADING and loaded and remote_loaded:
		_go.rpc_id(rival,round_id,sealed.ticket)
		_go(round_id,sealed.ticket)


@rpc("authority","call_remote","reliable")
func _go(id:int,ticket:Array) -> void:
	if phase!=LOADING or id!=round_id or not loaded: return
	if not draft.matches(ticket) or sealed.get("ticket")!=ticket:
		leave("双方开战阵容不符")
		return
	phase=PLAY
	deadline=Time.get_ticks_msec()+10000


static func pack_input(input:Dictionary) -> int:
	return Protocol.pack_input(input)

static func unpack_input(bits:int) -> Dictionary:
	return Protocol.unpack_input(bits)

static func valid(bits:int) -> bool:
	return Protocol.valid(bits)


@rpc("any_peer","call_remote","reliable")
func _intent(id:int,n:int,bits:int):
	if not _guest() or phase!=PLAY or id!=round_id: return
	if not valid(bits) or n!=received or pending.size()>=60:
		leave("对端输入异常，已结束本局")
		return
	received+=1
	pending.append(bits)

@rpc("authority","call_remote","reliable")
func _commit(id:int,n:int,a:int,b:int):
	if phase!=PLAY or id!=round_id: return
	if n!=received or not valid(a) or not valid(b) or stream.size()>=90:
		leave("对局数据异常，请重新连接")
		return
	received+=1
	stream.append(Protocol.pack_pair(a,b))

func _input(event: InputEvent) -> void:
	if phase == PLAY and not OS.has_feature("android") and event.is_action_pressed("p1_attack"):
		actions.attack_edge = true

func step(arena,input:Dictionary):
	if phase!=PLAY: return
	# Sample once, even when ENet momentarily stalls. Retain one-shot keys.
	var bits := 1
	var target := frame + local_frames.size() if seat == 0 else sent
	var barrier:=Protocol.locked(arena.duel,countdown)
	if barrier==0:
		actions.sample(input)
	else:
		actions.reset()
	var send_now:=Protocol.may_send(barrier,target-frame)
	if send_now and seat == 0 and local_frames.size() < 4:
		local_frames.append(actions.take())
	elif send_now and seat == 1 and sent - frame < Protocol.lookahead(latency):
		_intent.rpc_id(1,round_id,sent,actions.take())
		sent += 1
	if seat==0 and not local_frames.is_empty() and pending.size()>=(3 if frame==0 else 1):
		bits=local_frames.pop_front()
		var guest:int=pending.pop_front()
		_commit.rpc_id(rival,round_id,frame,bits,guest)
		stream.append(Protocol.pack_pair(bits,guest))
	if stream.is_empty():
		stall+=1
		return
	stall=0
	deadline=Time.get_ticks_msec()+10000
	# Drain brief packet bursts without letting clients set the host's clock.
	for k in (2 if seat==1 and stream.size()>2 else 1):
		if k>0 and (arena.duel.finisher_left>0 or arena.duel.victory_left>0):break
		var pair:int=stream.pop_front()
		frame+=1
		if countdown>0:
			countdown-=1
			if arena.intro_active:
				arena.sync_online_intro(frame)
		else: arena._advance_match(Protocol.unpack_pair(pair))
		if arena.duel.settled():
			_last_set_result=arena.duel.result
			phase=OVER
			deadline=0
			if seat==0:
				draft.state.reset_locks()
				draft.state.version+=1
				_publish()
			break
		if frame%120==0:
			if seat==0: _verify.rpc_id(rival,round_id,frame,_digest(arena.duel))
			elif not _compare(frame,_digest(arena.duel)): return

# The hash and local simulation can arrive in either order.
func _compare(n:int,value:int)->bool:
	if not checks.has(n):
		checks[n]=value
	elif checks[n]!=value:
		leave("双方状态不同步，请使用相同版本")
		return false
	else: checks.erase(n)
	return true

static func _digest(d) -> int:
	return Protocol.digest(d)

@rpc("authority","call_remote","reliable")
func _verify(id:int,n:int,value:int):
	if phase==PLAY and id==round_id and n%120==0 and absi(n-frame)<=90: _compare(n,value)

func rematch() -> void:
	if phase!=OVER or votes[seat] or not draft.matches(sealed.get("ticket")): return
	if seat==0:
		if draft.state.lock(0,true): _publish()
	else:
		_again.rpc_id(1,round_id,sealed.ticket)


@rpc("any_peer","call_remote","reliable")
func _again(id:int,ticket:Array) -> void:
	if _guest() and id==round_id and phase==OVER and draft.matches(ticket) and draft.state.lock(1,true):
		_publish()
