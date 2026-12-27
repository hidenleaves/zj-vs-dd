extends "res://tools/review/screens.gd"
## Layout fixtures only. test_six_peaks covers real fighting and the KO transition.
func run():
	if not prepare():
		quit(2)
		return
	root.get_node("MatchLog").recording_enabled=false
	actors(false)
	await room("challenge",false)
	stage.records=stage.Records.new("user://peaks_frame_%d.cfg"%OS.get_process_id())
	stage.route.hero_index=0
	for i in stage.route.HEROES.size():
		stage.board.change_hero()
		await shot("01_signup_"+str(i),13)
		stage.choose("next")
	stage.choose("hard")
	await shot("02_heights",14)
	stage.choose("easy")
	stage.choose("play")
	for idx in 6:
		var a=stage.arena
		a.set_physics_process(false)
		if idx==0:
			a.sync_online_intro(a.battle_intro.cast.FIRST+a.battle_intro.cast.ACCENT)
			await shot("03_intro")
		if a.intro_active:a.sync_online_intro(a.battle_intro.duration)
		for j in 15:a._advance_match([{},{}])
		await shot("04_battle_"+str(idx))
		if idx==0:
			a._restart()
			await shot("04_retry")
			stage.choose("back")
			a._open_menu("main")
			await shot("04_pause")
			a.menu.quit.emit()
			await shot("04_leave")
			stage.choose("back")
			a._close_menu()
		a.players[0].health=57+idx*5
		a.players[1].health=0
		a.hud.best[0]=4+idx
		a.duel.tick=1247+idx*60
		a.duel.result="P1 WINS"
		stage._physics_process(1./60.)
		stage._resolve_round()
		await shot("05_camp_"+str(idx),17)
		if idx==0:
			stage.choose("back")
			await shot("05_stop")
			stage.choose("back")
		if idx!=5:stage.choose("charge" if idx%2 else "heal")
	stage.choose("again")
	await shot("06_record")
	stage.choose("play")
	for i in 3:
		var a=stage.arena
		a.set_physics_process(false)
		if a.intro_active:a.sync_online_intro(a.battle_intro.duration)
		if i==2:
			a._restart()
			await shot("07_no_retry")
			stage.choose("back")
		a.players[0].health=0
		a.duel.tick=400
		a.duel.result="P2 WINS"
		stage._physics_process(1./60.)
		stage._resolve_round()
		await shot("07_lost_"+str(i))
		if i<2:stage.choose("retry")
	await clear()
	await finish()
