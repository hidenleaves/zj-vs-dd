extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
func _initialize():
	for side in 2:
		for target in 4:
			var d=D.new()
			var a=d.players[side]
			var b=d.players[1-side]
			a.select(1)
			b.select(2 if target==3 else int(target==1),target==2)
			a.x=300
			b.x=300+55*a.face
			var hits=[]
			for i in 140:
				var keys=[{},{}]
				keys[side]={attack=i==0 or (a.confirmed and a.move in [1,2,3])}
				var hp=b.health
				d.advance(keys)
				if b.health!=hp: hits.append(a.move)
			if hits!=[1,2,3,7,7,7,7,7] or b.health!=67:
				printerr("FAIL ",side,target,hits)
				quit(1)
				return
	print("BOXER_OK")
	quit()
