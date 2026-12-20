extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const R=D.Relay
var errors:=0
var checks:=0
func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		errors+=1
func _initialize():
	var count:=0
	for x in 343:
		var ids:=R.decode(1000+x)
		if ids.is_empty():continue
		count+=1
		expect(R.encode(ids)==1000+x,"wire")
		var d=D.new()
		d.start_team([ids,ids])
		for j in 3:
			expect(d.relay.current(1).slot==ids[j],"order")
			d.players[0].health=88
			d.players[0].command=1
			d.players[0].energy=81
			d.players[1].health=0
			d.players[1].state=d.Fighter.State.DOWN
			d.pending_result="P1 WINS"
			for n in 3:d.advance([{},{}])
			if j==2:break
			expect(d.result=="" and d.players[0].health==100 and d.players[1].health==100,"restore")
			expect(d.players[0].energy==0 and d.players[0].command==0 and d.wolves==[{},{}],"clear")
			for n in R.READY:d.advance([{"attack":true},{}])
			expect(d.players[0].command==0 and d.players[0].age==0,"ready")
		expect(d.result=="P1 WINS" and d.relay.current(0).kills==3,"sweep")
	expect(count==210,"orders")
	var pair=[[4,2,5],[5,0,1]]
	var d=D.new()
	d.start_team(pair)
	for k in 3:
		d.relay.remaining=1
		d.advance([{},{}])
		for n in R.READY:d.advance([{},{}])
	expect(d.result=="DRAW","timeout tie")
	d=D.new()
	d.start_team(pair)
	for k in 3:
		for f in d.players:
			f.health=0
			f.state=f.State.DOWN
		d.pending_result="DRAW"
		for n in R.READY+3:d.advance([{},{}])
	expect(d.result=="DRAW","double KO")
	# Alternate winners, including a low HP survivor, and re-create a fresh match.
	d=D.new()
	d.start_team(pair)
	for loser in [0,1,0,1,0]:
		var holder=d.players[1-loser]
		holder.health=22
		holder.ink={hit=true}
		holder.fan={lost=9}
		holder.command=4
		d.players[loser].health=0
		d.players[loser].state=d.Fighter.State.DOWN
		d.pending_result="P%d WINS"%(2-loser)
		d.ko_slow_clock=2
		d._settle_ko()
		d.relay.settle(d)
		if d.result=="":
			var fresh=d.players[1-loser]
			expect(fresh.health==37 and fresh.command==0 and fresh.ink.is_empty() and fresh.fan.is_empty(),"survivor")
			for n in R.READY:d.advance([{},{}])
	expect(d.result=="P2 WINS" and d.relay.cursor==[3,2],"alternating")
	d=D.new()
	d.start_team(pair)
	d.players[1].health=80
	d.relay.remaining=1
	d.advance([{},{}])
	expect(d.relay.cursor==[0,1] and d.relay.timed,"timeout survivor")
	for face in [-1,1]:
		for x in [-55,0,62,100,162,211]:
			for state in ["open","block","parry","dash","down","jump"]:
				d=D.new()
				var p=d.players[0]
				var q=d.players[1]
				p.select(3,false)
				p.x=320+face*162
				p.ink={x=320,face=face,age=50,again=50,strike=50,hit=false,swapped=true,destination=Vector2i(p.x,-31)}
				q.x=320+face*x
				if state in ["block","parry"]:q.state=q.State.GUARD;q.guard_window=int(state=="parry")
				if state=="down":q.state=q.State.DOWN
				if state=="dash":q.state=q.State.DASH
				if state=="jump":q.y=-90;q.grounded=false
				d.poses[0]=D.motion_for(p)
				d.poses[1]=D.motion_for(q)
				for t in 3:
					d.impacts.clear()
					D.Contacts.resolve(d)
					p.ink.age+=1
				var amount:=8 if state=="open" else 1 if state=="block" else 0
				expect(q.health==100-(amount if x>=0 and x<=162 else 0),"ink %s %s %s hp %s"%[face,x,state,q.health])
		for map in [0,5]:
			d=D.new()
			d.map_id=map
			var p=d.players[0]
			p.face=face
			p.select(5,false)
			var blade:=D.Fighter.Moves.RULES.qingya.projectile(p,0,true)
			expect(blade.size==Vector2i(68 if map==0 else 94,14),"blade")
	print("RELAY checks=",checks," failures=",errors)
	quit(int(errors>0))
