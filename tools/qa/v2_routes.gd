extends SceneTree
## Reproducible headless sparring. Configure both fighters once. After the bell,
## only the public duel input API advances them. A late guard tests block gaps.
const D = preload("res://scripts/combat/duel.gd")
const Config = preload("res://scripts/combat/match_config.gd")
const F = D.Fighter
const R = D.Roster
const ROUTES := ["basic","skill","link","ranged","super","cash"]
var errors:=0
var out:FileAccess
var rows:=0
var cap:=0
var limit:=100
var distance_x:=40
var path:=""
var mapped:=false
var sample:=false

func _initialize()->void:
	call_deferred("run")

func run()->void:
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--out="):path=opt.trim_prefix("--out=")
		if opt.begins_with("--hp="):limit=int(opt.trim_prefix("--hp="))
		if opt.begins_with("--gap="):distance_x=int(opt.trim_prefix("--gap="))
		if opt=="--sample":sample=true
		if opt=="--mapped":mapped=true
	if path.is_empty():
		printerr("Specify --out=path.csv")
		quit(2)
		return
	out=FileAccess.open(path,FileAccess.WRITE)
	if out==null:
		printerr("Output unavailable")
		quit(2)
		return
	out.store_line("attacker,opponent,seat,gap,hp,route,guard,started,damage,unblocked,chip,contacts,blocks,open_tick,finish_tick,meter0,meter1,taken_meter,events")
	for a in R.COUNT:
		for b in R.COUNT:
			if sample and b!=0:continue
			for seat in 2:
				for r in ROUTES:
					for guard in [false,true]:
						probe(a,b,seat,r,guard)
		print(R.IDS[a]," total=",rows)
	out.close()
	print("ROUTE gap=",distance_x," hp=",limit," rows=",rows," lethal=",cap," errors=",errors)
	quit(int(errors>0 or rows==0))

func probe(a:int,b:int,seat:int,route:String,guard:bool)->void:
	var d:=D.new()
	var teams:=[[a],[b]]
	if seat:teams.reverse()
	if not Config.apply(d,Config.create(1,teams,0,1)):
		errors+=1
		return
	var p:F=d.players[seat]
	var q:F=d.players[1-seat]
	for i in 2:
		d.players[i].x=320+(1 if i else -1)*distance_x/2
		if d.players[i].works and i!=seat:d.players[i].works.passive=true
	q.energy=0
	q.max_health=limit
	q.health=limit
	var target:=5 if route in ["super","cash"] else 4 if route in ["skill","link"] else 8 if route=="ranged" else 1
	if target==8 and not p.moves.has(8):return
	if p.kind==7:
		if target in [5,8]:
			F.Moves.RULES.shenbaiye.gain(p,200)
			for i in 160:
				d.advance([{},{}])
				if p.umbrella.phase==2:break
		elif target==4:F.Moves.RULES.shenbaiye.gain(p,100)
	else:p.energy=100 if target==5 else 50 if target==4 else 0
	var meter:=p.energy
	var from_tick:=d.tick
	var damage:=0
	var chip:=0
	var hits:=0
	var blocks:=0
	var first_free:=-1
	var seen:=-1
	var played:=[]
	var timeline:=[]
	var done:=false
	var interacted:=false
	for frame in 680:
		var edge:={}
		if frame==0:
			if route=="skill":edge={skill=true}
			elif route=="ranged":edge={ranged=true}
			elif route=="super":edge={attack=true,skill=true,ultimate=true}
			else:edge={attack=true}
		elif p.state==F.State.ATTACK and p.action_serial!=seen and p.move not in [4,5,8]:
			var s:Dictionary=p.moves[p.move]
			var dest:=int(s.link)
			var last_link:bool=dest>0 and p.moves[dest].link==0
			var use_link:bool=last_link
			if p.kind==1:use_link=p.move==1
			if p.kind==3:use_link=p.move==2
			if p.spirit:use_link=p.move==1
			if mapped and route in ["link","cash"]:
				var table:=F.Cancel.row(p)
				var source:int=table[target-4].back()
				if route=="link" and p.kind in [1,7]:source=1 if p.kind==1 else 2
				if route=="cash" and p.kind==1:source=3
				use_link=p.move==source
			if route in ["link","cash"] and use_link:
				var at:=F.Cancel.interval(p,s).x if mapped else int(s.get("link_start",s.start+s.active))
				if p.age>=at-1 and p.confirmed and d.freeze==0:
					seen=p.action_serial
					edge={skill=true} if route=="link" else {attack=true,skill=true,ultimate=true}
			elif dest and p.age>=2:
				seen=p.action_serial
				edge={attack=true}
		var inputs:=[{},{}]
		inputs[seat]=edge
		if guard and hits:inputs[1-seat]={guard=true}
		var was:=d.tick
		var serial:=p.action_serial
		d.advance(inputs)
		if was==d.tick:continue
		var t:=d.tick-from_tick
		if serial!=p.action_serial:played.append(str(p.move))
		if p.state==F.State.ATTACK:interacted=true
		for event in d.impacts:
			if event.source!=seat:continue
			var loss:=int(event.get("actual_damage",0))
			if event.blocked:
				blocks+=1
				chip+=loss
			else:
				hits+=1
				damage+=loss
			timeline.append("%d@%d=%d%s"%[event.move,t,loss,"p" if event.perfect else "g" if event.blocked else ""])
		if hits and first_free<0 and q.state in [F.State.FREE,F.State.GUARD,F.State.BLOCK]:first_free=t
		if q.health<=0:
			cap+=1
			break
		if p.state not in [F.State.ATTACK,F.State.STUN] and p.command==0:
			if p.spirit and not d.wolves[seat].is_empty():continue
			if p.kind==8 and target in [8,4] and t<130:continue
			if p.kind==3 and target==8 and t<96:continue
			if t>=45 or interacted:
				done=true
				break
	if (not done and q.health>0) or limit-q.health!=damage+chip:
		if errors<4:printerr("FAIL route ",R.IDS[a]," ",R.IDS[b]," ",route, " hp ",q.health," registered ",damage+chip," ",timeline)
		errors+=1
	rows+=1
	var line:=[R.IDS[a],R.IDS[b],seat,distance_x,limit,route,int(guard),"-".join(played),limit-q.health,damage,chip,hits,blocks,first_free,d.tick-from_tick,meter,p.energy,q.energy,"/".join(timeline)]
	out.store_csv_line(PackedStringArray(line))
