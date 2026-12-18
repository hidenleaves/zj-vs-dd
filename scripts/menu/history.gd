extends Control
## Local match-data reader. Records are written by MatchLog when a duel finishes.

const MENU_SCENE := "res://scenes/main_menu.tscn"
const INK := Color("0a1424")
const PANEL := Color("111f33")
const PANEL_LIGHT := Color("172a43")
const BORDER := Color("314b65")
const PAPER := Color("f4eee2")
const MUTED := Color("92a9bd")
const CYAN := Color("25d9d4")
const CORAL := Color("ff765f")
const GOLD := Color("ffd27d")
const CHARACTER_ORDER := ["xuanling", "zj", "boxer", "naruto", "yanqiu", "xuanyi", "qingya"]

var _player_picker: OptionButton
var _mode_picker: OptionButton
var _back_button: Button
var _summary_values: Dictionary = {}
var _character_box: VBoxContainer
var _history_list: VBoxContainer
var _history_scroll: ScrollContainer
var _range_label: Label
var _storage_label: Label
var _player_ids: Array[String] = []
var _mode_ids: Array[String] = []
var _updating_filters := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_install_theme()
	_build_ui()
	_populate_filters()
	_refresh_view()
	if _player_picker.disabled:
		_back_button.grab_focus.call_deferred()
	else:
		_player_picker.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode in [KEY_ESCAPE, KEY_F9]:
			get_viewport().set_input_as_handled()
			_go_back()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	for x in range(0, int(size.x), 32):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(CYAN, 0.025), 1.0)
	for y in range(0, int(size.y), 32):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(CYAN, 0.025), 1.0)
	draw_rect(Rect2(0, 0, 8, size.y), CYAN)
	draw_rect(Rect2(8, 0, 2, size.y), CORAL)


