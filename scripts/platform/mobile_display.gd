extends Node
## The root keeps the same logical arena on every device. OS chrome and
## fractional scaling are isolated from the PC, Web and server defaults.
const ARENA := Vector2i(640, 360)
const PREVIEW_FLAG := "--mobile-preview"
var preview := false
var native := false

func _ready() -> void:
	native = OS.has_feature("android")
	preview = OS.has_feature("editor") and PREVIEW_FLAG in OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		return
	if not native and not preview:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var window := get_window()
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if native:
		_apply_android()
	window.size_changed.connect(_report)
	_report.call_deferred()

func _notification(what: int) -> void:
	if native and what == NOTIFICATION_APPLICATION_RESUMED:
		_apply_android.call_deferred()

func _apply_android() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	DisplayServer.screen_set_keep_on(true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

static func arena_rect(screen: Vector2i) -> Rect2i:
	if screen.x <= 0 or screen.y <= 0:
		return Rect2i()
	var factor := minf(float(screen.x) / ARENA.x, float(screen.y) / ARENA.y)
	var size := Vector2i((Vector2(ARENA) * factor).floor())
	return Rect2i((screen - size) / 2, size)

func _report() -> void:
	if not OS.is_debug_build():
		return
	var size := get_window().size
	var safe := DisplayServer.get_display_safe_area() if native else Rect2i(Vector2i.ZERO, size)
	print("MOBILE_DISPLAY native=",native," preview=",preview," size=",size,
			" arena=",arena_rect(size)," safe=",safe," logical=",get_window().content_scale_size)

func uses_touch() -> bool:
	return native or preview
