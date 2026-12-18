extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func bout(attacker: int, defender: int, gap: int):
	var d := Duel.new()
	d.players[0].select(attacker % 6,attacker==6)
	d.players[1].select(defender % 6,defender==6)
	d.players[0].x = 150
	d.players[1].x = 150 + gap
	return d

func _initialize():
	# Six base fighters and Xuanling, with the same input path in both runs.
	for defender in 7:
		for attacker in [2,4,6]:
			for evade in [false,true]:
				var d = bout(attacker,defender,150)
				var start := 10 if attacker==6 else 11
				for n in 38:
					d.advance([{ranged=n==0},{burst=evade and n==start,axis=-1 if evade and n==start else 0}])
				check((d.players[1].health==100)==evade,"attacker %d defender %d evade %s hp %d"%[attacker,defender,evade,d.players[1].health])
				if attacker==4 and evade:
					check(d.players[0].fan.get("lost",0)>0,"passed fan counts as a miss")
	for attacker in [3,5]:
		for evade in [false,true]:
			var d = bout(attacker,0,58)
			var start := 29 if attacker==3 else 17
			for n in start+5:
				d.advance([{ranged=n==0},{burst=evade and n==start,axis=-1 if evade and n==start else 0}])
			check((d.players[1].health==100)==evade,"ink or Qingya %d evade %s"%[attacker,evade])
	var melee = bout(4,0,50)
	for n in 5:
		melee.advance([{attack=n==0},{burst=n==3,axis=-1 if n==3 else 0}])
	check(melee.players[1].health<100,"dash is not immune to melee")
	var late = bout(4,0,240)
	for n in 30:
		late.advance([{ranged=n==0},{burst=n==2,axis=-1 if n==2 else 0}])
	check(late.players[1].health==86,"no protection after dash")
	print("DASH_RANGED checks=%d failures=%d"%[checks,failures])
	quit(int(failures>0))
