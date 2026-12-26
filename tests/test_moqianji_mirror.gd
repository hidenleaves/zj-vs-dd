extends SceneTree
## Simultaneous damage must not depend on which seat commits first.
const Duel=preload("res://scripts/combat/duel.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
var failures:=0

func _initialize():call_deferred("test")

func need(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func arena(gap:int,hp:int)->Duel:
	var d:=Duel.new()
	need(Match.apply(d,Match.create(1,[[9],[9]],0,1)),"mirror ticket")
	for i in 2:
		d.players[i].x=210+i*gap
		d.players[i].health=hp
		d.players[i].energy=100
	return d

func test():
	for sample in [[{},120],[{ranged=true},120],[{ranged=true},122],[{skill=true},120],[{skill=true,ultimate=true},120]]:
		var d:=arena(sample[1],2)
		var wire:=Net.pack_input(sample[0])
		d.advance(Net.unpack_pair(Net.pack_pair(wire,wire)))
		for frame in 330:
			if d.result!="":break
			d.advance([{},{}])
		need(d.result=="DRAW" and d.players[0].health==0 and d.players[1].health==0,"simultaneous KO "+str(sample))
	# The web springs one tick before the trap. No capture after an interruption.
	for side in 2:
		var d:=arena(120,100)
		var input:=[{skill=true},{skill=true,ultimate=true}]
		if side:input.reverse()
		d.advance(input)
		for frame in 58:d.advance([{},{}])
		need(d.players[side].health==100 and d.players[1-side].health==90 and not d.players[1-side].works.seq.confirmed,"interrupted trap "+str(side))
	var duel:=arena(120,100)
	duel.advance([{skill=true,ultimate=true},{}])
	var bird=duel.players[0].works.seq.bird
	for frame in 130:
		if not bird.missiles.is_empty():break
		duel.advance([{},{}])
	need(not bird.missiles.is_empty(),"summit feathers")
	if not bird.missiles.is_empty():
		var prior:=Net.digest(duel)
		bird.missiles[0].tip.x+=1.
		need(prior!=Net.digest(duel),"summit missile digest")
	print("MOQIANJI_MIRROR failures=",failures)
	quit(int(failures>0))
