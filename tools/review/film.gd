extends SceneTree
## In-engine 60 Hz capture driver for the six original fighters. Only the test
## driver provides input. Game code owns animation, camera, audio, damage and KO.
## --write-movie <capture.avi> --script res://tools/review/film.gd -- peaks
const Roster=preload("res://scripts/characters/roster.gd")
const Labels=preload("res://scripts/presentation/move_labels.gd")
const SLOTS=[0,1,2,4,5,6]
const AI=preload("res://scripts/combat/ai_controller.gd")
const ZjInputs=preload("res://tools/review/zj_inputs.gd")
var prefs
var logbook
var session:=""
var errors:=0
var scene
var span:=""
var seed_value:=217

func _initialize():call_deferred("run")

func check(cond:bool,note:String):
	if not cond:
		errors+=1
		printerr("FILM_FAIL ",note)

func chapter(name:String):
	print("FILM_MARK ",Engine.get_frames_drawn()," ",name)

func hold(n:int):
	for j in n:await process_frame

func play(id:String):
	var next=load("res://scenes/"+id+".tscn").instantiate()
	if is_instance_valid(scene):
		if scene.has_method("stop_audio"):scene.stop_audio()
		root.remove_child(scene)
		scene.queue_free()
	scene=next
	if id=="challenge":scene.records_path=session+"peaks.cfg"
	if id=="arena":scene.force_intro_for_test=true
	root.add_child(scene)
	scene.set_physics_process(false)

func run():
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(2);return
	span=args[0]
	prefs=root.get_node("GameInput")
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	session="user://reels_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(session)
	logbook=root.get_node("MatchLog")
	logbook.history_path=session+"reel.jsonl"
	logbook.frame_directory=session+"frames"
	logbook.recording_enabled=true
	logbook.reload()
	prefs.solo=true
	prefs.training=false
	prefs.map_id=0
	prefs.roster=[0,0]
	prefs.xuanling=[true,false]
	prefs.shake=true
	prefs.flash=true
	var settings=load("res://scripts/menu/preferences.gd").new()
	settings.apply_audio()
	match span:
		"peaks","sample","ascent":await challenge()
		"lessons":await learn()
		"highlights":await highlights()
		_:check(false,"unknown take")
	print("FILM_DONE ",span," frames=",Engine.get_frames_drawn()," errors=",errors," logged=",logbook.get_records().size())
	if is_instance_valid(scene):
		if scene.has_method("stop_audio"):scene.stop_audio()
		scene.queue_free()
	if DisplayServer.get_name()=="headless":
		# Fast dry-runs use the real-time dummy backend. Let outstanding one-shot
		# voices finish before tearing down the autoload that owns menu audio.
		var until:=Time.get_ticks_msec()+750
		while Time.get_ticks_msec()<until:
			OS.delay_msec(6)
			await process_frame
	quit(int(errors>0))

func challenge():
	play("challenge")
	var ascent:=span=="ascent"
	if ascent:
		scene.choose("next")
		scene.choose("hard")
		check(scene.route.hero()==0 and scene.route.difficulty==1,"ZJ selected for the hard route")
	chapter("登峰 · ZJ" if ascent else "六境连战 · 玄铃")
	await hold(149)
	scene.choose("play")
	var bout:=0
	while scene.phase=="fight" and bout<9:
		bout+=1
		var arena=scene.arena
		arena.set_physics_process(false)
		var rival=scene.route.opponent()
		var level:int=scene.route.level()
		var label:String="第%d境 · %s · %s"%[scene.route.wins+1,prefs.map_name(),scene.route.fighter(rival)]
		chapter(label)
		var bot=AI.new(0,5,seed_value+bout*11)
		var controls=ZjInputs.new() if ascent else null
		arena.combat_ai=AI.new(1,level,seed_value+bout*71)
		arena.capture.combat_ai=arena.combat_ai
		while arena.intro_active:
			await process_frame
			arena._entrance_tick(1)
		await process_frame
		var n:=0
		while arena.duel.result=="" and n<7200:
			var keys:Dictionary=controls.press(arena.duel,bot) if ascent else bot.think(arena.duel)
			arena._advance_match([keys,arena.combat_ai.fight_input(arena.duel)])
			n+=1
			if span=="sample" and n>=120:return
			await process_frame
		print("FILM_BOUT step=",bout," stage=",scene.route.wins+1," level=",level," result=",arena.duel.result,
				" hp=",arena.players[0].health,"/",arena.players[1].health," ticks=",arena.duel.tick," playback=",n)
		check(arena.duel.result!="","round timed out")
		if arena.duel.result=="":return
		scene._physics_process(1./60.)
		while scene.phase=="finish":
			await process_frame
			scene._physics_process(1./60.)
		if scene.phase=="rest" or scene.phase=="lost":
			var action:="retry" if scene.phase=="lost" else "heal" if scene.route.hp<78 else "charge"
			var button=scene.board.buttons[action]
			await hold(72)
			button.grab_focus()
			await hold(58)
			button.pressed.emit()
		else:break
	check(scene.phase=="clear" and scene.route.wins==6,"completed six matches")
	if ascent:check(scene.route.retries==2 and bout==6,"hard route cleared without retry")
	check(logbook.get_records().size()==bout,"all matches recorded")
	chapter("登顶镇灵塔")
	await hold(274)
