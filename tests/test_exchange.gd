extends SceneTree
## A player pressing normals or guarding without walking is not an idle dummy.
## Use the same packed CPU input as the authoritative room and its predictor.
const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")
const Net = preload("res://scripts/net/protocol.gd")
const Stage = preload("res://scripts/combat/stage_platforms.gd")
const SLOTS := [0,1,2,4,5,6]
var checks := 0
var failures := 0
var longest := 0
var first_hit := 0
var adapt := 0


func _initialize():
	call_deferred("run")


func check(ok:bool, reason:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=20:printerr("FAIL ",reason)


func run():
	# First fight on the hard route. Both ZJ repeatedly swung from x=359/438.
	var duel=Duel.new()
	var player=AI.new(0,5,3120)
	var cpu=AI.new(1,1,3180)
	var hp:=200
	var last:=0
	for j in 7200:
		duel.advance([player.think(duel),Net.unpack_input(Net.room_cpu_input(cpu,duel))])
		var total:int=duel.players[0].health+duel.players[1].health
		longest=maxi(longest,duel.tick-last)
		if total<hp:
			last=duel.tick
			hp=total
		if duel.result!="":break
	print("MIRROR ticks=",duel.tick," quiet=",longest," hp=",duel.players[0].health,"/",duel.players[1].health,
		" adjustments=",cpu.spacing.adjustments)
	check(duel.result!="","same-character fight ended")
	check(longest<480,"two stationary attackers should not repeat short punches for eight seconds")
	var full:="--matrix" in OS.get_cmdline_user_args()
	var samples:=0
	for actor in SLOTS:
		for foe in SLOTS if full else [actor]:
			for level in 6 if full else [1,5]:
				for gap in [75,79,83,91] if full else [79]:
					for posture in 3:
						for arrangement in 4 if full else 1:
							samples+=1
							verify(actor,foe,level,gap,posture,samples,arrangement if full else samples%4)
		print("EXCHANGE_PROGRESS actor=",actor," scenarios=",samples," failures=",failures," longest=",first_hit)
	print("EXCHANGE checks=",checks," failures=",failures," scenarios=",samples," adjusted=",adapt,
		" max_quiet=",longest," max_first_hit=",first_hit)
	quit(int(failures!=0))


func verify(actor:int,foe:int,level:int,gap:int,posture:int,n:int,arrangement:int):
	var duel=Duel.new()
	var y:=-94 if arrangement>=2 else 0
	duel.map_id=3 if y else 0
	duel.platforms=Stage.for_map(duel.map_id)
	for i in 2:
		var slot:=actor if i else foe
		var p=duel.players[i]
		p.select(maxi(0,slot-1),slot==0)
		p.x=280+gap if bool(i)!=bool(arrangement%2) else 280
		p.y=y
		p.support_y=y
		p.energy=0
	var cpu=AI.new(1,level,18001+n*101)
	var elapsed:=0
	for k in 600:
		var left:Dictionary
		if posture==0:left={"attack":k%11==0}
		elif posture==1:left={"guard":true}
		else:left={"attack":k%24==0,"guard":k%48>35}
		duel.advance([left,Net.unpack_input(Net.room_cpu_input(cpu,duel))])
		elapsed=k+1
		if duel.players[0].health+duel.players[1].health<200:break
	first_hit=maxi(first_hit,elapsed)
	if cpu.spacing.adjustments:adapt+=1
	check(duel.players[0].health+duel.players[1].health<200,
		"no contact actor=%d foe=%d level=%d distance=%d posture=%d sample=%d"%[actor,foe,level,gap,posture,n])
