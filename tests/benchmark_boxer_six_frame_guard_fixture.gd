extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const Bot = preload("res://scripts/combat/boxer_six_frame_guard_ai.gd")


func _initialize() -> void:
	var failures := 0
	for seat in 2:
		for gap in [47,80,120,240,540]:
			for scenario in ["shot","no_shot"]:
				failures += _run(seat,gap,scenario)
		for scenario in ["buffered","already_guarding","locked","frozen","back_facing"]:
			failures += _run(seat,120,scenario)
	print("SIX_GUARD_FIXTURE ", JSON.stringify({"failures":failures}))
	quit(1 if failures else 0)


func _run(seat:int,gap:int,scenario:String) -> int:
	var d := Duel.new()
	d.matrix_audit = true
	d.players[0].x = 320-floori(gap/2.0)
	d.players[1].x = d.players[0].x+gap
	var own: Duel.Fighter = d.players[seat]
	var enemy: Duel.Fighter = d.players[1-seat]
	own.select(1)
	enemy.select(2)
	if scenario == "buffered":
		enemy.state = Duel.Fighter.State.BLOCK
		enemy.lock = 3
	if scenario == "frozen":
		d.freeze = 3
	var bot := Bot.new(seat,4,932001)
	bot.pressure_enabled = true
	bot.block_reply = true
	bot.ultimate_policy = &"reward"
	bot.six_frame_guard_enabled = true
	var button := -1
	var age1 := -1
	var issue := -1
	var effect := -1
	var impact := {}
	var freeze_steps := 0
	var reached_deadline := false
	for f in 37:
		var before := int(d.tick)
		var hp := own.health
		var cmds := [{},{}]
		if before == 0 and scenario not in ["no_shot"]:
			cmds[1-seat] = {"ranged":true}
			if button < 0:
				button = before+1
		if scenario == "locked" and before == 6:
			own.state = Duel.Fighter.State.STUN
			own.lock = 4
		if scenario == "already_guarding" and before == 6:
			own.state = Duel.Fighter.State.GUARD
			d.guard_held[seat] = true
		cmds[seat] = bot.think(d)
		if scenario == "already_guarding" and before == 6:
			cmds[seat] = {"guard":true}
		if scenario == "back_facing" and before == 1:
			# Invert retained shot facing after ordinary cast begins, before delayed capture.
			enemy.face *= -1
		var mark := bot.six_frame_guard_shot
		if int(mark.get("issued",-1)) == before+1:
			issue = before+1
		d.advance(cmds)
		if int(d.tick) == before:
			freeze_steps += 1
			continue
		bot.record(d,hp)
		if age1 < 0 and int(d.matrix_pre[1-seat].move) == 8 and int(d.matrix_pre[1-seat].age) == 1:
			age1 = int(d.tick)
		if int(d.tick) == age1+6 and age1 > 0:
			reached_deadline = true
		if int(d.tick) == issue and int(d.matrix_pre[seat].state) == Duel.Fighter.State.GUARD:
			effect = int(d.tick)
		for event:Dictionary in d.impacts:
			if int(event.source) == 1-seat and bool(event.get("shuriken",false)):
				impact = {"tick":d.tick,"blocked":bool(event.blocked),"perfect":bool(event.perfect)}
	var stats := bot.six_frame_guard_stats
	var expected := true
	if scenario == "no_shot":
		expected = stats.is_empty() and issue < 0 and age1 < 0
	elif scenario == "shot" and gap in [120,240]:
		expected = button == age1 and issue == button+6 and effect == issue and bool(impact.get("blocked",false))
	elif scenario == "frozen":
		expected = freeze_steps >= 3 and issue == age1+6 and effect == issue
	elif scenario == "already_guarding":
		expected = int(stats.get("already_guarding",0)) == 1 and issue < 0
	elif scenario == "locked":
		expected = int(stats.get("locked",0)) == 1 and issue < 0
	elif scenario == "buffered":
		expected = age1 > button and issue == age1+6 and issue != button+6 and effect == issue
	elif scenario == "back_facing":
		expected = int(stats.get("outside_trajectory",0)) == 1 and issue < 0
	elif scenario == "shot" and gap in [47,80]:
		expected = int(stats.get("locked",0)) == 1 and issue < 0
	elif scenario == "shot" and gap == 540:
		expected = int(stats.get("outside_trajectory",0)) == 1 and issue < 0
	print("SIX_GUARD_CASE ",JSON.stringify({"seat":seat,"gap":gap,"scenario":scenario,
		"button":button,"cast_age1":age1,"issued":issue,"effect":effect,"impact":impact,
		"freeze_steps":freeze_steps,"deadline_reached":reached_deadline,"stats":stats,"ok":expected}))
	return 0 if expected else 1
