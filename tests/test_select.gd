extends SceneTree
const AdventureBackdrop=preload("res://scripts/presentation/adventure_backdrop.gd")
const StagePlatforms=preload("res://scripts/combat/stage_platforms.gd")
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
	var original_solo:bool=prefs.solo
	var original_map:int=prefs.map_id
	for solo in [false,true]:
		prefs.solo=solo
		prefs.map_id=0
		change_scene_to_file("res://scenes/select.tscn")
		await scene_changed
		await process_frame
		var ui=current_scene
		assert(ui.map_button != null and ui._sky.visible and not ui._map_backdrop.visible)
		for wanted in range(1,6):
			await click_at(ui.map_button.get_global_rect().get_center())
			assert(prefs.map_id==wanted)
			assert(not ui._sky.visible and ui._map_backdrop.visible)
			assert(ui._map_backdrop.stage_index==wanted-1)
		await click_at(ui.map_button.get_global_rect().get_center())
		assert(prefs.map_id==0 and ui._sky.visible and not ui._map_backdrop.visible)
		for expected_map in [1,2,3]:
			await click_at(ui.map_button.get_global_rect().get_center())
			assert(prefs.map_id==expected_map)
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
		assert(prefs.map_id==3)
		assert(current_scene.duel.platforms==StagePlatforms.for_map(3))
		assert(current_scene.selected_bgm.resource_path.ends_with("/adventure/music/rooftop.wav"))
		var backdrop_count:=0
		for child:Node in current_scene.get_children():
			if child.get_script()==AdventureBackdrop:
				backdrop_count+=1
				assert(child.stage_index==2)
		assert(backdrop_count==3)
		current_scene.stop_audio()
	print("SELECT_INPUT_OK")
	if current_scene != null:
		current_scene.queue_free()
	await create_timer(0.15).timeout
	prefs.solo=original_solo
	prefs.map_id=original_map
	quit()
