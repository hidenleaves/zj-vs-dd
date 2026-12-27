extends SceneTree
const Duel=preload("res://scripts/combat/duel.gd")
const F=preload("res://scripts/combat/fighter.gd")
const ST=F.State
var d
var p
var q
var w
var fails:=0
var tests:=0
var log_events=[]
func init_case(distance:=120,face:=1):
	d=Duel.new()
	p=d.players[0]
	q=d.players[1]
	p.select(8)
	q.select(1)
	p.face=face
	q.face=-face
	p.x=320
	q.x=p.x+distance*face
	w=p.works
	w.reset(p,0)
	log_events=[]
func need(ok:bool,name:String):
	tests+=1
	if not ok:
		fails+=1
		push_error(name)
func run_pair(first:Dictionary={},second:Dictionary={}):
	var tick=d.tick
	d.advance([first,second])
	if tick!=d.tick:log_events.append_array(d.impacts)
func ticks(n:int):
	for i in n:run_pair()
func cast(face:int,outcome:int,alive:bool,lethal:bool):
	init_case(119,face)
	p.energy=100
	if not alive:w.health=0
	if lethal:q.health=11
	run_pair({"ultimate":true,"skill":true})
	var ko_early=false
	for i in 540:
		run_pair({},{"guard":outcome==2,"axis":face if outcome==1 and i<30 else 0})
		if q.health==0 and p.state==ST.ATTACK and q.state in [ST.KO,ST.DOWN]:ko_early=true
		if p.state!=ST.ATTACK and not lethal:break
	var expected:int=42 if alive else 33
	var hits=log_events.filter(func(e):return e.source==0 and e.move==5 and not e.blocked)
	var dmg=log_events.reduce(func(v,e):return v+e.actual_damage,0)
	need(not ko_early,"early KO")
	need(hits.size()==(0 if outcome else 11 if alive else 8),"combo count")
	need(dmg==(11 if lethal else 0 if outcome==1 else 1 if outcome==2 else expected),"damage")
	need((w.health>0)==alive,"wrong revival")
	need(p.energy==0,"energy")
	if lethal:need(d.result=="P1 WINS","finish")
	print("CAST face=",face," response=",outcome," alive=",alive," lethal=",lethal," hit=",hits.size()," dmg=",dmg," ko_early=",ko_early)
func _initialize():
	call_deferred("test")
func test():
	for face in [-1,1]:
		for partner in [true,false]:
			for mode in 3:cast(face,mode,partner,false)
			cast(face,0,partner,true)
	init_case(45)
	need(w.max_health==p.max_health,"same max hp")
	run_pair({},{"attack":true})
	ticks(6)
	need(p.health==100 and w.health==96 and not w.ready(),"shared guard")
	ticks(21)
	run_pair({},{"attack":true})
	ticks(6)
	need(p.health<100,"no repeated shield")
	init_case(150)
	w.x=279
	w.cool=80
	run_pair({"attack":true,"guard":true})
	ticks(19)
	need(w.cool==0 and w.wind_cd>0,"wind up")
	w.x=388
	run_pair({"ranged":true,"guard":true})
	ticks(17)
	need(w.x==p.x-53 and w.action=="待命","recall")
	init_case(100)
	w.x=q.x-32
	w.stagger=21
	run_pair({},{"attack":true})
	ticks(4)
	need(w.sleep_ticks==180 and p.health==100 and w.health==96,"overload 180 ticks")
	var at=d.tick
	for i in 240:
		if d.tick-at>=179:break
		run_pair({},{"attack":i%26==0})
	need(w.sleep_ticks==1 and w.health==96,"invulnerable while disabled")
	run_pair()
	need(w.operational() and w.sleep_ticks==0,"restart")
	init_case(105)
	w.x=q.x-36
	w.health=3
	run_pair({},{"attack":true})
	ticks(330)
	need(w.health==0 and w.action=="损毁" and p.health==100 and d.result=="" and q.health==100,"dead ape remains dead")
	init_case(40)
	p.health=2
	w.cool=110
	run_pair({},{"attack":true})
	ticks(210)
	need(d.result=="P2 WINS" and w.health>0,"hero loss ends match")
	init_case(40)
	run_pair({},{"attack":true})
	for i in 8:run_pair({"guard":true})
	need(tagged("玄甲 · 震返")==1 and p.health==100,"counter")
	init_case(130)
	run_pair({"skill":true})
	ticks(50)
	need(tagged("千络 · 缚足")==1 and q.health==90,"trap")
	init_case(170)
	run_pair({"ranged":true})
	ticks(85)
	need(tagged("青鸢 · 俯爆")==1 and q.health==80,"single bird detonation")
	init_case(175)
	run_pair({"ranged":true})
	for i in 76:run_pair({},{"axis":-1})
	need(tagged("青鸢 · 俯爆")==0,"can avoid")
	init_case(120)
	ticks(103)
	need(q.health==100 and w.x>p.x,"still approaching at tick 103")
	ticks(55)
	need(q.health==94 and w.cool>0,"auto notice & cooldown")
	init_case(48)
	for i in 166:run_pair({"attack":i in [0,8,24,47,72]})
	print("CHAIN ",tagged("悟巧 · 空接")," hp ",q.health)
	need(tagged("悟巧 · 空接")==1 and q.health==72,"five then follow")

	for enemy in [6,7]:
		for seat in 2:
			var live:=Duel.new()
			var pair:=[[9],[enemy+1]]
			if seat:pair.reverse()
			need(Match.apply(live,Match.create(1,pair,0,1)),"interception ticket")
			live.players[0].x=280
			live.players[1].x=324
			for k in 23:
				var input:=[{},{}]
				if k==0:input[1-seat]={attack=true}
				live.advance(input)
			var owner=live.players[seat]
			need(owner.health==100 and owner.works.health<100,"live interception "+str([seat,enemy]))
	parity()
	relay_order()
	print("MOQIANJI checks=",tests," failures=",fails)
	quit(int(fails>0))

