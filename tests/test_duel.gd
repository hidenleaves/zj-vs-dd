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
	a.select(2)
	b.select(2)
	run_frames(1,HIT,HIT)
	run_frames(3)
	check(a.health==95 and b.health==95 and a.state==a.State.STUN and b.state==b.State.STUN,"same-frame first contacts interrupt both unarmored jabs")
	reset()
	a.energy=100
	b.energy=100
	var ult := {skill=true,ultimate=true}
	run_frames(1,ult,ult)
	check(d.cinematic.is_empty() and d.ultimate_event==1,"simultaneous ultimates use one cue without advancing one player")
	run_frames(12)
	check(a.health==84 and b.health==84,"simultaneous ultimates trade")
	reset()
	a.energy=100
	run_frames(1,ult,HIT)
	run_frames(9)
	check(a.state==a.State.STUN and d.cinematic.is_empty(),"interrupted ultimate cancels slow motion")
	reset()
	d.freeze=3
	run_frames(4,{},GUARD)
	check(b.guard_window==b.PERFECT_GUARD_FRAMES,"held guard begins on first playable frame")
	reset()
	a.energy=100
	b.x=550
	run_frames(1,ult)
	run_frames(1,{},HIT)
	run_frames(2)
	check(b.state==b.State.ATTACK,"slow motion retains a one-frame attack")
	reset()
	a.health=6
	b.health=6
	a.y=-120
	a.vy=-9
	a.health=0
	b.health=0
	run_frames(240)
	check(d.result=="DRAW" and a.state==a.State.DOWN and b.state==b.State.DOWN,"earlier KO stays down during a staggered landing")

	reset()
	run_frames(1,HIT,HIT)
	run_frames(3)
	check(a.health == 95 and b.health == 95,"trade")
	run_frames(3)
	check(d.tick == 4,"pause")
	reset()
	run_frames(1,HIT,GUARD)
	run_frames(3,{},GUARD)
	check(b.health == 100 and b.state == b.State.BLOCK,"perfect guard")
	run_frames(1,HIT)
	run_frames(5)
	check(a.move == 2,"guard link")
	reset()
	run_frames(8,{},GUARD)
	run_frames(1,HIT,GUARD)
	run_frames(4,{},GUARD)
	check(b.health == 99 and b.state == b.State.BLOCK,"normal guard takes ten percent")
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
	check(b.health == 95,"single contact")
	reset()
	run_frames(1,HIT)
	run_frames(3)
	run_frames(1,HIT)
	run_frames(9)
	check(a.move == 2 and b.health == 88 and not a.command,"buffer consumed")
	run_frames(1,HIT)
	run_frames(30)
	check(b.health == 78 and a.move == 3 and b.x == 393,"finisher")
	reset()
	run_frames(1,SKILL)
	run_frames(9)
	check(b.health == 82 and a.energy == 4,"skill costs fifty, one connected skill returns four")
	run_frames(42)
	run_frames(1,SKILL)
	check(a.state == a.State.FREE,"energy limit")
	reset()
	run_frames(1,HIT)
	run_frames(4)
	run_frames(1,SKILL)
	run_frames(15)
	check(a.move == 4 and b.health == 77,"cancel")
	reset()
	a.health = 5
	b.health = 5
	run_frames(1,HIT,HIT)
	run_frames(3)
	check(d.result == "" and d.pending_result == "DRAW","double KO waits for both fighters to fall")
	check(a.state == a.State.KO and b.state == b.State.KO,"double KO enters fall state")
	run_frames(140)
	check(d.result == "DRAW","double KO settles after both fighters are down")
	reset()
	b.health = 5
	d.wolves[1]={x=320,face=-1,hp=30,age=10,count=0,hit=-1,attack=4,spec=b.moves[1]}
	run_frames(1,HIT)
	run_frames(3)
	check(d.wolves[1].is_empty(),"KO clears surviving summons before slow motion")
	check(d.result == "" and d.pending_result == "P1 WINS","KO waits before the result")
	check(b.state == b.State.KO and not b.hurt().has_area(),"KO victim cannot be hit again")
	run_frames(6)
	run_frames(3)
	var slow_tick: int = d.tick
	run_frames(2)
	check(d.tick == slow_tick,"KO simulation advances at one third speed")
	run_frames(1)
	check(d.tick == slow_tick + 1,"KO slow clock releases every third real frame tick %d -> %d clock %d" % [slow_tick,d.tick,d.ko_slow_clock])
	var settled_on_down := false
	for frame in 140:
		d.advance([{axis=-1},{}])
		if d.result != "":
			settled_on_down = b.state == b.State.DOWN
			break
		check(d.pending_result == "P1 WINS","KO result remains pending while falling")
	check(settled_on_down and d.result == "P1 WINS" and a.x == 290,"KO result waits for knockdown and locks input")
	reset()
	run_frames(1,{},HIT)
	run_frames(3)
	check(a.health == 95 and b.health == 100,"mirrored")
	print("DUEL checks=",checks," failures=",failures)
	quit(failures)
