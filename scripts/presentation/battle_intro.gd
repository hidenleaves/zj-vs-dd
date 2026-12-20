extends Control

signal finished
signal countdown_changed(value: String)

const TOTAL_FRAMES := 245
const LOCK := preload("res://assets/arena/intro_lock.png")
const SHACKLE := preload("res://assets/arena/intro_shackle.png")
const CHAINS := preload("res://assets/arena/intro_chain.png")
const INK := Color("110c32")
const PAPER := Color("fff5df")
const PINK := Color("ff80a3")
const SIDES := [Color("54f5de"), Color("ff955e")]
const SCREEN := Vector2(320, 173)
const CHAIN_SIZE := Vector2(264, 40)
const UNLOCK := 205

const GLYPHS := {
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
var shake_enabled := true
var flash_enabled := true
var _last_countdown := ""
var ribbon: Control

func roster(hud):
	ribbon=load("res://scripts/presentation/intro_ribbon.gd").new()
	ribbon.hud=hud
	add_child(ribbon)


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func start() -> void:
	frame = 0
	if ribbon:ribbon.sync(0)
	active = true
	visible = true
	_last_countdown = ""
	queue_redraw()


func tick(amount := 1) -> void:
	if not active:
		return
	frame += amount
	if ribbon:ribbon.sync(frame)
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
	if value >= 145 and value < UNLOCK:
		return "1"
	return ""


static func caption_for_frame(value: int) -> String:
	if value >= UNLOCK and value < 226:
		return "FIGHT"
	if value >= 12 and value < 25:
		return "LOCKED"
	return ""


func _draw() -> void:
	if not active:
		return
	var fade := smoothstep(0.0, 18.0, TOTAL_FRAMES - frame)
	var closed := smoothstep(0.0, 17.0, frame) * (1.0 - smoothstep(UNLOCK, 238.0, frame))
	draw_rect(Rect2(0, 0, 640, 360), Color(INK, 0.58 * fade))
	_draw_shutters(roundi(60.0 * closed))

	var digit := digit_for_frame(frame)
	var beat := (frame - 25) % 60 if digit != "" else -1
	var lift := 1.0 - smoothstep(0.0, 12.0, frame)
	var drop := clampf((frame - 227) / 17.0, 0.0, 1.0)
	var center := SCREEN + Vector2(0, roundf(-240.0 * lift + 300.0 * drop * drop))
	if shake_enabled and beat >= 0 and beat < 7:
		center.y += [2, 2, 0, -2, -1, 0, 1][beat]

	var gap := roundf(12.0 * (1.0 - smoothstep(12.0, 19.0, frame) + smoothstep(UNLOCK, 214.0, frame)))
	var plate := center - Vector2(100, 74)
	var bail := center - Vector2(48, 106 + gap)
	var light := Color(1, 1, 1, fade)
	draw_texture(LOCK, plate + Vector2(0, 5), Color(INK, 0.65 * fade))
	draw_texture(SHACKLE, bail, light)
	# Leave the long leg in its socket while the short one pops free.
	if gap > 0:
		var leg := Rect2(bail + Vector2(3, 51), Vector2(25, gap + 3))
		draw_texture_rect_region(SHACKLE, leg, Rect2(3, 46, 25, 5), light)
	draw_texture(LOCK, plate, light)
	_draw_chains(SCREEN if frame < 12 else center, beat)
	_draw_display(center, digit, beat, fade)


# Each row is a full metal chain. The small terminal links overlap the lock's sockets.
static func chain_rect(side: int, at_frame: int, center: Vector2) -> Rect2:
	var travel := 1.0 - smoothstep(2.0, 17.0, at_frame) + smoothstep(UNLOCK + 2, 224.0, at_frame)
	var offset := 86.0 + roundf(244.0 * travel)
	var x := center.x - offset - CHAIN_SIZE.x if side == 0 else center.x + offset
	return Rect2(x, center.y - 19, CHAIN_SIZE.x, CHAIN_SIZE.y)


func _draw_chains(center: Vector2, beat: int) -> void:
	for side in 2:
		var bounds := chain_rect(side, frame, center)
		var source := Rect2(Vector2(0, side * 40), CHAIN_SIZE)
		var shadow := Rect2(bounds.position + Vector2(0, 4), CHAIN_SIZE)
		draw_texture_rect_region(CHAINS, shadow, source, Color(INK, 0.6))
		draw_texture_rect_region(CHAINS, bounds, source)
		if not flash_enabled:
			continue
		# Glints travel over successive links toward the sockets on each voice cue.
		var direction := 1 if side == 0 else -1
		var tip := bounds.end.x if side == 0 else bounds.position.x
		if beat >= 0 and beat < 27:
			for index in 5:
				var age := beat - 4 * index
				if age >= 0 and age <= 10:
					var pos := Vector2(tip - direction * (239 - 48 * index), bounds.position.y + 6)
					_glint(pos, mini(age, 10 - age), PAPER)
		var impact := frame - (UNLOCK if frame >= UNLOCK else 16)
		if impact >= 0 and impact < 13:
			var x := center.x - direction * (104 + impact * 2)
			for dy in [-1, 1]:
				_glint(Vector2(x, center.y + dy * (13 + impact * 2)), 6 - absi(impact - 5), SIDES[side])


func _glint(pos: Vector2, radius: int, hue: Color) -> void:
	if radius <= 0:
		return
	draw_rect(Rect2(pos.x - radius, pos.y - 1, radius * 2, 2), hue)
	draw_rect(Rect2(pos.x - 1, pos.y - radius - 1, 2, radius * 2 + 2), hue)
	if radius >= 4:
		draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)


