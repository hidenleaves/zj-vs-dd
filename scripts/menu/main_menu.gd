extends Control

const CAROUSEL_SCRIPT := preload("res://scripts/menu/mode_carousel.gd")
const REFERENCE_BACKDROP := preload("res://scripts/menu/reference_menu_backdrop.gd")
const MENU_BACKGROUND := preload("res://assets/ui/main_menu_landscape.png")
const MENU_BACKGROUND_VIDEO := preload("res://assets/ui/main_menu_background.ogv")
const GAME_SCENE := "res://scenes/select.tscn"
const SETTINGS_PATH := "user://menu_settings.cfg"

const INK := Color("f4eee2")
const MUTED := Color("92a2b4")
const DIM := Color("526278")
const GOLD := Color("25d9d4")
const GOLD_BRIGHT := Color("8ffff8")
const PAPER := Color("f3eddd")
const COMIC_INK := Color("171824")
const CYAN := Color("25d9d4")
const CYAN_BRIGHT := Color("8ffff8")
const CORAL := Color("ff765f")
const PANEL := Color(0.035, 0.055, 0.090, 0.96)
const BORDER := Color(0.30, 0.39, 0.47, 0.78)

const MODES := [
	{
		"id": "single",
		"title": "单人模式",
		"english": "SOLO",
		"meta": "单人 · 对战电脑",
		"description": "选择单人对战电脑。可调整对手难度并练习连招。",
		"action": "选择角色",
	},
	{
		"id": "local",
		"title": "双人模式",
		"english": "LOCAL VERSUS",
		"meta": "本地双人 · 同屏对决",
		"description": "支持同角色对战。按 Tab 查看操作。",
		"action": "选择角色",
	},
	{
		"id": "online",
		"title": "联网模式",
		"english": "NETWORK",
		"meta": "双人直连 · 创建或加入房间",
		"description": "使用房主 IP 直连。各自选角，双方准备后开始对战。",
		"action": "进入联机大厅",
	},
	{
		"id": "tutorial",
		"title": "新手教程",
		"english": "TUTORIAL",
		"meta": "契灵使玄铃 · 互动教学",
		"description": "从移动、四段连招、远攻、灵狼召唤到满能量焚息，逐步完成实战目标，最后与简单人机交手。",
		"action": "开始教程",
	},
	{
		"id": "challenge",
		"title": "挑战模式",
		"english": "CHALLENGE",
		"meta": "连续战斗 · 规划中",
		"description": "连续迎战不同规则与条件的对手，记录连胜、最佳表现和战斗评分。",
		"action": "查看挑战规则",
	},
	{
		"id": "adventure",
		"title": "冒险模式",
		"english": "ADVENTURE",
		"meta": "霓虹灵潮 · 第一章可玩",
		"description": "选择一名角色接受五重试炼。血量跨关保留，每次胜利选择灵契强化，守关人等待在天穹终端。",
		"action": "进入冒险地图",
	},
	{
		"id": "controls",
		"title": "键位设置",
		"english": "CONTROLS",
		"meta": "键盘 / 手柄 · 本地保存",
		"description": "查看并重新绑定双人操作。键位使用物理位置记录，冲突输入会被拒绝。",
		"action": "打开键位设置",
	},
]

const BINDING_ROWS := [
	{"section": "PLAYER 1", "action": &"p1_left", "label": "左移"},
	{"section": "PLAYER 1", "action": &"p1_right", "label": "右移"},
	{"section": "PLAYER 1", "action": &"p1_jump", "label": "跳跃"},
	{"section": "PLAYER 1", "action": &"p1_attack", "label": "攻击"},
	{"section": "PLAYER 1", "action": &"p1_guard", "label": "防御"},
	{"section": "PLAYER 1", "action": &"p1_dash", "label": "冲刺"},
	{"section": "PLAYER 1", "action": &"p1_skill", "label": "技能"},
	{"section": "PLAYER 1", "action": &"p1_ranged", "label": "远攻"},
	{"section": "PLAYER 2", "action": &"p2_left", "label": "左移"},
	{"section": "PLAYER 2", "action": &"p2_right", "label": "右移"},
	{"section": "PLAYER 2", "action": &"p2_jump", "label": "跳跃"},
	{"section": "PLAYER 2", "action": &"p2_attack", "label": "攻击"},
	{"section": "PLAYER 2", "action": &"p2_guard", "label": "防御"},
	{"section": "PLAYER 2", "action": &"p2_dash", "label": "冲刺"},
	{"section": "PLAYER 2", "action": &"p2_skill", "label": "技能"},
	{"section": "PLAYER 2", "action": &"p2_ranged", "label": "远攻"},
]