func _install_theme() -> void:
	var ui_theme := Theme.new()
	var font := SystemFont.new()
	font.fallbacks = [preload("res://assets/fonts/NotoSansSC-VF.ttf")]
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif",
	])
	font.font_weight = 600
	ui_theme.default_font = font
	ui_theme.default_font_size = 11
	theme = ui_theme


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	var root := VBoxContainer.new()
	root.name = "Content"
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.custom_minimum_size = Vector2(0, 34)
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	var title := Label.new()
	title.text = "对战数据读取器"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", PAPER)
	header.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "每局自动保存 · 本机记录"
	subtitle.size_flags_vertical = Control.SIZE_SHRINK_END
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", MUTED)
	header.add_child(subtitle)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_player_picker = OptionButton.new()
	_player_picker.name = "PlayerFilter"
	_player_picker.custom_minimum_size = Vector2(132, 28)
	_style_option(_player_picker)
	_player_picker.item_selected.connect(_on_filter_changed)
	header.add_child(_player_picker)
	_mode_picker = OptionButton.new()
	_mode_picker.name = "ModeFilter"
	_mode_picker.custom_minimum_size = Vector2(108, 28)
	_style_option(_mode_picker)
	_mode_picker.item_selected.connect(_on_filter_changed)
	header.add_child(_mode_picker)
	_back_button = Button.new()
	_back_button.name = "BackButton"
	_back_button.text = "返回主菜单"
	_back_button.custom_minimum_size = Vector2(76, 28)
	_back_button.add_theme_font_size_override("font_size", 9)
	_style_button(_back_button)
	_back_button.pressed.connect(_go_back)
	header.add_child(_back_button)

	var summary := HBoxContainer.new()
	summary.name = "Summary"
	summary.custom_minimum_size = Vector2(0, 54)
	summary.add_theme_constant_override("separation", 6)
	root.add_child(summary)
	for spec: Array in [
		["matches", "对局"], ["wins", "胜场"], ["losses", "负场"],
		["win_rate", "胜率"], ["damage_average", "平均伤害"], ["perfect_blocks", "完美防御"],
	]:
		summary.add_child(_summary_card(String(spec[0]), String(spec[1])))

	var body := HBoxContainer.new()
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	var left_panel := PanelContainer.new()
	left_panel.name = "CharacterPanel"
	left_panel.custom_minimum_size = Vector2(218, 0)
	left_panel.add_theme_stylebox_override("panel", _panel_style(PANEL, BORDER, 18))
	body.add_child(left_panel)
	var left_margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		left_margin.add_theme_constant_override("margin_" + side, 10)
	left_panel.add_child(left_margin)
	var left_content := VBoxContainer.new()
	left_content.add_theme_constant_override("separation", 6)
	left_margin.add_child(left_content)
	var character_title := Label.new()
	character_title.text = "角色表现"
	character_title.add_theme_font_size_override("font_size", 13)
	character_title.add_theme_color_override("font_color", CYAN)
	left_content.add_child(character_title)
	var character_hint := Label.new()
	character_hint.text = "所选玩家的各角色累计数据"
	character_hint.add_theme_font_size_override("font_size", 8)
	character_hint.add_theme_color_override("font_color", MUTED)
	left_content.add_child(character_hint)
	_character_box = VBoxContainer.new()
	_character_box.name = "CharacterRows"
	_character_box.add_theme_constant_override("separation", 4)
	left_content.add_child(_character_box)

	var right_panel := PanelContainer.new()
	right_panel.name = "HistoryPanel"
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _panel_style(PANEL, BORDER, 18))
	body.add_child(right_panel)
	var right_margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		right_margin.add_theme_constant_override("margin_" + side, 10)
	right_panel.add_child(right_margin)
	var right_content := VBoxContainer.new()
	right_content.add_theme_constant_override("separation", 6)
	right_margin.add_child(right_content)
	var history_header := HBoxContainer.new()
	right_content.add_child(history_header)
	var history_title := Label.new()
	history_title.text = "最近对局"
	history_title.add_theme_font_size_override("font_size", 13)
	history_title.add_theme_color_override("font_color", CYAN)
	history_header.add_child(history_title)
	var history_spacer := Control.new()
	history_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_header.add_child(history_spacer)
	_range_label = Label.new()
	_range_label.add_theme_font_size_override("font_size", 9)
	_range_label.add_theme_color_override("font_color", MUTED)
	history_header.add_child(_range_label)
	_history_scroll = ScrollContainer.new()
	_history_scroll.name = "HistoryScroll"
	_history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_history_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_history_scroll.focus_mode = Control.FOCUS_ALL
	right_content.add_child(_history_scroll)
	_history_list = VBoxContainer.new()
	_history_list.name = "HistoryRows"
	_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list.add_theme_constant_override("separation", 4)
	_history_scroll.add_child(_history_list)

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	for control: Control in [_player_picker, _mode_picker, _back_button, _history_scroll]:
		var focus_style := StyleBoxFlat.new()
		focus_style.bg_color = Color(CYAN, 0.08)
		focus_style.border_color = CYAN
		focus_style.set_border_width_all(1)
		focus_style.set_corner_radius_all(4)
		control.add_theme_stylebox_override("focus", focus_style)
	_storage_label = Label.new()
	_storage_label.text = "汇总：match_history.jsonl  ·  逐帧：match_frames/*.jsonl.gz  ·  F9 / ESC 返回"
	_storage_label.add_theme_font_size_override("font_size", 8)
	_storage_label.add_theme_color_override("font_color", MUTED)
	footer.add_child(_storage_label)
	root.add_child(footer)


func _summary_card(key: String, caption: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(PANEL_LIGHT, BORDER, 5))
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 0)
	card.add_child(content)
	var value := Label.new()
	value.name = "Value_" + key
	value.text = "0"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", 18)
	value.add_theme_color_override("font_color", PAPER)
	content.add_child(value)
	_summary_values[key] = value
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", MUTED)
	content.add_child(label)
	return card