func _draw_display(center: Vector2, digit: String, beat: int, fade: float) -> void:
	var caption := caption_for_frame(frame)
	if caption != "":
		var color: Color = SIDES[0] if caption == "FIGHT" else PINK
		_draw_pixel_text(caption, center + Vector2(0, 2), 3, color.darkened(0.58))
		_draw_pixel_text(caption, center, 3, color)
	elif digit != "":
		var pixel_size := 9 if beat < 5 and shake_enabled else 8
		_draw_pixel_text(digit, center + Vector2(0, 2), pixel_size, Color("fa648e"), 2)
		_draw_pixel_text(digit, center - Vector2(0, 1), pixel_size, PAPER, 2)
		for side in 2:
			var direction := -1 if side == 0 else 1
			# Each side of the lock has three recessed status lights.
			for lamp in (3 - int(digit)):
				var pos := center + Vector2(-75 if side == 0 else 67, -10 + 7 * lamp)
				draw_rect(Rect2(pos, Vector2(8, 7)), Color(INK, 0.77))
			var pulse := roundi(1.5 * sin(beat * TAU / 60.0)) if flash_enabled else 0
			_glint(center + Vector2(40 * direction, -9), 4 + pulse, SIDES[side])
			_glint(center + Vector2(48 * direction, 1), 2, PAPER)
			for k in 3:
				draw_rect(Rect2(center.x + 41 * direction + k * 4 - 5, center.y + 11, 2, 5), PINK)
	else:
		# A brief smiling face as the latch closes and as the lock drops away.
		for side in [-1, 1]:
			for col in range(-3, 4):
				var pos := center + Vector2(24 * side + col * 3, -9 + absi(col) * 3)
				draw_rect(Rect2(pos, Vector2(3, 5)), Color(PAPER, fade))
			draw_rect(Rect2(center.x + 6 * side - 4, center.y + 11, 9, 3), Color(PINK, fade))
		draw_rect(Rect2(center.x - 2, center.y + 8, 5, 4), Color(PINK, fade))


func _draw_shutters(height: int) -> void:
	if height == 0:
		return
	for edge in 2:
		draw_set_transform(Vector2(0, 360 * edge), 0, Vector2(1, 1 - 2 * edge))
		draw_rect(Rect2(0, height - 60, 640, 60), INK)
		draw_rect(Rect2(0, height - 51, 640, 42), Color("222343"))
		for i in 5:
			draw_rect(Rect2(0, height - 48 + i * 8, 640, 2), Color("2b2b50"))
		for side in 2:
			var hue: Color = SIDES[side]
			var start := 0 if side == 0 else 382
			draw_rect(Rect2(start, height - 7, 258, 2), hue)
			for i in 6:
				var x := 256 + i * 9 if side == 0 else 379 - i * 9
				for step in 4:
					var dx := step * (1 - 2 * side)
					draw_rect(Rect2(x + dx, height - 13 + step * 2, 5, 2), hue.darkened(i * 0.12))
		_glint(Vector2(320, height - 11), 4, PINK)
	draw_set_transform(Vector2.ZERO)


func _draw_pixel_text(text: String, center: Vector2, scale_px: int, color: Color, bold := 0) -> void:
	var width := (text.length() * 6 - 1) * scale_px
	var origin := (center - Vector2(width, 7 * scale_px) * 0.5).round()
	for char_index in text.length():
		var glyph: Array = GLYPHS[text[char_index]]
		for row in 7:
			for column in 5:
				if glyph[row][column] == "1":
					var pos := origin + Vector2(char_index * 6 + column, row) * scale_px
					draw_rect(Rect2(pos, Vector2.ONE * scale_px).grow(bold), color)