var _font: SystemFont
var _display_font: SystemFont
var _background_poster: TextureRect
var _background_video: VideoStreamPlayer
var _carousel: Control
var _mode_meta: Label
var _mode_description: Label
var _enter_button: Button
var _sound_button: Button
var _video_button: Button
var _ai_button: Button
var _settings_overlay: Control
var _settings_panel: PanelContainer
var _settings_kicker: Label
var _settings_title: Label
var _settings_content: VBoxContainer
var _settings_scroll: ScrollContainer
var _settings_notice: Label
var _settings_close: Button
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _binding_buttons: Dictionary = {}
var _waiting_action: StringName = &""
var _waiting_button: Button
var _settings_kind := ""

var _settings := {
	"master_volume": 0.82,
	"music_volume": 0.68,
	"sfx_volume": 0.84,
	"fullscreen": false,
	"shake_enabled": true,
	"flash_enabled": true,
	"ai_level": 1,
}


func _ready() -> void:
	if "--server" in OS.get_cmdline_user_args():
		get_tree().call_deferred("change_scene_to_file", "res://scenes/server.tscn")
		return
	if "--pso-battle" in OS.get_cmdline_user_args():
		GameInput.solo = true
		GameInput.roster[0] = 0
		GameInput.xuanling[0] = false
		GameInput.roster[1] = 0
		GameInput.xuanling[1] = true
		GameInput.ai_level = 4
		AdventureRun.cancel_battle()
		get_tree().call_deferred("change_scene_to_file", "res://scenes/select.tscn")
		return
	if "--hell-boxer-select" in OS.get_cmdline_user_args():
		# Hell preset: Naruto player against the uploaded six-frame guard boxer.
		GameInput.solo = true
		GameInput.roster = [2, 1]
		GameInput.xuanling = [false, false]
		GameInput.ai_level = 5
		GameInput.map_id = 0
		AdventureRun.cancel_battle()
		get_tree().call_deferred("change_scene_to_file", "res://scenes/select.tscn")
		return
	_font = SystemFont.new()
	_font.fallbacks = [preload("res://assets/fonts/NotoSansSC-VF.ttf")]
	_font.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"Noto Sans CJK SC",
		"sans-serif",
	])
	_font.font_weight = 600
	_display_font = SystemFont.new()
	_display_font.fallbacks = [preload("res://assets/fonts/NotoSansSC-VF.ttf")]
	_display_font.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"Arial Black",
		"sans-serif",
	])
	_display_font.font_weight = 900
	_install_theme()
	_load_settings()
	_ensure_audio_buses()
	_apply_audio_settings()
	GameInput.ai_level = clampi(int(_settings["ai_level"]), 0, GameInput.AI_LEVEL_NAMES.size() - 1)
	_build_background()
	_build_header()
	_build_carousel()
	_build_footer()
	_build_toast()
	_add_sidebar_button(
		"F8   调校", Vector2(20, 119), "DeveloperModeButton",
		func(): get_tree().change_scene_to_file("res://scenes/tuning.tscn")
	)
	_add_sidebar_button(
		"F9   数据", Vector2(20, 147), "MatchHistoryButton",
		func(): get_tree().change_scene_to_file("res://scenes/history.tscn")
	)
	_add_sidebar_button(
		"⚙   设置", Vector2(20, 175), "GeneralSettingsButton",
		_open_settings.bind("audio")
	)
	_build_settings_overlay()
	_wire_focus()
	_on_mode_changed(_carousel.selected_index)
	call_deferred(&"_focus_default")
	print("MENU_READY modes=%d" % MODES.size())


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_F8 and not _settings_overlay.visible:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/tuning.tscn")
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_F9 and not _settings_overlay.visible:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/history.tscn")
		return
	if _waiting_action == &"":
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and key_event.physical_keycode == KEY_ESCAPE:
			_cancel_binding_capture()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not _event_is_pressed(event):
			return
		_apply_captured_binding(event)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if _settings_overlay.visible:
		_close_settings()
		get_viewport().set_input_as_handled()
	elif _waiting_action != &"":
		_cancel_binding_capture()
		get_viewport().set_input_as_handled()
	else:
		get_tree().quit()


func _focus_default() -> void:
	if is_inside_tree(): _carousel.grab_focus()


func _on_mode_changed(index: int) -> void:
	if index < 0 or index >= MODES.size():
		return
	var mode: Dictionary = MODES[index]
	_mode_meta.text = "%02d  /  %s    %s" % [
		index + 1,
		String(mode["title"]),
		String(mode["english"]),
	]
	_mode_description.text = String(mode["description"])
	if String(mode["id"]) == "adventure":
		_mode_description.text += "\n历史最佳：已通过 %d / %d 关。" % [AdventureRun.best_cleared, AdventureRun.STAGES.size()]
	_enter_button.text = String(mode["action"]) + "   ▶"


