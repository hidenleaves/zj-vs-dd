extends "res://scripts/menu/menu_view.gd"
## Owns modal focus and key capture. The parent handles scene changes.
signal closed
const Print=preload("res://scripts/presentation/manga.gd")
var _reset_button:Button
const Preferences = preload("res://scripts/menu/preferences.gd")
var preferences: Preferences
var _settings: Dictionary:
	get: return preferences.values

const BINDING_ROWS := [
	{"section": "玩家一", "action": &"p1_left", "label": "左移"},
	{"section": "玩家一", "action": &"p1_right", "label": "右移"},
	{"section": "玩家一", "action": &"p1_jump", "label": "跳跃"},
	{"section": "玩家一", "action": &"p1_attack", "label": "攻击"},
	{"section": "玩家一", "action": &"p1_guard", "label": "防御"},
	{"section": "玩家一", "action": &"p1_dash", "label": "冲刺"},
	{"section": "玩家一", "action": &"p1_skill", "label": "技能"},
	{"section": "玩家一", "action": &"p1_ranged", "label": "远攻"},
	{"section": "玩家二", "action": &"p2_left", "label": "左移"},
	{"section": "玩家二", "action": &"p2_right", "label": "右移"},
	{"section": "玩家二", "action": &"p2_jump", "label": "跳跃"},
	{"section": "玩家二", "action": &"p2_attack", "label": "攻击"},
	{"section": "玩家二", "action": &"p2_guard", "label": "防御"},
	{"section": "玩家二", "action": &"p2_dash", "label": "冲刺"},
	{"section": "玩家二", "action": &"p2_skill", "label": "技能"},
	{"section": "玩家二", "action": &"p2_ranged", "label": "远攻"},
]

var _settings_panel: PanelContainer
var _settings_kicker: Label
var _settings_title: Label
var _settings_content: VBoxContainer
var _settings_scroll: ScrollContainer
var _settings_notice: Label
var _settings_close: Button
var _binding_buttons: Dictionary = {}
var _waiting_action: StringName = &""
var _waiting_button: Button
var _settings_kind := ""

func _input(event: InputEvent) -> void:
	if not visible: return
	if _waiting_action == &"":
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_BACK:
		_cancel_binding_capture()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and (key_event.physical_keycode == KEY_ESCAPE or key_event.keycode==KEY_ESCAPE):
			_cancel_binding_capture()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not _event_is_pressed(event):
			return
		_apply_captured_binding(event)
		get_viewport().set_input_as_handled()


func _ready() -> void:
	name = "SettingsOverlay"
	Print.theme_for(self,650)
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.color = Color(0.005, 0.008, 0.015, 0.64)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_settings_panel = PanelContainer.new()
	_settings_panel.name = "SettingsPanel"
	var sheet:=_panel_style(Color("111c30fa"),Color("46647e"),1,1)
	sheet.border_width_left=4
	sheet.border_width_bottom=3
	_settings_panel.add_theme_stylebox_override(&"panel",sheet)
	add_child(_settings_panel)
	_settings_panel.anchor_left = 1.0
	_settings_panel.anchor_right = 1.0
	_settings_panel.anchor_top = 0.0
	_settings_panel.anchor_bottom = 0.0
	_settings_panel.offset_left = -332.0
	_settings_panel.offset_right = -24.0
	_settings_panel.offset_top = 64.0
	_settings_panel.offset_bottom = 333.0

	var panel_margin := MarginContainer.new()
	panel_margin.add_theme_constant_override(&"margin_left", 17)
	panel_margin.add_theme_constant_override(&"margin_right", 17)
	panel_margin.add_theme_constant_override(&"margin_top", 9)
	panel_margin.add_theme_constant_override(&"margin_bottom", 7)
	_settings_panel.add_child(panel_margin)

	var panel_box := VBoxContainer.new()
	panel_box.add_theme_constant_override(&"separation", 5)
	panel_margin.add_child(panel_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 10)
	panel_box.add_child(header)

	var heading_box := VBoxContainer.new()
	heading_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_box.add_theme_constant_override(&"separation", 0)
	header.add_child(heading_box)
	_settings_kicker = _make_label("系统", 10, Print.CYAN, heading_box)
	_settings_title = _make_label("设置", 17, INK, heading_box)

	_settings_close = _make_button("×", Vector2(42,34) if MobileDisplay.uses_touch() else Vector2(28,28), "CloseSettingsButton")
	Print.button(_settings_close,Print.NAVY,Print.CORAL,17)
	_reset_button=_make_button("恢复默认键位",Vector2(102,25),"ResetBindingsButton")
	Print.button(_reset_button,Print.NAVY,Print.GOLD,11)
	_reset_button.pressed.connect(_reset_bindings)
	header.add_child(_reset_button)
	_settings_close.pressed.connect(close)
	header.add_child(_settings_close)

	var line := HSeparator.new()
	line.modulate = Color(1, 1, 1, 0.35)
	panel_box.add_child(line)

	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "SettingsScroll"
	_settings_scroll.follow_focus=true
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_box.add_child(_settings_scroll)
	_settings_content = VBoxContainer.new()
	_settings_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_content.add_theme_constant_override(&"separation", 8)
	_settings_scroll.add_child(_settings_content)

	_settings_notice = _make_label("", 11, Print.DIM, panel_box)
	_settings_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_notice.custom_minimum_size = Vector2(0, 20)

	_settings_notice.text = "设置会立即生效，并在下次启动时保留。按退出键返回。"


