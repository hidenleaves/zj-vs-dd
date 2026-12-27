extends SceneTree

const Edit = preload("res://scripts/select/selection_state.gd")
const Draft = preload("res://scripts/net/selection_sync.gd")
const Match = Edit.Match
const Relay = Match.Relay
const Roster = Edit.Roster
const Loader = preload("res://scripts/select/match_loader.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var checks:=0
var failures:=0


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=15:
			printerr("FAIL ",label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	if "--negative-control" in OS.get_cmdline_user_args():
		check(false,"expected runner control")
		quit(int(failures>0))
		return
	codecs()
	local()
	room()
	umbrella_sync()
	outcomes()
	await assets()
	print("SELECTION_MODEL checks=",checks," failures=",failures)
	quit(int(failures>0))


func codecs() -> void:
	var unique:={}
	for a in Roster.COUNT:
		check(Roster.network_slot(Roster.network_id(a))==a,"single mapping")
		check(Roster.next(Roster.next(a,1),-1)==a,"order")
		for b in Roster.COUNT:
			for c in Roster.COUNT:
				var ids:=[a,b,c]
				var code:=4000+100*a+10*b+c if 9 in ids else 3000+81*a+9*b+c if 8 in ids else 2000+64*a+8*b+c if 7 in ids else 1000+49*a+7*b+c
				if a==b or a==c or b==c:
					check(Relay.encode(ids)==-1 and Relay.decode(code).is_empty(),"duplicates")
				else:
					unique[code]=true
					check(Relay.encode(ids)==code and Relay.decode(code)==ids,"stable team round trip")
					check(Relay.lead(code)==Roster.network_id(a),"lead voice ID")
	check(unique.size()==720,"all legal triples")
	# Exhaust the entire 16-bit wire domain, then check larger and non-integer inputs.
	for code in range(-32768,65536):
		var single:=code>=0 and code<Roster.COUNT
		check(Relay.legal(code)==(single or unique.has(code)),"wire domain")
		check(not Relay.decode(code).is_empty()==unique.has(code),"complete domain")
	for bad in [-9223372036854775807-1,9223372036854775807,4294967295,true,1001.0,0.0,null,"1055",[],{}]:
		check(not Relay.legal(bad) and Relay.lead(bad)==-1 and Relay.decode(bad).is_empty(),"malformed ID")
	for row in [[],[0],[0,1],[0,1,2,3],[0,1,Roster.COUNT],[0,1,-1],[0,1,true],[0,1,2.0],{"x":1},null]:
		check(not Relay.valid(row) and Relay.encode(row)==-1,"illegal lineup")
	var valid:=Relay.encode([0,3,5])
	for pair in [[],[1],[1,1,2],[valid,1],[1,valid],[valid,-1],[-1,valid],[valid,1343],[0,1.0],null]:
		for mode in [1,3]:
			check(Relay.lineup(pair,mode).is_empty(),"mixed lineups never create teammates")
	check(Relay.lineup([0,2],Relay.SINGLE)==[[Roster.SPIRIT_SLOT],[1]],"legacy 1v1 codes")
	check(Relay.lineup([0,1],Relay.TEAM).is_empty() and Relay.lineup([valid,valid],Relay.SINGLE).is_empty(),"wrong format")
	check(Relay.lineup([0,1],9).is_empty(),"unknown format")
	print("CODEC legal=",unique.size()," legacy_valid=",210," checked_domain=-32768..65535 + int64 boundaries")


func local() -> void:
	var s:=Edit.new()
	s.setup({},[2,1],0,false,false)
	check(s.teams==[[],[]] and s.config().is_empty() and not s.can_start(),"no automatic team")
	for side in 2:
		var line:Array=[[0,3,5],[1,4,6]][side]
		for j in 3:
			var rev:=s.revision
			s.browse(side,line[j])
			check(s.revision==rev and s.teams[side]==line.slice(0,j),"preview does not commit")
			check(not s.lock(side,true) and not s.focus(side,j+1),"no lock and no holes")
			check(s.choose(side,line[j]) and s.teams[side]==line.slice(0,j+1),"one member per pick")
			check(not s.choose(side,line[j]),"no duplicate")
		check(s.remove(side,1) and s.teams[side]==[line[0],line[2]] and not s.can_start(),"remove middle compacts prefix")
		check(s.choose(side,line[1]) and Relay.valid(s.teams[side]),"refill")
	var initial:=s.teams.duplicate(true)
	for i in 2:
		for a in 3:
			for b in 3:
				s.focus(i,a)
				var before:Array=s.teams[i].duplicate()
				s.choose(i,before[b])
				check(s.teams[i][a]==before[b] and s.teams[i][b]==before[a] and Relay.valid(s.teams[i]),"swap")
	for i in 100:
		var snapshot:=s.teams.duplicate(true)
		s.set_mode(Relay.SINGLE)
		s.choose(i%2,i%Roster.COUNT)
		var solo:=s.singles.duplicate()
		s.set_mode(Relay.TEAM)
		check(s.teams==snapshot,"1v1 cannot touch relay")
		s.shuffle(i%2)
		check(Relay.valid(s.teams[i%2]) and s.singles==solo,"random must not edit singles")
	check(s.begin().is_empty(),"both votes needed")
	s.lock(0,true)
	check(s.begin().is_empty() and not s.choose(0,3) and not s.focus(0,2) and not s.shuffle(0),"locked team protected")
	s.lock(0,false)
	s.focus(0,2)
	s.lock(0,true)
	s.lock(1,true)
	var chosen:=s.begin()
	check(Match.valid(chosen) and s.begin().is_empty() and s.preview[0]==chosen.teams[0][0],"freeze exact leaders, no double start")
	check(chosen.is_read_only() and chosen.teams.is_read_only() and chosen.teams[0].is_read_only(),"immutable")
	s.teams[0]=[]
	check(Match.valid(chosen),"deep ownership")
	s.resume_edit()
	check(s.begin().is_empty(),"invalid lineup")
	s=Edit.new()
	s.setup({teams=initial},[1,0],5,true,false)
	check(s.locks==[false,true] and not s.can_start() and not s.shuffle(1),"automatic CPU shown and confirmed")
	check(s.teams[0].is_empty() and not s.lock(0,true),"no silent teammates from saved match")
	for id in [1,2,0]:s.choose(0,id)
	s.lock(0,true)
	check(s.can_start(),"player vote needed in solo")
	s.set_map(2)
	check(s.locks==[false,true],"stage invalidates votes")
	s.set_mode(1)
	check(s.can_start() and s.editable(1),"selectable 1v1 CPU")
	s=Edit.new()
	s.setup({teams=initial},[0,1],0,true,true)
	check(s.mode==Relay.SINGLE and not s.set_mode(3) and s.can_start(),"training stays 1v1")


func room() -> void:
	var host:=Draft.new()
	var guest:=Draft.new()
	host.open()
	check(guest.install(host.packet(),true)==Draft.Result.UPDATED,"initial sync")
	var first:=host.packet()
	check(first.team_rows==[[],[]] and first.choices==[-1,-1] and not host.state.can_start(),"open room is empty")
	check(guest.propose(1,Draft.Action.VOTE,1).is_empty(),"no vote on an empty plan")
	for bad in [[0,0],[0,1,2],[3,4,5,6],[-1],[Roster.COUNT],[true],[1.0],null,"1"]:
		check(guest.propose(1,Draft.Action.ROW,bad).is_empty(),"bad partial")
	var one:=guest.propose(1,Draft.Action.ROW,[1])
	var two:=guest.propose(1,Draft.Action.ROW,[1,4])
	check(host.accept(1,one) and not host.accept(1,one),"partial dedup")
	guest.install(host.packet())
	var v:=Edit.new()
	guest.copy_view(v,1)
	check(v.teams[1]==[1,4] and guest.state.teams[1]==[1] and guest.waiting(),"newest prefix is pending")
	check(host.accept(1,two) and not host.accept(1,one),"late prefix rejected")
	guest.install(host.packet())
	check(not guest.waiting() and guest.choices()==[-1,-1],"only row acknowledgement, never a match code")
	var forged:=host.packet()
	forged.team_rows[1]=[1,1]
	check(not Draft.valid(forged),"duplicate on wire")
	forged=host.packet()
	forged.votes[0]=true
	check(not Draft.valid(forged),"fabricated vote while incomplete")
	check(host.accept(0,host.propose(0,Draft.Action.PICK,Relay.encode([2,4,0]))),"host filled")
	guest.install(host.packet())
	var early:=guest.propose(1,Draft.Action.PICK,Relay.encode([1,4,6]))
	var late:=guest.propose(1,Draft.Action.PICK,Relay.encode([1,4,8]))
	check(guest.waiting() and guest.propose(1,Draft.Action.VOTE,1).is_empty(),"no unacknowledged ready")
	host.accept(1,early)
	var old:=host.packet()
	guest.install(old)
	check(guest.waiting(),"same lead older reserve ACK still pending")
	check(host.accept(1,late),"second full code accepted")
	var latest:=host.packet()
	check(not host.accept(1,late) and not host.accept(1,early),"duplicates and older commands")
	guest.install(latest)
	check(not guest.waiting() and guest.choices()==host.choices() and guest.state.teams[1]==[1,4,8],"full team ACK")
	check(guest.install(old)==Draft.Result.OLD and guest.install(first)==Draft.Result.OLD,"old snapshots")
	check(guest.install(latest)==Draft.Result.SAME,"duplicate room")
	var wrong:=latest.duplicate(true)
	wrong.choices[1]=2
	check(guest.install(wrong)==Draft.Result.INVALID,"mixed packet")
	wrong=latest.duplicate(true)
	wrong.version+=1
	wrong.map_id=3
	check(guest.install(wrong)==Draft.Result.INVALID,"same revision with forged stage")
	var vote:=guest.propose(1,Draft.Action.VOTE,1)
	var plan:=host.state.config()
	host.accept(0,host.propose(0,Draft.Action.PICK,Relay.encode([2,4,3])))
	check(not host.matches(plan.ticket) and not host.accept(1,vote) and not host.state.can_start(),"reserve edit invalidates late ready")
	guest.install(host.packet())
	host.accept(1,guest.propose(1,Draft.Action.VOTE,1))
	guest.install(host.packet())
	check(host.state.locks==[false,true] and not host.state.can_start(),"single confirmed")
	check(guest.propose(1,Draft.Action.PICK,Relay.encode([1,6,3])).is_empty(),"locked client")
	plan=host.state.config()
	host.accept(0,host.propose(0,Draft.Action.MAP,4))
	check(host.state.locks==[false,false] and not host.matches(plan.ticket),"map resets ready and loaded")
	guest.install(host.packet())
	var old_mode:=guest.propose(1,Draft.Action.PICK,Relay.encode([3,5,1]))
	var stay:=host.state.teams.duplicate(true)
	host.accept(0,host.propose(0,Draft.Action.MODE,1))
	guest.install(host.packet())
	check(guest.state.mode==1 and not guest.waiting() and not host.accept(1,old_mode),"mode resets pending")
	var fake:=guest.propose(1,Draft.Action.PICK,3)
	fake.action=Draft.Action.MODE
	check(not host.accept(1,fake),"server rejects guest format")
	guest.install(host.packet())
	host.accept(0,host.propose(0,Draft.Action.MODE,3))
	check(host.state.teams==stay,"network team restored in order")
	guest.install(host.packet())
	var gone:=guest.propose(1,Draft.Action.PICK,Relay.encode([2,0,3]))
	host.invalidate()
	check(not host.accept(1,gone),"stale seat")
	guest.install(host.packet())
	host.accept(1,guest.propose(1,Draft.Action.VOTE,1))
	host.accept(0,host.propose(0,Draft.Action.VOTE,1))
	guest.install(host.packet())
	check(guest.state.can_start() and host.state.can_start() and host.state.config()==guest.state.config(),"identical launch")
	var previous:=host.packet()
	host.open(true)
	guest.install(host.packet(),true)
	check(guest.install(previous)==Draft.Result.OLD and guest.state.locks==[false,true],"stale room on re-entry")
	print("ROOM_SYNC versions, stale non-lead, mode races, vote rejection, rejoin, CPU")


func umbrella_sync() -> void:
	var host:=Duel.new()
	var peer:=Duel.new()
	var slot:=Roster.IDS.find("shenbaiye")
	for d in [host,peer]:
		d.players[0].select(Roster.KINDS[slot])
	check(Protocol.digest(host)==Protocol.digest(peer),"umbrella initial parity")
	for key in host.players[0].umbrella:
		var value:Variant=host.players[0].umbrella[key]
		host.players[0].umbrella[key]=not value if value is bool else value+1
		check(Protocol.digest(host)!=Protocol.digest(peer),"umbrella digest tracks "+key)
		peer.players[0].umbrella[key]=host.players[0].umbrella[key]
		check(Protocol.digest(host)==Protocol.digest(peer),"umbrella digest restores "+key)


func outcomes() -> void:
	var d:=Duel.new()
	check(not d.start_team([[0],[0,1,2]]) and d.relay==null,"invalid duel")
	check(d.start_team([[0,4,5],[1,2,6]]) and not d.start_team([[0,4,5],[1,2,6]]),"single setup")
	d.players[0].max_health=140
	d.players[0].health=84
	d.players[1].health=59
	d.relay.remaining=1
	d.advance([{},{}])
	check(d.players[0].health==95 and d.players[0].max_health==140,"20 percent of missing HP based on real max")
	check(d.relay.current(0).kills==0 and d.relay.current(0).time_wins==1 and d.relay.outcome=="time","time win not counted as KO")
	for i in Duel.Relay.READY:
		d.advance([{},{}])
	d.ultimate_event=3
	d.ultimate_event_player=0
	d.cinematic={phase="slow"}
	d.guard_held=[true,true]
	d.players[0].ink={active=true}
	d.players[0].fan={active=true}
	d.players[0].flying_sword=true
	d.players[0].command=5
	d.players[0].ttl=7
	d.players[1].health=0
	d.wolves=[{x=1},{}]
	d.freeze=8
	d.ko_slow_clock=9
	d.relay.finish_move=5
	d.result="P1 WINS"
	d.relay.settle(d)
	check(d.ultimate_event==0 and d.ultimate_event_player==-1 and d.cinematic.is_empty() and d.freeze==0 and d.ko_slow_clock==0,"cinematic cleared")
	check(d.relay.finish_move==0 and d.relay.bouts.back().move==5 and d.relay.remaining==Relay.LIMIT,"bout timer and finisher")
	check(d.wolves==[{},{}] and d.guard_held==[false,false] and d.players[0].command==0 and d.players[0].ttl==0,"input and summons cleared")
	check(not d.players[0].flying_sword and d.players[0].fan.is_empty() and d.players[0].ink.is_empty(),"temporary projectiles cleared")
	check(d.relay.current(0).kills==1 and d.relay.current(1).slot==6,"KO and order")
	d=Duel.new()
	d.start_team([[0,4,5],[1,2,6]])
	for j in 3:
		d.players[0].health=0
		d.players[1].health=0
		d.result="DRAW"
		d.relay.settle(d)
		# First replacements are strangers, then the swordsman faces the fan.
		var duration:int=[300,420,0][j]
		check(d.relay.ready==duration,"double KO restarts both seats unless the benches are empty")
		for i in duration:d.advance([{},{}])
	check(d.result=="DRAW" and d.relay.outcome=="double_ko" and d.relay.cursor==[3,3],"simultaneous KO")


func assets() -> void:
	var loader:=Loader.new()
	var six:=Match.create(3,[[1,2,3],[4,5,6]],5,9)
	var reserve:=Match.create(3,[[1,2,3],[4,5,0]],5,10)
	var stage:=Match.create(3,[[1,2,3],[4,5,0]],1,11)
	check(Loader.pack_ids(six.slots,5)==["battle","map5","boxer","fox","naruto","ink","duelists","night","solitude"],"unique pack list")
	var practice:=Loader.new(false)
	var drill:=Match.create(1,[[6],[1]],0,1)
	check(await practice.prepare(self,drill),"practice with Qingya")
	check(not Roster.FINALE_PACK in Loader.pack_ids(drill.slots,0,false),"skip optional film group for practice")
	for file in Roster.FINALE_FILES:
		check(not practice.resources.has(Roster.FINALE_ROOT+file),"no drill film "+file)
	check(practice.start(self,drill,false)==ERR_INVALID_DATA,"practice-only resource set cannot start a lethal duel")
	check(await loader.prepare(self,six),"six fighters primed")
	check(loader.ready_for(six) and not loader.ready_for(reserve),"new non-lead invalidates proof")
	for slot in six.slots:
		for path in Roster.resources(slot):
			check(loader.resources.has(path),"asset "+path)
	check(await loader.prepare(self,reserve) and not loader.ready_for(stage),"map change invalidates proof")
	check(await loader.prepare(self,stage) and not loader.ready_for(six),"proof replaced")
	var ninth:=Match.create(3,[[1,2,8],[8,7,6]],1,12)
	check(Match.from_ticket(ninth.ticket)==ninth,"ninth fighter as lead and reserve")
	check(Loader.pack_ids(ninth.slots,1).count("umbrella")==1,"one umbrella pack for two teams")
	check(not loader.ready_for(ninth) and await loader.prepare(self,ninth),"new roster band primed")
	for path in Roster.resources(8):
		check(loader.resources.has(path),"umbrella resource "+path)
	var tenth:=Match.create(3,[[9,2,8],[6,7,9]],1,13)
	check(Match.from_ticket(tenth.ticket)==tenth,"mechanic as lead and reserve")
	check(Loader.pack_ids(tenth.slots,1).count("workshop")==1,"shared workshop pack")
	check(Loader.pack_ids([0,7,7,0],0)==["battle","alloy","arc","spear","pass"],"reserve and mirror cards mount once")
	check(Loader.pack_ids([0,7,7,0],0,false)==["battle","alloy","spear"],"no duel cards in drills")
	check(Loader.pack_ids([1,5],0)==["battle","boxer","duelists","night"],"no unrelated spear or machinery")
	check(not loader.ready_for(tenth) and await loader.prepare(self,tenth),"new mechanical roster primed")
	for path in Roster.resources(9):check(loader.resources.has(path),"mechanism resource "+path)
	var same:=Match.create(3,[[1,2,3],[3,2,1]],3,1)
	check(same.slots==[1,2,3],"duplicate fighters loaded once")
	check(Loader.paths(same).size()<Loader.paths(six).size(),"smaller plan")
	loader.arena_path="res://missing-selection-arena.tscn"
	check(not await loader.prepare(self,six) and not loader.ready_for(six),"scene failure fails closed")
