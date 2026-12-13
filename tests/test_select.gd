extends SceneTree
func _initialize():
	call_deferred("run")
func click_at(pos:Vector2):
	var m=InputEventMouseMotion.new()
	m.position=pos
	root.push_input(m,true)
	for pressed in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=pos
		e.pressed=pressed
		root.push_input(e,true)
		await process_frame
func tap(k:Key):
	for pressed in [true,false]:
		var e=InputEventKey.new()
		e.keycode=k
		e.pressed=pressed
		root.push_input(e,true)
		await process_frame
func run():
	var prefs=root.get_node("GameInput")
	for solo in [false,true]:
		prefs.solo=solo
		change_scene_to_file("res://scenes/select.tscn")
		await scene_changed
		await process_frame
		var ui=current_scene
		for side in 2:
			for id in [1,0,3,4,2]:
				await click_at(ui.portraits[side][id].get_global_rect().get_center())
				assert(ui.selected(side)==id)
		var idle_before=ui.naruto_motions[0].elapsed
		await create_timer(0.25).timeout
		assert(ui.naruto_motions[0].animation==&"idle")
		assert(ui.naruto_motions[0].elapsed>idle_before)
		await tap(KEY_D)
		await tap(KEY_RIGHT)
		assert(ui.selected(0)==0 and ui.selected(1)==0)
		await tap(KEY_A)
		await tap(KEY_LEFT)
		assert(ui.selected(0)==2 and ui.selected(1)==2)
		await tap(KEY_ENTER)
		await process_frame
		assert(current_scene.scene_file_path=="res://scenes/arena.tscn")
		assert(current_scene.hud.xuanling==[true,true])
	print("SELECT_INPUT_OK")
	if current_scene != null:
		current_scene.queue_free()
	await create_timer(0.15).timeout
	quit()