func open(kind: String) -> void:
	_settings_kind = kind
	_waiting_action = &""
	_waiting_button = null
	visible = true
	_rebuild_settings_content()
	call_deferred(&"_focus_first_setting")


func close() -> void:
	if _waiting_action != &"":
		_cancel_binding_capture()
	visible = false
	_settings_kind = ""
	closed.emit()


func _rebuild_settings_content() -> void:
	for child in _settings_content.get_children():
		_settings_content.remove_child(child)
		child.queue_free()
	_binding_buttons.clear()
	_settings_scroll.scroll_vertical = 0
	_layout_page(_settings_kind=="controls")

	match _settings_kind:
		"audio":
			_settings_kicker.text = "声音"
			_settings_title.text = "声音设置"
			_build_audio_settings()
		"video":
			_settings_kicker.text = "画面与显示"
			_settings_title.text = "画面设置"
			_build_video_settings()
		"ai":
			_settings_kicker.text = "对手"
			_settings_title.text = "电脑难度"
			_build_ai_settings()
		"controls":
			_settings_kicker.text = "操作"
			_settings_title.text = "键位设置"
			_build_control_settings()
		_:
			_settings_kicker.text = "系统"
			_settings_title.text = "设置"


func _build_audio_settings() -> void:
	_add_section_label("音量", "拖动滑块调整音量。" if MobileDisplay.uses_touch() else "拖动滑块或按左右方向键调整。")
	_add_audio_slider("主音量", "master_volume")
	_add_audio_slider("音乐", "music_volume")
	_add_audio_slider("战斗音效", "sfx_volume")
	_settings_notice.text = "音量即时生效，音乐与音效可以单独静音。"


func _build_video_settings() -> void:
	_add_section_label("显示", "游戏画布 640 × 360  ·  像素缩放")
	if not MobileDisplay.uses_touch() and not OS.has_feature("android"):
		_add_video_toggle("全屏显示", "fullscreen", "在窗口与全屏之间切换。")
	_add_video_toggle("保留镜头震动", "shake_enabled", "关闭后不播放战斗镜头震动。")
	_add_video_toggle("保留强闪光", "flash_enabled", "关闭后弱化或替换强白闪。")
	_settings_notice.text = "设置自动保存。对局中也可在暂停页减少特效。"


