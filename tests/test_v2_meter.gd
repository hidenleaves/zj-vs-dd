extends SceneTree
## Gains are asserted from live contact sequences. No fake contact injection.
const D=preload("res://scripts/combat/duel.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const R=D.Roster
var failures:=0
var checks:=0

func check(value:bool,label:String)->void:
	checks+=1
	if value:return
	failures+=1
	if failures<=18:printerr("FAIL ",label)

func duel(id:String,seat:int,foe:="zj",standard:=true)->D:
	var d:=D.new()
	var sides:=[[R.IDS.find(id)],[R.IDS.find(foe)]]
	if seat:sides.reverse()
	check(Match.apply(d,Match.create(1,sides,0,1)),"sealed test")
	d.standard_rules=standard
	for i in 2:
		d.players[i].x=300+i*40
		d.players[i].energy=0
		if d.players[i].works:d.players[i].works.passive=true
	return d

func series(d:D,seat:int,start:Dictionary,frames:=130,policy:="open")->Array:
	var out:=[]
	for frame in frames:
		var intent:=[{},{}]
		if frame==0:intent[seat]=start
		intent[1-seat]={guard=policy=="guard" or (policy=="perfect" and frame>=4)}
		var tick:=d.tick
		d.advance(intent)
		if d.tick!=tick:
			for event in d.impacts:
				if event.source==seat:out.append(event.duplicate(true))
	return out

func _initialize()->void:
	for side in 2:
		for id in ["zj","boxer","yanqiu","xuanyi","qingya","yanchi","xuanling","naruto"]:
			var d:=duel(id,side)
			var a:D.Fighter=d.players[side]
			a.energy=50
			var events:=series(d,side,{skill=true},230)
			check(events.size()>0,id+" skill connected")
			check(a.energy==4,id+" skill pays once not per contact, got "+str(a.energy))
			if events.size()>0:
				check(events[0].get("meter_gain",-1)==4,id+" contact carries actual first reward")
				for e in events.slice(1):check(e.get("meter_gain",-1)==0,"no recredit "+id)
			d=duel(id,side)
			a=d.players[side]
			a.energy=100
			events=series(d,side,{skill=true,attack=true,ultimate=true},440)
			check(events.size()>0 and a.energy==0,id+" ultimate never earns")
			check(d.players[1-side].energy in range(1,21),id+" committed ultimate defender budget")
		for policy in ["guard","perfect","miss","legacy"]:
			var d:=duel("zj",side,"zj",policy!="legacy")
			d.players[side].energy=50
			if policy=="miss":
				d.players[0].x=64
				d.players[1].x=576
			var events:=series(d,side,{skill=true},60,policy)
			check(d.players[side].energy==(1 if policy=="guard" else 0),"guard policy "+policy)
			check((events.size()==0)==(policy=="miss"),"no manufactured hit "+policy)
		for id in ["zj","boxer","yanqiu","moqianji","yanchi","shenbaiye"]:
			var d:=duel("zj",side,id)
			var events:=series(d,side,{attack=true},22)
			var victim:D.Fighter=d.players[1-side]
			var amount:int={"zj":5,"boxer":6,"yanqiu":4,"moqianji":4,"yanchi":5,"shenbaiye":2}[id]
			check(events.size()==1 and victim.energy==amount,"defender profile "+id+" got "+str(victim.energy))
		var d:=duel("xuanling",side)
		d.players[1-side].health=6
		d.players[side].energy=50
		var events:=series(d,side,{skill=true},48)
		check(events.size()==1 and events[0].get("lethal",false) and events[0].get("actual_damage",0)==6,"wolf records kill")
		d=duel("yanqiu",side)
		var a:D.Fighter=d.players[side]
		events=series(d,side,{ranged=true},42)
		check(events.size()==1 and a.energy==6,"independent ink pays")
		series(d,side,{ranged=true},56)
		check(a.energy==6,"one ink seal only")
		d=duel("qingya",side)
		d.players[side].energy=99
		events=series(d,side,{attack=true},32)
		check(d.players[side].energy==100 and events[0].get("meter_gain",-1)==1,"record cap delta")
		d=duel("xuanling",side)
		d.players[side].energy=50
		series(d,side,{skill=true},30)
		var before:=Net.digest(d)
		d.wolves[side].paid=false
		check(Net.digest(d)!=before,"consumed summon reward is authoritative")
	print("METER checks=",checks," failures=",failures)
	quit(int(failures>0))