func _on_mode_activated(index: int) -> void:
	if index < 0 or index >= MODES.size():
		return
	var mode: Dictionary = MODES[index]
	match String(mode["id"]):
		"local", "single":
			AdventureRun.cancel_battle()
			GameInput.solo = mode.id == "single"
			GameInput.shake = _settings.shake_enabled
			GameInput.flash = _settings.flash_enabled
			get_tree().change_scene_to_file(GAME_SCENE)
		"controls":
			_open_settings("controls")
		"tutorial":
			AdventureRun.cancel_battle()
			GameInput.shake = _settings.shake_enabled
			GameInput.flash = _settings.flash_enabled
			get_tree().change_scene_to_file("res://scenes/tutorial.tscn")
		"online":
			AdventureRun.cancel_battle()
			GameInput.shake = _settings.shake_enabled
			GameInput.flash = _settings.flash_enabled
			get_tree().change_scene_to_file(NetDuel.LOBBY)
		"challenge":
			_show_toast("挑战模式入口已预留，连续战斗规则尚未接入")
		"adventure":
			GameInput.solo = true
			GameInput.shake = _settings.shake_enabled
			GameInput.flash = _settings.flash_enabled
			get_tree().change_scene_to_file("res://scenes/adventure.tscn")
		_:
			_show_toast("单人模式界面已就绪，AI 对局将在战斗灰盒之后接入")


func _build_background() -> void:
	_background_poster = TextureRect.new()
	_background_poster.name = "LandscapeBackground"
	_background_poster.texture = MENU_BACKGROUND
	_background_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background_poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_poster.z_index = -3
	add_child(_background_poster)
	_background_poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_background_video = VideoStreamPlayer.new()
	_background_video.name = "AnimatedBackground"
	_background_video.stream = MENU_BACKGROUND_VIDEO
	_background_video.expand = true
	_background_video.autoplay = true
	_background_video.loop = true
	_background_video.audio_track = 0
	_background_video.bus = &"Music"
	_background_video.volume_db = 0.0
	_background_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_video.z_index = -2
	# Keep the still visible until the decoder presents its first frame.
	_background_video.visible = false
	add_child(_background_video)
	_background_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop: Control = REFERENCE_BACKDROP.new()
	backdrop.name = "Backdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.z_index = -1
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if (
		is_instance_valid(_background_video)
		and not _background_video.visible
		and _background_video.is_playing()
		and _background_video.stream_position > 0.0
	):
		_background_video.show()


func _exit_tree() -> void:
	if is_instance_valid(_background_video):
		_background_video.stop()
		_background_video.stream = null


func _build_decorative_type() -> void:
	var left_glyph := _make_label("战", 88, Color(0.73, 0.83, 0.88, 0.045))
	left_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left_glyph.anchor_top = 0.5
	left_glyph.anchor_bottom = 0.5
	left_glyph.offset_left = 6.0
	left_glyph.offset_right = 124.0
	left_glyph.offset_top = -95.0
	left_glyph.offset_bottom = 85.0

	var right_glyph := _make_label("灵", 88, Color(0.73, 0.83, 0.88, 0.045))
	right_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	right_glyph.anchor_left = 1.0
	right_glyph.anchor_right = 1.0
	right_glyph.anchor_top = 0.5
	right_glyph.anchor_bottom = 0.5
	right_glyph.offset_left = -124.0
	right_glyph.offset_right = -6.0
	right_glyph.offset_top = -95.0
	right_glyph.offset_bottom = 85.0

	for x_ratio in [0.28, 0.72]:
		var rule := ColorRect.new()
		rule.color = Color(0.42, 0.53, 0.60, 0.12)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rule)
		rule.anchor_left = x_ratio
		rule.anchor_right = x_ratio
		rule.anchor_top = 0.27
		rule.anchor_bottom = 0.73
		rule.offset_left = 0.0
		rule.offset_right = 1.0


func _build_header() -> void:
	var settings_bar := HBoxContainer.new()
	settings_bar.name = "TopSettings"
	settings_bar.add_theme_constant_override(&"separation", 4)
	add_child(settings_bar)
	settings_bar.anchor_left = 1.0
	settings_bar.anchor_right = 1.0
	settings_bar.anchor_top = 0.0
	settings_bar.anchor_bottom = 0.0
	settings_bar.offset_left = -190.0
	settings_bar.offset_right = -15.0
	settings_bar.offset_top = 18.0
	settings_bar.offset_bottom = 39.0

	_sound_button = _make_compact_button("♪ 声音", settings_bar)
	_sound_button.name = "SoundSettingsButton"
	_sound_button.tooltip_text = "主音量、音乐与技能音效"
	_sound_button.pressed.connect(_open_settings.bind("audio"))
	_video_button = _make_compact_button("▣ 画面", settings_bar)
	_video_button.name = "VideoSettingsButton"
	_video_button.tooltip_text = "全屏、画面震动与强闪光"
	_video_button.pressed.connect(_open_settings.bind("video"))
	_ai_button = _make_compact_button("⚙ AI 难度", settings_bar)
	_ai_button.name = "AISettingsButton"
	_ai_button.tooltip_text = "六档电脑观察延迟、防御、连招和惩罚能力"
	_ai_button.pressed.connect(_open_settings.bind("ai"))
	for button: Button in [_sound_button, _video_button, _ai_button]:
		_style_compact_button(button)


