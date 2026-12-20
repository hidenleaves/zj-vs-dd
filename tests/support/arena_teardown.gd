extends RefCounted
## Simulation tests can enqueue an entire fight in one frame. Give the audio
## mixer time to consume those commands before releasing its playback objects.
static func release(scene: Node, arena: Node) -> void:
	var tree := scene.get_tree()
	scene.set_physics_process(false)
	arena.set_physics_process(false)
	await _drain(tree, 120)
	arena.stop_audio()
	scene.queue_free()
	await tree.process_frame
	await _drain(tree, 400)


# --fixed-fps can finish a simulated second before an audio callback runs.
# Use the same wall time with normal and accelerated test runners.
static func _drain(tree: SceneTree, milliseconds: int) -> void:
	var until := Time.get_ticks_msec() + milliseconds
	await tree.create_timer(milliseconds / 1000.0, true, false, true).timeout
	while Time.get_ticks_msec() < until:
		OS.delay_msec(5)
		await tree.process_frame
