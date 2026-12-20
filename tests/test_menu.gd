extends SceneTree

const MENU_SCENE := "res://scenes/main_menu.tscn"
const SIZES: Array[Vector2i] = [
	Vector2i(640, 360),
	Vector2i(853, 360),
	Vector2i(640, 480),
]

var checks: int = 0
var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred(&"_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL: " + description)


func _on_timeout() -> void:
	printerr("FAIL: menu tests exceeded 20 seconds.")
	quit(1)


func _run() -> void:
	create_timer(20.0).timeout.connect(_on_timeout)
	_check(
		String(ProjectSettings.get_setting("application/run/main_scene")) == MENU_SCENE,
		"main menu is the project entry scene"
	)

	for action: StringName in GameInput.REBINDABLE_ACTIONS:
		_check(InputMap.has_action(action), "input action exists: %s" % action)
		_check(
			not InputMap.action_get_events(action).is_empty(),
			"input action has a default binding: %s" % action
		)

	var packed := load(MENU_SCENE) as PackedScene
	_check(packed != null, "menu scene loads")
	if packed == null:
		quit(1)
		return

	for size_index in range(SIZES.size()):
		var size := SIZES[size_index]
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var menu := packed.instantiate() as Control
		viewport.add_child(menu)
		await process_frame
		await process_frame

		var carousel := menu.get("_carousel") as Control
		var sound_button := menu.get("_sound_button") as Button
		var video_button := menu.get("_video_button") as Button
		var ai_button := menu.get("_ai_button") as Button
		var tutorial_button := menu.get_node("TutorialButton") as Button
		var history_button := menu.find_child("MatchHistoryButton", true, false) as Button
		var controls_button := menu.get_node("ControlsButton") as Button
		var mode_description := menu.get("_mode_description") as Label
		_check(carousel != null and carousel.get("modes").size() == 6, "carousel has six modes at %s" % size)
		_check(
			tutorial_button != null and controls_button != null and String(carousel.get("modes")[3]["id"]) == "challenge",
			"tutorial and controls are separate from the six modes at %s" % size
		)
		_check(viewport.gui_get_focus_owner() == carousel, "carousel owns initial focus at %s" % size)

		var screen := Rect2(Vector2.ZERO, Vector2(size))
		for control: Control in [
			carousel,
			sound_button,
			video_button,
			ai_button,
			tutorial_button,
			history_button,
			controls_button,
			mode_description,
		]:
			_check(
				control != null and screen.encloses(control.get_global_rect()),
				"%s remains inside %s" % [control.name if control else "missing", size]
			)

		if size_index == 0:
			carousel.select_relative(-1)
			_check(carousel.selected_index == 5, "mode carousel wraps upward")
			_check(mode_description.text.contains("陪练"), "mode metadata follows wrapped selection")
			carousel.select_relative(1)
			_check(carousel.selected_index == 0, "mode carousel wraps downward")
			carousel.select_relative(-1)
			carousel.select_relative(-1)
			var backdrop=menu.get("_backdrop")
			backdrop._process(12.0)
			_check(backdrop.mode==4 and backdrop.slot==-1 and not backdrop.first.visible and not backdrop.second.visible,"chapter courier remains the only figure after twelve seconds")
			backdrop.swap(1)
			_check(backdrop.slot==-1 and backdrop.timer==0.,"clicking the courier only replays the letter")
			carousel.select_relative(1)
			carousel.select_relative(1)
			_check(backdrop.first.visible and backdrop.slot==0 and not backdrop.second.visible,"normal roster returns outside the chapter")

			for key in [KEY_LEFT,KEY_UP,KEY_A,KEY_W,KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S]:
				var before:int=carousel.selected_index
				var input:=InputEventKey.new()
				input.keycode=key
				input.pressed=true
				menu._input(input)
				var step:= -1 if key in [KEY_LEFT,KEY_UP,KEY_A,KEY_W] else 1
				_check(carousel.selected_index==posmod(before+step,6),"direction key changes mode")
			var wheel:=InputEventMouseButton.new()
			wheel.pressed=true
			wheel.button_index=MOUSE_BUTTON_WHEEL_UP
			menu._input(wheel)
			_check(carousel.selected_index==5,"wheel cycles backwards")
			var pad:=InputEventJoypadButton.new()
			pad.button_index=JOY_BUTTON_DPAD_RIGHT
			pad.pressed=true
			menu._input(pad)
			_check(carousel.selected_index==0,"gamepad cycles forward")
			sound_button.pressed.emit()
			await process_frame
			await process_frame
			var overlay := menu.get("_settings_overlay") as Control
			var content := overlay.get("_settings_content") as VBoxContainer
			_check(overlay.visible, "audio settings opens")
			_check(content.get_child_count() >= 4, "audio settings builds its controls")
			var focused := viewport.gui_get_focus_owner()
			_check(focused != null and overlay.is_ancestor_of(focused), "modal keeps focus inside")
			overlay.call("close")
			_check(not overlay.visible, "settings overlay closes")
			_check(viewport.gui_get_focus_owner() == carousel, "carousel focus restores after close")

			menu.call("_open_settings", "video")
			await process_frame
			_check(
				(overlay.get("_settings_title") as Label).text == "画面设置",
				"video settings content is selected"
			)
			overlay.call("close")

			menu.call("_open_settings", "ai")
			await process_frame
			_check(
				(overlay.get("_settings_title") as Label).text == "电脑难度",
				"AI settings content is selected"
			)
			var ai_selector := content.find_child("AILevelSelector", true, false) as OptionButton
			_check(ai_selector != null and ai_selector.item_count == 6, "six CPU levels are exposed")
			_check(ai_selector != null and ai_selector.get_item_text(5).begins_with("地狱"),
				"Hell is the sixth CPU level")
			var prefs := root.get_node("GameInput")
			var original_ai := int(prefs.ai_level)
			overlay.call("_on_ai_level_changed", 5)
			_check(int(prefs.ai_level) == 5, "Hell difficulty applies immediately")
			overlay.call("_on_ai_level_changed", original_ai)
			overlay.call("close")

			controls_button.pressed.emit()
			await process_frame
			var binding_buttons := overlay.get("_binding_buttons") as Dictionary
			_check(binding_buttons.size() == 16, "sixteen gameplay bindings are exposed")
			overlay.call("close")

		viewport.queue_free()
		await process_frame

	# Navigation audio survives scene transitions. Drain it before quitting the mixer.
	await create_timer(0.9).timeout
	print("MENU_TESTS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