func _build_carousel() -> void:
	_carousel = CAROUSEL_SCRIPT.new()
	_carousel.name = "ModeCarousel"
	_carousel.font = _font
	_carousel.set_modes(MODES)
	add_child(_carousel)
	_carousel.anchor_left = 0.5
	_carousel.anchor_right = 0.5
	_carousel.anchor_top = 0.5
	_carousel.anchor_bottom = 0.5
	_carousel.offset_left = -150.0
	_carousel.offset_right = 46.0
	_carousel.offset_top = -120.0
	_carousel.offset_bottom = 72.0
	_carousel.selection_changed.connect(_on_mode_changed)
	_carousel.mode_activated.connect(_on_mode_activated)


func _build_footer() -> void:
	_mode_meta = _make_label("", 10, CYAN_BRIGHT)
	_mode_meta.add_theme_font_override(&"font", _display_font)
	_mode_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_mode_meta.anchor_left = 0.0
	_mode_meta.anchor_right = 0.0
	_mode_meta.anchor_top = 0.0
	_mode_meta.anchor_bottom = 0.0
	_mode_meta.offset_left = 72.0
	_mode_meta.offset_right = 348.0
	_mode_meta.offset_top = 259.0
	_mode_meta.offset_bottom = 274.0

	_mode_description = _make_label("", 8, Color("fff7e9"))
	_mode_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_mode_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_description.anchor_left = 0.0
	_mode_description.anchor_right = 0.0
	_mode_description.anchor_top = 0.0
	_mode_description.anchor_bottom = 0.0
	_mode_description.offset_left = 82.0
	_mode_description.offset_right = 334.0
	_mode_description.offset_top = 278.0
	_mode_description.offset_bottom = 305.0

	_enter_button = _make_button("进入模式", Vector2(132, 28), "EnterModeButton")
	_enter_button.anchor_left = 0.0
	_enter_button.anchor_right = 0.0
	_enter_button.anchor_top = 0.0
	_enter_button.anchor_bottom = 0.0
	_enter_button.offset_left = 372.0
	_enter_button.offset_right = 582.0
	_enter_button.offset_top = 286.0
	_enter_button.offset_bottom = 313.0
	_enter_button.add_theme_font_override(&"font", _display_font)
	_enter_button.add_theme_font_size_override(&"font_size", 16)
	_enter_button.add_theme_color_override(&"font_color", COMIC_INK)
	_enter_button.add_theme_color_override(&"font_hover_color", COMIC_INK)
	_enter_button.add_theme_color_override(&"font_focus_color", COMIC_INK)
	_enter_button.add_theme_color_override(&"font_pressed_color", PAPER)
	var enter_normal := _comic_button_style(CYAN, COMIC_INK, 2)
	enter_normal.shadow_color = Color(CORAL, 0.95)
	enter_normal.shadow_offset = Vector2(4, 3)
	var enter_hover := _comic_button_style(CYAN_BRIGHT, COMIC_INK, 2)
	enter_hover.shadow_color = Color(CORAL, 0.95)
	enter_hover.shadow_offset = Vector2(4, 3)
	var enter_pressed := _comic_button_style(CORAL, COMIC_INK, 2)
	enter_pressed.shadow_color = Color(CYAN, 0.90)
	enter_pressed.shadow_offset = Vector2(3, 2)
	_enter_button.add_theme_stylebox_override(&"normal", enter_normal)
	_enter_button.add_theme_stylebox_override(&"hover", enter_hover)
	_enter_button.add_theme_stylebox_override(&"pressed", enter_pressed)
	_enter_button.add_theme_stylebox_override(&"focus", _comic_focus_style())
	_enter_button.pressed.connect(_activate_selected_mode)
	add_child(_enter_button)

	var hint := _make_label("↑ ↓ / 滚轮切换   ·   ENTER / 点击进入   ·   ESC 退出", 7, Color(COMIC_INK, 0.86))
	hint.add_theme_color_override(&"font_color", PAPER)
	hint.add_theme_color_override(&"font_outline_color", COMIC_INK)
	hint.add_theme_constant_override(&"outline_size", 2)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -210.0
	hint.offset_right = 210.0
	hint.offset_top = -15.0
	hint.offset_bottom = -3.0

	var left_footer := _make_label("P1   /   P2    ·    LOCAL", 7, Color(CYAN.darkened(0.38), 0.94))
	left_footer.add_theme_color_override(&"font_color", CYAN_BRIGHT)
	left_footer.add_theme_color_override(&"font_outline_color", COMIC_INK)
	left_footer.add_theme_constant_override(&"outline_size", 2)
	left_footer.anchor_left = 0.0
	left_footer.anchor_top = 1.0
	left_footer.anchor_bottom = 1.0
	left_footer.offset_left = 22.0
	left_footer.offset_top = -19.0
	left_footer.offset_right = 220.0
	left_footer.offset_bottom = -6.0

	var right_footer := _make_label("60 HZ   /   VS", 7, Color(CYAN.darkened(0.38), 0.94))
	right_footer.add_theme_color_override(&"font_color", CYAN_BRIGHT)
	right_footer.add_theme_color_override(&"font_outline_color", COMIC_INK)
	right_footer.add_theme_constant_override(&"outline_size", 2)
	right_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_footer.anchor_left = 1.0
	right_footer.anchor_right = 1.0
	right_footer.anchor_top = 1.0
	right_footer.anchor_bottom = 1.0
	right_footer.offset_left = -220.0
	right_footer.offset_top = -19.0
	right_footer.offset_right = -25.0
	right_footer.offset_bottom = -6.0
	hint.visible = false
	left_footer.visible = false
	right_footer.visible = false


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "Toast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override(
		&"panel",
		_comic_button_style(COMIC_INK, CYAN, 2)
	)
	add_child(_toast_panel)
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -205.0
	_toast_panel.offset_right = 205.0
	_toast_panel.offset_top = 86.0
	_toast_panel.offset_bottom = 112.0
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false

	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 12)
	margin.add_theme_constant_override(&"margin_right", 12)
	margin.add_theme_constant_override(&"margin_top", 5)
	margin.add_theme_constant_override(&"margin_bottom", 5)
	_toast_panel.add_child(margin)
	_toast_label = _make_label("", 9, INK, margin)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.visible = false
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_settings_overlay)
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scrim := ColorRect.new()
	scrim.name = "Scrim"
	scrim.color = Color(0.005, 0.008, 0.015, 0.64)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_settings_panel = PanelContainer.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.add_theme_stylebox_override(
		&"panel",
		_panel_style(PANEL, Color(GOLD, 0.46), 1, 7)
	)
	_settings_overlay.add_child(_settings_panel)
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
	panel_margin.add_theme_constant_override(&"margin_top", 15)
	panel_margin.add_theme_constant_override(&"margin_bottom", 14)
	_settings_panel.add_child(panel_margin)

	var panel_box := VBoxContainer.new()
	panel_box.add_theme_constant_override(&"separation", 8)
	panel_margin.add_child(panel_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 10)
	panel_box.add_child(header)

	var heading_box := VBoxContainer.new()
	heading_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_box.add_theme_constant_override(&"separation", 0)
	header.add_child(heading_box)
	_settings_kicker = _make_label("SYSTEM", 7, GOLD, heading_box)
	_settings_title = _make_label("设置", 17, INK, heading_box)

	_settings_close = _make_button("×", Vector2(28, 28), "CloseSettingsButton")
	_settings_close.add_theme_font_size_override(&"font_size", 17)
	_settings_close.pressed.connect(_close_settings)
	header.add_child(_settings_close)

	var line := HSeparator.new()
	line.modulate = Color(1, 1, 1, 0.35)
	panel_box.add_child(line)

	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "SettingsScroll"
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_box.add_child(_settings_scroll)
	_settings_content = VBoxContainer.new()
	_settings_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_content.add_theme_constant_override(&"separation", 8)
	_settings_scroll.add_child(_settings_content)

	_settings_notice = _make_label("", 8, MUTED, panel_box)
	_settings_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_notice.custom_minimum_size = Vector2(0, 24)

	_settings_notice.text = "设置会立即生效，并在下次启动时保留。ESC 返回。"


