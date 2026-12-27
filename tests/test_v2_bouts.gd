extends SceneTree
## Run unchanged against the stable combat scripts before the migration.
const D = preload("res://scripts/combat/duel.gd")
const Config = preload("res://scripts/combat/match_config.gd")
const Net = preload("res://scripts/net/protocol.gd")
const Clock = D.BoutClock
const F = D.Fighter
const R = D.Roster
const TEAMS := [[0,1,2],[1,2,0]]
var failed := 0
var checks := 0

func check(value:bool, label:String) -> void:
	checks += 1
	if not value:
		failed += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	for test in ["relay_resources","timeout","repeats","chipped"]:
		check(call(test)==true,"completed "+test)
	print("BOUTS checks=",checks," failures=",failed)
	quit(int(failed>0))

func arena(pair:Array) -> D:
	var d := D.new()
	check(Config.apply(d,Config.create(pair[0].size(),pair,0,1)),"seal")
	return d

func finish(d:D, side:int) -> void:
	var victim:F=d.players[1-side]
	victim.health=0
	victim.state=F.State.DOWN
	d.pending_result="P%d WINS"%(side+1)
	for i in D.KO_SLOW_STEP:d.advance([{},{}])

func relay_resources() -> bool:
	for side in 2:
		var d:=arena(TEAMS)
		var p:F=d.players[side]
		p.health=60
		d.advance([{},{}])
		p.health=30
		p.energy=81
		p.command=4
		finish(d,side)
		p=d.players[side]
		print("carry P",side+1," hp=",p.health," energy=",p.energy," clock=",d.relay.remaining)
		check(p.health==44 and p.energy==81,"recover missing HP and keep energy")
		check(d.players[1-side].energy==0 and d.players[1-side].health==100,"new member")
		check(p.command==0 and d.relay.remaining==Clock.LIMIT and d.relay.ready==Clock.SOLO_ENTRANCE,"new clock and no buffered command")
	for sample in [[1,0],[7,1],[8,2],[67,13],[125,25]]:
		var d:=arena(TEAMS)
		var p:F=d.players[0]
		p.max_health=130
		p.health=130-sample[0]
		finish(d,0)
		check(d.players[0].health==130-sample[0]+sample[1],"nearest whole HP "+str(sample))
	for awakened in [false,true]:
		var d:=arena([[R.IDS.find("shenbaiye"),0,1],[1,2,0]])
		var p:F=d.players[0]
		F.Moves.RULES.shenbaiye.gain(p,200 if awakened else 190)
		if awakened:
			for i in 120:
				d.advance([{},{}])
				if p.umbrella.phase==2:break
			check(p.umbrella.phase==2,"entered night")
		finish(d,0)
		p=d.players[0]
		print("awakening spent=",awakened," units=",p.umbrella.units)
		check(p.umbrella.phase==0 and p.umbrella.units==(0 if awakened else 190) and p.energy==(0 if awakened else 95),"carry only unspent intent")
	for hp in [0,29]:
		var d:=arena([[R.IDS.find("moqianji"),0,1],[1,2,0]])
		d.advance([{},{}])
		d.players[0].works.health=hp
		finish(d,0)
		for i in D.Relay.READY+2:d.advance([{},{}])
		print("summon ",hp," -> ",d.players[0].works.health)
		check(d.players[0].works.health==hp,"do not heal puppet")
	return true

