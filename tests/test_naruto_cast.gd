extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
func _initialize():
	for side in 2:
		for gap in [40,75,170,490]:
			for guard in [false,true]:
				for ult in [false,true]:
					var d = Duel.new()
					var a = d.players[side]
					var b = d.players[1-side]
					a.select(2)
					b.select(2)
					a.energy = 100
					a.x = 60 if side==0 else 580
					b.x = a.x + gap*a.face
					var tick = -1
					for j in 155:
						var keys = [{},{}]
						keys[side] = {skill=j==0,ultimate=ult}
						keys[1-side] = {guard=guard}
						d.advance(keys)
						if j==0 and guard: assert(d.poses[1-side].frame == 83)
						if tick<0 and not d.impacts.is_empty():
							tick = j
							assert(d.poses[1-side].animation == (&"guard" if guard else &"hurt"))
					var reached: bool = ult or gap <= 75
					assert((tick >= 0) == reached)
					var expected_health:=100
					if reached:
						if guard:
							expected_health=96 if ult else 98
						else:
							expected_health=68 if ult else 84
					assert(b.health == expected_health)
					if ult and gap == 490:
						if tick != 124:
							printerr("NARUTO_CAST_TIMING side=%d gap=%d guard=%s tick=%d" % [side, gap, guard, tick])
							quit(1)
							return
	print("NARUTO_CAST_OK")
	quit()