func tagged(name:String):
	return log_events.filter(func(e):return e.get("tag","")==name).size()

const Match=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const AI=preload("res://scripts/combat/ai_controller.gd")

func parity():
	for seat in 2:
		for slot in Match.Roster.COUNT:
			var local:=Duel.new()
			var remote:=Duel.new()
			var pair:=[[9],[slot]]
			if seat:pair.reverse()
			var cfg:=Match.create(1,pair,slot%Net.MAP_COUNT,1)
			need(Match.apply(local,cfg) and Match.apply(remote,Match.from_ticket(cfg.ticket)),"two tickets")
			for game in [local,remote]:
				game.players[0].x=250
				game.players[1].x=390
				game.players[seat].energy=100
			for frame in 520:
				var pair_input:=[{},{}]
				if frame==0:pair_input[seat]={skill=true,ultimate=true}
				if frame==394:pair_input[seat]={ranged=true}
				if frame==487:pair_input[seat]={guard=true,ranged=true}
				if frame==511:pair_input[seat]={guard=true,attack=true}
				var wire:=Net.pack_pair(Net.pack_input(pair_input[0]),Net.pack_input(pair_input[1]))
				remote.advance(Net.unpack_pair(wire))
				local.advance(pair_input)
				if Net.digest(local)!=Net.digest(remote):
					need(false,"digest mismatch "+str([slot,seat,frame]))
					break
				if frame==365:
					need(local.players[seat].hits==11 and local.players[1-seat].health==58,"cast parity "+str([slot,seat]))
			need(local.players[seat].works.seat==seat,"role ownership")
			if slot==9:
				need(local.players[seat].works!=local.players[1-seat].works,"distinct mirror companions")
				var prev:=Net.digest(local)
				local.players[seat].works.cool+=1
				need(Net.digest(local)!=prev,"companion digest")
	for seat in 2:
		var a:=Duel.new()
		var b:=Duel.new()
		var cfg:=Match.create(1,[[9],[9]],4,2)
		need(Match.apply(a,cfg) and Match.apply(b,cfg),"mirror cpu")
		var left:=AI.new(seat,2,5150)
		var right:=AI.new(seat,2,5150)
		for frame in 810:
			var ia:=[{},{}]
			var ib:=[{},{}]
			ia[seat]=left.fight_input(a)
			ib[seat]=Net.unpack_input(Net.room_cpu_input(right,b))
			a.advance(ia)
			b.advance(ib)
			if Net.digest(a)!=Net.digest(b):
				need(false,"cpu parity "+str([seat,frame]))
				break
		need(a.players[1-seat].health<100,"cpu scored")

func relay_order():
	var game:=Duel.new()
	var rows:=[[9,7,5],[2,9,0]]
	var cfg:=Match.create(3,rows,1,2)
	need(Match.apply(game,Match.from_ticket(cfg.ticket)),"relay apply")
	game.advance([{},{}])
	var previous=game.players[0].works
	previous.health=0
	previous.bird.state=previous.bird.BROKEN
	game.result="P1 WINS"
	game.relay.settle(game)
	for i in game.Relay.READY+2:game.advance([{},{}])
	need(game.players[1].kind==8 and game.players[1].works.seat==1,"reserve initialized")
	need(game.players[0].works!=previous and game.players[0].works.health==0 and not game.players[0].works.operational(),"destroyed companion stays down")
	need(game.players[1].works.health==game.players[1].max_health,"reserve companion at full HP")
	for fighter in game.players:
		var bird=fighter.works.bird
		need(bird.state==bird.READY and bird.pos.y<fighter.y-80,"fresh bird on relay")
	game.result="P2 WINS"
	game.relay.settle(game)
	need(game.players[0].works==null and game.players[1].works!=null,"retire on swap")
