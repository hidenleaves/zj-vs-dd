extends RefCounted
## Two real clients. The only injected transport events are a re-ordered
## selection, a stale copy of an authoritative packet, and a wrong load receipt.
const Draft=preload("res://scripts/net/selection_sync.gd")
const Relay=Draft.Relay
const STANDARD=[[4,2,0],[6,5,1]]
const UMBRELLA=[[8,2,0],[6,7,1]]
var suite
var net
var rpc_api

func _wait(label:String,predicate:Callable,limit:=9000) -> bool:
	var end:=Time.get_ticks_msec()+limit
	while not predicate.call() and Time.get_ticks_msec()<end:
		await suite.process_frame
	if not predicate.call():
		suite.fail(label+" phase="+str(net.phase)+" online="+str(net.online)+" note="+net.note+" data="+str(net.draft.packet()))
		return false
	suite.check(true,label)
	return true

func visible(side:int,row:Array)->Array:
	return row if side==net.seat else Draft.roster_order(row)

func projected(rows:Array)->Array:
	return [visible(0,rows[0]),visible(1,rows[1])]

func _lock() -> bool:
	var plan:Dictionary=net.draft.state.config()
	var ok:bool=await net.assets.prepare(suite,plan)
	if not ok or not net.draft.matches(plan.ticket) or not net.choose(plan.codes[net.seat],true):
		suite.fail("complete load and vote "+str(plan.ticket))
		return false
	return true

