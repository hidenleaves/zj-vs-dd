extends RefCounted
## Simulation tests can enqueue an entire fight in one frame. Give the audio
## mixer time to consume those commands before releasing its playback objects.
static func release(scene: Node, arena: Node) -> void:
	var tree := scene.get_tree()
	scene.set_physics_process(false)
	arena.set_physics_process(false)
	await tree.create_timer(0.12).timeout
	arena.stop_audio()
	scene.queue_free()
	await tree.process_frame
	await tree.create_timer(0.35).timeout
