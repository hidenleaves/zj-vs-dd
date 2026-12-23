extends "res://scripts/menu/menu_view.gd"

const Print = preload("res://scripts/presentation/manga.gd")
const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

const CAROUSEL_SCRIPT := preload("res://scripts/menu/mode_carousel.gd")
const REFERENCE_BACKDROP := preload("res://scripts/menu/reference_menu_backdrop.gd")
const MENU_BACKGROUND := preload("res://assets/ui/main_menu_landscape.png")
const MENU_BACKGROUND_VIDEO := preload("res://assets/ui/main_menu_background.ogv")
const GAME_SCENE := "res://scenes/select.tscn"
const SettingsPanel = preload("res://scripts/menu/settings_panel.gd")
const Preferences = preload("res://scripts/menu/preferences.gd")

const LOBBY_BUTTON = preload("res://scripts/menu/lobby_button.gd")
const MODES := [
	{id="single",title="单人模式",description="与电脑对战，磨炼技艺",color=Color("43ead6")},
	{id="local",title="双人模式",description="同屏对决，一较高下",color=Color("ff9462")},
	{id="online",title="联网模式",description="创建或加入房间，实时对决",color=Color("87baff")},
	{id="challenge",title="挑战模式",description="六境连战 · 击败守擂者，登顶镇灵塔",color=Color("ff7764")},
	{id="adventure",title="冒险模式",description="浮生劫 · 血月轮回　卷一 客栈惊梦",color=Color("ffd174")},
	{id="training",title="训练模式",description="自由选取陪练，测试连招与技能",color=Color("a7ed87")},
]

var _available := MODES.duplicate()
var _font: Font
var _display_font: Font
var _background_poster: TextureRect
var _background_video: VideoStreamPlayer
var _carousel: Control
var _backdrop:Control
var _buttons:Array[Button]=[]
static var _last_mode:=0
var _mode_description: Label
var _hint:Label
var _sound_button: Button
var _video_button: Button
var _ai_button: Button
var _settings_overlay
var preferences := Preferences.new()
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


var version=VersionClient
var _update_prompt
var _touch_back_default:=true
var _back_until:=-1

func _notification(what:int) -> void:
	if what!=NOTIFICATION_WM_GO_BACK_REQUEST or not is_inside_tree() or not MobileDisplay.uses_touch():return
	if _update_prompt and _update_prompt.opened():
		_update_prompt.dismiss()
		return
	if is_instance_valid(_settings_overlay) and _settings_overlay.visible:
		_settings_overlay.close()
	elif is_instance_valid(_carousel) and not _carousel.confirming:
		var now:=Time.get_ticks_msec()
		if now<_back_until and _toast_panel.visible:
			get_tree().quit()
		else:
			_back_until=now+1600
			_show_toast("再按一次返回键退出游戏")


func _ready() -> void:
	GameInput.training = false
	if MobileDisplay.uses_touch():
		_touch_back_default=get_tree().quit_on_go_back
		get_tree().quit_on_go_back=false
		_available = [MODES[0], MODES[2], MODES[5]]
		_last_mode=clampi(_last_mode,0,_available.size()-1)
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
	_font = Print.face(680)
	_display_font = Print.face(900)
	_install_theme(_font)
	preferences.initialize(get_viewport()==get_tree().root)
	_build_background()
	_build_header()
	_build_carousel()
	_build_footer()
	_build_toast()
	_settings_overlay = preload("res://scripts/mobile/settings.gd").new() if MobileDisplay.uses_touch() else SettingsPanel.new()
	_settings_overlay.preferences = preferences
	add_child(_settings_overlay)
	_settings_overlay.closed.connect(_restore_lobby)
	_update_prompt=preload("res://scripts/update/prompt.gd").new()
	_update_prompt.client=version
	add_child(_update_prompt)
	version.menu_ready()

	_on_mode_changed(_carousel.selected_index)
	call_deferred(&"_focus_default")
	print("MENU_READY modes=%d" % _available.size())


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_settings_overlay): return
	if _update_prompt and _update_prompt.opened():
		if event.is_action_pressed("ui_cancel"):
			_update_prompt.dismiss()
			get_viewport().set_input_as_handled()
		return
	if not _settings_overlay.visible:
		if _carousel.confirming:
			get_viewport().set_input_as_handled()
			return
		var focus:=get_viewport().gui_get_focus_owner()
		if focus==_carousel or focus==null or event is InputEventMouseButton:
			if _carousel.navigate(event):
				_carousel.grab_focus()
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var local:Vector2=make_canvas_position_local(event.position)-size*Vector2(0.5,0.62)
			if absf(local.x)<(155 if _available[_carousel.selected_index].id=="local" else 91) and local.y<6 and local.y> -174:
				_backdrop.swap(_backdrop.slot+1)
				_carousel.grab_focus()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and event.keycode==KEY_F8 and not _settings_overlay.visible:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/tuning.tscn")
		return
	if event is InputEventKey and event.pressed and event.keycode==KEY_F9 and not _settings_overlay.visible:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/history.tscn")
		return


