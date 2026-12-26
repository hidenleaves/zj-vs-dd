extends SceneTree
const Duel=preload("res://scripts/combat/duel.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const Protocol=preload("res://scripts/net/protocol.gd")
var failures:=0
var checks:=0

func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		printerr("FAIL ",msg)
		failures+=1

func match_for(side:int,slot:int,hp:int,relay:bool)->Duel:
	var d:=Duel.new()
	var pair:=[[slot,4,2],[1,0,5]] if relay else [[slot],[1]]
	if side==1:pair.reverse()
	var c:=Match.create(3 if relay else 1,pair,0,1,145)
	check(Match.apply(d,c),"configured")
	d.players[0].x=275
	d.players[1].x=328
	d.players[side].energy=100
	d.players[1-side].health=hp
	return d


func trial(label:String,side:int,slot:int,hp:int,guard:bool,ult:bool,relay:bool,want:bool,miss:=false):
	var d:=match_for(side,slot,hp,relay)
	var baseline:=match_for(side,slot,hp,relay)
	baseline.finisher_enabled=false
	if miss:
		for game in [d,baseline]:
			game.players[1].x=608
			game.players[0].x=32
	var shown:=0
	var blocks:=0
	var damage:=0
	var at:=-1
	var last:=0
	for frame in 380:
		var controls:=[{},{}]
		if frame==1:controls[side]={attack=true,ultimate=ult}
		if guard:controls[1-side]={guard=true}
		var tick:=d.tick
		d.advance(controls)
		baseline.advance(controls)
		if d.tick!=tick:
			for e in d.impacts:
				if e.source==side:
					blocks+=int(e.blocked)
					damage+=e.get("actual_damage",0)
					last=e.move
		if d.finisher_left>0:
			shown+=1
			at=frame
			check(d.finisher_side==side and d.finisher_left==162+d.finisher_lead and last==5,label+" confirmed hit")
			if d.players[1-side].health>0:
				check(d.cast_age==99 and d.pending_result=="" and d._forced_ko(side),label+" proven combo on voice cue")
			else:
				check(d.result=="" and d.pending_result=="" and d.players[1-side].ko_held and damage==hp,label+" lethal hit before fall")
				check(d.players[1-side].command==0,"actual kill")
			var before:=d.tick
			var time:int=d.relay.remaining if relay else -1
			var first:=Protocol.digest(d)
			var window:int=162+d.finisher_lead
			for k in window:
				d.advance([{attack=true,axis=1},{skill=true,axis=-1}])
				check(d.tick==before and d.finisher_left==window-1-k and d.result=="" and d.ko_slow_clock==0,"timing")
				check(d.players[0].command==0 and d.players[1].command==0,"no buffered commands")
				if relay:check(d.relay.serial==0 and d.relay.remaining==time and d.relay.cursor==[0,0],"no replacement during film")
				if k==1:check(first!=Protocol.digest(d),"different cutscene times affect digest")
			check(d.finisher_side==-1 and d.finisher_left==0,"held for cast tail and 2.7 seconds")
		check(Protocol.digest(baseline)==Protocol.digest(d),label+" no change in playable state")
		if d.result!="" or (d.relay and d.relay.serial>0):break
	check(shown==int(want),label+" trigger count")
	if guard and not miss:check(blocks>0,"actual guard")
	if want:
		check(damage==hp,label+" full lethal damage")
		if relay:
			check(d.relay.serial==1 and d.relay.current(side).kills==1 and d.relay.bouts[0].move==5,"one award")
			check(d.relay.cursor[1-side]==1 and d.players[1-side].health==100,"next fighter")
		else:check(d.result=="P%d WINS"%(side+1),"single KO")
	print("FINISHER_TRIAL ",label," shown=",shown," at=",at," damage=",damage," blocks=",blocks," result=",d.result)


func run():
	var q:int=Match.Roster.IDS.find("qingya")
	trial("P1 first contact",0,q,1,false,true,false,true)
	trial("P2 multi-hit",1,q,26,false,true,false,true)
	trial("P1 exact full combo",0,q,40,false,true,true,true)
	trial("P2 relay",1,q,13,false,true,true,true)
	trial("survive",0,q,41,false,true,false,false)
	trial("blocked",0,q,100,true,true,false,false)
	trial("whiff",0,q,1,false,true,false,false,true)
	trial("normal KO",0,q,1,false,false,false,false)
	trial("caster without a finisher",0,0,1,false,true,false,false)
	var simultaneous:=match_for(0,q,1,false)
	simultaneous.players[0].health=0
	simultaneous.players[1].health=0
	simultaneous.pending_result="DRAW"
	simultaneous.impacts=[{source=0,move=5,blocked=false,actual_damage=1}]
	check(not simultaneous._start_finisher(),"no victory on double KO")
	print("FINISHER checks=",checks," failures=",failures)
	quit(int(failures>0))