func _open_settings(kind: String) -> void:
	_settings_kind = kind
	_waiting_action = &""
	_waiting_button = null
	_settings_overlay.visible = true
	_set_background_interactive(false)
	_rebuild_settings_content()
	call_deferred(&"_focus_first_setting")


func _close_settings() -> void:
	if _waiting_action != &"":
		_cancel_binding_capture()
	_settings_overlay.visible = false
	_settings_kind = ""
	_set_background_interactive(true)
	_carousel.grab_focus()


func _rebuild_settings_content() -> void:
	for child in _settings_content.get_children():
		_settings_content.remove_child(child)
		child.queue_free()
	_binding_buttons.clear()
	_settings_scroll.scroll_vertical = 0

	match _settings_kind:
		"audio":
			_settings_kicker.text = "AUDIO MIX"
			_settings_title.text = "声音设置"
			_build_audio_settings()
		"video":
			_settings_kicker.text = "DISPLAY & COMFORT"
			_settings_title.text = "画面设置"
			_build_video_settings()
		"ai":
			_settings_kicker.text = "CPU BEHAVIOR"
			_settings_title.text = "电脑难度"
			_build_ai_settings()
		"controls":
			_settings_kicker.text = "INPUT MAP"
			_settings_title.text = "键位设置"
			_build_control_settings()
		_:
			_settings_kicker.text = "SYSTEM"
			_settings_title.text = "设置"


