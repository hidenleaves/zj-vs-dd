extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
	if not ok:
		printerr("FAIL ",msg)
		failures+=1
func run():
	root.get_node("VersionClient").checked=true
	root.get_node("NetRoom").block_auto=true
	root.get_node("MatchLog").recording_enabled=false
	var g=root.get_node("GameInput")
	g.training=false
	g.solo=false
	g.map_id=0
	for team in [true,false]:
		change_scene_to_file("res://scenes/select.tscn")
		await scene_changed
		var s=current_scene
		check(s.squads==[[],[]] and s.fight_button.disabled,"new human seats start empty")
		for id in [0,3,5]:
			s.portraits[0][id].pressed.emit()
			if id==0:
				check(s.squads[0]==[0] and not s.draft_buttons[0][1].picture and not s.draft_buttons[0][2].picture,"one means one")
				s._lock_team(0)
				check(not s.locks[0] and s.fight_button.disabled,"incomplete cannot lock")
		s.draft_buttons[0][1].pressed.emit()
		var first:int=s.squads[0][0]
		var second:int=s.squads[0][1]
		s.portraits[0][first].pressed.emit()
		check(s.squads[0][0]==second and s.squads[0][1]==first,"swap")
		s.draft_buttons[1][3].pressed.emit()
		check(s.Relay.valid(s.squads[1]),"random")
		s.draft_buttons[0][4].pressed.emit()
		s.pick(0,second)
		check(s.squads[0][1]==first,"lock")
		s.draft_buttons[0][4].pressed.emit()
		if not team:s.mode_button.pressed.emit()
		var pair=s.squads.duplicate(true)
		s.map_button.pressed.emit()
		if team:
			check(s.fight_button.disabled,"disabled before votes")
			s.fight()
			check(not s._starting_fight,"bypass blocked")
			s._lock_team(0)
			check(s.fight_button.disabled,"second side required")
			s._lock_team(1)
			check(not s.fight_button.disabled,"both teams ready")
			check(s.selected(0)==pair[0][0] and s.selected(1)==pair[1][0],"actual starters shown")
		s.fight_button.pressed.emit()
		await scene_changed
		var a=current_scene
		check((a.duel.relay!=null)==team,"format")
		if team:
			check(a.duel.relay.teams==pair,"order")
			a._open_menu("main")
			var t:int=a.duel.relay.elapsed
			for n in 8:await physics_frame
			check(a.duel.relay.elapsed==t,"paused")
			a._close_menu()
			a._restart()
			check(a.duel.relay.cursor==[0,0] and a.duel.relay.serial==0,"restart")
		a.stop_audio()
		a.capture.abort()
	current_scene.queue_free()
	await process_frame
	await create_timer(.5).timeout
	print("TEAM_UI failures=",failures)
	quit(int(failures>0))
