extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	root.get_node("GameInput").solo = true
	change_scene_to_file("res://scenes/arena.tscn")
	await scene_changed
	var arena = current_scene
	var frames := 0
	while not arena.duel.result and frames < 2400:
		await physics_frame
		frames += 1
	assert(arena.duel.result=="P2 WINS")
	print("RATE_OK frames=",frames," tick=",arena.duel.tick," result=",arena.duel.result)
	arena._restart()
	assert(arena.duel.tick==0 and arena.players[0].health==100)
	arena.stop_audio()
	arena.queue_free()
	arena = null
	await create_timer(0.15).timeout
	quit()
