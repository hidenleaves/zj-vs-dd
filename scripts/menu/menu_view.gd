extends Control
const ComicPalette = preload("res://scripts/presentation/manga.gd")
## Shared lobby widget styles; no navigation or input state.
const INK := ComicPalette.PAPER
const MUTED := ComicPalette.DIM
const DIM := Color("526278")
const GOLD := ComicPalette.CYAN
const GOLD_BRIGHT := Color("8ffff8")
const PAPER := ComicPalette.PAPER
const COMIC_INK := ComicPalette.INK
const CYAN := ComicPalette.CYAN
const CYAN_BRIGHT := Color("8ffff8")
const CORAL := ComicPalette.CORAL
const PANEL := Color(0.035, 0.055, 0.090, 0.96)
const BORDER := Color(0.30, 0.39, 0.47, 0.78)

func _install_theme(_font: Font) -> void:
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
