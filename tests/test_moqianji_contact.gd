extends SceneTree
## Against an active Wu Qiao. Run alongside the stationary-body trials.
const Duel=preload("res://scripts/combat/duel.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const S=preload("res://scripts/characters/shenbaiye/rules.gd")
var checks:=0
var errors:=0

func check(ok:bool,details:String)->void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL ", details)

func _initialize():
	run.call_deferred()

func scenario(side:int,attacker:String,night:bool)->bool:
	var slots:=[[Match.Roster.IDS.find(attacker)],[Match.Roster.IDS.find("moqianji")]]
	if side: slots.reverse()
	var cfg:=Match.create(1,slots,0,1)
	var d:=Duel.new()
	var shadow:=Duel.new()
	for sim in [d,shadow]:
		if not Match.apply(sim,cfg):return false
		sim.players[0].x=216
		sim.players[1].x=260
		if night:S._set_units(sim.players[side],S.CAP)
	var p=d.players[side]
	var b=d.players[1-side]
	var w=b.works
	var label:=str([side,attacker,night])
	for n in 84 if night else 0:
		d.advance([{},{}])
		shadow.advance([{},{}])
		if p.umbrella.phase==S.Phase.YELAN:break
	if night:check(p.umbrella.phase==S.Phase.YELAN,"full awakening "+label)
	check(w.ready() and not w.passive,"real companion "+label)
	var got:=false
	var sent:=[]
	var damage:=[]
	var hp:int=b.health
	for frame in 210:
		var press:=frame==0
		if p.state==p.State.ATTACK and p.moves[p.move].link and not sent.has(p.move):
			var age:int=5 if attacker=="yanchi" else p.moves[p.move].start
			if p.age==age:
				press=true
				sent.append(p.move)
		var pair:=[{attack=true} if press else {},{}]
		if side:pair.reverse()
		var before:=d.tick
		d.advance(pair)
		shadow.advance(Net.unpack_pair(Net.pack_pair(Net.pack_input(pair[0]),Net.pack_input(pair[1]))))
		if Net.digest(d)!=Net.digest(shadow):return false
		if d.tick==before:continue
		if not got and p.contact and p.move==1:
			got=true
			check(not p.confirmed and p.hits==1 and b.health==hp and d.impacts.is_empty(),"intercepted opening "+label)
			check(w.health==w.max_health-p.moves[1].damage and w.cool>0 and not w.ready(),"partner paid "+label)
			if attacker=="shenbaiye":check(p.umbrella.units==(S.CAP if night else 0),"no gain off partner "+label)
		for event in d.impacts:
			if event.source==side:
				check(event.move!=1,"no duplicate opening "+label)
				damage.append(event.actual_damage)
		if p.state==p.State.FREE:break
	var expected:Array=([5,5,8] if attacker=="yanchi" else [4,2,3,5,6,8] if night else [1,2,1,2,2])
	check(got and damage==expected and b.health==hp-expected.reduce(func(a,v):return a+v,0),"followups "+label)
	if attacker=="shenbaiye":check(p.umbrella.units==(S.CAP if night else S.HIT_GAIN*5),"actual contacts only "+label)
	print("CONTACT ",label," hp=",b.health," partner=",w.health," followups=",damage," ticks=",d.tick)
	return true

func run():
	for side in 2:
		check(scenario(side,"yanchi",false),"yanchi parity")
		for night in [false,true]:
			check(scenario(side,"shenbaiye",night),"shenbaiye parity")
	print("LIVE_CONTACT checks=",checks," failures=",errors)
	quit(int(errors>0))