func _build_audio_settings() -> void:
	_add_section_label("MASTER OUTPUT", "调整游戏整体输出。")
	_add_audio_slider("主音量", "master_volume")
	_add_audio_slider("音乐", "music_volume")
	_add_audio_slider("战斗音效", "sfx_volume")
	_settings_notice.text = "三个音量会立即应用。当前没有正式音乐素材，但音频总线已建立。"


func _build_video_settings() -> void:
	_add_section_label("DISPLAY", "当前为 640×360 像素逻辑画布，整数倍缩放。")
	_add_video_toggle("全屏显示", "fullscreen", "在窗口与全屏之间切换。")
	_add_section_label("COMFORT", "为后续命中特效预留的舒适性开关。")
	_add_video_toggle("保留镜头震动", "shake_enabled", "关闭后不播放战斗镜头震动。")
	_add_video_toggle("保留强闪光", "flash_enabled", "关闭后弱化或替换强白闪。")
	_settings_notice.text = "画面设置会保存到用户目录。像素美术始终使用最近邻过滤。"


func _build_ai_settings() -> void:
	_add_section_label(
		"SIX LEVELS",
		"电脑只使用可见状态和延迟后的信息，读取位置、起手、受击、能量与墨影。"
	)
	var selector := OptionButton.new()
	selector.name = "AILevelSelector"
	selector.custom_minimum_size = Vector2(0, 32)
	for i in GameInput.AI_LEVEL_NAMES.size():
		selector.add_item("%s  /  %s" % [
			GameInput.AI_LEVEL_NAMES[i],
			GameInput.AI_LEVEL_CODES[i],
		], i)
	selector.select(GameInput.ai_level)
	selector.item_selected.connect(_on_ai_level_changed)
	_settings_content.add_child(selector)

	var detail := _make_label(
		GameInput.AI_LEVEL_DESCRIPTIONS[GameInput.ai_level],
		9,
		MUTED,
		_settings_content
	)
	detail.name = "AILevelDescription"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(0, 34)
	_settings_notice.text = "难度会立即写入设置。单人模式下一局生效。"


func _build_control_settings() -> void:
	_add_section_label(
		"PLAYER INPUT",
		"点击右侧键位后按下新按键。Esc 取消，冲突输入会被拒绝。"
	)
	var last_section := ""
	for row: Dictionary in BINDING_ROWS:
		var section := String(row["section"])
		if section != last_section:
			_add_section_label(section, "支持同一动作同时保留键盘与手柄绑定。")
			last_section = section
		_add_binding_row(StringName(row["action"]), String(row["label"]))

	var reset_button := _make_button("恢复默认键位", Vector2(0, 28), "ResetBindingsButton")
	reset_button.pressed.connect(_reset_bindings)
	_settings_content.add_child(reset_button)
	_settings_notice.text = "键位按物理位置保存。菜单返回键 Esc 不参与重绑定。"


func _add_section_label(title: String, description: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 1)
	_settings_content.add_child(box)
	_make_label(title, 8, GOLD, box)
	var note := _make_label(description, 8, MUTED, box)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_audio_slider(title: String, key: String) -> void:
	var block := VBoxContainer.new()
	block.add_theme_constant_override(&"separation", 3)
	_settings_content.add_child(block)

	var header := HBoxContainer.new()
	block.add_child(header)
	_make_label(title, 10, INK, header)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var value_label := _make_label("", 9, GOLD, header)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = float(_settings[key]) * 100.0
	slider.custom_minimum_size = Vector2(0, 18)
	value_label.text = "%d%%" % int(slider.value)
	slider.value_changed.connect(_on_audio_changed.bind(key, value_label))
	block.add_child(slider)


func _add_video_toggle(title: String, key: String, description: String) -> void:
	var block := VBoxContainer.new()
	block.add_theme_constant_override(&"separation", 0)
	_settings_content.add_child(block)
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.button_pressed = bool(_settings[key])
	toggle.add_theme_font_size_override(&"font_size", 10)
	toggle.toggled.connect(_on_video_toggled.bind(key))
	block.add_child(toggle)
	var note := _make_label(description, 8, MUTED, block)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_binding_row(action: StringName, label: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 28)
	row.add_theme_constant_override(&"separation", 8)
	_settings_content.add_child(row)
	var action_label := _make_label(label, 9, INK, row)
	action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var binding_button := _make_button(GameInput.binding_text(action), Vector2(112, 26), "Binding_%s" % action)
	binding_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	binding_button.pressed.connect(_begin_binding_capture.bind(action, binding_button))
	row.add_child(binding_button)
	_binding_buttons[action] = binding_button


