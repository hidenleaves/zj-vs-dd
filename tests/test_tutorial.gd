extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")

var tutorial
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func wait_for_success(limit: int = 180) -> bool:
	for frame in limit:
		tutorial.advance_frame({}, {}, 1.0 / 60.0)
		if tutorial.phase == "success":
			return true
	return false


func finish_success_step() -> void:
	var limit := 260
	while tutorial.phase == "success" and limit > 0:
		tutorial.advance_frame({}, {}, 1.0 / 60.0)
		limit -= 1


func drive_combo(limit: int = 150) -> bool:
	var actor = tutorial.arena.players[0]
	var sent: Array = []
	for frame in limit:
		var attack: bool = frame == 0 or (
			actor.state == actor.State.ATTACK
			and actor.confirmed
			and actor.move in [1, 2, 3]
			and not sent.has(actor.move)
		)
		if attack and frame > 0:
			sent.append(actor.move)
		tutorial.advance_frame({"attack": attack}, {}, 1.0 / 60.0)
		if tutorial.phase == "success":
			return true
	return false


func inside(control: Control, parent: Control = null) -> bool:
	if control == null or not control.visible:
		return false
	var screen := Rect2(Vector2.ZERO, Vector2(640, 360))
	return screen.encloses(control.get_global_rect())