func _unhandled_input(event: InputEvent) -> void:
	if OS.has_feature("android"):return
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if _settings_overlay.visible:
		_settings_overlay.close()
		get_viewport().set_input_as_handled()
	else:
		get_tree().quit()


func _focus_default() -> void:
	if is_inside_tree() and not _update_prompt.opened(): _carousel.grab_focus()


func _on_mode_changed(index: int) -> void:
	if index < 0 or index >= _available.size():
		return
	if index != _last_mode: MenuSounds.play(self, "tick")
	_last_mode=index
	var mode:Dictionary=_available[index]
	_mode_description.text=mode.description
	_carousel.accessibility_name=mode.title
	_backdrop.choose(MODES.find(mode),mode.color)
	_hide_toast()


func _tutorial() -> void:
	MenuSounds.play(self, "confirm")
	AdventureRun.cancel_battle()
	GameInput.shake=preferences.values.shake_enabled
	GameInput.flash=preferences.values.flash_enabled
	get_tree().change_scene_to_file("res://scenes/tutorial.tscn")


func _on_mode_activated(index: int) -> void:
	if index < 0 or index >= _available.size():
		return
	var mode: Dictionary = _available[index]
	if mode.id not in ["single","local","training"]:
		MenuSounds.play(self, "confirm")
	match String(mode["id"]):
		"local", "single", "training":
			AdventureRun.cancel_battle()
			GameInput.training = mode.id == "training"
			GameInput.solo = mode.id != "local"
			GameInput.shake = preferences.values.shake_enabled
			GameInput.flash = preferences.values.flash_enabled
			get_tree().change_scene_to_file(GAME_SCENE)
		"online":
			if not version.can_connect() and not version.busy and version.checked:
				_update_prompt.open()
				return
			AdventureRun.cancel_battle()
			GameInput.training = false
			GameInput.solo = false
			GameInput.shake = preferences.values.shake_enabled
			GameInput.flash = preferences.values.flash_enabled
			get_tree().change_scene_to_file(NetDuel.LOBBY)
		"challenge":
			AdventureRun.cancel_battle()
			GameInput.shake = preferences.values.shake_enabled
			GameInput.flash = preferences.values.flash_enabled
			get_tree().change_scene_to_file("res://scenes/challenge.tscn")
		"adventure":
			GameInput.solo = true
			GameInput.shake = preferences.values.shake_enabled
			GameInput.flash = preferences.values.flash_enabled
			get_tree().change_scene_to_file("res://scenes/adventure.tscn")


func _build_background() -> void:
	_background_poster = TextureRect.new()
	_background_poster.name = "LandscapeBackground"
	_background_poster.texture = MENU_BACKGROUND
	_background_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background_poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_poster.z_index = -3
	add_child(_background_poster)
	if MobileDisplay.uses_touch():_background_poster.add_to_group("wing_source")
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

	var backdrop := REFERENCE_BACKDROP.new()
	_backdrop=backdrop
	backdrop.font=_display_font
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
	if MobileDisplay.uses_touch():get_tree().quit_on_go_back=_touch_back_default
	if is_instance_valid(_background_video):
		_background_video.stop()
		_background_video.stream = null