func sequence(actor,j:int,sent:Array)->Dictionary:
	var tap:bool=j==0 or (actor.state==actor.State.ATTACK and actor.confirmed and actor.move in [1,2,3] and not sent.has(actor.move))
	if tap and j>0:sent.append(actor.move)
	return {"attack":tap}

func prompt(keys:Dictionary,side:=0):
	var axis=int(keys.get("axis",0))
	for key in ["left","right","jump","dash","attack","guard","skill","ranged"]:
		var op:="p%d_"%(side+1)+String(key)
		var value:bool=axis<0 if key=="left" else axis>0 if key=="right" else keys.get("burst" if key=="dash" else key,false)
		if key=="guard" and keys.get("ultimate",false):value=true
		if value and not Input.is_action_pressed(op):Input.action_press(op)
		elif not value and Input.is_action_pressed(op):Input.action_release(op)

func learn():
	play("tutorial")
	chapter("入门卷 · 玄铃")
	await hold(150)
	scene.start_tutorial()
	for lesson in 8:
		check(scene.phase=="lesson" and scene.stage_index==lesson,"lesson "+str(lesson))
		if errors:return
		chapter("第%d课 · %s"%[lesson+1,scene.LESSONS[lesson].title])
		var sent:=[]
		for n in range(-86,320):
			var keys:={}
			if n>=0:
				match lesson:
					0:
						if n<20:keys.axis=-1
						elif n<58:keys.axis=1
						if n==44:keys.jump=true
						if n==88:keys.burst=true
					1,2,3,4:keys=sequence(scene.arena.players[0],n,sent)
					5:keys.ranged=n==0
					6:keys.skill=n==0
					7:
						keys.guard=true
						if n==14:keys={"guard":true,"skill":true,"ultimate":true}
			scene.advance_frame(keys)
			await process_frame
			if scene.phase=="success":break
		check(scene.phase=="success","lesson completion "+str(lesson))
		if errors:return
		if lesson==4:check(scene.arena.players[1].health==77,"true damage of 4 hits")
		while scene.phase=="success":
			scene.advance_frame({})
			await process_frame
	check(scene.phase=="practice","practice match")
	chapter("八课完成 · 实战")
	var player=AI.new(0,5,921)
	for n in 4800:
		scene.advance_frame(player.think(scene.arena.duel))
		await process_frame
		if scene.phase=="practice_over":break
	check(scene.phase=="practice_over" and logbook.get_records().size()==1,"only one official practice duel is recorded")
	if errors:return
	await hold(137)
	chapter("训练模式 · 自由木桩")
	prefs.training=true
	prefs.solo=true
	prefs.map_id=0
	play("arena")
	for drill in 4:
		if drill:
			scene._cycle_drill()
			chapter("训练模式 · "+scene.players[1].NAMES[drill])
		var sent:=[]
		var dummy=scene.players[1]
		var caught:=false
		for n in [190,160,175,298][drill]:
			var keys:={}
			var t:int=scene.duel.tick
			match drill:
				0:
					if n>=39:keys=sequence(scene.players[0],n-39,sent)
				1:
					keys.attack=n in [39,80]
				2:
					keys.attack=n in [39,68]
				3:
					var offset:int=t%dummy.TEMPO
					keys.guard=offset>=dummy.STRIKE+int(dummy.moves[1].start)-2 and offset<dummy.STRIKE+16
			prompt(keys)
			scene._advance_match([keys,{}])
			if dummy.report=="完美防御":caught=true
			await process_frame
		prompt({})
		if drill==0:check(dummy.best_damage==23,"training full chain")
		if drill==1:check(dummy.shield_damage>0,"guard chip")
		if drill==2:check(dummy.shield_damage>0 and dummy.best_damage>0,"late button blocked")
		if drill==3:check(caught and scene.hud.perfect[0]>0,"timed parry")
	scene._open_menu("main")
	await hold(108)
	scene._open_menu("controls")
	await hold(130)
	prefs.training=false
	play("history")
	check(logbook.get_records().size()==1,"drills do not create records")
	chapter("战绩 · 逐帧查看")
	await hold(127)
	if scene._focus_buttons.is_empty():check(false,"history missing");return
	scene._focus_buttons[0].pressed.emit()
	await hold(60)
	var reader=scene._reader
	if reader.tape.rows.is_empty():check(false,"no frame data");return
	reader.action("next_hit")
	await hold(75)
	reader.action("play")
	await hold(198)
	reader.action("next_hit")
	await hold(78)
	reader.action("prev")
	await hold(42)
	reader.action("next")
	await hold(90)