func _build_ai_settings() -> void:
	_add_section_label(
		"六档难度",
		"电脑只使用可见状态和延迟后的信息，读取位置、起手、受击、能量与墨影。"
	)
	var selector := OptionButton.new()
	selector.name = "AILevelSelector"
	selector.add_theme_font_size_override("font_size",14)
	Print.popup(selector.get_popup())
	selector.custom_minimum_size = Vector2(0, 32)
	for i in GameInput.AI_LEVEL_NAMES.size():
		selector.add_item(GameInput.AI_LEVEL_NAMES[i], i)
	selector.select(GameInput.ai_level)
	selector.item_selected.connect(_on_ai_level_changed)
	_settings_content.add_child(selector)

	var detail := _make_label(
		GameInput.AI_LEVEL_DESCRIPTIONS[GameInput.ai_level],
		12,
		Print.DIM,
		_settings_content
	)
	detail.name = "AILevelDescription"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(0, 34)
	_settings_notice.text = "难度会立即写入设置。单人模式下一局生效。"


func _layout_page(is_controls:bool):
	_reset_button.visible=is_controls
	_settings_panel.anchor_left=.5 if is_controls else 1.
	_settings_panel.anchor_right=_settings_panel.anchor_left
	_settings_panel.anchor_top=.5
	_settings_panel.anchor_bottom=.5
	_settings_panel.offset_left=-250 if is_controls else -360
	_settings_panel.offset_right=250 if is_controls else -23
	_settings_panel.offset_top=-166 if is_controls else -145
	_settings_panel.offset_bottom=166 if is_controls else 145
	_settings_content.add_theme_constant_override("separation",3 if is_controls else 9)
	_settings_kicker.visible=not is_controls
	_settings_notice.custom_minimum_size.y=18 if is_controls else 31

func _build_control_settings() -> void:
	var headings:=HBoxContainer.new()
	headings.add_theme_constant_override("separation",8)
	_settings_content.add_child(headings)
	_make_label("动作",11,Print.DIM,headings).custom_minimum_size.x=65
	for i in 2:
		var heading:=_make_label("P1   ·   玩家一" if not i else "P2   ·   玩家二",12,Print.CYAN if not i else Print.CORAL,headings)
		heading.size_flags_horizontal=SIZE_EXPAND_FILL
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in 8:
		var row:=HBoxContainer.new()
		row.name="Command%d"%i
		row.add_theme_constant_override("separation",8)
		_settings_content.add_child(row)
		var action_label:=_make_label(BINDING_ROWS[i].label,12,INK,row)
		action_label.custom_minimum_size.x=65
		for seat in 2:
			var action:StringName=BINDING_ROWS[i+seat*8].action
			var b:=_make_button(GameInput.binding_summary(action),Vector2(0,23),"Binding_%s"%action)
			Print.button(b,Color("1b3748") if seat==0 else Color("322b41"),Print.CYAN if seat==0 else Print.CORAL,11)
			b.clip_text=true
			b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			b.tooltip_text=GameInput.action_label(action)+"    "+b.text
			b.size_flags_horizontal=SIZE_EXPAND_FILL
			b.pressed.connect(_begin_binding_capture.bind(action,b))
			row.add_child(b)
			_binding_buttons[action]=b
	_settings_notice.text="选中后按新键，Esc 或 Back 取消。键盘、鼠标和手柄可同时保留。"

func _add_section_label(title: String, description: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 1)
	_settings_content.add_child(box)
	_make_label(title, 11, Print.GOLD, box)
	var note := _make_label(description, 10, Print.DIM, box)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_audio_slider(title: String, key: String) -> void:
	var block := VBoxContainer.new()
	block.add_theme_constant_override(&"separation", 3)
	_settings_content.add_child(block)

	var header := HBoxContainer.new()
	block.add_child(header)
	_make_label(title, 12, INK, header)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var value_label := _make_label("", 11, Print.CYAN, header)

	var slider := HSlider.new()
	slider.name=key
	slider.accessibility_name=title
	Print.volume(slider)
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = float(_settings[key]) * 100.0
	slider.custom_minimum_size = Vector2(0, 25 if MobileDisplay.uses_touch() else 18)
	value_label.text = "%d%%" % int(slider.value)
	slider.value_changed.connect(_on_audio_changed.bind(key, value_label))
	block.add_child(slider)


