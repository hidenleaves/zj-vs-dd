extends RefCounted
## One authoritative editor per room, and one replica per network client.
## version orders snapshots (including acknowledgements). revision identifies
## the exact load plan. epoch invalidates in-flight commands on a seat/mode change.
const Editor = preload("res://scripts/select/selection_state.gd")
const Match = Editor.Match
const Relay = Match.Relay
const Stages = Match.Stages
enum Action { PICK, MAP, MODE, VOTE, ROW }
enum Result { INVALID=-2, OLD=-1, SAME=0, UPDATED=1 }

var state := Editor.new()
var epoch := 1
var acks := [0,0]
var sequence := 0
var outgoing := {}
var needs_sync := false


func open(vs_cpu:=false) -> void:
	state=Editor.new()
	state.session=randi_range(1,2147483646)
	state.singles=[2,1]
	if vs_cpu:
		state.cpu[1]=true
		state.teams[1]=Editor.random_team()
		state.singles[1]=state.teams[1][0]
	state.reset_locks()
	state.refresh_preview()
	epoch=1
	acks=[0,0]
	sequence=0
	outgoing.clear()
	needs_sync=false


func invalidate(freed:=-1) -> void:
	# A returning player keeps their own choices, a new occupant starts fresh.
	if freed in [0,1]:
		state.singles[freed]=[2,1][freed]
		state.teams[freed]=[]
		state.edit_slot[freed]=0
	state.reset_locks()
	state.refresh_preview()
	state.version+=1
	state.revision+=1
	epoch+=1
	outgoing.clear()


func choices() -> Array:
	if state.mode==Relay.TEAM:
		return [Relay.encode(state.teams[0]),Relay.encode(state.teams[1])]
	return Relay.codes(state.pair(),state.mode)


func packet() -> Dictionary:
	return {session=state.session, mode=state.mode, version=state.version, revision=state.revision,
			map_id=state.map_id, epoch=epoch, acks=acks.duplicate(), votes=state.locks.duplicate(),
			choices=choices(), team_rows=state.teams.duplicate(true),
			team_codes=[Relay.encode(state.teams[0]),Relay.encode(state.teams[1])],
			solo_codes=Relay.codes([[state.singles[0]],[state.singles[1]]],Relay.SINGLE),
			cpu=state.cpu.duplicate()}


static func flags(data:Variant) -> bool:
	return data is Array and data.size()==2 and typeof(data[0])==TYPE_BOOL and typeof(data[1])==TYPE_BOOL


static func valid(data:Dictionary) -> bool:
	for k in ["session","epoch","revision","version","mode"]:
		if typeof(data.get(k))!=TYPE_INT or data[k]<1:
			return false
	if data.version<data.revision or data.epoch>data.revision or not Stages.valid(data.get("map_id")):
		return false
	if not flags(data.get("votes")) or not flags(data.get("cpu")) or data.cpu[0] or (data.cpu[1] and not data.votes[1]):
		return false
	if not data.get("acks") is Array or data.acks.size()!=2:
		return false
	for value in data.acks:
		if typeof(value)!=TYPE_INT or value<0:
			return false
	if data.mode not in [Relay.TEAM,Relay.SINGLE] or Relay.lineup(data.get("solo_codes"),Relay.SINGLE).is_empty():
		return false
	for key in ["choices","team_rows","team_codes"]:
		if not data.get(key) is Array or data[key].size()!=2:return false
	for i in 2:
		var row:Variant=data.team_rows[i]
		if not Relay.valid_draft(row) or typeof(data.team_codes[i])!=TYPE_INT or data.team_codes[i]!=Relay.encode(row):
			return false
		if typeof(data.choices[i])!=TYPE_INT or (data.cpu[i] and not Relay.valid(row)):
			return false
		if data.mode==Relay.TEAM and not Relay.valid(row):
			for voter in 2:
				if data.votes[voter] and not data.cpu[voter]:return false
	return data.choices==(data.team_codes if data.mode==Relay.TEAM else data.solo_codes)


