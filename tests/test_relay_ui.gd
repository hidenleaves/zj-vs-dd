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
		s.map_button.pressed.emit()
		if not team:
			s.mode_button.pressed.emit()
			s.pick(0,6)
			s.pick(1,4)
		else:
			s.pick(0,0)
			check(s.squads[0]==[0] and not s.draft_buttons[0][1].picture and not s.draft_buttons[0][2].picture,"one means one")
			s._lock_team(0)
			check(not s.locks[0] and s.fight_button.disabled,"incomplete cannot lock")
			s.pick(0,6)
			s.draft_buttons[0][1].pressed.emit()
			s.pick(0,0)
			check(s.squads[0]==[6,0],"swap while editing")
			s.draft_buttons[0][2].pressed.emit()
			s.pick(0,5)
			s.pick(0,4)
			check(s.locks==[true,false] and s.squads[0]==[6,0,5],"full team locks")
			check(s.fight_button.disabled,"second side required")
			s.fight()
			check(not s._starting_fight,"bypass blocked")
			s.draft_buttons[0][4].pressed.emit()
			check(not s.locks[0] and s.squads[0]==[6,0],"undo last pick")
			s.pick(0,5)
			s.draft_buttons[1][3].pressed.emit()
			check(s.Relay.valid(s.squads[1]),"random")
			check(s.stage_board.showdown and not s.fight_button.disabled,"both teams ready")
			var board=s.stage_board
			var press:=InputEventMouseButton.new()
			press.button_index=MOUSE_BUTTON_LEFT
			press.pressed=true
			press.position=board.slot_center(0,1)
			check(board.pointer(press) and s.squads[0]==[0,5,6],"tap reserve promotes it")
			check(not board.pointer(press),"ignore a second tap on moving cards")
			s.shift_lineup(0,1)
			check(s.squads[0]==[6,0,5],"reverse slide")
			var permutations:={}
			for cycle in 2:
				for n in 3:
					permutations[s.Relay.encode(s.squads[0])]=true
					s.shift_lineup(0,-1)
				s.shift_lineup(0,0)
			check(permutations.size()==6 and s.squads[0]==[6,0,5],"all six orders reachable")
		var pair=s.state.pair()
		check(s.selected(0)==pair[0][0] and s.selected(1)==pair[1][0],"actual starters shown")
		if s.fight_button.disabled:
			quit(1)
			return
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
		a.capture.abort()
		await preload("res://tests/support/arena_teardown.gd").release(a,a)
	print("TEAM_UI failures=",failures)
	quit(int(failures>0))
