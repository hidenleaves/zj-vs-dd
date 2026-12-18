extends Node2D
## Step 01: engine/asset preview. No fighter input, damage, AI or collision yet.

const MUTED := Color("8b9bb2")
const INK := Color("e9f0fa")
const GOLD := Color("edc379")

var tick_count: int = 0
var _ui_elapsed: float = 0.0
var _font: SystemFont
var _clock_label: Label
var _effect_label: Label
var _play_label: Label
var _auto_toggle: CheckButton
@onready var fx: Node2D = $Stage/FxPreview
@onready var preview_timer: Timer = $PreviewTimer
@onready var ui_root: Control = $UI/Root


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = SystemFont.new()
	_font.fallbacks = [preload("res://assets/fonts/NotoSansSC-VF.ttf")]
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "sans-serif"])
	_build_ui()
	fx.selection_changed.connect(_on_selection_changed)
	fx.played.connect(_on_preview_played)
	preview_timer.timeout.connect(_on_preview_timeout)
	_on_selection_changed(fx.current_label())
	print("FOUNDATION_READY engine=%s physics=%d assets=%d" % [
		Engine.get_version_info().string, Engine.physics_ticks_per_second, fx.effects.size()])


func _physics_process(_delta: float) -> void:
	tick_count += 1


func _process(delta: float) -> void:
	_ui_elapsed += delta
	if _ui_elapsed >= 0.25:
		_ui_elapsed = 0.0
		_clock_label.text = "逻辑 %d Hz   ·   tick %06d   ·   %d FPS" % [
			Engine.physics_ticks_per_second, tick_count, Engine.get_frames_per_second()]


func _input(event: InputEvent) -> void:
	# Preview shortcuts precede GUI focus, so Space never activates a focused
	# "next effect" button instead of the advertised play action.
	if event.is_echo():
		return
	if event.is_action_pressed(&"preview_play"):
		fx.play_preview()
	elif event.is_action_pressed(&"preview_next"):
		fx.next_effect()
		fx.play_preview()
	elif event.is_action_pressed(&"preview_reset"):
		reset_foundation()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()
	else:
		return
	get_viewport().set_input_as_handled()


func reset_foundation() -> void:
	tick_count = 0
	fx.reset_preview()
	preview_timer.start()


func _build_ui() -> void:
	_label("ZJ  /  VS  /  DD", Vector2(24, 15), 26, INK)
	_label("01  工程基础", Vector2(495, 23), 15, GOLD)
	_label("占位素材预览  /  非战斗版本", Vector2(25, 52), 11, MUTED)
	_clock_label = _label("逻辑 60 Hz", Vector2(25, 75), 10, MUTED)
	_label("P1  ·  静态占位", Vector2(117, 120), 11, Color("75d9ce"))
	_label("P2  ·  静态占位", Vector2(437, 120), 11, Color("efad89"))
	_effect_label = _label("", Vector2(245, 102), 11, GOLD)
	_play_label = _label("特效预览  0", Vector2(273, 274), 10, MUTED)
	_button("播放特效", Vector2(139, 303), fx.play_preview)
	_button("切换特效", Vector2(237, 303), _on_next_pressed)
	_button("重置", Vector2(335, 303), reset_foundation)
	_auto_toggle = CheckButton.new()
	_auto_toggle.text = "自动"
	_auto_toggle.position = Vector2(429, 301)
	_auto_toggle.button_pressed = true
	_auto_toggle.add_theme_font_override(&"font", _font)
	_auto_toggle.add_theme_font_size_override(&"font_size", 12)
	_auto_toggle.toggled.connect(_on_auto_toggled)
	ui_root.add_child(_auto_toggle)
	_label("SPACE 播放    V 切换    R 重置    ESC 退出", Vector2(176, 337), 10, MUTED)
	_label("CC0 / MIT", Vector2(25, 337), 10, MUTED)
	_label("GODOT 4.8", Vector2(546, 337), 10, MUTED)


func _label(text: String, pos: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_override(&"font", _font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	ui_root.add_child(label)
	return label


func _button(text: String, pos: Vector2, handler: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.position = pos
	button.custom_minimum_size = Vector2(88, 28)
	button.add_theme_font_override(&"font", _font)
	button.add_theme_font_size_override(&"font_size", 12)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("182438")
	panel.border_color = Color("33465f")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	button.add_theme_stylebox_override(&"normal", panel)
	var hover := panel.duplicate() as StyleBoxFlat
	hover.bg_color = Color("293c52")
	hover.border_color = GOLD
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", hover)
	button.pressed.connect(handler)
	ui_root.add_child(button)


func _on_next_pressed() -> void:
	fx.next_effect()
	fx.play_preview()


func _on_selection_changed(label: String) -> void:
	_effect_label.text = label
	print("FX_SELECTED " + label)


func _on_preview_played(total: int) -> void:
	_play_label.text = "特效预览  %d" % total
	print("FX_PLAYED %d" % total)


func _on_auto_toggled(enabled: bool) -> void:
	preview_timer.paused = not enabled


func _on_preview_timeout() -> void:
	fx.play_preview()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("0a101c"))
	draw_rect(Rect2(16, 94, 608, 202), Color("101b2b"))
	for x in range(32, 625, 24):
		draw_line(Vector2(x, 96), Vector2(x, 295), Color("182538"))
	for y in range(110, 296, 24):
		draw_line(Vector2(18, y), Vector2(622, y), Color("182538"))
	draw_line(Vector2(24, 279), Vector2(616, 279), Color("63778a"), 1.0)
	draw_rect(Rect2(24, 280, 592, 10), Color("1e3041"))
	draw_line(Vector2(24, 91), Vector2(616, 91), Color("314158"))
	draw_line(Vector2(320, 142), Vector2(320, 270), Color("2b4054"))
	for x in [160, 480]:
		draw_ellipse_shadow(Vector2(x, 278))


func draw_ellipse_shadow(pos: Vector2) -> void:
	var points := PackedVector2Array()
	for i in range(32):
		var angle: float = TAU * i / 32.0
		points.append(pos + Vector2(cos(angle) * 27.0, sin(angle) * 4.0))
	draw_colored_polygon(points, Color(0, 0, 0, 0.4))