func run() -> void:
	var prefs = root.get_node("GameInput")
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	var logbook=root.get_node("MatchLog")
	var logdir:="user://tutorial_test_%d"%Time.get_ticks_usec()
	logbook.history_path=logdir+"/test.jsonl"
	logbook.frame_directory=logdir
	logbook.recording_enabled=true
	logbook.reload()
	prefs.solo = false
	prefs.roster = [2, 1]
	prefs.xuanling = [false, false]
	prefs.map_id = 4
	var original := {
		"solo": prefs.solo,
		"roster": prefs.roster.duplicate(),
		"xuanling": prefs.xuanling.duplicate(),
		"map_id": prefs.map_id,
	}

	var packed := load("res://scenes/tutorial.tscn") as PackedScene
	check(packed != null, "tutorial scene loads")
	tutorial = packed.instantiate()
	root.add_child(tutorial)
	await process_frame
	tutorial.set_physics_process(false)
	var overlay = tutorial.overlay
	var arena = tutorial.arena

	check(tutorial.phase == "welcome", "tutorial opens on welcome lesson card")
	check(not arena.intro_active and not arena.system_sound.playing and arena.battle_music.playing,"welcome starts theme without a round bell")
	check(not arena.capture.match_capture_active,"welcome is not a match")
	check(tutorial.LESSONS.size() == 8, "tutorial contains eight interactive lessons")
	check(arena.adventure_battle == false and arena.duel.platforms.is_empty(), "tutorial uses flat safe training floor")
	check(arena.combat_ai == null, "controller owns tutorial opponent input")
	check(overlay.start_button.visible and inside(overlay.start_button), "start button visible and inside canvas")
	check(not overlay.restart_button.visible and not overlay.menu_button.visible, "lesson buttons start hidden")
	check(overlay.view.get("phase") == "welcome", "overlay receives welcome state")
	check(overlay.view.bindings.attack == prefs.binding_text("p1_attack"), "tutorial reads the current attack binding")

	var joined := "".join(tutorial.LESSONS.map(func(lesson): return "".join(lesson.lines)))
	for fact in ["直拳 · 伤害 4", "上勾拳 · 伤害 5", "造成 6 伤害", "飞踢 · 伤害 8", "9 伤害", "15 伤害", "4+5+6+8 = 23 伤害", "光束 · 伤害 8", "50 能量", "100 能量", "32"]:
		check(joined.contains(fact), "lesson text explains " + fact)

	tutorial.start_tutorial()
	check(tutorial.phase == "lesson" and tutorial.stage_index == 0, "start opens movement lesson")
	check(arena.players[0].kind == 0 and arena.players[0].spirit, "player starts as Xuanling")
	check(arena.players[1].kind == 0 and not arena.players[1].spirit, "opponent is ZJ practice robot")
	check(not overlay.start_button.visible, "start button hides after beginning")
	check(overlay.view.get("lesson").key_hint.contains("移动"), "movement lesson shows current controls")

	tutorial.advance_frame({"axis": -1})
	tutorial.advance_frame({"axis": -1})
	for i in 4:
		tutorial.advance_frame({"axis": 1})
	tutorial.advance_frame({"jump": true})
	check(tutorial.progress[0] and tutorial.progress[1] and tutorial.progress[2], "movement records left, right and jump")
	for i in 40:
		if arena.players[0].grounded:
			break
		tutorial.advance_frame({})
	tutorial.advance_frame({"burst": true})
	check(tutorial.progress.all(func(done): return done), "movement records dash")
	check(tutorial.phase == "success", "movement lesson completes after all goals")
	check(overlay.view.get("success") == true, "overlay celebrates completed lesson")

	finish_success_step()
	check(tutorial.phase == "lesson" and tutorial.stage_index == 1, "movement advances to straight punch")
	check(overlay.view.get("lesson").title == "直拳", "first attack card introduces straight punch")
	tutorial.advance_frame({"attack": true})
	check(wait_for_success(), "straight punch hits in lesson one")
	check(tutorial.progress[0], "straight punch goal recorded")
	finish_success_step()

	check(tutorial.stage_index == 2, "straight advances to uppercut lesson")
	check(drive_combo(), "straight to uppercut combo lands")
	check(tutorial.progress == [true, true], "both combo goals recorded for second hit")
	finish_success_step()

	check(tutorial.stage_index == 3, "uppercut advances to launch lesson")
	check(drive_combo(), "three-hit combo launches opponent")
	check(tutorial.progress == [true, true], "launch lesson tracks uppercut and fox")
	finish_success_step()

	check(tutorial.stage_index == 4, "launch advances to flying kick lesson")
	check(drive_combo(), "four-hit straight-uppercut-launch-kick combo lands")
	check(tutorial.progress == [true, true], "flying kick lesson tracks full chain")
	check(arena.players[1].health==77 and tutorial._combo_hits==4,"advertised total matches four live hits")
	finish_success_step()

	check(tutorial.stage_index == 5, "flying kick advances to ranged lesson")
	check(overlay.view.get("lesson").title == "白焰光束", "ranged card introduces white-flame beam")
	var energy_before_ranged: int = arena.players[0].energy
	tutorial.advance_frame({"ranged": true})
	check(wait_for_success(), "ranged beam hits distant target")
	check(arena.players[0].energy == energy_before_ranged + 10, "ranged costs no energy and grants the normal hit gain")
	finish_success_step()

	check(tutorial.stage_index == 6, "ranged advances to wolf skill lesson")
	check(arena.players[0].energy == 100, "skill lesson starts with enough energy")
	tutorial.advance_frame({"skill": true})
	check(wait_for_success(90), "skill input summons tracking wolf")
	check(arena.players[0].energy == 50, "normal skill spends fifty energy")
	check(not arena.duel.wolves[0].is_empty(), "wolf remains active for lesson demonstration")
	finish_success_step()

	check(tutorial.stage_index == 7, "skill advances to ultimate lesson")
	check(arena.players[0].energy == 100, "ultimate lesson starts at full energy")
	var lesson_duel = arena.duel
	lesson_duel.players[1].health = 1
	tutorial.advance_frame({"guard": true, "skill": true, "ultimate": true})
	check(wait_for_success(200), "guard plus skill releases flame breath and hits")
	check(arena.players[0].energy == 0, "ultimate spends full energy")
	check(tutorial.progress == [true, true], "ultimate checks input and first flame hit")
	check(logbook.get_records().is_empty() and not arena.capture.match_capture_active,"lessons write no partial match")
	finish_success_step()
	check(lesson_duel.result=="P1 WINS" and lesson_duel.players[0].hits==8, "lethal tutorial breath completes before practice")

	check(tutorial.phase == "practice", "final lesson advances to simple bot practice")
	check(tutorial.ai.difficulty == 0 and tutorial.ai.profile().name == "简单", "practice uses built-in simple AI profile")
	check(arena.players[0].kind == 0 and arena.players[0].spirit, "practice keeps Xuanling as player")
	check(arena.players[1].kind == 0 and not arena.players[1].spirit and arena.players[1].health == 100, "practice resets ZJ opponent")
	check(arena.duel.tick == 0, "practice starts with a fresh duel")
	check(arena.capture.match_capture_active and arena.capture._mode=="tutorial","only the live sparring round starts a recording")
	check(arena.system_sound.stream==arena.ROUND_START and arena.battle_music.playing,"practice has a bell and keeps the music bed")
	for frame in 40:
		tutorial.advance_frame({}, {}, 1.0 / 60.0)
	check(arena.duel.tick > 0 and not tutorial.ai.last_trace.is_empty(), "simple bot is actively producing inputs")
	arena.players[1].health = 0
	for frame in 90:
		tutorial.advance_frame({}, {}, 1.0 / 60.0)
		if tutorial.phase == "practice_over":
			break
	check(tutorial.phase == "practice_over", "practice detects KO result")
	var records=logbook.get_records()
	check(records.size()==1 and records[0].mode=="tutorial","exactly one practice result")
	if not records.is_empty():
		check(logbook.read_frames(records[0]).size()==records[0].frame_count+1,"practice can be opened in the frame reader")
	check(overlay.view.get("practice_result") == "P1 WINS", "practice result reaches overlay")
	check(overlay.restart_button.visible and overlay.menu_button.visible, "practice result exposes replay and menu controls")
	check(inside(overlay.restart_button) and inside(overlay.menu_button), "practice result buttons stay inside canvas")
	tutorial.start_practice()
	check(tutorial.phase == "practice" and tutorial.practice_runs == 2, "practice can restart")
	check(arena.players[0].health == 100 and arena.players[1].health == 100 and arena.duel.result == "", "practice restart resets health and result")

	await Teardown.release(tutorial, tutorial.arena)
	check(prefs.solo == original.solo, "leaving tutorial restores solo preference")
	check(prefs.roster == original.roster and prefs.xuanling == original.xuanling, "leaving tutorial restores character selection")
	check(prefs.map_id == original.map_id, "leaving tutorial restores selected map")

	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	var menu = current_scene
	var tutorial_button := menu.get_node("TutorialButton") as Button
	check(tutorial_button != null, "main menu exposes tutorial entry")
	tutorial_button.pressed.emit()
	await scene_changed
	await process_frame
	check(current_scene.scene_file_path == "res://scenes/tutorial.tscn", "menu action opens the tutorial scene")
	await Teardown.release(current_scene, current_scene.arena)

	# Navigation audio survives scene transitions. Drain it before quitting the mixer.
	await create_timer(0.9).timeout
	for file in DirAccess.get_files_at(logdir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(logdir.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(logdir))
	print("TUTORIAL checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
