extends SceneTree
var ui
var failures:=0
func _initialize():run.call_deferred()
func wait_frames(n):
	for i in n:await process_frame
func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func choose(side:int,id:int):
	var b=ui.stage_board
	var ev:=InputEventMouseButton.new()
	ev.position=b.tile(b.ORDER.find(id)).get_center()
	ev.button_index=MOUSE_BUTTON_LEFT if side==0 else MOUSE_BUTTON_RIGHT
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)
	check(ui.squads[side].back()==id,"mouse pick")
	check((not b.scrolls[side].visible or ui.locks[side]) and b.cues[side].playing,"clear immediately and play cue")
func space():
	var key:=InputEventKey.new()
	key.keycode=KEY_SPACE
	key.pressed=true
	root.push_input(key,true)
	key.echo=true
	root.push_input(key,true)
	key.echo=false
	key.pressed=false
	root.push_input(key,true)

func run():
	root.get_node("GameInput").solo=false
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	ui=current_scene
	await wait_frames(4)
	var board=ui.stage_board
	for j in board.ORDER.size():
		var r:Rect2=board.tile(j)
		check(r.position.x>=82 and r.end.x<=558 and board.hit(r.get_center())==board.ORDER[j],"roster tile "+str(j))
	ui._browse(0,2)
	ui._browse(1,4)
	await wait_frames(37)
	for stage in ui.Stages.MAP_NAMES.size():
		var index:int=ui.selection_map()
		var backdrop=ui._sky if index==0 else ui._map_backdrop
		check(backdrop.visible and backdrop.texture==ui.Stages.picture(index),"selected scene")
		check(ui.stage_board.scrolls[0].slot==2 and ui.stage_board.scrolls[1].slot==4,"portrait identity")
		ui.cycle_map()
	choose(0,2)
	check(ui.stage_board.scrolls[1].visible,"other side")
	ui._focus_member(0,0)
	check(ui.stage_board.scrolls[0].visible,"reopen starter")
	ui._focus_member(0,1)
	await wait_frames(16)
	choose(1,4)
	await wait_frames(18)
	ui._browse(0,5)
	ui._browse(1,6)
	await wait_frames(32)
	ui._update_focus(0)
	space()
	check(ui.state.pair()==[[2,5],[4]] and ui.stage_board.blank[0],"Space picks once for P1")
	await wait_frames(10)
	ui._update_focus(1)
	space()
	check(ui.state.pair()==[[2,5],[4,6]] and ui.stage_board.blank[1],"Space picks once for P2")
	await wait_frames(14)
	ui._browse(0,8)
	ui._browse(1,7)
	await wait_frames(26)
	choose(0,8)
	await wait_frames(10)
	choose(1,7)
	await wait_frames(14)
	check(ui.stage_board.showdown and ui.locks==[true,true],"automatic lineup")
	check(ui.selected(0)==2 and ui.selected(1)==4,"locked starters")
	check(ui.state.pair()==[[2,5,8],[4,6,7]],"lineup")
	for side in 2:
		var seen:=[]
		for op in [ui.Commands.Op.NEXT,ui.Commands.Op.NEXT,ui.Commands.Op.ABOVE,ui.Commands.Op.NEXT,ui.Commands.Op.NEXT,ui.Commands.Op.BELOW]:
			ui._operate(op,side)
			var row=ui.state.pair()[side]
			check(not seen.has(row) and ui.selected(side)==row[0],"distinct order and correct lead")
			seen.append(row)
	check(ui.state.pair()==[[2,5,8],[4,6,7]],"order restored")
	space()
	check(ui._starting_fight,"Space launches completed relay")
	await scene_changed
	check(current_scene.scene_file_path=="res://scenes/arena.tscn","arena entered")
	print("ARCADE_STAGE failures=",failures)
	for child in root.get_node("GameInput").get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.queue_free()
	# The arena has just enqueued the announcer, music and ambient track.
	# Drain those audio commands before tearing down this headless test.
	await preload("res://tests/support/arena_teardown.gd").release(current_scene,current_scene)
	quit(int(failures>0))
