extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")

func _initialize():
	call_deferred("run")

func run():
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	var a = arena.players[0]
	var b = arena.players[1]
	Input.action_press("p1_right")
	Input.action_press("p2_left")
	for i in 60:
		arena._physics_process(0)
	assert(a.x == 300 and b.x == 340)
	Input.action_release("p1_right")
	Input.action_release("p2_left")
	a.step(0,true,false,1)
	assert(a.y < 0)
	for i in 30:
		a.step(0,false,false,1)
	assert(a.y == 0)
	a.step(-1,false,true,1)
	for i in 7:
		a.step(0,false,true,1)
	assert(a.x == 230 and a.cooldown == 5)
	for i in 4:
		a.step(0,false,true,1)
	assert(a.x == 230 and a.cooldown == 1)
	a.step(0,false,true,-1)
	assert(a.x == 220 and a.cooldown == 12)
	for i in 90:
		a.step(-1,false,false,1)
		b.step(1,false,false,-1)
	assert(a.x == 32 and b.x == 608)
	print("ARENA_OK")
	await Teardown.release(arena, arena)
	quit()
