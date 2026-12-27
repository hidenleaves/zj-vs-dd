extends SceneTree
const Draft=preload("res://scripts/net/selection_sync.gd")
const Editor=Draft.Editor
const Relay=Editor.Relay
const Stages=Editor.Stages
const Loader=preload("res://scripts/select/match_loader.gd")

var checks:=0
var failures:=0

func check(ok:bool,detail:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<9:printerr("FAIL ",detail)

func _initialize()->void:
	var lab=Editor.new()
	if not lab.has_method("vote_map"):
		check(false,"no independent stage ballots after lineup")
	else:
		offline(lab)
		network()
		var partial:=Loader.pack_ids([0,1,2,3,7,8],3,true,false)
		check("map3" not in partial and "alloy" in partial and "arc" in partial and "pass" in partial,"pre-reveal has all fighters and no candidate map")
		var full:=Loader.pack_ids([0,1,2,3,7,8],4)
		check("map4" in full and "map3" not in full and full.size()==partial.size()+1,"only chosen stage downloaded")
	print("BALLOT checks=",checks," failures=",failures)
	quit(int(failures>0))

func offline(e)->void:
	for practice in [false,true]:
		e.setup({},[],2,true,practice)
		check(not e.has_ballot() and not e.vote_map(0,3) and e.set_map(4),"CPU or training retains manual pick")
	e.setup({},[],2,false,false)
	check(not e.has_ballot() and not e.vote_map(1,4),"no vote before full team")
	var counts:=[0,0]
	seed(48221)
	for mode in [Relay.SINGLE,Relay.TEAM]:
		for a in Stages.MAP_NAMES.size():
			for b in Stages.MAP_NAMES.size():
				for trial in 12:
					e.setup({mode=mode},[],(a+1)%Stages.MAP_NAMES.size(),false,false)
					if mode==Relay.TEAM:
						e.teams=[[4,2,8],[6,0,7]]
						e.locks=[true,true]
					check(e.has_ballot() and e.vote_map(0,a),"player one votes")
					check(not e.vote_map(-1,b) and not e.vote_map(1,99),"illegal side or stage")
					var before:int=e.revision
					check(e.vote_map(1,b)==(b!=((a+1)%Stages.MAP_NAMES.size())),"change or keep")
					check(e.ballot(0)==a and e.ballot(1)==b and e.can_start(),"two choices never unlock local lineup")
					check(e.revision==before+int(b!=(a+1)%Stages.MAP_NAMES.size()),"one revision per edit")
					var preview:Dictionary=e.config()
					check(preview==e.config(),"preview is pure")
					var final:Dictionary=e.begin()
					check(final.map_id in [a,b] and final==e.config() and e.begin().is_empty(),"single sealed stage")
					if a!=b:counts[int(final.map_id==b)]+=1
					e.resume_edit()
					check(e.begin()==final,"loader retry never rerolls")
					e.resume_edit()
	print("DRAW total=",counts[0]+counts[1]," maps=",counts)
	check(absi(counts[0]-counts[1])<100,"both sides have equal chance")

func network()->void:
	var action:int=Draft.Action.get("BALLOT",-1)
	var server=Draft.new()
	server.open(true)
	check(server.propose(0,action,1).is_empty(),"no CPU ballot")
	for mode in [Relay.SINGLE,Relay.TEAM]:
		for lead in 2:
			for shared in [true,false]:
				server.open()
				server.state.set_length(3)
				if mode==Relay.SINGLE:server.state.set_mode(mode)
				else:
					server.state.replace_team(0,[8,1,0])
					server.state.replace_team(1,[7,4,9])
				var seats:=[Draft.new(),Draft.new()]
				for s in 2:check(seats[s].install(server.for_seat(s),true)>0,"install")
				var a:Dictionary=seats[0].propose(0,action,2)
				var b:Dictionary=seats[1].propose(1,action,2 if shared else 5)
				b.side=0
				var req:=[a,b]
				for s in [lead,1-lead]:
					check(server.accept(s,req[s]),"concurrent legal edit")
					check(not server.accept(s,req[s]),"duplicate edit")
				check(server.state.ballot(0)==2 and server.state.ballot(1)==b.value,"only owner can vote")
				var past:Dictionary=server.for_seat(0)
				for s in 2:check(seats[s].install(server.for_seat(s))>0 and not seats[s].waiting(),"confirmed")
				for bogus in [[3],[2,9],[2,"2"],[3,4,5],false,[]]:
					var bad:Dictionary=past.duplicate(true)
					bad.version+=1
					bad.ballots=bogus
					check(seats[0].install(bad)==Draft.Result.INVALID,"reject bad or unversioned ballot")
				var old:Dictionary=seats[lead].propose(lead,Draft.Action.VOTE,1)
				check(server.accept(lead,old),"ready")
				check(not server.accept(lead,old),"duplicate ready")
				var other:=1-int(lead)
				check(server.accept(other,seats[other].propose(other,action,3)),"change opponent vote")
				check(server.state.locks==[false,false] and not server.accept(lead,old),"old receipts invalid")
				for s in 2:seats[s].install(server.for_seat(s))
				check(server.accept(other,seats[other].propose(other,action,req[other].value)),"vote restored")
				for s in 2:seats[s].install(server.for_seat(s))
				var stale:Dictionary=server.state.config()
				for s in [lead,other]:
					var cmd:Dictionary=seats[s].propose(s,Draft.Action.VOTE,1)
					check(server.accept(s,cmd),"ready for exact preview")
				var final:Dictionary=server.state.config()
				check(final.map_id in [2,b.value] and server.state.can_start() and server.state.ballots.is_empty(),"authority final draw")
				check(not server.matches(stale.ticket),"old load receipts invalid at reveal")
				for s in 2:
					check(seats[s].install(server.for_seat(s))>0 and seats[s].matches(final.ticket),"same final map, rows, revision")
					check(seats[s].install(past)==Draft.Result.OLD,"late ballot")
				server.invalidate()
				check(server.state.ballots.is_empty() and server.state.locks==[false,false] and not server.accept(lead,old),"return invalidates ballot")
