extends SceneTree
const Duel=preload("res://scripts/combat/duel.gd")
const Match=preload("res://scripts/combat/match_config.gd")
var failures:=0

func trial(slot:int,hp:int,lock:int,expected:String,guard:=false,miss:=false,team:=false,meter:=50):
	var d:=Duel.new()
	var pair:=[[slot,0,2],[1,0,5]] if team else [[slot],[1]]
	Match.apply(d,Match.create(3 if team else 1,pair,0,1,0))
	d.river_enabled=true
	var a=d.players[0]
	var b=d.players[1]
	a.x=32 if miss else 275
	b.x=608 if miss else 328
	a.energy=100
	b.health=hp
	b.energy=meter
	if lock:
		b.state=Duel.Fighter.State.STUN
		b.lock=lock
	var reference:=Duel.new()
	Match.apply(reference,Match.create(3 if team else 1,pair,0,1,0))
	reference.finisher_enabled=false
	reference.river_enabled=false
	reference.players[0].x=a.x
	reference.players[1].x=b.x
	reference.players[0].energy=a.energy
	reference.players[1].health=b.health
	reference.players[1].energy=b.energy
	reference.players[1].state=b.state
	reference.players[1].lock=b.lock
	var timing:="none"
	var count:=0
	for frame in 700:
		var before:=d.finisher_left
		var inputs:=[{attack=true,ultimate=true} if frame==1 else {},{guard=guard or timing!="none",burst=timing!="none",jump=timing!="none"}]
		d.advance(inputs)
		if before==0:reference.advance(inputs)
		if d.tick!=reference.tick or d.result!=reference.result or d.players[1].health!=reference.players[1].health or (team and d.relay.remaining!=reference.relay.remaining):
			failures+=1
			printerr("FAIL film changed combat timing at ",frame)
			return
		if timing=="none" and (d.confirmed_finisher()>=0 or d.finisher_left>0):
			timing="cast" if b.health==hp else "combo" if b.health>0 else "ko"
		if before==0 and d.finisher_left>0:
			count+=1
			if b.health>0 and (not a.confirmed or d.cast_age!=Duel.VOICE_END_TICKS[Match.Roster.IDS[slot]]):
				failures+=1
				printerr("FAIL premature cut ",slot)
		if d.result!="" or (team and d.relay.serial>0):break
	if expected!=timing or count!=int(expected!="none") or (count>0 and b.health!=0):
		failures+=1
		printerr("FAIL ",slot," ",hp," ",lock," expected ",expected," got ",timing," count ",count," hp ",b.health)
	else:print("PASS ",slot," ",hp," ",lock," ",timing)

func _initialize():
	for slot in [6,4]:
		var hp:=40 if slot==6 else 32
		# Before contact a player with a breakout is never a guaranteed KO.
		trial(slot,hp,60,"cast",false,false,false,49)
		trial(slot,hp,60,"combo",false,false,false,50)
		trial(slot,hp,0,"combo")
		trial(slot,hp,0,"combo",false,false,true)
		trial(slot,hp+1,0,"none")
		trial(slot,hp,3,"none",true)
		trial(slot,1,0,"ko")
	trial(6,1,60,"none",false,true)
	quit(int(failures>0))
