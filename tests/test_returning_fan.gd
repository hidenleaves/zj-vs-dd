extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const Weapons = preload("res://scripts/presentation/equipped_weapons.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var checks := 0
var failed := 0

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ",description)

func _initialize() -> void:
	for direction in [1,-1]:
		for mode in ["hit","block","perfect","miss","dash","interrupt","jump","near"]:
			var d := Duel.new()
			var a = d.players[0]
			var b = d.players[1]
			a.select(4)
			b.select(5)
			a.x = 100 if direction==1 else 540
			b.x = a.x + direction * (410 if mode=="miss" else 42 if mode=="near" else 240)
			var launched := false
			var caught := false
			var moved := false
			var hits := 0
			var attempted := false
			var label: String = str(direction) + mode
			var missing_ticks := 0
			var returning := false
			for i in 250:
				var input := {ranged=i==0}
				if not a.fan.is_empty():
					input.attack = true
					input.guard = mode not in ["dash","jump"]
					if a.state==a.State.FREE:
						attempted = true
						if not moved and mode in ["dash","jump"]:
							input.burst = mode=="dash"
							input.jump = mode=="jump"
							input.axis = direction
							moved = true
					if mode=="interrupt" and i==9:
						a.receive(b.moves[1],-direction,false)
				d.advance([input,{guard=mode=="block" or (mode=="perfect" and i>=17)}])
				if not a.fan.is_empty():
					if not launched:
						var digest := Protocol.digest(d)
						a.fan.x += 1
						check(Protocol.digest(d)!=digest,label+" flight hashed")
						a.fan.x -= 1
						check(Weapons.describe(a,d.poses[0]).layers.is_empty(),label+" empty hand")
					launched = true
					check(a.command!=1 and (a.state!=a.State.ATTACK or a.move==8),label+" no basic or buffered attack")
					check(a.state not in [a.State.GUARD,a.State.BLOCK] and a.guard_window == 0,label+" no empty-handed guard")
					if a.fan.lost > 0 and d.freeze == 0:
						missing_ticks += 1
						check(not a.fan_visible_in_flight() and not a.strike().has_area() and not a.can_ranged(),label+" lost fan disabled")
					if a.fan.back>=0:
						returning = true
						check(not a.strike().has_area(),label+" harmless return")
				elif launched and not caught:
					caught = true
					check(Weapons.describe(a,d.poses[0]).layers.size()==1,label+" one caught fan")
					check(a.command!=1,label+" no auto attack")
				if d.freeze==5 and not d.impacts.is_empty():
					hits+=1
					check(d.impacts[0].perfect==(mode=="perfect"),label+" guard timing")
				if caught:
					break
			var lost: bool = mode in ["miss","interrupt"]
			check(returning != lost,label+" hits and guards rebound")
			check(missing_ticks == (180 if lost else 0),label+" exact missing duration")
			check(launched and caught and attempted,label+" flight and recovery")
			check(hits==(0 if mode in ["miss","interrupt"] else 1),label+" one outbound contact")
			check(b.health==(100 if mode in ["miss","interrupt","perfect"] else 98 if mode=="block" else 86),label+" damage")
			if mode=="dash":check(a.x!=(100 if direction==1 else 540),label+" mobile catch")
			if mode=="jump":check(not a.grounded,label+" airborne catch")
			d.advance([{attack=true},{}])
			check(a.state==a.State.ATTACK and a.move==(6 if mode=="jump" else 1),label+" basic restored")
	for mode in ["outbound","return","lost","low_energy"]:
		var duel := Duel.new()
		var owner = duel.players[0]
		owner.select(4)
		owner.energy = 50 if mode=="low_energy" else 100
		duel.players[1].x = 300 if mode=="return" else 580
		for i in (10 if mode=="outbound" else 24 if mode=="return" else 60):
			duel.advance([{ranged=i==0},{}])
		check(not owner.fan.is_empty(), "fan absent before ultimate")
		duel.advance([{guard=true,skill=true,ultimate=true},{}])
		if mode=="low_energy":
			check(owner.energy==50 and owner.fan.lost>0 and owner.state!=owner.State.GUARD,"low energy cannot recall")
		else:
			check(owner.fan.is_empty() and owner.energy==0 and owner.move==5 and owner.age==1 and duel.ultimate_event==1,"ultimate recalls "+mode)
	# Hitstop pauses both players and does not consume the 60 playable stun ticks.
	for roster in 7:
		var match_state := Duel.new()
		match_state.players[0].select(4)
		var target = match_state.players[1]
		target.select(roster % 6, roster == 6)
		target.x = 320
		for tick in 32:
			match_state.advance([{ranged=tick==0},{}])
			if target.health < 100:
				break
		check(target.state==target.State.STUN and target.lock==60, "fan hit starts one second of stun %d" % roster)
		for tick in match_state.freeze:
			match_state.advance([{},{}])
		for tick in 59:
			match_state.advance([{}, {guard=true}])
		check(target.state==target.State.STUN and target.lock==1, "still stunned after 59 ticks %d" % roster)
		match_state.advance([{}, {guard=true}])
		check(target.state==target.State.GUARD, "guard available on tick 60 %d" % roster)
	print("RETURNING_FAN checks=%d failures=%d"%[checks,failed])
	quit(int(failed>0))
