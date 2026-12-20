extends SceneTree
## A motionless opponent exposes repeat misses which a moving player can mask.
## -- --matrix covers both edges and center of the ground and all versus ledges.
const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")
const Stage = preload("res://scripts/combat/stage_platforms.gd")
const Net = preload("res://scripts/net/protocol.gd")
const SLOTS := [0, 1, 2, 4, 5, 6]
var runs := 0
var failures := 0
var worst := 0
var longest := 0
var adjusted := 0
var only := -1
var cases := 0


func _initialize():
	call_deferred("run")


func run():
	var args := OS.get_cmdline_user_args()
	for flag in args:
		if flag.begins_with("--map="):only=int(flag.trim_prefix("--map="))
	var broad := "--matrix" in args
	if only < 0:
		# Same normal-difficulty opponent and jump as the browser loopback room.
		for i in 30:check_game(3, 1, 1, 0, 8549 + i * 29011, 160, 0, 480, 0, i*3)
		for i in 25:check_game(3, 1, 1, 0, 8549 + i * 29011, 123, -94, 173+i, -94, -1, 72)
		# Retain the two transitions found by the full matrix in the short suite.
		if not broad:
			check_game(1, 1, 1, 0, 10334, 424, -92, 128, 0, -1)
			check_game(1, 5, 0, 1, 10373, 476, -135, 128, 0, -1)
			check_game(5, 1, 2, 4, 21048, 57, -129, 512, 0, -1)
			check_game(5, 2, 2, 0, 21832, 574, -129, 128, 0, -1)
	for map in 6:
		if only >= 0 and only != map:continue
		var spans := Stage.for_map(map)
		spans.push_front({"x_from": 30, "x_to": 610, "y": 0})
		for ledge in spans:
			var left := maxi(32, ledge.x_from+2)
			var right := mini(608, ledge.x_to-2)
			var points := [left, (left+right)/2, right]
			for point in (3 if broad else 1):
				var x: int = points[point if broad else 1]
				for role in (6 if broad else 1):
					for level in (6 if broad else 1):
						var slot: int = role if broad else cases%6
						var difficulty := level if broad else (cases+map)%6
						var choice: int = SLOTS[slot]
						var target: int = SLOTS[(slot+difficulty+map+point+1)%6]
						var seed_id := 6181+map*2551+slot*911+difficulty*233+point*17+x
						var bot_x := 512 if x<320 else 128
						check_game(map, difficulty, choice, target, seed_id, x, ledge.y, bot_x, 0, -1)
						cases+=1
			print("SPACING_PROGRESS map=",map," y=",ledge.y," runs=",runs," failures=",failures," worst=",worst)
	print("SPACING checks=",runs," failures=",failures," adjusted=",adjusted," longest=",longest," max_quiet=",worst)
	quit(1 if failures else 0)


func check_game(map:int, level:int, choice:int, target:int, seed_id:int, start:int,
		y:int, other:int, bot_y:int, jump:int, hp:=100):
	var d=Duel.new()
	d.map_id=map
	d.platforms=Stage.for_map(map)
	var human=d.players[0]
	var bot=d.players[1]
	human.select(maxi(0,target-1),target==0)
	bot.select(maxi(0,choice-1),choice==0)
	human.x=start
	human.y=y
	human.support_y=y
	human.health=hp
	bot.x=other
	bot.y=bot_y
	bot.support_y=bot_y
	if hp<100:bot.energy=40
	var cpu=AI.new(1,level,seed_id)
	var last:=0
	var gap:=0
	var ticks:=0
	for k in 4800:
		var b=Net.room_cpu_input(cpu,d)
		d.advance([{"jump":jump==k},Net.unpack_input(b)])
		ticks=k+1
		gap=maxi(gap,ticks-last)
		if human.health!=hp:
			hp=human.health
			last=ticks
		if d.result!="" or gap>810:break
	runs+=1
	longest=maxi(longest,ticks)
	worst=maxi(worst,gap)
	if cpu.spacing.adjustments:adjusted+=1
	if d.result!="P2 WINS":
		failures+=1
		print("FAIL spacing map=",map," level=",level," cpu=",choice," target=",target," seed=",seed_id,
			" start=",start,",",y," from=",other,",",bot_y," jump=",jump," hp=",hp," end=",human.x,",",human.y,
			" bot=",bot.x,",",bot.y," state=",int(bot.state),"/",bot.move," nav=",cpu.ledge_pursuit.plans,
			" adjusted=",cpu.spacing.adjustments," quiet=",gap," elapsed=",ticks)
