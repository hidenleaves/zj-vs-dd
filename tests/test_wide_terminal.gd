extends SceneTree
const Duel=preload("res://scripts/combat/duel.gd")
const Stages=preload("res://scripts/combat/stage_platforms.gd")
var failures:=0

func _initialize():
	for side in 2:
		for move in ["blade","wave","pull","falls","jab"]:
			var d:=Duel.new()
			d.map_id=5
			d.platforms=Stages.for_map(5)
			if d.players[0].x!=240 or d.players[1].x!=720:failures+=1
			var p=d.players[side]
			var q=d.players[1-side]
			p.select(4 if move=="pull" else 3 if move=="falls" else 1 if move=="jab" else 5,false)
			q.select(0,false)
			p.energy=100
			d.players[0].x=32
			d.players[1].x=928
			var input:=[{},{}]
			input[side]={"guard":true,"ranged":true} if move=="blade" else {"attack":true} if move=="jab" else {"skill":true,"ultimate":move=="falls"}
			d.advance(input)
			for n in 165:d.advance([{},{}])
			print(move," ",side," damage ",100-q.health," gap ",absi(p.x-q.x))
			if (q.health==100)!=(move=="jab"):failures+=1
			if move=="wave" and q.health!=83:failures+=1
			if move=="pull" and absi(p.x-q.x)>60:failures+=1
	print("WIDE_TERMINAL failures=",failures)
	quit(int(failures>0))
