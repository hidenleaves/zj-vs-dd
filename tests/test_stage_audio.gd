extends SceneTree
var checks:=0
var failures:=0
func _initialize(): call_deferred("run")

func check(ok: bool, label: String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func run():
	var prefs=root.get_node("GameInput")
	prefs.training=true
	var sounds=preload("res://scripts/presentation/menu_sounds.gd")
	var roster=preload("res://scripts/characters/roster.gd")
	for k in 7:
		sounds.pick_online(prefs,k)
		check(prefs.get_node("Selection0").stream.resource_path.ends_with("/"+roster.IDS[[2,0,1,3,4,5,6][k]]+".wav"),"online pick")
		await process_frame
	for map_id in 6:
		prefs.map_id=map_id
		var arena=load("res://scenes/arena.tscn").instantiate()
		root.add_child(arena)
		arena.set_physics_process(false)
		var bed=arena.ambience
		check(bed.playing and bed.stream.loop and bed.bus==&"SFX","loop on SFX")
		check(bed.stream.resource_path.ends_with("/"+bed.STAGES[map_id]+".ogg"),"map selection")
		await create_timer(.82).timeout
		arena._duck_for_ultimate()
		await create_timer(.12).timeout
		check(bed.volume_db<bed.level-7 and arena.battle_music.volume_db < -7,"duck ambience and bgm")
		if map_id==0:
			await create_timer(1.42).timeout
			check(is_equal_approx(bed.volume_db,bed.level) and is_zero_approx(arena.battle_music.volume_db),"mix recovers")
		arena._restart()
		check(bed.playing and arena.battle_music.volume_db==0,"restart clears fades")
		arena.stop_audio()
		check(not bed.playing,"stop ambience")
		arena.queue_free()
		await process_frame
	await create_timer(.55).timeout
	print("STAGE_AUDIO checks=",checks," failures=",failures)
	quit(1 if failures else 0)
