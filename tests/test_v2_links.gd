extends SceneTree
## Compare a literal local tap with that same tap after the network codec.
const D=preload("res://scripts/combat/duel.gd")
const Config=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const R=D.Roster
var errors:=0
var checks:=0

func check(ok:bool,detail:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<=14:printerr("FAIL ",detail)

func run(id:String,seat:int,opener:int,presses:Array,mode:String)->Dictionary:
	var games:=[D.new(),D.new()]
	var pair:=[[R.IDS.find(id)],[0]]
	if seat:pair.reverse()
	for d:D in games:
		check(Config.apply(d,Config.create(1,pair,0,1)),"pair")
		d.standard_rules=mode!="legacy"
		d.players[0].x=300
		d.players[1].x=340 if mode!="miss" else 545
		d.players[seat].energy=100 if mode.begins_with("cash") else 0 if mode=="poor" else 50
	var d:D=games[0]
	var p:D.Fighter=d.players[seat]
	var q:D.Fighter=d.players[1-seat]
	var trigger:=-1
	var last:=-1
	var attempts:=[]
	var rewards:=0
	var order:=[]
	var lag:=0
	for frame in range(280):
		var tap:={}
		if frame==0:tap={attack=true}
		elif p.state==p.State.ATTACK and p.move!=opener and p.moves[p.move].link>0 and last!=p.action_serial and p.age==2:
			tap={attack=true}
			last=p.action_serial
		if mode=="miss" and frame==4:trigger=frame
		if trigger>=0 and frame-trigger in presses:
			tap={skill=true,guard=mode.begins_with("cash"),ultimate=mode.begins_with("cash")}
			attempts.append(frame)
		var input:=[{},{}]
		input[seat]=tap
		input[1-seat]={guard=mode=="cash_blocked" or mode=="blocked" or (mode=="cash_cover" and trigger>=0)}
		var old:=d.tick
		var counter:=p.action_serial
		d.advance(input)
		games[1].advance(Net.unpack_pair(Net.pack_pair(Net.pack_input(input[0]),Net.pack_input(input[1]))))
		check(Net.digest(d)==Net.digest(games[1]),"network "+id+" "+str(frame))
		if d.tick==old:continue
		if counter!=p.action_serial:order.append(p.move)
		for e in d.impacts:
			if e.source!=seat:continue
			if e.move==opener and trigger<0:
				trigger=frame
				lag=e.spec.pause
			if e.get("precise",false):
				rewards+=1
				check(e.move==4 and e.meter_gain>4 and not e.blocked,"earned skill marker")
		if frame>16 and p.state==p.State.FREE and p.command==0 and d.wolves[seat].is_empty():break
	return {moves=order,energy=p.energy,precise=rewards,damage=100-q.health,lag=lag,attempts=attempts}

func _initialize():
	for seat in 2:
		for item in [[[1],"early",false],[[2],"early",false],[[3],"strict",true],[[4],"strict",true],[[5],"strict",true],[[6],"late",false],[[1,3],"repeat",false],[[3,4],"repeat",false],[[3],"legacy",false]]:
			var a:=run("zj",seat,1,item[0],item[1])
			check(a.moves==[1,4] and a.damage>5,"ordinary route survives "+str(item)+str(a))
			check(a.precise==int(item[2]),"edge clock "+str(item)+str(a))
			check(a.energy==(10 if item[1]=="legacy" else 17 if item[2] else 14),"one award "+str(item)+str(a))
		for mode in ["blocked","poor","miss","cash_blocked"]:
			var a:=run("zj",seat,1,[3],mode)
			check(not a.moves.has(4) and not a.moves.has(5) and not a.precise,"no shortcut "+mode)
		for entry in [["zj",2],["xuanyi",2],["qingya",2],["yanchi",3],["yanqiu",10],["xuanling",2]]:
			var a:=run(entry[0],seat,entry[1],[2],"cash")
			check(a.moves.back()==5 and a.energy==0 and a.damage>25,"confirmed cashout "+str(entry)+" "+str(a))
			check(a.precise==0,"no super rebate")
		var b:=run("qingya",seat,2,[4],"strict")
		check(b.precise==1 and b.energy==27,"one reward on three hits "+str(b))
	print("CANCEL checks=",checks," failures=",errors)
	quit(int(errors>0))