func _begin_binding_capture(action: StringName, button: Button) -> void:
	if _waiting_action != &"":
		_cancel_binding_capture()
	_waiting_action = action
	_waiting_button = button
	button.text = "请按新输入..."
	_settings_notice.text = "正在绑定 %s。按 Esc 取消。" % GameInput.action_label(action)


func _cancel_binding_capture() -> void:
	if _waiting_button != null and is_instance_valid(_waiting_button):
		_waiting_button.text = GameInput.binding_text(_waiting_action)
	_waiting_action = &""
	_waiting_button = null
	_settings_notice.text = "已取消绑定。点击右侧键位可再次修改。"


func _apply_captured_binding(event: InputEvent) -> void:
	if _waiting_action == &"":
		return
	var action := _waiting_action
	var result := GameInput.rebind(action, event)
	if bool(result.get("ok", false)):
		if _waiting_button != null and is_instance_valid(_waiting_button):
			_waiting_button.text = GameInput.binding_text(action)
		_waiting_action = &""
		_waiting_button = null
		_settings_notice.text = String(result.get("message", "绑定成功"))
	else:
		if _waiting_button != null and is_instance_valid(_waiting_button):
			_waiting_button.text = "冲突，请重按"
		_settings_notice.text = String(result.get("message", "无法绑定该输入"))


func _reset_bindings() -> void:
	GameInput.reset_defaults()
	for action: StringName in _binding_buttons:
		var button := _binding_buttons[action] as Button
		if button != null:
			button.text = GameInput.binding_text(action)
	_settings_notice.text = "已恢复默认键位。"


func _on_audio_changed(value: float, key: String, value_label: Label) -> void:
	_settings[key] = clampf(value / 100.0, 0.0, 1.0)
	value_label.text = "%d%%" % int(round(value))
	_apply_audio_settings()
	_save_settings()


func _on_video_toggled(enabled: bool, key: String) -> void:
	_settings[key] = enabled
	if key == "fullscreen":
		_apply_window_mode()
	_save_settings()


func _on_ai_level_changed(index: int) -> void:
	GameInput.ai_level = clampi(index, 0, GameInput.AI_LEVEL_NAMES.size() - 1)
	_settings["ai_level"] = GameInput.ai_level
	var detail := _settings_content.get_node_or_null("AILevelDescription") as Label
	if detail != null:
		detail.text = GameInput.AI_LEVEL_DESCRIPTIONS[GameInput.ai_level]
	_settings_notice.text = "电脑难度已设为 %s。" % GameInput.ai_level_name()
	_on_mode_changed(_carousel.selected_index)
	_save_settings()


func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


func _apply_audio_settings() -> void:
	_set_bus_volume("Master", float(_settings["master_volume"]))
	_set_bus_volume("Music", float(_settings["music_volume"]))
	_set_bus_volume("SFX", float(_settings["sfx_volume"]))


func _set_bus_volume(bus_name: String, linear_value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, linear_value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear_value, 0.001)))


func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN \
		if bool(_settings["fullscreen"]) \
		else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for key: String in _settings.keys():
		var fallback: Variant = _settings[key]
		_settings[key] = config.get_value("menu", key, fallback)


func _save_settings() -> void:
	var config := ConfigFile.new()
	for key: String in _settings.keys():
		config.set_value("menu", key, _settings[key])
	config.save(SETTINGS_PATH)


func _set_background_interactive(enabled: bool) -> void:
	_carousel.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	_carousel.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	for button in [_sound_button, _video_button, _ai_button, _enter_button]:
		var typed_button := button as Button
		typed_button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
		typed_button.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func _focus_first_setting() -> void:
	var focusables := _settings_content.find_children("*", "Control", true, false)
	for node in focusables:
		var control := node as Control
		if control != null and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
			control.grab_focus()
			return
	_settings_close.grab_focus()


func _wire_focus() -> void:
	_carousel.focus_neighbor_left = _sound_button.get_path()
	_carousel.focus_neighbor_right = _video_button.get_path()
	_sound_button.focus_neighbor_bottom = _enter_button.get_path()
	_sound_button.focus_neighbor_right = _video_button.get_path()
	_video_button.focus_neighbor_left = _sound_button.get_path()
	_video_button.focus_neighbor_right = _ai_button.get_path()
	_video_button.focus_neighbor_bottom = _enter_button.get_path()
	_ai_button.focus_neighbor_left = _video_button.get_path()
	_ai_button.focus_neighbor_bottom = _enter_button.get_path()
	_enter_button.focus_neighbor_top = _sound_button.get_path()


func _activate_selected_mode() -> void:
	_carousel.activate_selected()


func _show_toast(message: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_interval(1.65)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.32)
	_toast_tween.finished.connect(_hide_toast)


func _hide_toast() -> void:
	_toast_panel.visible = false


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