func _populate_filters() -> void:
	_updating_filters = true
	var records := MatchLog.get_records()
	var players := MatchLog.list_players(records)
	_player_picker.clear()
	_player_ids.clear()
	for player: Dictionary in players:
		_player_ids.append(String(player["id"]))
		_player_picker.add_item(String(player["label"]))
	var preferred := _player_ids.find("local_p1")
	if preferred < 0 and not _player_ids.is_empty():
		preferred = 0
	if preferred >= 0:
		_player_picker.select(preferred)
	_player_picker.disabled = _player_ids.is_empty()

	_mode_picker.clear()
	_mode_ids = [""]
	_mode_picker.add_item("全部模式")
	for mode: String in MatchLog.MODE_LABELS:
		for record: Dictionary in records:
			if String(record.get("mode", "")) == mode:
				_mode_ids.append(mode)
				_mode_picker.add_item(String(MatchLog.MODE_LABELS[mode]))
				break
	_mode_picker.select(0)
	_updating_filters = false


func _on_filter_changed(_index: int) -> void:
	if not _updating_filters:
		_refresh_view()


func _refresh_view() -> void:
	var records := MatchLog.get_records()
	var player_id := ""
	if not _player_ids.is_empty() and _player_picker.selected >= 0:
		player_id = _player_ids[_player_picker.selected]
	var mode_filter := ""
	if not _mode_ids.is_empty() and _mode_picker.selected >= 0:
		mode_filter = _mode_ids[_mode_picker.selected]
	var summary := MatchLog.summarize_player(player_id, mode_filter, records)
	_set_summary(summary)
	_rebuild_characters(summary)
	_rebuild_history(records, player_id, mode_filter)


func _set_summary(summary: Dictionary) -> void:
	(_summary_values["matches"] as Label).text = str(int(summary["matches"]))
	(_summary_values["wins"] as Label).text = str(int(summary["wins"]))
	(_summary_values["losses"] as Label).text = str(int(summary["losses"]))
	(_summary_values["win_rate"] as Label).text = "%d%%" % roundi(float(summary["win_rate"]) * 100.0)
	(_summary_values["damage_average"] as Label).text = "%.1f" % float(summary["damage_average"])
	(_summary_values["perfect_blocks"] as Label).text = str(int(summary["perfect_blocks"]))


func _rebuild_characters(summary: Dictionary) -> void:
	_clear_children(_character_box)
	var characters: Dictionary = summary["characters"]
	var shown := 0
	for character_id: String in CHARACTER_ORDER:
		if not characters.has(character_id):
			continue
		var entry: Dictionary = characters[character_id]
		_character_box.add_child(_character_row(entry))
		shown += 1
	if shown == 0:
		_character_box.add_child(_empty_label("完成对局后，这里会显示各角色数据。"))


func _character_row(entry: Dictionary) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _panel_style(PANEL_LIGHT, Color(BORDER, 0.55), 4))
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)
	var name_label := Label.new()
	name_label.text = String(entry["name"])
	name_label.custom_minimum_size = Vector2(48, 0)
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", GOLD)
	box.add_child(name_label)
	var matches := int(entry["matches"])
	var wins := int(entry["wins"])
	var rate := roundi(100.0 * float(wins) / float(maxi(1, matches)))
	var stats := Label.new()
	stats.text = "%d 场 · %d 胜 %d%% · 均伤 %.1f" % [
		matches, wins, rate, float(entry["damage_total"]) / float(maxi(1, matches)),
	]
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_font_size_override("font_size", 9)
	stats.add_theme_color_override("font_color", PAPER)
	box.add_child(stats)
	return row


