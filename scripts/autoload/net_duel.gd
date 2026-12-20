extends Node

const Relay=preload("res://scripts/combat/relay.gd")
## Two-player ENet room. Only the host commits an ordered pair of inputs.
const Protocol=preload("res://scripts/net/protocol.gd")
const LOBBY="res://scenes/online.tscn"
const ARENA="res://scenes/arena.tscn"
const VERSION=31
const PORT=24760
const NAMES=["玄铃","ZJ","拳术师","鸣人","砚秋","玄一","青崖剑使"]
const BUTTONS=["jump","burst","attack","guard","skill","ranged","ultimate"]
enum {OFF,CONNECTING,WAITING,ROOM,LOADING,PLAY,OVER}
var phase:=OFF
var seat:=0
var rival:=0
var peer:ENetMultiplayerPeer
var choices:=[0,2]
var votes:=[false,false]
var map_id:=0
var note:="房主创建房间，另一位玩家输入房主的 IP 加入。"
var address:=""
var port:=PORT
var deadline:=0
var round_id:=0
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
var saved:=[]
var checks:={}
var buffered:=0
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
	saved=[GameInput.solo,GameInput.roster.duplicate(),GameInput.xuanling.duplicate(),GameInput.map_id]
	choices=[0,2]
	votes=[false,false]
	map_id=0
	multiplayer.multiplayer_peer=peer
	phase=WAITING if host else CONNECTING
	note="等待对手加入" if host else "正在连接房主…"
	deadline=0 if host else Time.get_ticks_msec()+9000

func leave(reason:String="已离开房间"):
	var back:=phase>=LOADING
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
	if not saved.is_empty():
		GameInput.solo=saved[0]
		GameInput.roster=saved[1]
		GameInput.xuanling=saved[2]
		GameInput.map_id=saved[3]
		saved=[]
	if back: get_tree().call_deferred("change_scene_to_file",LOBBY)

