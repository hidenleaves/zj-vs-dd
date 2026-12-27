extends SceneTree

const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")
const NAMES := ["ZJ", "拳术师", "玄铃", "鸣人", "砚秋", "玄一", "青崖剑使", "燕迟", "沈白夜", "墨千机"]
const MAP_FILES := [
	"rooftop.png", "liuhunjie_640x360.png", "zoulang_640x360.png",
	"louding_640x360.png", "pubu_640x360.png", "shuangji_640x360.png",
]
const CYCLE_ORDER := [0, 1, 3, 4, 5, 6, 7, 8, 9, 2]

var checks: int = 0
var failures: PackedStringArray = []
var _timed_out: bool = false


func _initialize() -> void:
	call_deferred(&"_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL: " + description)


func _on_timeout() -> void:
	_timed_out = true
	printerr("FAIL: select tests exceeded 35 seconds")
	quit(1)


func _click_at(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _joy(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _wait_for_scene(path: String, timeout_msec: int = 3000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			return true
	return false


func _run() -> void:
	create_timer(35.0).timeout.connect(_on_timeout)
	var prefs := root.get_node("GameInput")
	var original_solo: bool = prefs.solo
	var original_map: int = prefs.map_id
	var original_roster: Array = prefs.roster.duplicate()
	var original_xuanling: Array = prefs.xuanling.duplicate()

	for solo in [false, true]:
		prefs.solo = solo
		prefs.selection_book={mode=1,singles=[0,3]}
		prefs.map_id = 0
		prefs.roster = [0, 1]
		prefs.xuanling = [false, false]
		change_scene_to_file("res://scenes/select.tscn")
		await scene_changed
		await process_frame
		await process_frame
		var ui = current_scene
		_check(ui is Control, "select root is a Control")
		_check(ui.map_button != null and ui._sky.visible and not ui._map_backdrop.visible, "rooftop is the default backdrop")
		_check(ui.hero_cards.size() == 2 and ui.cards.size() == 2, "two independent hero-card controls exist")
		_check(ui.vs_mark != null and ui.vs_mark.visible, "animated Versus mark is present")
		_check(ui._transition != null and not ui._transition.visible, "battle transition waits until start")
		_check(root.gui_get_focus_owner() == ui.portraits[0][ui.selected(0)], "first editable slot owns focus")

		for i in 2:
			_check(ui._roster_rows[i] is Control and ui._roster_rows[i].clip_contents, "roster %d uses a clipped scrolling viewport" % (i + 1))
			_check(ui.portraits[i].size() == NAMES.size(), "roster %d keeps every fighter" % (i + 1))
			var used_slots: Array[int] = []
			for id in NAMES.size():
				var slot: Button = ui.portraits[i][id]
				_check(slot.get_parent() == ui._roster_rows[i], "slot %d/%d lives in its fixed row" % [i + 1, id + 1])
				var visual_index: int = posmod(CYCLE_ORDER.find(id) - CYCLE_ORDER.find(ui.selected(i)) + 5, NAMES.size())-2
				_check(is_equal_approx(slot.position.x, float(visual_index) * 68.0), "slot %d/%d follows the wheel order" % [i + 1, id + 1])
				_check(not visual_index in used_slots, "slot %d/%d occupies a unique wheel position" % [i + 1, id + 1])
				used_slots.append(visual_index)
				_check(slot.get("avatar") is TextureRect, "slot %d/%d uses a separate avatar node" % [i + 1, id + 1])
				_check(
					(slot.get("avatar") as TextureRect).flip_h == (id in [0,9]),
					"slot %d/%d keeps its avatar facing the roster direction" % [i + 1, id + 1]
				)
				_check(slot.get("name_label") is Label, "slot %d/%d uses a separate name label" % [i + 1, id + 1])
			var hero: Control = ui.hero_cards[i]
			_check(hero.get("portrait") is TextureRect, "hero %d uses a TextureRect portrait" % (i + 1))
			var overlay := hero.get("frame_overlay") as Control
			_check(
				hero.get("name_label") is Label
				and overlay != null
				and overlay.get_child_count() == 1
				and overlay.get_child(0) == hero.get("name_label"),
				"hero %d keeps only the plain character ID" % (i + 1)
			)
			var selected_slot: Button = ui.portraits[i][ui.selected(i)]
			_check(is_equal_approx(selected_slot.position.x, 204.0), "roster %d starts with its selected fighter centered" % (i + 1))

		var logical_viewport := Rect2(0, 0, 640, 360)
		for control: Control in ui.find_children("*", "Control", true, false):
			if control.is_visible_in_tree():
				_check(
					logical_viewport.encloses(control.get_global_rect()),
					"control stays inside the logical canvas: %s" % String(control.name)
				)
		if not solo:
			await _joy(JOY_BUTTON_DPAD_UP)
			_check(root.gui_get_focus_owner()==ui.portraits[1][ui.selected(1)],"controller chooses P2 without special portrait")
			await _joy(JOY_BUTTON_DPAD_LEFT)
			_check(ui.selected(1)==1 and ui.selected(0)==0,"left is visual neighbour")
			await _joy(JOY_BUTTON_DPAD_RIGHT)
			await _joy(JOY_BUTTON_DPAD_DOWN)
			await create_timer(.21).timeout

		var primary:Button=ui.map_button if solo else ui.ballot_cards[0]
		_check(primary.visible and (solo or ui.ballot_cards[1].visible),"visible stage controls")
		var map_name_label := ui.map_button.get("map_name_label") as Label
		var map_thumbnail := ui.map_button.get("map_thumbnail") as TextureRect
		_check(map_name_label != null and map_name_label.text == prefs.MAP_NAMES[0], "map button starts with current map name")
		_check(map_thumbnail != null and map_thumbnail.texture != null and map_thumbnail.texture.resource_path.ends_with(MAP_FILES[0]), "map button starts with rooftop thumbnail")
		for wanted in range(1, prefs.MAP_NAMES.size()):
			await _click_at(primary.get_global_rect().get_center())
			_check(ui.selection_map()==wanted and prefs.map_id==0, "map click advances to %d" % wanted)
			_check(not ui._sky.visible and ui._map_backdrop.visible, "map %d switches the full backdrop" % wanted)
			_check(ui._map_backdrop.stage_index == wanted - 1, "map %d selects the matching backdrop layer" % wanted)
			_check(map_name_label.text == prefs.MAP_NAMES[wanted], "map %d updates the visible name" % wanted)
			_check(map_thumbnail.texture.resource_path.ends_with(MAP_FILES[wanted]), "map %d updates the thumbnail" % wanted)
		await _click_at(primary.get_global_rect().get_center())
		_check(prefs.map_id == 0 and ui._sky.visible and not ui._map_backdrop.visible, "map selection wraps to rooftop")
		_check(map_name_label.text == prefs.MAP_NAMES[0] and map_thumbnail.texture.resource_path.ends_with(MAP_FILES[0]), "rooftop name and thumbnail restore together")
		for expected_map in [1, 2, 3]:
			await _click_at(primary.get_global_rect().get_center())
			_check(ui.selection_map()==expected_map and prefs.map_id==0, "map advances to fight setup %d" % expected_map)

		if not solo:
			_check(ui.state.ballot(0)==3 and ui.state.ballot(1)==0,"left vote only")
			for n in 3:await _click_at(ui.ballot_cards[1].get_global_rect().get_center())
			_check(ui.state.ballots==[3,3],"two matching votes applied")
		for side in 2:
			for id in [1, 0, 3, 4, 6, 5, 7, 8, 9, 2]:
				var previous: int = ui.selected(side)
				await _click_at(ui.portraits[side][id].get_global_rect().get_center())
				_check(ui.selected(side) == id, "side %d selects fighter %d" % [side + 1, id + 1])
				var hero: Control = ui.hero_cards[side]
				_check(int(hero.get("character_id")) == id, "hero %d updates to fighter %d" % [side + 1, id + 1])
				var expected_flip := (side == 0) if id in [0,9] else (side == 1)
				_check((hero.get("portrait") as TextureRect).flip_h == expected_flip, "hero %d faces the correct opponent direction" % (side + 1))
				_check((hero.get("name_label") as Label).text == NAMES[id], "hero %d updates the name" % (side + 1))
				_check((hero.get("frame_overlay") as Control).get_child_count() == 1, "hero %d adds no badge, role or lock text" % (side + 1))
				_check(float(hero.get("flash_amount")) > 0.0, "hero %d flashes after lock-in" % (side + 1))
				var enter_tween := hero.get("_enter_tween") as Tween
				_check(enter_tween != null and enter_tween.is_valid(), "hero %d starts a Tween on every switch" % (side + 1))
				var wheel_tween: Tween = ui._scroll[side]
				if previous != id:
					_check(wheel_tween!=null and wheel_tween.is_valid(), "roster %d starts a scroll Tween" % (side + 1))
				await create_timer(0.24).timeout
				if id==8:
					_check(hero.portrait.texture.atlas.resource_path.ends_with("/shenbaiye/portrait.webp"),"Bailu hero art")
				for k in NAMES.size():
					var slot: Button = ui.portraits[side][k]
					var expected_index: int = posmod(CYCLE_ORDER.find(k)-CYCLE_ORDER.find(id)+5, NAMES.size())-2
					_check(is_equal_approx(slot.position.x, float(expected_index) * 68.0), "wheel %d settles fighter %d in a cyclic slot" % [side + 1, k + 1])
					_check(bool(slot.get("active")) == (k == id), "slot highlight follows fighter %d/%d" % [side + 1, k + 1])
				_check(is_equal_approx((ui.portraits[side][id] as Button).position.x, 204.0), "selected fighter %d stays centered after scrolling" % (side + 1))
				if previous != id:
					_check(not bool(ui.portraits[side][previous].get("active")), "previous fighter clears its highlight")
			await create_timer(0.18).timeout
			var settled: Control = ui.hero_cards[side]
			var clipped := settled.get("portrait_clip") as Control
			_check(clipped.position.is_equal_approx(Vector2.ZERO) and is_equal_approx(clipped.modulate.a, 1.0), "hero %d completes its 150ms slide and fade" % (side + 1))

		var before_cycle: int = ui.selected(0)
		await _click_at(ui.cards[0].get_global_rect().get_center())
		var expected_cycle: int = CYCLE_ORDER[posmod(CYCLE_ORDER.find(before_cycle) + 1, CYCLE_ORDER.size())]
		_check(ui.selected(0) == expected_cycle, "clicking the large P1 card cycles the fighter")
		ui.pick(0, 2)
		ui.pick(1, 4)
		ui.pick(1, 2)
		for side in 2:
			var cue := prefs.get_node_or_null("Selection%d" % side) as AudioStreamPlayer
			_check(cue != null and cue.bus == &"SFX" and cue.stream.resource_path.ends_with("/xuanling.wav"), "independent selection sounds")
		await _tap(KEY_D)
		await _tap(KEY_RIGHT)
		_check(ui.selected(0) == 0 and ui.selected(1) == 0, "D and Right advance both sides to ZJ")
		await create_timer(0.24).timeout
		_check(is_equal_approx((ui.portraits[0][0] as Button).position.x, 204.0) and is_equal_approx((ui.portraits[1][0] as Button).position.x, 204.0), "keyboard selection centers both ZJ slots")
		await _tap(KEY_A)
		await _tap(KEY_LEFT)
		_check(ui.selected(0) == 2 and ui.selected(1) == 2, "A and Left wrap both sides to Xuanling")
		await create_timer(0.24).timeout
		_check(is_equal_approx((ui.portraits[0][2] as Button).position.x, 204.0) and is_equal_approx((ui.portraits[1][2] as Button).position.x, 204.0), "keyboard wrap centers both Xuanling slots")
		if not solo:
			var versus_before := float(ui.vs_mark.get("energy"))
			await create_timer(0.18).timeout
			_check(absf(float(ui.vs_mark.get("energy")) - versus_before) > 0.02, "Versus mark light pulses periodically")

		_check(prefs.roster==[0,1] and prefs.xuanling==[false,false] and prefs.map_id==0,"preview leaves match state untouched")
		await _tap(KEY_ENTER)
		var gate:=Time.get_ticks_msec()+3000
		while current_scene==ui and not ui._transition.visible and Time.get_ticks_msec()<gate:
			await process_frame
		_check(current_scene == ui and ui._transition.visible, "starting the fight enters the diagonal transition before scene change")
		_check(await _wait_for_scene("res://scenes/arena.tscn"), "arena loads after the transition")
		var arena = current_scene
		_check(arena.hud.xuanling == [true, true], "locked Xuanling choices reach the arena")
		_check(prefs.map_id == 3, "map choice survives the transition")
		_check(arena.duel.platforms == StagePlatforms.for_map(3), "map selection installs its platforms")
		_check(arena.selected_bgm.resource_path.ends_with("/adventure/music/rooftop.wav"), "map selection installs its music")
		var backdrop_count := 0
		for child: Node in arena.get_children():
			if child.get_script() == AdventureBackdrop:
				backdrop_count += 1
				_check(child.stage_index == 2, "arena backdrop matches selected map")
		_check(backdrop_count == 3, "arena creates all three selected-map layers")
		arena.stop_audio()
		arena.queue_free()
		await create_timer(0.08).timeout

	prefs.solo = false
	prefs.map_id = 0
	prefs.roster = [0, 1]
	prefs.xuanling = [false, false]
	change_scene_to_file("res://scenes/select.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var back_ui = current_scene
	await _click_at(back_ui.back_button.get_global_rect().get_center())
	_check(await _wait_for_scene("res://scenes/main_menu.tscn"), "back returns to the main menu")

	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	prefs.solo = original_solo
	prefs.map_id = original_map
	prefs.roster = original_roster
	prefs.xuanling = original_xuanling
	# The selection transition plays on GameInput across scene changes.
	await create_timer(0.8).timeout
	print("SELECT_INPUT_OK checks=%d failures=%d" % [checks, failures.size()])
	if not _timed_out:
		quit(0 if failures.is_empty() else 1)