func install(data:Dictionary, first:=false) -> int:
	if not valid(data):
		return Result.INVALID
	if not first:
		if data.session!=state.session or data.version<state.version or data.revision<state.revision or data.epoch<epoch:
			return Result.OLD
		if data.version==state.version:
			var current:=packet()
			for key in current:
				if current[key]!=data[key]:
					return Result.INVALID
			return Result.SAME
		if data.acks[0]<acks[0] or data.acks[1]<acks[1]:
			return Result.OLD
		if data.cpu!=state.cpu:
			return Result.INVALID
		if data.revision==state.revision:
			# A new ready/ack version may not also rewrite a saved inactive row.
			var before:=packet()
			for key in ["mode","map_id","epoch","choices","team_rows","team_codes","solo_codes"]:
				if before[key]!=data[key]:return Result.INVALID
		if data.mode!=state.mode and data.epoch==epoch:
			return Result.INVALID
	if first or data.epoch!=epoch:
		outgoing.clear()
		needs_sync=false
	if first:
		sequence=0
	acks=data.acks.duplicate()
	epoch=data.epoch
	state.session=data.session
	state.mode=data.mode
	state.version=data.version
	state.revision=data.revision
	state.map_id=data.map_id
	state.locks=data.votes.duplicate()
	state.cpu=data.cpu.duplicate()
	state.teams=data.team_rows.duplicate(true)
	var pair:=Relay.lineup(data.solo_codes,Relay.SINGLE)
	state.singles=[pair[0][0],pair[1][0]]
	state.refresh_preview()
	_acknowledge()
	return Result.UPDATED


func waiting() -> bool:
	return needs_sync or not outgoing.is_empty()


func propose(side:int,action:int,value:Variant) -> Dictionary:
	if side not in [0,1] or state.cpu[side] or needs_sync or outgoing.has(Action.VOTE) or outgoing.has(Action.MODE):
		return {}
	if action!=Action.ROW and typeof(value)!=TYPE_INT:return {}
	var config:=state.config()
	if action==Action.VOTE:
		if waiting() or config.is_empty() or value not in [0,1] or state.locks[side]==bool(value):
			return {}
	elif not state.editable(side):
		return {}
	elif action==Action.PICK:
		if Relay.lineup([value,value],state.mode).is_empty():
			return {}
	elif action==Action.ROW:
		if state.mode!=Relay.TEAM or not Relay.valid_draft(value) or value.size()>=Relay.TEAM:
			return {}
		value=value.duplicate()
	elif action==Action.MODE:
		if side!=0 or value not in [Relay.SINGLE,Relay.TEAM] or value==state.mode:
			return {}
	elif action==Action.MAP:
		if side!=0 or not Stages.valid(value):
			return {}
	else:
		return {}
	if action in [Action.ROW,Action.PICK]:
		# The full prefix supersedes earlier unsent / in-flight prefixes.
		outgoing.erase(Action.ROW)
		outgoing.erase(Action.PICK)
	sequence=maxi(sequence,acks[side])+1
	# Edits only need an editor identity. Only a ready vote carries a match ticket.
	var request:={seq=sequence,epoch=epoch,action=action,value=value,session=state.session,
			revision=state.revision,mode=state.mode}
	if action==Action.VOTE:request.ticket=config.ticket.duplicate()
	outgoing[action]={seq=sequence,side=side,value=value.duplicate() if value is Array else value}
	return request


