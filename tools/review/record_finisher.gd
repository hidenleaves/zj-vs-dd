extends SceneTree
## Run on a rendered viewport. No HP, energy, move, replay or AI overrides.
const Roster=preload("res://scripts/characters/roster.gd")
var folder:=""
var shots:Dictionary={}
var errors:=0
var token:=""
var record:=false

func _initialize():call_deferred("run")

func expect(value:bool,label:String):
	if not value:
		printerr("FAIL ",label)
		errors+=1

func shot(id:String):
	await RenderingServer.frame_post_draw
	if not folder.is_empty():
		shots[id]=root.get_texture().get_image()

func hold(n:int):
	for i in n:await process_frame

func run():
	var flags:=OS.get_cmdline_user_args()
	if flags.size()>0:
		folder=flags[0]
		DirAccess.make_dir_recursive_absolute(folder)
	var side:=int("p2" in flags)
	var team:="team" in flags
	var river:="river" in flags
	var lead:=4 if river else 6
	var ticks:=120 if river else 162
	var test_pause:="pause" in flags
	token=("relay" if team else "duel")+str(side+1)
	root.get_node("VersionClient").checked=true
	root.get_node("NetRoom").block_auto=true
	root.get_node("MatchLog").recording_enabled=false
	var game=root.get_node("GameInput")
	game.solo=false
	game.training=false
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	var ui=current_scene
	await hold(19)
	if not team:ui.mode_button.pressed.emit()
	var starters:=[lead,1] if side==0 else [1,lead]
	var expected:=[]
	for i in 2:
		var lineup:Array=([lead,6 if river else 4,2] if i==side else [1,5,0]) if team else [starters[i]]
		for id in lineup:
			ui.portraits[i][id].pressed.emit()
			await hold(15)
		expected.append(lineup)
	expect(ui.state.pair()==expected and ui.state.can_start(),"confirmed teams")
	if errors:
		quit(1)
		return
	await hold(32)
	ui.fight_button.pressed.emit()
	await scene_changed
	var a=current_scene
	a.set_physics_process(false)
	var d=a.duel
	expect(a.finale!=null and (d.river_enabled if river else d.finisher_enabled),"assets held by arena")
	print("FINALE_MATCH team=",team," side=",side," initial=",d.players[side].energy," / ",d.players[1-side].health," map=",d.map_id)
	var seen:=0
	var trigger:=-1
	var decoded:=0
	var duration:=0
	var last:=0.
	var skew:=0.
	var opponent=d.players[1-side]
	for frame in 1750:
		if a.intro_active:
			a.battle_intro.tick()
		else:
			var user=d.players[side]
			var inputs:=[{},{}]
			if not seen and not a._pending_film and d.pending_result.is_empty() and d.freeze==0 and user.state==user.State.FREE and not (d.relay and d.relay.ready):
				if opponent.health<=(28 if river else 40) and user.energy==100:
					inputs[side]={attack=true,ultimate=true}
				elif absi(opponent.x-user.x)>48:
					inputs[side]={axis=signi(opponent.x-user.x)}
				else:inputs[side]={attack=true}
			var hp:int=opponent.health
			a._advance_match(inputs)
			if hp!=opponent.health:
				print("CONTACT ",frame," damage=",hp-opponent.health," hp=",opponent.health," special=",user.move," energy=",user.energy)
			if a._overlay_ticks==ticks:
				seen+=1
				trigger=frame
				expect(a.finale.visible and not a.ultimate_voice.playing,"overlay follows line")
				print("FINALE_BEGIN frame=",frame," movie_frame=",Engine.get_process_frames()," side=",side," tick=",d.tick)
			if a._overlay_ticks>0:
				duration+=1
				var elapsed:int=ticks-a._overlay_ticks
				expect(a.finale.caption.visible==(not river and elapsed>=20 and elapsed<146),"subtitle timing at tick %d"%elapsed)
				if elapsed==80 and test_pause:
					a._open_menu("main")
					var film_time:float=a.finale.movie.stream_position
					await hold(20)
					expect(is_equal_approx(film_time,a.finale.movie.stream_position) and a.finale.sound.stream_paused,"pause both tracks")
					a._close_menu()
					expect(not a.finale.movie.paused and not a.finale.sound.stream_paused,"resume")
				if elapsed in [1,30,57,90,125,150,179,215,ticks-6]:
					print("MEDIA n=",elapsed," film_s=",snappedf(a.finale.movie.stream_position,.001)," audio_s=",snappedf(a.finale.sound.get_playback_position(),.001)," subtitle=",a.finale.caption.visible)
					if elapsed>=30 and elapsed<=340:
						skew=maxf(skew,absf(a.finale.movie.stream_position-a.finale.sound.get_playback_position()))
					await shot("film%03d"%elapsed)
				expect(a.finale.visible,"active overlay")
				expect(a.finale.get_global_rect().is_equal_approx(a.get_viewport_rect()),"film fills viewport")
				if team and d.relay.serial>0 and d.relay.ready<=6:
					expect(a.finale.modulate.a==0.0,"next fighter unobstructed")
				if a.finale.movie.visible:
					decoded+=1
					last=maxf(last,a.finale.movie.stream_position)
			if seen and not a.finale.visible and (d.result!="" or (team and d.relay.serial>0)):
				print("FINALE_RESULT frame=",frame," result=",d.result," duration=",duration," decoded=",decoded," video_s=",last," swaps=",d.relay.serial if team else 0)
				expect(seen==1 and duration==ticks and frame-trigger>=ticks and not a.finale.visible and not a.finale.sound.playing,"complete window")
				print("FINALE_AV largest_sample_delta=",snappedf(skew,.001))
				expect(skew<.14,"audio follows picture")
				expect(decoded>ticks-25 and last>ticks/60.-.24,"full playback")
				if team:expect(d.relay.cursor[1-side]==1 and d.relay.current(side).kills==1,"single relay KO")
				else:expect(d.result=="P%d WINS"%(side+1),"winner")
				break
		await process_frame
	expect(seen==1 and (d.result!="" or (team and d.relay.serial==1)),"completed")
	await shot("result")
	for k in 120:
		if team:a._advance_match([{},{}])
		await process_frame
	if team:await shot("next")
	if test_pause:
		a._restart()
		expect(a.duel.finisher_left==0 and not a.finale.visible and a.intro_active,"restart clean")
	await preload("res://tests/support/arena_teardown.gd").release(a,a)
	for id in shots:shots[id].save_png(folder.path_join(token+"-"+id+".png"))
	print("FINALE_MEDIA_DONE errors=",errors)
	quit(int(errors>0))
