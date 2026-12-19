extends SceneTree
const Fighter = preload("res://scripts/combat/fighter.gd")
const Motion = preload("res://scripts/characters/naruto/motion.gd")

func _initialize():
	for id in [1,2]:
		for move in [1,5]:
			var p = Fighter.new(200)
			p.select(id)
			var spec = Fighter.new(400)
			spec.select(1)
			p.receive(spec.moves[move],1,false)
			var art = Motion.new()
			var frames = 0
			while p.state != Fighter.State.FREE and frames < 90:
				if id == 2:
					art.advance(p)
					assert(art.frame >= 72 and art.frame <= 82)
				p.advance({},-1)
				frames += 1
			print(id, " move ",move," recovery ",frames)
			assert(frames == ([14,60] if id==1 else [13,34])[int(move==5)])
			p.advance({guard=true},-1)
			assert(p.state == Fighter.State.GUARD)
			assert(p.x == (204 if move == 1 else 270))
	quit()
