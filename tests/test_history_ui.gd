extends SceneTree

const HISTORY_SCENE := "res://scenes/history.tscn"
const SIZES: Array[Vector2i] = [
	Vector2i(640, 360), Vector2i(853, 360), Vector2i(640, 480),
]

var checks := 0
var failures := 0
var paths: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	var log = root.get_node("MatchLog")
	var path := _temp("filled")
	log.history_path = path
	log.frame_directory = "user://history_ui_frames_unused"
	log.reload()
	log.record_match(_payload("solo", "local_p1", "xuanling", "win",
		"cpu", "boxer", "loss", 100, 0))
	log.record_match(_payload("local", "local_p1", "zj", "loss",
		"local_p2", "xuanling", "win", 30, 0))
	log.record_match(_payload("online_direct", "local_p1", "xuanling", "win",
		"remote", "boxer", "loss", 100, 0))
	var packed := load(HISTORY_SCENE) as PackedScene
	_check(packed != null, "history scene loads")
	if packed == null:
		quit(1)
		return
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var history := packed.instantiate() as Control
		viewport.add_child(history)
		await process_frame
		await process_frame
		var player_picker := history.get("_player_picker") as OptionButton
		var mode_picker := history.get("_mode_picker") as OptionButton
		var back := history.get("_back_button") as Button
		var scroll := history.get("_history_scroll") as ScrollContainer
		var summary := history.get("_summary_values") as Dictionary
		var characters := history.get("_character_box") as VBoxContainer
		var rows := history.get("_history_list") as VBoxContainer
		_check(not player_picker.disabled and player_picker.item_count == 4,
			"player filter lists local, CPU and remote profiles at %s" % size)
		_check(mode_picker.item_count == 4, "mode filter lists all present modes at %s" % size)
		_check((summary["matches"] as Label).text == "3", "summary counts matches at %s" % size)
		_check((summary["wins"] as Label).text == "2", "summary counts wins at %s" % size)
		_check((summary["losses"] as Label).text == "1", "summary counts losses at %s" % size)
		_check((summary["win_rate"] as Label).text == "67%", "summary formats win rate at %s" % size)
		_check((summary["damage_average"] as Label).text == "76.7", "summary formats average damage at %s" % size)
		_check(characters.get_child_count() == 2, "two played characters have rows at %s" % size)
		_check(rows.get_child_count() == 3, "every match has a history row at %s" % size)
		_check(String(rows.get_child(0).find_children("*", "Label", true, false)[1].text).contains("玄铃"),
			"history row shows played character at %s" % size)
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		for control: Control in [player_picker, mode_picker, back, scroll]:
			_check(screen.encloses(control.get_global_rect()),
				"%s remains on screen at %s" % [control.name, size])
		for node: Node in history.find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree():
				continue
			if scroll.is_ancestor_of(control):
				continue
			var rect := control.get_global_rect()
			if rect.size.x > 0.0 and rect.size.y > 0.0:
				_check(screen.encloses(rect), "%s stays inside %s" % [history.get_path_to(control), size])
		var focused := viewport.gui_get_focus_owner()
		_check(focused != null and (focused == player_picker or history.is_ancestor_of(focused)),
			"data reader owns focus at %s" % size)
		if size == SIZES[0]:
			var p2_index := (history.get("_player_ids") as Array).find("local_p2")
			player_picker.select(p2_index)
			history.call("_on_filter_changed", p2_index)
			_check((summary["matches"] as Label).text == "1" and (summary["wins"] as Label).text == "1",
				"player filter switches summary to local P2")
			var solo_index := (history.get("_mode_ids") as Array).find("solo")
			player_picker.select(0)
			mode_picker.select(solo_index)
			history.call("_on_filter_changed", solo_index)
			_check((summary["matches"] as Label).text == "1" and rows.get_child_count() == 1,
				"mode filter restricts summary and history")
			var all:={}
			var roster=preload("res://scripts/characters/roster.gd")
			for id in roster.IDS:
				all[id]={name=roster.CHARACTER_NAMES[id],matches=1,wins=1,damage_total=100}
			history.call("_rebuild_characters",{characters=all})
			await process_frame
			await process_frame
			var list:=characters.get_parent() as ScrollContainer
			_check(characters.get_child_count()==roster.COUNT and screen.encloses(list.get_global_rect()),"all fighters fit in history panel")
			list.ensure_control_visible(characters.get_child(-1))
			await process_frame
			_check(list.get_global_rect().encloses(characters.get_child(-1).get_global_rect()),"last fighter is reachable")
		viewport.queue_free()
		await process_frame

	log.history_path = _temp("empty")
	log.reload()
	var empty_viewport := SubViewport.new()
	empty_viewport.size = Vector2i(640, 360)
	root.add_child(empty_viewport)
	var empty_history := packed.instantiate() as Control
	empty_viewport.add_child(empty_history)
	await process_frame
	await process_frame
	_check((empty_history.get("_player_picker") as OptionButton).disabled, "empty history disables player filter")
	_check(empty_viewport.gui_get_focus_owner() == empty_history.get("_back_button"),
		"empty history leaves keyboard focus on Back")
	empty_viewport.queue_free()
	await process_frame
	_cleanup()
	# Filtering emits a short SFX on a persistent bus.
	var end_at:=Time.get_ticks_msec()+360
	while Time.get_ticks_msec()<end_at:
		OS.delay_msec(4)
		await process_frame
	print("HISTORY_UI_TESTS checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _payload(mode: String, p1_id: String, p1_char: String, p1_result: String,
		p2_id: String, p2_char: String, p2_result: String, p1_damage: int, frames: int) -> Dictionary:
	return {
		"timestamp_unix": 1765869720,
		"mode": mode,
		"map_id": 0,
		"map_name": "霓虹天台",
		"duration_frames": 420 + frames,
		"duration_seconds": float(420 + frames) / 60.0,
		"winner_side": 0 if p1_result == "win" else 1,
		"participants": [
			{
				"side": 0, "player_id": p1_id, "player_label": "本地玩家", "control": "human" if p1_id.begins_with("local_") else "remote",
				"character_id": p1_char, "character_name": "玄铃" if p1_char == "xuanling" else ("ZJ" if p1_char == "zj" else "拳术师"),
				"outcome": p1_result, "damage_dealt": p1_damage, "hits": 5, "blocks": 2, "perfect_blocks": 1, "health_remaining": 60,
			},
			{
				"side": 1, "player_id": p2_id, "player_label": "对手", "control": "cpu" if p2_id == "cpu" else "human",
				"character_id": p2_char, "character_name": "玄铃" if p2_char == "xuanling" else "拳术师",
				"outcome": p2_result, "damage_dealt": 40, "hits": 2, "blocks": 0, "perfect_blocks": 0, "health_remaining": 0,
			},
		],
	}


func _temp(label: String) -> String:
	var path := "user://history_ui_%s_%d.jsonl" % [label, Time.get_ticks_usec()]
	paths.append(path)
	return path


func _cleanup() -> void:
	for path: String in paths:
		for suffix: String in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