func lineup(a:int,b:int,m:int,solo:=false):
	prefs.solo=solo
	prefs.training=false
	prefs.map_id=m
	prefs.ai_level=3
	prefs.roster=[Roster.KINDS[a],Roster.KINDS[b]]
	prefs.xuanling=[a==Roster.SPIRIT_SLOT,b==Roster.SPIRIT_SLOT]
	play("arena")

func highlights():
	# Six staged starts for the move catalogue. No artificial knockdowns or HP
	# adjustments. These excerpts do not enter the two full match recordings.
	for i in 6:
		var slot:int=SLOTS[i]
		var other:int=SLOTS[(i+1)%6]
		var side:int=i%2
		var hero:String=Roster.display_names()[slot]
		lineup(slot if not side else other,other if not side else slot,i)
		scene.capture.abort()
		chapter("%s · %s · %s"%[hero,Labels.ULTIMATES[slot],prefs.map_name()])
		scene.sync_online_intro(scene.battle_intro.duration)
		scene.system_sound.stop()
		var left:int=[261,492,205,207,240,68][i]
		var right:int=[315,555,377,376,399,206][i]
		var height:int=[0,-135,0,-94,0,-129][i]
		for k in 2:
			var fighter=scene.players[k]
			fighter.x=left if k==0 else right
			fighter.y=height
			fighter.support_y=height
			fighter.vy=0
			fighter.grounded=true
			fighter.energy=100
		for k in 64:scene._advance_match([{},{}])
		var end:=-1
		for n in 280:
			var pair:=[{},{}]
			if n==26:pair[side]={"skill":true,"ultimate":true}
			prompt(pair[side],side)
			scene._advance_match(pair)
			var who=scene.players[side]
			if end<0 and n>80 and who.state==who.State.FREE and scene.duel.cinematic.is_empty():
				end=n+38
				scene.create_tween().tween_property(scene.battle_music,"volume_db",-32.,0.6)
			await process_frame
			if n==end:break
		var hp:int=scene.players[1-side].health
		print("FILM_CAST ",hero," hp=",hp," side=",side," height=",height," end=",end)
		check(hp<100 and scene.duel.ultimate_event>0 and end>0,"cast "+hero)
		prompt({},side)
	check(logbook.get_records().is_empty(),"catalogue is separate from match records")
	for game in 2:
		var solo:=game==1
		var a:int=[5,4][game]
		var b:int=[6,2][game]
		lineup(a,b,[4,3][game],solo)
		chapter("%s · %s 对 %s"%["单人对战" if solo else "本地双人",Roster.display_names()[a],Roster.display_names()[b]])
		var left=AI.new(0,4,seed_value+game*19)
		var right=AI.new(1,prefs.ai_level if solo else 4,seed_value+game*17+32)
		if solo:
			scene.combat_ai=right
			scene.capture.combat_ai=right
		while scene.intro_active:
			await process_frame
			scene._entrance_tick(1)
		await process_frame
		for n in 5000:
			var keys:=[left.fight_input(scene.duel),right.fight_input(scene.duel)]
			prompt(keys[0])
			if not solo:prompt(keys[1],1)
			scene._advance_match(keys)
			await process_frame
			if scene.duel.result!="":break
		prompt({},0)
		prompt({},1)
		print("FILM_MATCH ",scene._recording_mode()," hp=",scene.players[0].health,"/",scene.players[1].health,
				" result=",scene.duel.result," max=",scene.hud.best," parry=",scene.hud.perfect," tick=",scene.duel.tick)
		check(scene.duel.result!="" and logbook.get_records().size()==game+1,"played and stored match "+str(game))
		await hold(152)
