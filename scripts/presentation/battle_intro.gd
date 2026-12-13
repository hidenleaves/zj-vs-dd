extends Control

signal finished
signal countdown_changed(value: String)

const TOTAL_FRAMES := 245
const INK := Color("0a0b12")
const IRON := Color("202536")
const IRON_HI := Color("4b5268")
const PAPER := Color("fff1d2")
const GOLD := Color("efb95f")
const JADE := Color("63dfc2")
const RED := Color("bd493d")

const GLYPHS := {
	"0": ["01110","10001","10011","10101","11001","10001","01110"],
	"1": ["00100","01100","00100","00100","00100","00100","01110"],
	"2": ["01110","10001","00001","00010","00100","01000","11111"],
	"3": ["11110","00001","00001","01110","00001","00001","11110"],
	"C": ["01111","10000","10000","10000","10000","10000","01111"],
	"D": ["11110","10001","10001","10001","10001","10001","11110"],
	"E": ["11111","10000","10000","11110","10000","10000","11111"],
	"F": ["11111","10000","10000","11110","10000","10000","10000"],
	"G": ["01111","10000","10000","10111","10001","10001","01111"],
	"H": ["10001","10001","10001","11111","10001","10001","10001"],
	"I": ["11111","00100","00100","00100","00100","00100","11111"],
	"K": ["10001","10010","10100","11000","10100","10010","10001"],
	"L": ["10000","10000","10000","10000","10000","10000","11111"],
	"O": ["01110","10001","10001","10001","10001","10001","01110"],
	"T": ["11111","00100","00100","00100","00100","00100","00100"],
}

var frame := 0
var active := false
var reduced := false
var _last_countdown := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func start() -> void:
	frame = 0
	active = true
	visible = true
	_last_countdown = ""
	queue_redraw()


func tick(amount := 1) -> void:
	if not active:
		return
	frame += amount
	var countdown := digit_for_frame(frame)
	if countdown != "" and countdown != _last_countdown:
		_last_countdown = countdown
		countdown_changed.emit(countdown)
	queue_redraw()
	if frame >= TOTAL_FRAMES:
		active = false
		visible = false
		finished.emit()


static func digit_for_frame(value: int) -> String:
	if value >= 25 and value < 85:
		return "3"
	if value >= 85 and value < 145:
		return "2"
	if value >= 145 and value < 205:
		return "1"
	return ""


static func caption_for_frame(value: int) -> String:
	if value >= 205 and value < 226:
		return "FIGHT"
	if value >= 12 and value < 25:
		return "LOCKED"
	return ""


func _draw() -> void:
	if not active:
		return
	var close_t := smoothstep(0.0, 1.0, clampf(float(frame) / 24.0, 0.0, 1.0))
	var release_t := smoothstep(0.0, 1.0, clampf(float(frame - 205) / 28.0, 0.0, 1.0))
	var shutter_scale := close_t * (1.0 - release_t)
	var fade := clampf(float(TOTAL_FRAMES - frame) / 18.0, 0.0, 1.0)
	var ink_alpha := 0.83 * fade
	draw_rect(Rect2(0, 0, 640, 360), Color(INK, ink_alpha))

	_draw_hazard_frame(fade)
	_draw_shutters(shutter_scale, fade, close_t)
	_draw_chains(close_t * (1.0 - release_t), fade)
	_draw_lock_plate(fade)

	var caption := caption_for_frame(frame)
	if caption != "":
		var caption_scale := 5 if caption == "LOCKED" else 9
		var color := GOLD if caption == "LOCKED" else JADE
		_draw_pixel_text(caption, Vector2.ZERO, caption_scale, color, fade)
		return

	var digit := digit_for_frame(frame)
	if digit == "":
		return
	var local_frame := frame % 60
	var appear := clampf(float(local_frame) / 7.0, 0.0, 1.0)
	var punch := 1.0 + (1.0 - appear) * 0.40
	var jolt := Vector2.ZERO
	if local_frame < 7 and not reduced:
		var amount := 5.0 * (1.0 - local_frame / 7.0)
		jolt.x = roundf(sin(local_frame * 3.1) * amount)
		jolt.y = roundf(cos(local_frame * 2.3) * amount * 0.55)
	_draw_pixel_text(digit, jolt, roundi(15 * punch), PAPER, fade)
	var scan_y := 126 + int(frame * 3.7) % 109
	draw_rect(Rect2(231, scan_y, 178, 2), Color(JADE, 0.24 * fade))
	draw_rect(Rect2(231, scan_y + 3, 178, 1), Color(INK, 0.45 * fade))