func _rebuild_history(records: Array[Dictionary], player_id: String, mode_filter: String) -> void:
	_clear_children(_history_list)
	records.reverse()
	var count := 0
	for record: Dictionary in records:
		if not mode_filter.is_empty() and String(record.get("mode", "")) != mode_filter:
			continue
		var selected: Dictionary = {}
		var opponent: Dictionary = {}
		for participant: Dictionary in record.get("participants", []):
			if String(participant.get("player_id", "")) == player_id:
				selected = participant
			else:
				opponent = participant
		if selected.is_empty() or opponent.is_empty():
			continue
		_history_list.add_child(_history_row(record, selected, opponent))
		count += 1
	_range_label.text = "共 %d 场" % count
	if count == 0:
		_history_list.add_child(_empty_label("还没有符合条件的战绩。完成一局对战后会自动保存在这里。"))


func _history_row(record: Dictionary, selected: Dictionary, opponent: Dictionary) -> PanelContainer:
	var outcome := String(selected.get("outcome", "draw"))
	var outcome_text := "胜" if outcome == "win" else ("负" if outcome == "loss" else "平")
	var outcome_color := CYAN if outcome == "win" else (CORAL if outcome == "loss" else GOLD)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _panel_style(PANEL_LIGHT, Color(outcome_color, 0.42), 4))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 1)
	row.add_child(content)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	content.add_child(line)
	var result := Label.new()
	result.text = outcome_text
	result.custom_minimum_size = Vector2(18, 0)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", 12)
	result.add_theme_color_override("font_color", outcome_color)
	line.add_child(result)
	var title := Label.new()
	title.text = "%s  %s  ·  %s  vs  %s" % [
		_format_time(int(record.get("timestamp_unix", 0))),
		String(MatchLog.MODE_LABELS.get(String(record.get("mode", "")), "对局")),
		String(selected.get("character_name", "未知")),
		String(opponent.get("character_name", "未知")),
	]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", PAPER)
	line.add_child(title)
	var map := Label.new()
	map.text = String(record.get("map_name", "未知地图"))
	map.add_theme_font_size_override("font_size", 8)
	map.add_theme_color_override("font_color", MUTED)
	line.add_child(map)
	var detail := Label.new()
	detail.text = "伤害 %d  ·  命中 %d  ·  格挡 %d  ·  完防 %d  ·  剩余生命 %d  ·  %.1f 秒  ·  逐帧 %d" % [
		int(selected.get("damage_dealt", 0)),
		int(selected.get("hits", 0)),
		int(selected.get("blocks", 0)),
		int(selected.get("perfect_blocks", 0)),
		int(selected.get("health_remaining", 0)),
		float(record.get("duration_seconds", 0.0)),
		int(record.get("frame_count", 0)),
	]
	detail.add_theme_font_size_override("font_size", 8)
	detail.add_theme_color_override("font_color", MUTED)
	content.add_child(detail)
	return row


func _format_time(unix_time: int) -> String:
	var zone: Dictionary = Time.get_time_zone_from_system()
	var offset := int(zone.get("bias", 0)) * 60
	var stamp := Time.get_datetime_dict_from_unix_time(unix_time + offset)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(stamp["year"]), int(stamp["month"]), int(stamp["day"]),
		int(stamp["hour"]), int(stamp["minute"]),
	]


func _empty_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", MUTED)
	return label


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _panel_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func _style_option(option: OptionButton) -> void:
	option.add_theme_font_size_override("font_size", 9)
	option.add_theme_color_override("font_color", PAPER)
	option.add_theme_color_override("font_hover_color", PAPER)
	option.add_theme_color_override("font_pressed_color", PAPER)
	option.add_theme_color_override("font_focus_color", PAPER)
	option.add_theme_stylebox_override("normal", _panel_style(PANEL_LIGHT, BORDER, 4))
	option.add_theme_stylebox_override("hover", _panel_style(Color("203955"), CYAN, 4))
	option.add_theme_stylebox_override("pressed", _panel_style(Color("203955"), CYAN, 4))


func _style_button(button: Button) -> void:
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_stylebox_override("normal", _panel_style(PANEL_LIGHT, BORDER, 4))
	button.add_theme_stylebox_override("hover", _panel_style(CYAN, CYAN, 4))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("8ffff8"), CYAN, 4))


func _go_back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
