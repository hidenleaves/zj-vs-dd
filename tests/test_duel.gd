extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const HIT = {attack=true}
const GUARD = {guard=true}
const SKILL = {skill=true}
var d
var a
var b
var failures := 0
var checks := 0

func reset():
	d = Duel.new()
	a = d.players[0]
	b = d.players[1]
	a.x = 290
	b.x = 350

func run_frames(n: int, first={}, second={}):
	for i in n:
		d.advance([first,second])

func check(ok: bool, title: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)

func _initialize():
	reset()
	run_frames(1,HIT,HIT)
	run_frames(3)
	check(a.health == 94 and b.health == 94,"trade")
	run_frames(3)
	check(d.tick == 4,"pause")
	reset()
	run_frames(1,HIT,GUARD)
	run_frames(3,{},GUARD)
	check(b.health == 100 and b.state == b.State.BLOCK,"guard")
	run_frames(1,HIT)
	run_frames(5)
	check(a.move == 2,"guard link")
	reset()
	b.x = 500
	run_frames(1,HIT)
	run_frames(5)
	run_frames(1,HIT)
	run_frames(16)
	check(a.move == 2 and a.state == a.State.ATTACK and not a.command and b.health==100,"whiff link without damage")
	run_frames(16)
	check(a.state==a.State.FREE and a.move==2,"no automatic followup")
	reset()
	run_frames(1,HIT)
	run_frames(20)
	check(b.health == 94,"single contact")
	reset()
	run_frames(1,HIT)
	run_frames(3)
	run_frames(1,HIT)
	run_frames(9)
	check(a.move == 2 and b.health == 86 and not a.command,"buffer consumed")
	run_frames(1,HIT)
	run_frames(30)
	check(b.health == 74 and a.move == 3 and b.x == 393,"finisher")
	reset()
	run_frames(1,SKILL)
	run_frames(9)
	check(b.health == 82 and a.energy == 0,"skill")
	run_frames(42)
	run_frames(1,SKILL)
	check(a.state == a.State.FREE,"energy limit")
	reset()
	run_frames(1,HIT)
	run_frames(4)
	run_frames(1,SKILL)
	run_frames(15)
	check(a.move == 4 and b.health == 76,"cancel")
	reset()
	a.health = 6
	b.health = 6
	run_frames(1,HIT,HIT)
	run_frames(3)
	check(d.result == "DRAW","double KO")
	reset()
	b.health = 6
	run_frames(1,HIT)
	run_frames(3)
	run_frames(20,{axis=-1})
	check(d.result == "P1 WINS" and a.x == 290,"KO lock")
	reset()
	run_frames(1,{},HIT)
	run_frames(3)
	check(a.health == 94 and b.health == 100,"mirrored")
	print("DUEL checks=",checks," failures=",failures)
	quit(failures)