func _draw_hazard_frame(alpha: float) -> void:
	for side in [-1, 1]:
		var x := 0 if side < 0 else 608
		draw_rect(Rect2(x, 0, 32, 360), Color(IRON, alpha))
		draw_rect(Rect2(x + (-2 if side < 0 else 30), 0, 2, 360), Color(IRON_HI, alpha))
	for y in range(0, 360, 16):
		var direction := 1 if (y / 16) % 2 == 0 else -1
		for k in 3:
			var x := 11 + k * 8 + direction * 2
			draw_rect(Rect2(x, y + 3, 5, 5), Color(GOLD, alpha * 0.34))
			draw_rect(Rect2(640 - x - 5, y + 3, 5, 5), Color(GOLD, alpha * 0.34))


func _draw_shutters(scale: float, alpha: float, close: float) -> void:
	if scale <= 0.001:
		return
	var height := roundi(72.0 * scale)
	draw_rect(Rect2(0, 0, 640, height), Color(IRON, alpha))
	draw_rect(Rect2(0, 360 - height, 640, height), Color(IRON, alpha))
	draw_rect(Rect2(0, height - 5, 640, 5), Color(GOLD, alpha * 0.76))
	draw_rect(Rect2(0, 360 - height, 640, 5), Color(GOLD, alpha * 0.76))
	for x in range(0, 640, 16):
		var depth := 7 + (x / 16) % 3 * 4
		if close > 0.85:
			draw_rect(Rect2(x, height - 5, 10, depth), Color(IRON, alpha))
			draw_rect(Rect2(x + 5, 360 - height - depth + 5, 10, depth), Color(IRON, alpha))
		for k in 2:
			draw_rect(Rect2(x + 4, 8 + k * 13, 7, 2), Color(IRON_HI, alpha * 0.55))
			draw_rect(Rect2(x + 4, 339 - k * 13, 7, 2), Color(IRON_HI, alpha * 0.55))


func _draw_chains(amount: float, alpha: float) -> void:
	if amount <= 0.01:
		return
	var y := 188
	for side in [-1, 1]:
		for index in 8:
			var from_x := -42.0 if side < 0 else 682.0
			var target_x := 199.0 if side < 0 else 441.0
			var x := lerpf(from_x, target_x, clampf(amount * 1.12 - index * 0.035, 0.0, 1.0))
			if side > 0:
				x = 640.0 - x
			var link := Rect2(roundf(x), y + (-7 if index % 2 else 0), 20, 14)
			draw_rect(link, Color(IRON_HI, alpha))
			draw_rect(link.grow(-3), Color(INK, alpha))
			draw_rect(Rect2(link.position + Vector2(2, 2), Vector2(16, 2)), Color(GOLD, alpha * 0.38))


func _draw_lock_plate(alpha: float) -> void:
	draw_rect(Rect2(228, 105, 184, 156), Color(INK, alpha * 0.92))
	draw_rect(Rect2(232, 109, 176, 148), Color(IRON, alpha * 0.97))
	draw_rect(Rect2(238, 115, 164, 136), Color(Color("111522"), alpha))
	for at in [
		Vector2(239, 116), Vector2(388, 116),
		Vector2(239, 236), Vector2(388, 236),
	]:
		draw_rect(Rect2(at, Vector2(6, 6)), Color(GOLD, alpha * 0.72))
	draw_rect(Rect2(259, 103, 122, 9), Color(IRON_HI, alpha))
	draw_rect(Rect2(277, 88, 86, 16), Color(IRON_HI, alpha))
	draw_rect(Rect2(286, 80, 68, 8), Color(IRON_HI, alpha))
	draw_rect(Rect2(286, 88, 8, 20), Color(INK, alpha))
	draw_rect(Rect2(346, 88, 8, 20), Color(INK, alpha))
	draw_rect(Rect2(276, 251, 88, 4), Color(RED, alpha * 0.8))
	for x in range(242, 402, 15):
		draw_rect(Rect2(x, 246, 8, 2), Color(IRON_HI, alpha * 0.6))


func _draw_pixel_text(
	text: String,
	offset: Vector2,
	scale: int,
	color: Color,
	alpha: float
) -> void:
	var advance := 6 * scale
	var width := text.length() * advance - scale
	var origin := Vector2(roundf(320.0 - width * 0.5), roundf(184.0 - 7.0 * scale * 0.5))
	origin += offset
	for char_index in text.length():
		var glyph: Array = GLYPHS.get(text[char_index], GLYPHS["0"])
		for row in 7:
			for column in 5:
				if glyph[row][column] == "1":
					draw_rect(
						Rect2(
							origin + Vector2(char_index * advance + column * scale, row * scale),
							Vector2(scale - 1, scale - 1)
						),
						Color(color, alpha)
					)