func _add_video_toggle(title: String, key: String, description: String) -> void:
	var block := VBoxContainer.new()
	block.add_theme_constant_override(&"separation", 0)
	_settings_content.add_child(block)
	var toggle := CheckButton.new()
	toggle.name=key
	toggle.add_theme_color_override("button_checked_color",Print.CYAN)
	toggle.add_theme_color_override("button_unchecked_color",Print.DIM)
	toggle.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	toggle.text = title
	toggle.button_pressed = bool(_settings[key])
	toggle.add_theme_font_size_override(&"font_size", 12)
	toggle.toggled.connect(_on_video_toggled.bind(key))
	block.add_child(toggle)
	var note := _make_label(description, 10, Print.DIM, block)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _begin_binding_capture(action: StringName, button: Button) -> void:
	if _waiting_action != &"":
		_cancel_binding_capture()
	_waiting_action = action
	_waiting_button = button
	button.text = "请按新键…"
	_settings_notice.text = "正在绑定 %s。按 Esc 或手柄 Back 取消。" % GameInput.action_label(action)


func _cancel_binding_capture() -> void:
	if _waiting_button != null and is_instance_valid(_waiting_button):
		_waiting_button.text = GameInput.binding_summary(_waiting_action)
	_waiting_action = &""
	_waiting_button = null
	_settings_notice.text = "已取消绑定，可重新选择键位。"


func _apply_captured_binding(event: InputEvent) -> void:
	if _waiting_action == &"":
		return
	var action := _waiting_action
	var result := GameInput.rebind(action, event)
	if bool(result.get("ok", false)):
		if _waiting_button != null and is_instance_valid(_waiting_button):
			_waiting_button.text = GameInput.binding_summary(action)
			_waiting_button.tooltip_text=GameInput.action_label(action)+"    "+_waiting_button.text
		_waiting_action = &""
		_waiting_button = null
		_settings_notice.text = String(result.get("message", "绑定成功"))
	else:
		if _waiting_button != null and is_instance_valid(_waiting_button):
			_waiting_button.text = "请另选按键"
		_settings_notice.text = String(result.get("message", "无法绑定该输入"))


func _reset_bindings() -> void:
	GameInput.reset_defaults()
	for action: StringName in _binding_buttons:
		var button := _binding_buttons[action] as Button
		if button != null:
			button.text = GameInput.binding_summary(action)
			button.tooltip_text=GameInput.action_label(action)+"    "+button.text
	_settings_notice.text = "已恢复默认键位。"


func _on_audio_changed(value: float, key: String, value_label: Label) -> void:
	_settings[key] = clampf(value / 100.0, 0.0, 1.0)
	value_label.text = "%d%%" % int(round(value))
	preferences.apply_audio()
	_save()


func _on_video_toggled(enabled: bool, key: String) -> void:
	_settings[key] = enabled
	if key == "fullscreen":
		preferences.apply_window_mode()
	elif key=="shake_enabled":GameInput.shake=enabled
	elif key=="flash_enabled":GameInput.flash=enabled
	_save()

func _save():
	if preferences.save()!=OK:
		_settings_notice.text="本次已生效，无法保存设置。请检查目录的写入权限。"


func _on_ai_level_changed(index: int) -> void:
	GameInput.ai_level = clampi(index, 0, GameInput.AI_LEVEL_NAMES.size() - 1)
	_settings["ai_level"] = GameInput.ai_level
	var detail := _settings_content.get_node_or_null("AILevelDescription") as Label
	if detail != null:
		detail.text = GameInput.AI_LEVEL_DESCRIPTIONS[GameInput.ai_level]
	_settings_notice.text = "电脑难度已设为 %s。" % GameInput.ai_level_name()
	_save()


func _focus_first_setting() -> void:
	if not visible:return
	var focusables := _settings_content.find_children("*", "Control", true, false)
	for node in focusables:
		var control := node as Control
		if control != null and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
			control.grab_focus()
			return
	_settings_close.grab_focus()


func _event_is_pressed(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > 0.65
	return false