func _lobby_button(id:int,caption:String,node_name:String,handler:Callable) -> Button:
	var b:=LOBBY_BUTTON.new()
	b.name=node_name
	b.caption=caption
	b.symbol=id
	b.accessibility_name=caption
	b.pressed.connect(handler)
	add_child(b)
	if id<4:
		b.anchor_top=0.5
		b.anchor_bottom=0.5
		b.offset_left=19
		b.offset_top=-80+id*36
		b.size=Vector2(80,29)
	else:
		b.anchor_left=1
		b.anchor_right=1
		b.offset_left=-174+(id-4)*53
		b.offset_top=17
		b.size=Vector2(49,22)
	if MobileDisplay.uses_touch():
		if id<4:
			b.size=Vector2(88,35)
		else:
			b.offset_left=-204+(id-4)*63
			b.offset_top=12
			b.size=Vector2(59,33)
	_buttons.append(b)
	return b


func _build_header() -> void:
	if not MobileDisplay.uses_touch():
		_lobby_button(0,"历史战绩","MatchHistoryButton",func(): get_tree().change_scene_to_file("res://scenes/history.tscn"))
		_lobby_button(1,"新手教程","TutorialButton",_tutorial)
		_lobby_button(2,"键位设置","ControlsButton",_open_settings.bind("controls"))
	_ai_button=_lobby_button(3,"电脑难度","AISettingsButton",_open_settings.bind("ai"))
	_sound_button=_lobby_button(4,"声音","SoundSettingsButton",_open_settings.bind("audio"))
	_video_button=_lobby_button(5,"设置","VideoSettingsButton",_open_settings.bind("video"))
	_lobby_button(6,"退出","ExitButton",func(): get_tree().quit())


func _build_carousel() -> void:
	_carousel=CAROUSEL_SCRIPT.new()
	_carousel.name="ModeCarousel"
	_carousel.font=_display_font
	_carousel.set_modes(_available)
	_carousel.select_index(_last_mode,false)
	add_child(_carousel)
	_carousel.anchor_left=0.5
	_carousel.anchor_right=0.5
	_carousel.anchor_top=1
	_carousel.anchor_bottom=1
	_carousel.offset_left=-147
	_carousel.offset_top=-96
	_carousel.size=Vector2(294,48)
	_carousel.selection_changed.connect(_on_mode_changed)
	_carousel.mode_activated.connect(_on_mode_activated)


func _footer_label(y:int,px:int,hue:Color) -> Label:
	var label:=_make_label("",px,hue)
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.offset_left=-170
	label.offset_top=y
	label.size=Vector2(340,18)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color",Color("08182d"))
	label.add_theme_constant_override("outline_size",3)
	return label


func _build_footer() -> void:
	_mode_description=_footer_label(-119,12,PAPER)
	_hint=_footer_label(-27,9,Color("d4e5e9"))
	if MobileDisplay.uses_touch():
		_hint.add_theme_font_size_override("font_size",11)
		_hint.text="左右滑动切换模式　·　点按进入"
		return
	_hint.text="方向键或滚轮切换　·　回车确认　·　点击角色换人"
	var shortcuts:=_footer_label(-27,9,Color("ccdae1"))
	shortcuts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	shortcuts.offset_left=-154
	shortcuts.offset_top=-27
	shortcuts.size=Vector2(131,18)
	shortcuts.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	shortcuts.text="F8  数值调整    /    F9  战绩"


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


func _open_settings(kind:String) -> void:
	_set_background_interactive(false)
	MenuSounds.play(self, "turn")
	_update_prompt.hide()
	_settings_overlay.open(kind)


func _restore_lobby() -> void:
	MenuSounds.play(self, "back")
	_set_background_interactive(true)
	_carousel.grab_focus()
	_update_prompt.show()


func _set_background_interactive(enabled: bool) -> void:
	_carousel.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	_carousel.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	_backdrop.paused=not enabled
	for button in _buttons:
		var typed_button := button as Button
		typed_button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
		typed_button.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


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