func drive(runner,rows:Array=STANDARD) -> bool:
	suite=runner
	net=suite.net
	rpc_api=suite.root.get_node("NetServer")
	var host:bool=net.seat==0
	var code:int=net.code
	var initial:=[[2,4,0],[1,5,6]]
	suite.check(net.draft.state.teams[net.seat].is_empty(),"human starts empty")
	for length in range(1,4):
		var prefix:Array=initial[net.seat].slice(0,length)
		suite.check(net.choose_team(prefix),"send ordered prefix")
		if not await _wait("row ACK",func():return net.draft.state.teams[net.seat]==prefix and not net.draft.waiting()):return false
		if length<3:
			suite.check(net.choices[net.seat]==-1 and not net.choose(-1,true),"no partial team ready")
	if not await _wait("both complete",func():return net.draft.state.teams==projected(initial)):return false
	print("ROW_ACK_OK seat=",net.seat," rows=",net.draft.state.teams)
	var original:Dictionary=net.draft.state.config()
	var stale:Dictionary=net.draft.packet()
	stale.merge({code=code,phase="room",online=[true,true],occupied=[true,true],round=0,ai_level=net.ai_level,cpu_seed=net.cpu_seed})
	suite.check(original.mode==3,"explicit team mode on both clients")
	if host:
		if not await _wait("guest first ready",func():return net.votes[1]):return false
		suite.check(net.choose_mode(1),"mode change invalidates peer vote")
	else:
		suite.check(not net.choose_mode(1) and not net.choose_map(3),"guest cannot change format or map")
		if not await _lock():return false
	if not await _wait("single format",func():return net.mode==1):return false
	suite.check(net.votes==[false,false] and net.assets.ticket.is_empty(),"votes and loads invalid after mode change")
	if not host:
		suite.check(net.choose(6,false),"edit single selection")
	else:
		if not await _wait("guest single selection",func():return net.choices[1]==6):return false
		suite.check(net.choose_mode(3),"restore teams")
	if not await _wait("team format",func():return net.mode==3):return false
	suite.check(net.draft.state.teams==original.teams and net.draft.state.singles[1]==6,"preserve each format separately")
	# Make the host wait for an acknowledgement. Under jitter, a subsequent
	# host edit may otherwise arrive in the same poll as the restored teams.
	if not host:
		if not await _lock():return false
	else:
		if not await _wait("guest saw restored teams",func():return net.votes[1]):return false
		# Intentionally hold back the old packet, then deliver it twice.
		var old:Dictionary=net.draft.propose(0,Draft.Action.PICK,Relay.encode([4,0,2]))
		var latest:Dictionary=net.draft.propose(0,Draft.Action.PICK,Relay.encode(rows[0]))
		suite.check(not net.choose(net.choices[0],true),"no ready while full order pending")
		rpc_api.request_selection(code,latest)
		if not await _wait("latest full pick",func():return not net.draft.waiting() and net.draft.state.teams[0]==visible(0,rows[0])):return false
		await suite.create_timer(.32).timeout
		for n in 2:rpc_api.request_selection(code,old)
		rpc_api.request_selection(code,latest)
		suite.check(net.choose_map(3),"map after delayed packet")
	if not await _wait("delayed packet ignored",func():return net.map_id==3 and net.draft.state.teams[0]==visible(0,rows[0])):return false
	var stamp:Dictionary=net.draft.state.config()
	if host:
		if not await _lock():return false
	else:
		if not await _wait("host loaded original bench",func():return net.votes[0]):return false
		suite.check(net.choose(Relay.encode([1,6,5]),false),"swap only second and third")
	if not await _wait("bench update",func():return net.revision>stamp.revision and net.draft.state.teams[1]==visible(1,[1,6,5])):return false
	suite.check(net.votes==[false,false] and net.assets.ticket.is_empty() and not net.assets.ready_for(stamp),"same starter still invalidates readiness and resources")
	var revision:int=net.revision
	net._on_room(stale)
	suite.check(net.revision==revision and net.draft.state.teams[1]==visible(1,[1,6,5]),"old full room state ignored")
	if host:
		var vote:Dictionary=net.draft.propose(0,Draft.Action.VOTE,1)
		vote.ticket=stamp.ticket.duplicate()
		rpc_api.request_selection(code,vote)
		if not await _wait("old vote acknowledged but not ready",func():return not net.draft.waiting()):return false
		suite.check(not net.votes[0],"old ticket cannot start")
		suite.check(net.choose_map(4),"publish reconnect barrier")
	if not await _wait("reconnect barrier",func():return net.map_id==4):return false
	print("ROOM_DELAY_OK seat=",net.seat," stale_ms=320 revision=",net.revision," full=",net.choices)
	var old_epoch:int=net.draft.epoch
	if not host:
		# Close the real transport without releasing the seat.
		net.peer_ref.disconnect_peer(1)
		if not await _wait("disconnect observed",func():return net.phase==net.CONNECTING):return false
	else:
		if not await _wait("peer offline",func():return not net.online[1]):return false
	if not await _wait("automatic rejoin",func():return net.phase==net.ROOM and net.online==[true,true] and net.draft.epoch>old_epoch,15000):return false
	suite.check(net.draft.state.teams==projected([rows[0],[1,6,5]]) and not net.votes.has(true),"preserve order but clear ready on reconnect")
	if host:
		suite.check(net.choose_map(2),"leave barrier")
	if not await _wait("leave barrier",func():return net.map_id==2):return false
	if not host:
		stale.join_nonce=net.join_nonce
		net.leave_room()
		net._on_joined(code,1,stale)
		suite.check(net.phase==net.LOBBY,"stale join nonce ignored")
		await suite.create_timer(.45).timeout
		net.join_room(code)
	else:
		if not await _wait("guest really left",func():return net.phase==net.WAITING and not net.occupied[1]):return false
		suite.check(net.choose_map(3),"host edit while waiting")
	if not await _wait("re-entered",func():return net.phase==net.ROOM and net.occupied[1] and net.map_id==3):return false
	suite.check(net.draft.state.teams[0]==visible(0,rows[0]) and net.draft.state.teams[1].is_empty(),"fresh seat, no old vote or bench")
	if not host:
		suite.check(net.choose(Relay.encode(rows[1]),false),"final order")
	if not await _wait("final rows",func():return net.draft.state.teams==projected(rows) and not net.draft.waiting()):return false
	suite.check(net.draft.hidden() and net.choices[1-net.seat]==Relay.encode(Draft.roster_order(rows[1-net.seat])),"no hidden order in team code")
	print("ROOM_REENTRY_OK seat=",net.seat," epoch=",net.draft.epoch," final=",net.choices)
	var before:Dictionary=net.draft.state.config()
	if not await _lock():return false
	if host:
		if not await _wait("loading first attempt",func():return net.phase==net.LOADING):return false
		rpc_api.request_loaded(code,net.round_id,original.ticket)
	if not await _wait("stale load cancels both starts",func():return net.phase==net.ROOM and net.round_id==1 and net.revision>before.revision):return false
	suite.check(not net.loaded and net.votes==[false,false] and net.assets.ticket.is_empty() and net.sealed.is_empty(),"no old arena or loaded flag")
	print("ROOM_STALE_LOAD_CANCELLED seat=",net.seat," old=",before.ticket," retry=",net.draft.state.config().ticket)
	return await _lock()