func _install_theme() -> void:
	var menu_theme := Theme.new()
	menu_theme.default_font = _font
	menu_theme.default_font_size = 11
	menu_theme.set_color(&"font_color", &"Label", INK)
	menu_theme.set_color(&"font_color", &"Button", INK)
	menu_theme.set_color(&"font_hover_color", &"Button", GOLD_BRIGHT)
	menu_theme.set_color(&"font_focus_color", &"Button", GOLD_BRIGHT)
	menu_theme.set_color(&"font_pressed_color", &"Button", INK)
	menu_theme.set_color(&"font_color", &"CheckButton", INK)
	menu_theme.set_color(&"font_hover_color", &"CheckButton", GOLD_BRIGHT)
	menu_theme.set_stylebox(
		&"normal",
		&"Button",
		_button_style(Color(0.045, 0.070, 0.108, 0.92), Color(0.24, 0.33, 0.41, 0.92), 1)
	)
	menu_theme.set_stylebox(
		&"hover",
		&"Button",
		_button_style(Color(0.080, 0.100, 0.140, 0.98), Color(GOLD, 0.76), 1)
	)
	menu_theme.set_stylebox(
		&"pressed",
		&"Button",
		_button_style(Color(0.040, 0.125, 0.155, 0.98), GOLD, 1)
	)
	menu_theme.set_stylebox(
		&"focus",
		&"Button",
		_focus_style()
	)
	theme = menu_theme


func _make_label(
	text: String,
	font_size: int,
	color: Color,
	parent: Node = null
) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	(parent if parent != null else self).add_child(label)
	return label


func _make_button(text: String, minimum_size: Vector2, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = minimum_size
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


func _add_sidebar_button(text: String, at: Vector2, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.position = at
	button.size = Vector2(76, 25)
	button.custom_minimum_size = Vector2(76, 25)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override(&"font", _display_font)
	button.add_theme_font_size_override(&"font_size", 10)
	button.add_theme_color_override(&"font_color", PAPER)
	button.add_theme_color_override(&"font_hover_color", PAPER)
	button.add_theme_color_override(&"font_focus_color", PAPER)
	button.add_theme_color_override(&"font_pressed_color", COMIC_INK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.085, 0.16, 0.78)
	normal.border_color = Color(PAPER, 0.92)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 5
	normal.content_margin_right = 5
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.045, 0.17, 0.27, 0.94)
	hover.border_color = CYAN_BRIGHT
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = CYAN
	pressed.border_color = PAPER
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = CYAN_BRIGHT
	focus.set_border_width_all(2)
	focus.expand_margin_left = 1.5
	focus.expand_margin_right = 1.5
	focus.expand_margin_top = 1.5
	focus.expand_margin_bottom = 1.5
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"focus", focus)
	button.pressed.connect(action)
	add_child(button)
	return button


func _make_compact_button(text: String, parent: HBoxContainer) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(48, 21)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override(&"font", _display_font)
	button.add_theme_font_size_override(&"font_size", 9)
	parent.add_child(button)
	return button


func _style_compact_button(button: Button) -> void:
	button.add_theme_color_override(&"font_color", COMIC_INK)
	button.add_theme_color_override(&"font_hover_color", COMIC_INK)
	button.add_theme_color_override(&"font_focus_color", COMIC_INK)
	button.add_theme_color_override(&"font_pressed_color", PAPER)
	button.add_theme_stylebox_override(&"normal", _compact_button_style(PAPER, Color(COMIC_INK, 0.28)))
	button.add_theme_stylebox_override(&"hover", _compact_button_style(CYAN, COMIC_INK))
	button.add_theme_stylebox_override(&"pressed", _compact_button_style(CORAL, COMIC_INK))
	button.add_theme_stylebox_override(&"focus", _compact_focus_style())


func _compact_button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background, 0.94)
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(1)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _compact_focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(CYAN, 0.95)
	style.border_color = COMIC_INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(1)
	style.shadow_color = Color(CORAL, 0.95)
	style.shadow_size = 0
	style.shadow_offset = Vector2(2, 2)
	return style


func _button_style(background: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(7)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _comic_button_style(background: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(1)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.shadow_color = Color(COMIC_INK, 0.88)
	style.shadow_size = 0
	style.shadow_offset = Vector2(3, 2)
	return style


func _comic_focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = PAPER
	style.set_border_width_all(1)
	style.set_corner_radius_all(1)
	style.expand_margin_left = 2.0
	style.expand_margin_top = 2.0
	style.expand_margin_right = 2.0
	style.expand_margin_bottom = 2.0
	return style


func _focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(GOLD_BRIGHT, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.expand_margin_left = 2.0
	style.expand_margin_top = 2.0
	style.expand_margin_right = 2.0
	style.expand_margin_bottom = 2.0
	return style


func _panel_style(
	background: Color,
	border: Color,
	border_width: int,
	radius: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.42)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	return style