func _process(_dt):
	if phase==OFF: return
	if deadline and Time.get_ticks_msec()>deadline:
		leave("连接超时，请检查 IP、端口和网络")
		return
	if rival and peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED and rival in multiplayer.get_peers():
		var remote:=peer.get_peer(rival)
		if remote: latency=roundi(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func _connected(id:int):
	if phase not in [WAITING,CONNECTING] or rival!=0: return
	rival=id
	deadline=Time.get_ticks_msec()+9000
	print("NET connected seat=",seat)
	if seat==1: _hello.rpc_id(1,VERSION)

func _lost(id:int):
	if phase!=OFF and rival==id:
		leave("版本验证时连接中断，请检查两边的游戏包版本和网络" if phase==CONNECTING else "对手已离线，房间已关闭")

func _failed():
	if phase!=OFF:
		leave("版本验证时连接中断，请检查两边的游戏包版本和网络" if phase==CONNECTING and rival>0 else "连接已断开，请检查房主 IP 和端口后重试")

func _guest() -> bool:
	return seat==0 and rival>1 and multiplayer.get_remote_sender_id()==rival

@rpc("any_peer","call_remote","reliable")
func _hello(version:int):
	if not _guest() or phase!=WAITING: return
	if version!=VERSION:
		leave("版本不一致，请双方使用相同的游戏包")
		return
	phase=ROOM
	deadline=0
	peer.refuse_new_connections=true
	_publish()

func choose(id:int,locked:bool):
	if phase!=ROOM or not Relay.legal(id): return
	if seat==1:
		_pick.rpc_id(1,id,locked)
	else:
		choices[0]=id
		votes[0]=locked
		_publish()

func choose_map(id:int):
	if phase!=ROOM or seat!=0 or votes[0] or id<0 or id>=GameInput.MAP_NAMES.size(): return
	map_id=id
	_publish()

@rpc("any_peer","call_remote","reliable")
func _pick(id:int,locked:bool):
	if not _guest() or phase!=ROOM or not Relay.legal(id): return
	choices[1]=id
	votes[1]=locked
	_publish()

func _publish():
	_room.rpc_id(rival,choices[0],choices[1],votes[0],votes[1],map_id)
	if votes[0] and votes[1]:
		_begin.rpc_id(rival,round_id+1)
		_begin(round_id+1)

@rpc("authority","call_remote","reliable")
func _room(a:int,b:int,x:bool,y:bool,map:int):
	if phase not in [CONNECTING,ROOM,PLAY,OVER] or not Relay.legal(a) or not Relay.legal(b): return
	if map<0 or map>=GameInput.MAP_NAMES.size(): return
	if phase==CONNECTING:
		phase=ROOM
		deadline=0
	choices=[a,b]
	votes=[x,y]
	map_id=map

@rpc("authority","call_remote","reliable")
func _begin(id:int):
	if phase not in [ROOM,OVER] or id!=round_id+1: return
	round_id=id
	phase=LOADING
	AdventureRun.cancel_battle()
	deadline=Time.get_ticks_msec()+15000
	votes=[false,false]
	loaded=false
	remote_loaded=false
	checks.clear()
	pending.clear()
	stream.clear()
	frame=0
	sent=0
	received=0
	stall=0
	buffered=0
	local_frames.clear()
	countdown=COUNT_IN
	GameInput.solo=false
	GameInput.map_id=map_id
	for i in 2:
		GameInput.roster[i]=maxi(0,Relay.lead(choices[i])-1)
		GameInput.xuanling[i]=Relay.lead(choices[i])==0
	get_tree().call_deferred("change_scene_to_file",ARENA)

func arena_loaded():
	if phase!=LOADING: return
	loaded=true
	if seat==1: _loaded.rpc_id(1,round_id)
	else: _start_if_ready()

@rpc("any_peer","call_remote","reliable")
func _loaded(id:int):
	if not _guest() or phase!=LOADING or id!=round_id: return
	remote_loaded=true
	_start_if_ready()

func _start_if_ready():
	if loaded and remote_loaded:
		_go.rpc_id(rival)
		_go()

@rpc("authority","call_remote","reliable")
func _go():
	if phase==LOADING and loaded:
		phase=PLAY
		deadline=Time.get_ticks_msec()+10000

static func pack_input(input:Dictionary) -> int:
	var bits:=clampi(input.get("axis",0),-1,1)+1
	for i in BUTTONS.size():
		if input.get(BUTTONS[i],false): bits|=4<<i
	return bits

static func unpack_input(bits:int) -> Dictionary:
	var intent:={axis=(bits&3)-1}
	for i in BUTTONS.size(): intent[BUTTONS[i]]=bool(bits&(4<<i))
	return intent

static func valid(bits:int) -> bool:
	return bits>=0 and bits<512 and (bits&3)!=3 and (not (bits&256) or bool(bits&64))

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
	stream.append(a|(b<<9))

func step(arena,input:Dictionary):
	if phase!=PLAY: return
	# Sample once, even when ENet momentarily stalls. Retain one-shot keys.
	var bits:=pack_input(input)
	if seat==0:
		if local_frames.size()<4:
			local_frames.append((bits|buffered) if frame+local_frames.size()>=COUNT_IN else 1)
			buffered=0
		else:
			buffered|=bits&~3
	elif sent-frame>=45:
		buffered|=bits&~3
	if seat==1 and sent-frame<45:
		_intent.rpc_id(1,round_id,sent,(bits|buffered) if sent>=COUNT_IN else 1)
		buffered=0
		sent+=1
	if seat==0 and pending.size()>=(3 if frame==0 else 1):
		bits=local_frames.pop_front()
		var guest:int=pending.pop_front()
		_commit.rpc_id(rival,round_id,frame,bits,guest)
		stream.append(bits|(guest<<9))
	if stream.is_empty():
		stall+=1
		return
	stall=0
	deadline=Time.get_ticks_msec()+10000
	# Drain brief packet bursts without letting clients set the host's clock.
	for k in (2 if seat==1 and stream.size()>2 else 1):
		var pair:int=stream.pop_front()
		frame+=1
		if countdown>0:
			countdown-=1
			if arena.intro_active:
				arena.sync_online_intro(COUNT_IN-countdown)
		else: arena._advance_match([unpack_input(pair&511),unpack_input(pair>>9)])
		if arena.duel.result:
			phase=OVER
			deadline=0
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

func rematch():
	if phase!=OVER or votes[seat]: return
	if seat==0:
		votes[0]=true
		_publish()
	else:
		_again.rpc_id(1,round_id)

@rpc("any_peer","call_remote","reliable")
func _again(id:int):
	if _guest() and id==round_id and phase==OVER:
		votes[1]=true
		_publish()
