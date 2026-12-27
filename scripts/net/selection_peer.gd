extends Node
## Shared client-side contract for dedicated rooms and direct ENet.
const Draft = preload("res://scripts/net/selection_sync.gd")
const Match = Draft.Match
const Loader = preload("res://scripts/select/match_loader.gd")
const Relay = Match.Relay

var draft:=Draft.new()
var assets:=Loader.new()
var sealed:Dictionary={}
var seat:=-1
var saved:=[]
var last_edit:=0
var choices:Array:
	get: return draft.choices()
var votes:Array:
	get: return draft.state.locks
var map_id:int:
	get: return draft.state.map_id
var mode:int:
	get: return draft.state.mode
var revision:int:
	get: return draft.state.revision


func _may_edit() -> bool:
	return false


func _send_edit(_cmd:Dictionary) -> void:
	pass


func _request_sync(_round_id:int) -> void:
	pass


func _submit(action:int,value:Variant) -> bool:
	if not _may_edit():
		return false
	var cmd:=draft.propose(seat,action,value)
	if cmd.is_empty():
		return false
	last_edit=Time.get_ticks_msec()
	_send_edit(cmd)
	return true


func choose(id:int,locked:bool) -> bool:
	if seat not in [0,1] or choices.size()!=2:
		return false
	if locked or votes[seat]:
		# Lock and edit are separate operations. A lock may reference only
		# the last acknowledged code (including reserves and exact order).
		if id!=choices[seat]:
			return false
		return _submit(Draft.Action.VOTE,int(locked))
	return _submit(Draft.Action.PICK,id)


func choose_team(row:Array) -> bool:
	if mode!=Relay.TEAM or seat not in [0,1] or votes[seat] or not Relay.valid_draft(row):
		return false
	return _submit(Draft.Action.PICK,Relay.encode(row)) if Relay.valid(row) else _submit(Draft.Action.ROW,row)


func choose_map(stage:int) -> bool:
	return _submit(Draft.Action.MAP,stage)


func vote_map(stage:int)->bool:
	return _submit(Draft.Action.BALLOT,stage)


func choose_length(length:int)->bool:
	return _submit(Draft.Action.LENGTH,length)

func choose_mode(format_id:int) -> bool:
	return _submit(Draft.Action.MODE,format_id)


func _check_pending() -> void:
	if _may_edit() and draft.waiting() and Time.get_ticks_msec()-last_edit>=3000:
		resync()


func resync(round_number:=-1) -> void:
	last_edit=Time.get_ticks_msec()
	draft.needs_sync=true
	assets.invalidate()
	_request_sync(round_number)


func receive(data:Dictionary,first:=false) -> int:
	var before:=revision
	var result:=draft.install(data,first)
	if result==Draft.Result.INVALID:
		if not first and not draft.needs_sync:
			resync()
		return result
	if result==Draft.Result.OLD:
		return result
	if first or revision!=before:
		assets.invalidate()
	if draft.needs_sync and data.get("refresh",false)==true:
		draft.outgoing.clear()
		draft.needs_sync=false
	elif draft.needs_sync:
		resync()
	return result


func restore_local() -> void:
	assets.invalidate()
	sealed={}
	if not saved.is_empty():
		get_node("/root/GameInput").restore_local_match(saved)
		saved=[]


func clear_room() -> void:
	restore_local()
	draft=Draft.new()
	last_edit=0


func enter_arena(config:Dictionary) -> Error:
	var settings:=get_node("/root/GameInput")
	if saved.is_empty():
		saved=settings.save_local_match()
	var result:=assets.start(get_tree(),config,true)
	if result==OK:
		get_node("/root/AdventureRun").cancel_battle()
	return result
