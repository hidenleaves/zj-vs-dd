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
			run_ticks(q,i,14 if skill else 8,{skill=true} if skill else {attack=true})
			run_ticks(q,i,50)
			check(q.players[1-i].health==(75 if skill else 87),"combo %s %s got %s"%[i,skill,q.players[1-i].health])
		var chain = match_up(i)
		var sequence = []
		run_ticks(chain,i,1,{attack=true})
		for tick in 110:
			var player = chain.players[i]
			var key = {}
			if player.state == Duel.Fighter.State.ATTACK:
				if sequence.is_empty() or sequence.back()!=player.move: sequence.append(player.move)
				var data = player.moves[player.move]
				if data.link and player.age == data.start+data.active-1: key.attack=true
			run_ticks(chain,i,1,key)
		check(sequence==[1,2,3,10,11],"five strikes "+str(sequence))
		check(chain.players[1-i].health==80,"single shadow hit and total 20 hp="+str(chain.players[1-i].health))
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
		check(b.health==92 and a.energy==56,"frame 30 pays for the ink seal once")
		run_ticks(d,i,22)
		var anchor = a.x
		a.x = 364 if i==0 else 276
		var origin = a.x
		run_ticks(d,i,1,{ranged=true})
		check(a.x==anchor and a.ink.x==origin and a.ink.swapped,"swap positions")
		run_ticks(d,i,24,{ranged=true})
		check(b.health==84 and not a.can_ranged(),"one extra hit, no third cast hp %d pos %d/%d ink %s" % [b.health,a.x,b.x,a.ink])
		while not a.ink.is_empty(): run_ticks(d,i,1)
		d=match_up(i,160)
		a=d.players[i]
		run_ticks(d,i,1,{ranged=true})
		check(absi(a.ink.x-a.x)==108,"seal leaves space behind target")
		run_ticks(d,i,40)
		check(d.players[1-i].health==92,"extended seal strike")
		d=match_up(i,103)
		a=d.players[i]
		a.energy=50
		run_ticks(d,i,1,{ranged=true})
		run_ticks(d,i,13)
		var base_x = a.x
		run_ticks(d,i,1,{skill=true})
		check(a.cast_intent==76 and a.ink.is_empty() and not a.can_ranged(),"seal consumed without refund")
		run_ticks(d,i,12)
		check(a.x==base_x and d.players[1-i].health==85,"charged stroke replaces echo")
		for response in ["stay","jump","dash","walk"]:
			d=match_up(i,220)
			a=d.players[i]
			b=d.players[1-i]
			run_ticks(d,i,1,{ranged=true})
			var origin_x = a.ink.x
			check(absi(origin_x-a.x)==156,"long seal cap")
			run_ticks(d,i,24,{}, {axis=-a.face} if response=="walk" else {})
			check(a.ink.x==origin_x,"seal does not track")
			run_ticks(d,i,1,{}, {burst=response=="dash",jump=response=="jump",axis=-a.face if response=="walk" else a.face})
			run_ticks(d,i,12,{}, {axis=-a.face} if response=="walk" else {})
			check(b.health==(92 if response=="stay" else 100),"long seal "+response)
		d=match_up(i,260)
		a=d.players[i]
		run_ticks(d,i,1,{ranged=true})
		run_ticks(d,i,179)
		check(a.ink.age==180 and a.ink_box().size.x==0,"three seconds and no lingering hit")
		run_ticks(d,i,1)
		check(a.ink.is_empty(),"expiry")
		run_ticks(d,i,1,{ranged=true})
		check(not a.ink.is_empty(),"recast")
		for swap_frame in [15,30,180]:
			d=match_up(i,260)
			a=d.players[i]
			b=d.players[1-i]
			run_ticks(d,i,1,{ranged=true})
			run_ticks(d,i,swap_frame-2)
			a.x=370 if i==0 else 270
			b.x=430 if i==0 else 210
			run_ticks(d,i,1,{ranged=true})
			check(a.ink.swapped,"swap on %d"%swap_frame)
			for n in 220:
				if a.ink.is_empty(): break
				run_ticks(d,i,1)
			check(b.health==(84 if swap_frame<=30 else 92),"repeat on %d hp %d" % [swap_frame,b.health])
			check(a.ink.is_empty(),"exchange cleanup on %d age %d expiry %d" % [swap_frame,int(a.ink.get("age",-1)),int(a.ink.get("expiry",-1))])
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
		d=match_up(i,90)
		a=d.players[i]
		run_ticks(d,i,1,{jump=true})
		run_ticks(d,i,4)
		run_ticks(d,i,1,{attack=true})
		check(a.y<0 and a.state==Duel.Fighter.State.ATTACK and a.move==6,"Yanqiu air A starts")
		for n in a.moves[6].end+30:
			if a.state != Duel.Fighter.State.ATTACK:
				break
			run_ticks(d,i,1)
		check(a.state==Duel.Fighter.State.FREE,"Yanqiu air A recovers")
		d=match_up(i,360)
		a=d.players[i]
		var max_whiff_move := 0
		run_ticks(d,i,1,{attack=true})
		for n in 70:
			var current:int = a.move if a.state==Duel.Fighter.State.ATTACK else 0
			max_whiff_move=maxi(max_whiff_move,current)
			var spec:Dictionary = a.moves.get(current,{})
			var key:Dictionary={}
			var link_start:=int(spec.get("link_start",int(spec.get("start",0))+int(spec.get("active",0))))
			var link_end:=int(spec.get("link_end",int(spec.get("start",0))+7))
			if current in [1,2,3,10] and a.age >= link_start and a.age <= link_end:
				key.attack=true
			run_ticks(d,i,1,key)
		check(max_whiff_move==11 and d.players[1-i].health==100,"Yanqiu chains A while whiffing")
		d=match_up(i)
		run_ticks(d,i,1,{ranged=true})
		run_ticks(d,i,24)
		run_ticks(d,i,1,{attack=true})
		run_ticks(d,i,12)
		check(d.players[1-i].health==96,"direct priority")
		for mode in ["hit","block","far","far_block","behind","air"]:
			d=match_up(i,85)
			var defender = d.players[1-i]
			if mode.begins_with("far"):
				d.players[i].x = 32 if i==0 else 608
				defender.x = 608 if i==0 else 32
			d.players[i].energy=100
			run_ticks(d,i,1,{skill=true,ultimate=true})
			if mode=="behind":
				defender.x = 32 if i==0 else 608
			if mode=="air":
				run_ticks(d,i,41)
				defender.y = -175
				defender.grounded = false
			var guarding = mode.ends_with("block")
			run_ticks(d,i,110,{}, {guard=guarding})
			check(defender.health==(98 if guarding else 68),"ultimate "+mode+" "+str(d.players[1-i].health))
	var prefs=root.get_node("GameInput")
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	var ui=current_scene
	if ui.team_mode: ui._toggle_format()
	for i in 2: ui.pick(i,4)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/ink-select.png")
	ui.fight()
	await scene_changed
	var arena=current_scene
	arena.set_physics_process(false)
	check(arena.players[0].kind==3 and arena.players[1].kind==3,"both selected")
	arena.players[0].x=270
	arena.players[1].x=410
	arena._advance_match([{jump=true},{}])
	for j in 4: arena._advance_match([{},{}])
	arena._advance_match([{attack=true},{}])
	check(arena.players[0].y<0 and arena.players[0].state==Duel.Fighter.State.ATTACK \
		and arena.players[0].move==6,"Yanqiu Arena air A starts")
	for j in 3: arena._advance_match([{},{}])
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/yanqiu-air-a.png")
	for guarding in [false,true]:
		arena._restart()
		arena.action_voices[0].stream = null
		arena.players[0].x=100
		arena.players[1].x=160 if guarding else 540
		for tick in 34:
			arena._advance_match([{ranged=tick==0},{guard=guarding}])
			if tick in [0,14,29]:
				var expected := str({0:"brush",14:"flight",29:"stamp"}[tick])
				check(arena.hit_voices.any(func(v): return v.stream != null and v.stream.resource_path.ends_with("ranged_"+expected+".wav")),"ranged cue "+expected)
		check(arena.action_voices[0].stream == null,"no splash on block or miss")
	arena._restart()
	arena.players[0].x=290
	arena.players[1].x=350
	arena._advance_match([{ranged=true},{ranged=true}])
	for j in 23: arena._advance_match([{},{}])
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/ink-battle.png")
	for j in 10: arena._advance_match([{},{}])
	check(arena.players[0].health==92 and arena.players[1].health==92,"mirrored ink trade")
	for voice in arena.action_voices:
		check(voice.stream != null and voice.stream.resource_path.ends_with("ranged_splash.wav"),"independent ink impact")
	arena._restart()
	arena.players[0].x=290
	arena.players[1].x=350
	arena._advance_match([{}, {ranged=true}])
	for j in 29: arena._advance_match([{},{}])
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/ink-left.png")
	check(arena.players[0].health==92,"left-facing ink sweep")
	arena._restart()
	check(arena.players[0].ink.is_empty() and arena.players[1].ink_cooldown==0,"restart")
	for side in [1,-1]:
		arena._restart()
		arena.players[0].x=320-52*side
		arena.players[1].x=320+52*side
		arena.players[0].energy=100
		arena._advance_match([{skill=true,ultimate=true},{}])
		for n in 180:
			if arena.players[0].age >= 28: break
			arena._advance_match([{},{}])
		check(arena._falls.visible and arena._falls.material.get_shader_parameter("facing")==float(side),"falls direction")
		var clip := arena.step_voices[0].stream as AudioStreamWAV
		var path := "falls_right.wav" if side==1 else "falls_left.wav"
		check(clip != null and clip.stereo and clip.resource_path.ends_with(path),"stereo waterfall")
		for n in 130: arena._advance_match([{},{}])
		check(not arena._falls.visible,"paint clears after ultimate")
	for role in [3,1,0,4]:
		prefs.roster=[role if role!=4 else 0,3]
		prefs.xuanling=[role==4,false]
		arena._restart()
		arena.players[0].energy=100
		arena._advance_match([{skill=true,ultimate=true},{}])
		for n in 7: arena._advance_match([{},{}])
		check(arena.hud.portrait_ticks[0]==29,"portrait "+str(role))
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/cast-%d.png"%role)
		for n in 60:
			arena._advance_match([{},{}])
			if role==3 and arena.players[0].age==16 and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://artifacts/ink-wave.png")
		check(arena.hud.portrait_ticks[0]==0,"portrait ends")
	arena._restart()
	arena.hud.reduced=true
	for player in arena.players: player.energy=100
	var both={skill=true,ultimate=true}
	arena._advance_match([both,both])
	check(arena.hud.portrait_ticks==[36,36],"simultaneous portraits")
	await process_frame
	arena._restart()
	check(arena.hud.portrait_ticks==[0,0],"clear both on restart")
	await preload("res://tests/support/arena_teardown.gd").release(arena, arena)
	print("YANQIU checks=",checks," failures=",failures)
	quit(1 if failures else 0)