func timeout() -> bool:
	for team in [false,true]:
		for side in 2:
			for tie in [false,true]:
				var d:=arena(TEAMS if team else [[0],[1]])
				d.players[side].health=50
				d.players[1-side].max_health=130
				d.players[1-side].health=65 if tie else 60
				d.freeze=4
				for i in Clock.LIMIT+d.freeze-1:d.advance([{},{}])
				check(d.tick==Clock.LIMIT-1 and d.result=="" and (not team or d.relay.bouts.is_empty()),"stop does not spend time")
				d.advance([{},{}])
				var observed:=d.result
				if team and d.relay.bouts.size():observed=d.relay.bouts[0].result
				print("clock team=",team," P",side+1," tie=",tie," result=",observed," tick=",d.tick)
				check(observed==("DRAW" if tie else "P%d WINS"%(side+1)),"compare ratios")
				if team and observed!="":
					check(d.relay.timed and d.relay.cursor[1-side]==1 and d.relay.cursor[side]==int(tie),"relay exits")
					check(d.relay.rows[side][0].kills==0,"timeout not KO")
					var duration:=Clock.ENTRANCE if tie else Clock.SOLO_ENTRANCE
					var at:=d.tick
					var played:=d.clock.played
					for frame in duration:
						check(Net.locked(d,0)==duration-frame and d.relay.timed,"timeout retains its full entrance barrier")
						d.advance([{attack=true},{guard=true}])
					check(d.tick==at and d.clock.remaining==Clock.LIMIT and d.clock.played==played,"the next bout starts with all of its time")
					check(not d.relay.timed and Net.locked(d,0)==0,"timeout clears at the last committed entrance frame")
					d.advance([{},{}])
					check(d.tick==at+1 and d.clock.remaining==Clock.LIMIT-1,"first playable frame after timeout")
	return true

func hit(d:D, side:int, id:int, start:bool=true, stun:int=20) -> int:
	var a:F=d.players[side]
	var b:F=d.players[1-side]
	if start:a.begin(id)
	var spec:Dictionary=a.moves[id].duplicate()
	spec.merge({stun=stun,damage=2,push=0,hits=3},true)
	d.impacts=[{source=side,pos=Vector2i.ZERO,move=id,side=a.face,spec=spec,
		blocked=false,perfect=false,continued=b.state==F.State.STUN}]
	D.Contacts._resolve_contacts(d)
	check(d.impacts[0].actual_damage==2,"constant damage")
	return b.lock

func repeats() -> bool:
	for side in 2:
		var d:=arena([[0],[0]])
		var q:F=d.players[1-side]
		var series:=[]
		for i in 8:
			if i in [1,4]:check(hit(d,side,2)==20,"independent move")
			series.append(hit(d,side,1))
			if i in [1,3]:check(hit(d,side,1,false)==series.back(),"multi-hit shares instance")
		print("repeats P",side+1," ",series," hp=",q.health)
		check(series==[20,20,17,14,11,8,4,0],"same move curve")
		check(q.health==76 and not q.fallen,"zero lock is not a forced knockdown")
		d.freeze=0
		d.advance([{},{}])
		check(hit(d,side,1)==20,"real action resets cycle")
	return true

func chipped() -> bool:
	for id in ["yanchi","qingya","yanqiu","boxer"]:
		for side in 2:
			var pair:=[[R.IDS.find(id)],[0]]
			if side:pair.reverse()
			var d:=arena(pair)
			var caster:F=d.players[side]
			var target:F=d.players[1-side]
			d.players[0].x=275
			d.players[1].x=323
			caster.energy=100
			target.health=1
			var windows:=0
			var stopped:=0
			var paid:=0
			var fall:=-1
			var chip:=false
			for frame in 980:
				var inputs:=[{attack=frame==0,ultimate=frame==0},{guard=true}]
				if side:inputs.reverse()
				var before:=d.tick
				var prev:=d.finisher_left
				d.advance(inputs)
				if prev>0:
					stopped+=1
					check(d.tick==before and target.state!=F.State.KO and d.result=="","film isolates fall")
				elif d.finisher_left>0:windows+=1
				if before!=d.tick:
					for e in d.impacts:
						paid+=int(e.actual_damage)
						if e.actual_damage>0:chip=e.blocked and not e.perfect
				if target.state==F.State.KO and fall<0:fall=d.tick
				if d.result!="":break
			print("chip ",id," P",side+1," blocked=",chip," windows=",windows," stopped=",stopped," paid=",paid," fall=",fall," settled=",d.tick)
			# Boxer deliberately pierces guard. The other three are real chip hits.
			check(chip==(id!="boxer") and windows==1 and paid==1 and stopped>0,"one finisher "+id)
			check(fall>0 and d.tick-fall>=F.KO_FALL_FRAMES and d.result=="P%d WINS"%(side+1),"complete fall")
	return true
