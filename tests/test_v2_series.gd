extends SceneTree
const Draft=preload("res://scripts/net/selection_sync.gd")
const Editor=Draft.Editor
const Match=Editor.Match
const Relay=Editor.Relay
const D=preload("res://scripts/combat/duel.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
var checks:=0
var failures:=0
func check(ok:bool,text:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<9:printerr("FAIL ",text)

func _initialize():
	var initial:Array=Match.create(1,[[0],[1]],0,1).ticket
	check(initial.size()==6,"keep legacy BO1")
	if not Editor.new().has_method("set_length"):
		check(false,"missing best of and intermission")
	else:
		for length in [3,5]:
			for mode in [1,3]:
				for first in 2:
					for cpu in [false,true]:
						check(run_series(length,mode,first,cpu),"series ended")
		check(offline(),"offline edits")
	print("SERIES checks=",checks," failures=",failures)
	quit(int(failures>0))

func offline()->bool:
	var e=Editor.new()
	e.setup({},[],0,false,false)
	e.teams=[[8,2,3],[4,5,9]]
	check(not e.set_length(4) and e.set_length(3),"legal lengths")
	e.locks=[true,true]
	var cfg:Dictionary=e.config()
	var d:=D.new()
	check(Match.apply(d,cfg),"full relay starts")
	var before:=Protocol.digest(d)
	var pair:Array=e.pair()
	d.players[1].health=0
	d.players[1].state=d.Fighter.State.DOWN
	d.pending_result="P1 WINS"
	for i in 3:d.advance([{},{}])
	check(d.result=="" and d.relay.cursor==[0,1] and d.series==[3,0,0,0,-1],"one KO is not a game")
	check(d.series_after().is_empty(),"no result yet")
	var run=Editor.new()
	run.setup({},[],0,false,false)
	check(run.resume_series(cfg,"P1 WINS"),"return new editor")
	check(run.pair()==pair and run.locked_members(0) and not run.locked_members(1),"winner kept")
	check(run.rotate_lineup(0,1) and run.pair()[0]!=pair[0],"winner reorders")
	check(not run.lock(0,false) and run.lock(1,false) and run.remove(1,0),"only losing member may be removed")
	var k:=D.new()
	check(Match.apply(k,Match.create(3,pair,0,1)) and Protocol.digest(k)!=before,"series is authoritative")
	var practice=Editor.new()
	practice.setup({},[],0,false,true)
	check(not practice.set_length(3) and not practice.resume_series(cfg,"P1 WINS"),"no series for dummy")
	return true

func run_series(length:int,mode:int,first:int,cpu:bool)->bool:
	var auth=Draft.new()
	auth.open(cpu)
	var e=auth.state
	e.mode=mode
	e.teams=[[9,2,0],[5,4,1]]
	e.singles=[9,5]
	e.refresh_preview()
	var guest=Draft.new()
	check(guest.install(auth.for_seat(1),true)>0,"join")
	if not cpu:
		check(guest.propose(1,Draft.Action.LENGTH,length).is_empty(),"only host can select length")
		var forged:Dictionary={action=Draft.Action.LENGTH,seq=1,value=length,session=e.session,epoch=auth.epoch,revision=e.revision,mode=e.mode}
		check(not auth.accept(1,forged),"server rejects guest settings")
	check(auth.accept(0,auth.propose(0,Draft.Action.LENGTH,length)),"length chosen")
	var path:=[first,-1,1-first,first]
	if length==5:path.append_array([1-first,first])
	for i in path.size():
		var winner:int=path[i]
		check(guest.install(auth.for_seat(1))>=0,"updated")
		if not cpu:
			check(auth.accept(1,guest.propose(1,Draft.Action.VOTE,1)),"peer vote")
		check(auth.accept(0,auth.propose(0,Draft.Action.VOTE,1)),"host vote")
		check(guest.install(auth.for_seat(1))>0,"reveal")
		var cfg:Dictionary=e.config()
		check(Match.valid(cfg) and cfg.ticket.size()==11 and cfg==guest.state.config(),"complete signed-off match")
		var forged:Array=cfg.ticket.duplicate()
		forged[7]=length
		check(Match.from_ticket(forged).is_empty(),"impossible points rejected")
		var d:=D.new()
		check(Match.apply(d,cfg),"begin")
		d.result="DRAW" if winner<0 else "P%d WINS"%(winner+1)
		var post:Array=d.series_after()
		check(post[3]==i+1 and post[1]+post[2]==i+1-int(i>=1),"count result once, draw gives no point")
		check(d.series_after()==post and cfg.series==d.series,"read result without accumulating")
		if i==path.size()-1:
			check(d.series_complete() and not auth.between_games(d.result),"new set after target")
			check(e.series==[length,0,0,0,-1] and e.can_start(),"new set scores reset for rematch")
			return true
		check(not d.series_complete() and auth.between_games(d.result),"intermission")
		check(not e.can_start() and e.series==post,"fresh votes")
		check(not e.set_length(1) and not e.set_mode(1 if mode==3 else 3),"format fixed")
		check(not auth.matches(cfg.ticket),"old receipt rejected")
		for side in 2:
			if cpu and side==1:continue
			var fixed:bool=winner<0 or side==winner
			var changed:bool=e.replace_team(side,[0,1,3] if not 3 in e.teams[side] else [0,1,6]) if mode==3 else e.choose(side,0 if e.singles[side]!=0 else 1)
			check(changed!=fixed,"eligible losing side only")
			if mode==3 and fixed:
				check(e.replace_team(side,e.ordered_team(side,1)),"winner may reorder")
			check(not fixed or not e.remove(side),"no hidden removal")
		check(e.set_map((e.map_id+1)%3),"new map")
		auth.invalidate()
		check(e.series==post,"preserve intermission on rejoin")
	return false