# Consume each sequence exactly once. Each edit contains the whole ordered
# prefix, allowing both sides to edit concurrently. Votes bind BOTH complete rows.
func accept(side:int,request:Dictionary) -> bool:
	if side not in [0,1] or state.cpu[side]:
		return false
	for key in ["seq","action","epoch","session","revision","mode"]:
		if typeof(request.get(key))!=TYPE_INT:return false
	if request.session!=state.session or request.epoch!=epoch or request.mode!=state.mode:
		return false
	if request.revision<1 or request.revision>state.revision or request.seq<=acks[side] or request.seq>acks[side]+65536:
		return false
	var value:Variant=request.get("value")
	if request.action==Action.ROW:
		if state.mode!=Relay.TEAM or not Relay.valid_draft(value) or value.size()>=Relay.TEAM:return false
	elif typeof(value)!=TYPE_INT:return false
	acks[side]=request.seq
	state.version+=1
	var accepted:=false
	if request.action==Action.VOTE:
		var at:=Match.from_ticket(request.get("ticket"))
		if value in [0,1] and not at.is_empty() and request.revision==state.revision and at.ticket==state.config().get("ticket"):
			accepted=state.lock(side,bool(value))
	elif state.editable(side):
		match request.action:
			Action.ROW:
				accepted=state.replace_team(side,value)
			Action.PICK:
				var pair:=Relay.lineup([value,value],state.mode)
				if not pair.is_empty():
					if state.mode==Relay.TEAM:
						accepted=state.replace_team(side,pair[0])
					else:
						accepted=state.choose(side,pair[0][0])
			Action.MAP:
				if side==0:
					accepted=state.set_map(value)
			Action.MODE:
				if side==0 and state.set_mode(value):
					epoch+=1
					accepted=true
		if accepted and request.action in [Action.ROW,Action.PICK]:
			state.reset_locks()
			state.refresh_preview()
	_acknowledge()
	return accepted


func _acknowledge() -> void:
	for action in outgoing.keys():
		var cmd:Dictionary=outgoing[action]
		if acks[cmd.side]<cmd.seq:
			continue
		# A lead alone is insufficient. A disagreement requires an explicit
		# authoritative refresh and never counts as a successful ready vote.
		if action==Action.PICK and choices()[cmd.side]!=cmd.value:
			needs_sync=true
		if action==Action.ROW and state.teams[cmd.side]!=cmd.value:
			needs_sync=true
		if action==Action.MAP and state.map_id!=cmd.value:
			needs_sync=true
		outgoing.erase(action)


func matches(ticket:Variant) -> bool:
	return not waiting() and not Match.from_ticket(ticket).is_empty() and state.config().get("ticket")==ticket


func copy_view(view,side:int) -> void:
	var reset:bool=view.session!=state.session or view.mode!=state.mode
	var old_preview:Array=view.preview.duplicate()
	var old_pair:Array=view.pair()
	var old_locks:Array=view.locks.duplicate()
	view.session=state.session
	view.map_id=state.map_id
	view.mode=state.mode
	view.revision=state.revision
	view.version=state.version
	view.singles=state.singles.duplicate()
	view.teams=state.teams.duplicate(true)
	view.locks=state.locks.duplicate()
	view.cpu=state.cpu.duplicate()
	if outgoing.has(Action.PICK) and side in [0,1] and not view.locks[side]:
		var code:int=outgoing[Action.PICK].value
		if view.mode==Relay.TEAM:
			view.teams[side]=Relay.decode(code)
		else:
			view.singles[side]=Editor.Roster.network_slot(code)
	if outgoing.has(Action.ROW) and side in [0,1] and not view.locks[side]:
		view.teams[side]=outgoing[Action.ROW].value.duplicate()
	if outgoing.has(Action.MAP):
		view.map_id=outgoing[Action.MAP].value
	for i in 2:
		if reset or i!=side or view.teams[i]!=old_pair[i]:
			view.edit_slot[i]=view.next_slot(i) if view.teams[i].size()<Relay.TEAM and i==side else 0
	view.refresh_preview()
	# An unrelated room acknowledgement cannot move the local cursor.
	if not reset and side in [0,1] and view.mode==Relay.TEAM and not view.locks[side] and not old_locks[side] and old_pair[side]==view.teams[side]:
		view.preview[side]=old_preview[side]
