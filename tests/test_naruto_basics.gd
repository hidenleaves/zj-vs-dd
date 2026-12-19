extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const NarutoMotion = preload("res://scripts/characters/naruto/motion.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func damage_at(move: int, gap: int) -> int:
	var duel = Duel.new()
	var attacker = duel.players[0]
	var target = duel.players[1]
	attacker.select(2)
	target.select(2)
	attacker.x = 180
	target.x = attacker.x+gap
	attacker.begin(move)
	for tick in 30:
		duel.advance([{},{}])
	return 100-target.health

func combo_sequence() -> Array:
	var duel=Duel.new()
	var attacker=duel.players[0]
	var target=duel.players[1]
	attacker.select(2)
	target.select(2)
	attacker.x=170
	target.x=440
	var seen:Array=[]
	var counts:={}
	for tick in 130:
		duel.advance([{attack=tick%5==0},{}])
		if attacker.state==attacker.State.ATTACK:
			if seen.is_empty() or seen.back()!=attacker.move:
				seen.append(attacker.move)
			counts[attacker.move]=int(counts.get(attacker.move,0))+1
	return [seen,counts]

func _initialize() -> void:
	check(damage_at(1,67)==5, "first punch reaches 67 px")
	check(damage_at(1,80)==0, "first punch stops outside extended range")
	check(damage_at(2,74)==6, "second punch reaches 74 px")
	check(damage_at(2,85)==0, "second punch stops outside extended range")
	check(damage_at(3,80)==9, "third kick matches boxer range")
	check(damage_at(3,85)==0, "third kick stops with boxer range")

	var probe = Duel.new().players[0]
	probe.select(2)
	var motion = NarutoMotion.new()
	var starts := [0,9,30]
	var ends := [8,29,40]
	for index in 3:
		probe.begin(index+1)
		probe.age = 1
		motion.advance(probe)
		check(motion.animation==&"basic_attack" and motion.frame==starts[index], "attack %d starts its source clip" % (index+1))
		probe.age = int(probe.moves[index+1].end)
		motion.advance(probe)
		check(motion.animation==&"basic_attack" and motion.frame==ends[index], "attack %d ends on source recovery frame" % (index+1))
	check(motion.animation!=&"hurt", "normal attack is not the hurt animation")
	probe.state = probe.State.STUN
	probe.lock = 8
	motion.advance(probe)
	check(motion.animation==&"hurt" and motion.frame>=72, "hurt still uses hurt frames")
	for tex in NarutoMotion.COMBO:
		check(tex.get_size()==Vector2(1920,768), "combo atlas dimensions")
		check(tex.get_image().detect_alpha()!=Image.ALPHA_NONE, "combo atlas transparency")

	var combo:=combo_sequence()
	check(combo[0].slice(0,3)==[1,2,3], "three normal attacks chain in order")
	check(int(combo[1].get(1,0))>=12 and int(combo[1].get(2,0))>=15 and int(combo[1].get(3,0))>=23, "chain keeps balanced unique-frame pacing")

	var armored=Fighter.new(180)
	armored.select(2)
	armored.begin(3)
	armored.hits=1
	var armor_state=armored.state
	armored.receive({damage=9,stun=40,push=24,pause=3},1,false)
	check(armored.health==91 and armored.state==armor_state and armored.move==3, "naruto finisher startup absorbs damage")

	var ranged = Duel.new().players[0]
	ranged.select(2)
	ranged.begin(8)
	ranged.age = int(ranged.moves[8].start)+5
	motion.advance(ranged)
	check(motion.animation==&"ranged" and motion.frame==0 and not motion.using_sheet, "shuriken recovery returns to idle")

	print("NARUTO_BASICS checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
