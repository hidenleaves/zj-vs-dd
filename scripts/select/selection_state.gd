extends RefCounted
## A human drafts an ordered prefix. An empty position is never a fighter.
## Preview, accepted picks and the sealed MatchConfig have separate lifetimes.
const Match = preload("res://scripts/combat/match_config.gd")
const Relay = Match.Relay
const Roster = Match.Roster
const Stages = Match.Stages
enum Phase { EDIT, PREPARE, START }
var mode := Relay.TEAM
var singles := [0,1]
var teams := [[],[]]
var edit_slot := [0,0]
var preview := [0,1]
var locks := [false,false]
var cpu := [false,false]
var map_id := 0
var session := 0
var revision := 1
var version := 1
var phase := Phase.EDIT
var training := false


func setup(book:Dictionary, first:Array, stage:int, solo:bool, practice:bool) -> void:
	training=practice
	teams=[[],[]]
	edit_slot=[0,0]
	cpu=[false,false]
	mode=Relay.TEAM
	if first.size()==2 and Roster.valid_slot(first[0]) and Roster.valid_slot(first[1]):
		singles=first.duplicate()
	var saved=book.get("singles")
	if saved is Array and saved.size()==2 and Roster.valid_slot(saved[0]) and Roster.valid_slot(saved[1]):
		singles=saved.duplicate()
	# A previous match is history, never implied consent to select teammates.
	if not practice:
		if book.get("mode")==Relay.SINGLE:
			mode=Relay.SINGLE
		if solo:
			teams[1]=random_team()
			cpu[1]=true
	else:
		mode=Relay.SINGLE
	map_id=stage if Stages.valid(stage) else 0
	reset_locks()
	refresh_preview()


static func random_team() -> Array:
	var pool:=Roster.ORDER.duplicate()
	pool.shuffle()
	return pool.slice(0,Relay.TEAM)


func reset_locks() -> void:
	locks=[false,false]
	if mode==Relay.TEAM or session>0:
		locks=cpu.duplicate()


func next_slot(side:int) -> int:
	return mini(teams[side].size(),Relay.TEAM-1)


func refresh_preview(side:=-1) -> void:
	for i in 2:
		if side>=0 and side!=i:continue
		var row:Array=teams[i]
		edit_slot[i]=clampi(edit_slot[i],0,next_slot(i))
		if mode==Relay.SINGLE or row.is_empty():
			preview[i]=singles[i]
		else:
			var pos:int=0 if locks[i] or phase!=Phase.EDIT else edit_slot[i]
			preview[i]=row[mini(pos,row.size()-1)]


func pair() -> Array:
	return teams.duplicate(true) if mode==Relay.TEAM else [[singles[0]],[singles[1]]]


func config() -> Dictionary:
	return Match.create(mode,pair(),map_id,revision,session)


func editable(side:int) -> bool:
	return phase==Phase.EDIT and side in [0,1] and not locks[side]


func can_start() -> bool:
	if phase!=Phase.EDIT or config().is_empty():
		return false
	return locks==[true,true] if mode==Relay.TEAM or session>0 else true


func set_mode(next_mode:int) -> bool:
	if phase!=Phase.EDIT or training or mode==next_mode or next_mode not in [Relay.SINGLE,Relay.TEAM]:
		return false
	mode=next_mode
	for i in 2:
		edit_slot[i]=next_slot(i) if teams[i].size()<Relay.TEAM else 0
	reset_locks()
	_changed()
	return true


func set_map(stage:int) -> bool:
	if phase!=Phase.EDIT or map_id==stage or not Stages.valid(stage):
		return false
	map_id=stage
	reset_locks()
	# A stage change invalidates votes, but keeps both browsing cursors.
	revision+=1
	version+=1
	return true


func focus(side:int,index:int) -> bool:
	if not editable(side) or mode!=Relay.TEAM or index<0 or index>next_slot(side) or index==edit_slot[side]:
		return false
	edit_slot[side]=index
	refresh_preview(side)
	version+=1
	return true


func browse(side:int,id:int) -> bool:
	if not editable(side) or not Roster.valid_slot(id) or preview[side]==id:
		return false
	if mode==Relay.SINGLE:
		return choose(side,id)
	preview[side]=id
	version+=1
	return true


func choose(side:int,id:int) -> bool:
	if not editable(side) or not Roster.valid_slot(id):
		return false
	if mode==Relay.TEAM:
		var j:int=edit_slot[side]
		var row:Array=teams[side].duplicate()
		var old:=row.find(id)
		if j==row.size() and j<Relay.TEAM:
			if old>=0:return false
			row.append(id)
			edit_slot[side]=mini(j+1,Relay.TEAM-1)
		elif j>=0 and j<row.size():
			if old==j:return false
			if old>=0:row[old]=row[j]
			row[j]=id
		else:
			return false
		return replace_team(side,row)
	if singles[side]==id:return false
	singles[side]=id
	_changed(side)
	return true


func remove(side:int,index:=-1) -> bool:
	if not editable(side) or mode!=Relay.TEAM or teams[side].is_empty():return false
	var row:Array=teams[side].duplicate()
	if index<0:index=mini(edit_slot[side],row.size()-1)
	if index>=row.size():return false
	row.remove_at(index)
	edit_slot[side]=row.size()
	return replace_team(side,row)


func replace_team(side:int,row:Array) -> bool:
	if not editable(side) or mode!=Relay.TEAM or not Relay.valid_draft(row) or teams[side]==row:
		return false
	teams[side]=row.duplicate()
	_changed(side)
	return true


func shuffle(side:int) -> bool:
	if not editable(side) or mode!=Relay.TEAM:
		return false
	var row:=random_team()
	if row==teams[side]:
		row.push_back(row.pop_front())
	edit_slot[side]=0
	return replace_team(side,row)


func lock(side:int,value:bool) -> bool:
	if phase!=Phase.EDIT or side not in [0,1] or locks[side]==value:
		return false
	if cpu[side] or (mode==Relay.SINGLE and session==0):
		return false
	if value and ((mode==Relay.TEAM and not Relay.valid(teams[side])) or (session>0 and config().is_empty())):
		return false
	locks[side]=value
	refresh_preview(side)
	version+=1
	return true


func begin() -> Dictionary:
	if not can_start():
		return {}
	var sealed:=config()
	phase=Phase.PREPARE
	refresh_preview()
	version+=1
	return sealed


func resume_edit() -> void:
	phase=Phase.EDIT
	refresh_preview()
	version+=1


func _changed(side:=-1) -> void:
	revision+=1
	version+=1
	refresh_preview(side)

func _can_reorder(side:int) -> bool:
	return session==0 and mode==Relay.TEAM and side in [0,1] and not cpu[side] and can_start()


# Pure candidate for local and network selection. Only the local editor can
# commit it here. A network client must send the entire row to its authority.
func ordered_team(side:int,shift:int)->Array:
	if mode!=Relay.TEAM or side not in [0,1] or shift not in [-1,0,1] or not Relay.valid(teams[side]):
		return []
	var row:Array=teams[side].duplicate()
	if shift==0:return [row[0],row[2],row[1]]
	if shift>0:row.push_front(row.pop_back())
	else:row.push_back(row.pop_front())
	return row


func swap_reserves(side:int) -> bool:
	if not _can_reorder(side):return false
	teams[side]=ordered_team(side,0)
	_changed(side)
	return true


func rotate_lineup(side:int,shift:int) -> bool:
	if not _can_reorder(side) or absi(shift)!=1:
		return false
	teams[side]=ordered_team(side,shift)
	_changed(side)
	return true
