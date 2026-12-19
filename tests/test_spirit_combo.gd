extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")
const Duel = preload("res://scripts/combat/duel.gd")
var failures := 0
var arena
var record := false

func _initialize():
	call_deferred("run")

func check(ok:bool, label:String):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func shot(label:String):
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/spirit-"+label+".png")

func setup(side:int,gap:int):
	arena._restart()
	for p in arena.players:
		p.select(0,true)
	arena.players[side].x = 200 if side==0 else 440
	arena.players[1-side].x = arena.players[side].x + gap*(1-2*side)

func run():
	var prefs = root.get_node("GameInput")
	prefs.roster=[0,0]
	prefs.xuanling=[true,true]
	change_scene_to_file("res://scenes/arena.tscn")
	await scene_changed
	arena=current_scene
	arena.set_physics_process(false)
	for side in 2:
		# The old 53px strike rectangle overlaps by one column at 69.
		setup(side,69)
		for n in 9:
			var keys=[{},{}]
			keys[side]={attack=n==0}
			arena._advance_match(keys)
			if n==4:
				check(arena.players[side].strike().intersects(arena.players[1-side].hurt()),"rectangle overlap fixture")
		check(arena.players[1-side].health==100 and arena.sparks.is_empty() and arena.players[side].energy==50,"transparent gap")
		for gap in [40,48,55]:
			setup(side,gap)
			var p=arena.players[side]
			var q=arena.players[1-side]
			var sent=[]
			var hits=[]
			for n in 135:
				var attack:bool=n==0 or (p.state==p.State.ATTACK and p.confirmed and p.move in [1,2,3] and not sent.has(p.move))
				if attack and n>0:
					sent.append(p.move)
				var inputs=[{},{}]
				inputs[side]={attack=attack}
				var health=q.health
				arena._advance_match(inputs)
				if health!=q.health:
					hits.append(p.move)
					check(arena.hud.counts[side]==hits.size(),"confirmed hit counter")
					if p.move==2: check(q.lock==33,"stun")
					if p.move==3: check(abs(q.x-p.x)>gap+40 and q.vy<0,"retreat and launch")
					if p.move==7: check(p.y<0 and q.y<0,"aerial kick")
					if side==0 and gap==55: await shot(str(p.move))
				if side==0 and gap==55 and p.move==3 and p.age==15 and not arena.duel.freeze:
					await shot("summon")
			check(hits==[1,2,3,7] and q.health==77,"chain %s %s %s health=%d"%[side,gap,hits,q.health])
			check(q.state==q.State.FREE and p.y==0 and q.y==0,"recovery")
		setup(side,120)
		var caster=arena.players[side]
		var victim=arena.players[1-side]
		caster.aim_x=victim.x
		caster.begin(3)
		check(caster.summon_x==victim.x,"portal at feet")
		for n in 10:
			arena._advance_match([{},{}])
			check(victim.health==100 and arena.sparks.is_empty(),"void cannot hit")
		arena._advance_match([{},{}])
		check(victim.health==94 and victim.vy<0,"fox emergence health=%d vy=%d age=%d"%[victim.health,victim.vy,caster.age])
		setup(side,120)
		caster=arena.players[side]
		victim=arena.players[1-side]
		caster.aim_x=victim.x
		caster.begin(3)
		victim.x+=55*(1-2*side)
		for n in 20: arena._advance_match([{},{}])
		check(victim.health==100,"dodge portal")
		for mode in ["normal","guard","outside","interrupted","late","empty"]:
			setup(side,300 if mode in ["outside","late"] else 110)
			caster=arena.players[side]
			victim=arena.players[1-side]
			caster.energy=99 if mode=="empty" else 100
			var ticks=[]
			for n in 130:
				var keys=[{},{}]
				keys[side]={skill=n==0,ultimate=n==0}
				keys[1-side]={guard=mode=="guard"}
				if n==9 and mode=="interrupted":
					caster.receive({damage=1,push=0,stun=8},-caster.face,false)
				if n==58 and mode=="late":
					victim.x=caster.x+90*caster.face
				var hp=victim.health
				arena._advance_match(keys)
				if hp!=victim.health:
					check(caster.age>=16 and caster.age<=87,"fire active window")
					check(ticks.is_empty() or caster.age-ticks.back()>=9,"fire tick rate")
					ticks.append(caster.age)
			check(caster.dealt==100-victim.health,"actual displayed damage")
			check(caster.energy==(99 if mode=="empty" else (5 if mode=="interrupted" else 0)),"ultimate meter "+mode)
			if mode=="normal":
				check(ticks.size()==8 and victim.health==68,"eight pulses %s health=%d" % [str(ticks),victim.health])
			elif mode=="late":
				check(ticks.size()>0 and ticks.size()<8,"enter fire late")
			elif mode=="guard":
				check(victim.health==92 and ticks.size()==8,"normal guard limits fire health=%d ticks=%s" % [victim.health,str(ticks)])
			else:
				check(victim.health==100 and ticks.is_empty(),"no damage %s health=%d ticks=%s" % [mode,victim.health,str(ticks)])
			if mode=="guard": check(caster.hits>0 and arena.hud.counts[side]==0,"guarded fire")
		for gap in [65,180,245]:
			setup(side,gap)
			for n in 48:
				var inputs=[{},{}]
				inputs[side]={ranged=n==0}
				arena._advance_match(inputs)
				if n==10 and gap==180: await shot("beam"+str(side))
			check(arena.players[1-side].health==(92 if gap<220 else 100),"laser range")
		for move in [1,2,3,8]:
			setup(side,50)
			var a=arena.players[side]
			a.aim_x=arena.players[1-side].x
			a.confirmed = move==3 # Simulate a connected uppercut before testing a guarded summon.
			a.begin(move)
			for n in 29:
				var inputs=[{guard=true},{guard=true}]
				inputs[side]={attack=n==8}
				arena._advance_match(inputs)
			var expected_health := 99 if move in [3,8] else 100
			check(a.move==move and not a.confirmed and arena.players[1-side].health==expected_health,
				"block %d health=%d expected=%d"%[move,arena.players[1-side].health,expected_health])
			check(a.x==(200 if side==0 else 440),"no retreat on block")
		setup(side,300)
		for n in 17:
			var inputs=[{},{}]
			inputs[side]={attack=n in [0,8]}
			arena._advance_match(inputs)
		check(arena.players[side].move==2,"whiff link")
		setup(side,390)
		var sequence=[]
		var actor=arena.players[side]
		var start_x=actor.x
		for n in 84:
			var inputs=[{},{}]
			inputs[side]={attack=n in [0,5,14,28]}
			arena._advance_match(inputs)
			if actor.state==actor.State.ATTACK and actor.age==1:
				sequence.append(actor.move)
				if actor.move==3:
					check(actor.x==start_x and abs(actor.summon_x-start_x)==106,"fixed summon")
				if actor.move==7:
					check(not actor.tracking,"no lock on whiff")
			check(arena.sparks.is_empty() and arena.hud.counts[side]==0,"no fake impact")
		check(sequence==[1,2,3,7] and abs(actor.x-start_x)==80,"complete whiff chain")
		check(actor.energy==50 and arena.players[1-side].health==100 and actor.y==0,"no false damage")
	var ordinary=Duel.new()
	ordinary.players[1].select(1)
	ordinary.advance([{ranged=true},{ranged=true}])
	for p in ordinary.players: check(p.state==p.State.FREE,"other profiles")
	ordinary = null
	arena._open_menu("controls")
	await shot("keys")
	print("SPIRIT_COMBO failures=",failures)
	await Teardown.release(arena, arena)
	quit(1 if failures else 0)
