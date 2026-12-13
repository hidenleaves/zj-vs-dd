extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func match_up(i: int, gap := 50):
	var d := Duel.new()
	d.players[i].select(3)
	d.players[i].x = 320 - gap if i==0 else 320 + gap
	d.players[1-i].x = 320
	return d

func run_ticks(d,i,n,key={},other={}):
	for j in n: d.advance([key,other] if i==0 else [other,key])

func _initialize():
	call_deferred("run")

func run():
	for i in 2:
		for skill in [false,true]:
			var q = match_up(i)
			run_ticks(q,i,1,{attack=true})
			run_ticks(q,i,11,{attack=true})
			run_ticks(q,i,14,{skill=true} if skill else {attack=true})
			run_ticks(q,i,50)
			check(q.players[1-i].health==(73 if skill else 76),"combo %s %s got %s"%[i,skill,q.players[1-i].health])
		var d = match_up(i)
		var a=d.players[i]
		var b=d.players[1-i]
		run_ticks(d,i,1,{ranged=true})
		var digest := Protocol.digest(d)
		a.ink_cooldown-=1
		check(digest!=Protocol.digest(d),"cooldown hash")
		a.ink_cooldown+=1
		run_ticks(d,i,28)
		check(b.health==100 and not a.ink.is_empty(),"telegraph")
		run_ticks(d,i,1)
		check(b.health==92 and a.energy==50,"frame 30")
		run_ticks(d,i,12,{ranged=true})
		check(b.health==92 and a.ink.is_empty(),"one hit and cooldown")
		run_ticks(d,i,55)
		run_ticks(d,i,1,{ranged=true})
		check(not a.ink.is_empty(),"recast")
		d=match_up(i)
		run_ticks(d,i,1,{ranged=true},{attack=true})
		run_ticks(d,i,40)
		check(d.players[i].ink.is_empty() and d.players[1-i].health==100,"interrupt")
		d=match_up(i)
		run_ticks(d,i,1,{ranged=true})
		run_ticks(d,i,24)
		d.players[i].x=370 if i==0 else 270
		run_ticks(d,i,6,{}, {guard=true})
		check(d.players[1-i].health==100 and d.players[1-i].state==Duel.Fighter.State.BLOCK,"crossup perfect block")
		d=match_up(i)
		run_ticks(d,i,1,{ranged=true})
		run_ticks(d,i,24)
		run_ticks(d,i,1,{attack=true})
		run_ticks(d,i,12)
		check(d.players[1-i].health==95,"direct priority")
		for mode in ["hit","block","miss"]:
			d=match_up(i,220 if mode=="miss" else 85)
			d.players[i].energy=100
			run_ticks(d,i,1,{skill=true,ultimate=true})
			run_ticks(d,i,110,{}, {guard=mode=="block"})
			check(d.players[1-i].health=={"hit":68,"block":98,"miss":100}[mode],"ultimate "+mode+" "+str(d.players[1-i].health))
	var prefs=root.get_node("GameInput")
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	var ui=current_scene
	for i in 2: ui.pick(i,4)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/ink-select.png")
	ui.fight()
	await scene_changed
	var arena=current_scene
	arena.set_physics_process(false)
	check(arena.players[0].kind==3 and arena.players[1].kind==3,"both selected")
	arena.players[0].x=290
	arena.players[1].x=350
	arena._advance_match([{ranged=true},{ranged=true}])
	for j in 23: arena._advance_match([{},{}])
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/ink-battle.png")
	for j in 10: arena._advance_match([{},{}])
	check(arena.players[0].health==92 and arena.players[1].health==92,"mirrored ink trade")
	arena._restart()
	check(arena.players[0].ink.is_empty() and arena.players[1].ink_cooldown==0,"restart")
	arena.stop_audio()
	arena.queue_free()
	await create_timer(0.15).timeout
	print("YANQIU checks=",checks," failures=",failures)
	quit(1 if failures else 0)
