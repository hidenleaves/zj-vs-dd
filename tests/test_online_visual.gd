extends SceneTree
## Windowed screenshot smoke test for the room-server lobby UI.
## Run: godot --path . --script res://tests/test_online_visual.gd

var net
var menu

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("res://artifacts/online-%s.png" % name)
	print("SHOT ", name)

func pause() -> void:
	await process_frame
	await process_frame

func run() -> void:
	net = root.get_node("NetRoom")
	net.block_auto = true
	net.phase = net.OFF
	net.address = "192.168.1.24"
	net.port = 24760
	change_scene_to_file("res://scenes/online.tscn")
	await scene_changed
	menu = current_scene
	await pause()
	await shot("idle")
	net.phase = net.CONNECTING
	menu.call("_refresh")
	await pause()
	await shot("connecting")
	net.phase = net.LOBBY
	net.online_players = 4
	net.open_rooms = 2
	menu.call("_refresh")
	await pause()
	await shot("lobby")
	net.phase = net.WAITING
	net.code = 826391
	net.seat = 0
	menu.call("_refresh")
	await pause()
	await shot("waiting")
	net.phase = net.ROOM
	net.code = 826391
	net.seat = 0
	net.draft.open()
	net.draft.state.replace_team(0,[6,5,4])
	net.draft.state.replace_team(1,[2,1,0])
	net.draft.state.lock(0,true)
	net.online = [true,true]
	net.occupied = [true,true]
	menu.call("_refresh")
	await pause()
	await shot("room")
	net.phase = net.OFF
	await preload("res://tests/support/arena_teardown.gd")._drain(self,170)
	menu.queue_free()
	await process_frame
	await preload("res://tests/support/arena_teardown.gd")._drain(self,400)
	quit(0)
