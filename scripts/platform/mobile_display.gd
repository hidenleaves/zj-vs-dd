extends Node
## The root keeps the same logical arena on every device. OS chrome and
## fractional scaling are isolated from the PC, Web and server defaults.
signal layout_changed
const ARENA := Vector2i(640, 360)
const WING_LAYER := 120
const PREVIEW_FLAG := "--mobile-preview"
var preview := false
var native := false
var options:=preload("res://scripts/mobile/options.gd").new()

func _ready() -> void:
	native = OS.has_feature("android")
	preview = OS.has_feature("editor") and PREVIEW_FLAG in OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		return
	if not native and not preview:
		return
	options.start()
	if OS.is_debug_build():
		var marker:="user://qa_soak_once"
		if preview and "--mobile-soak" in OS.get_cmdline_user_args():
			_begin_soak.call_deferred()
		elif native and FileAccess.file_exists(marker) and DirAccess.remove_absolute(ProjectSettings.globalize_path(marker))==OK:
			_begin_soak.call_deferred()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var window := get_window()
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if native:
		# Scene teardown during an Android back notification must never
		# restore auto-quit before the next scene handles that gesture.
		get_tree().quit_on_go_back=false
		_apply_android()
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
	_make_wings()
	window.size_changed.connect(_fit)
	window.size_changed.connect(_report)
	_fit()
	_report.call_deferred()

func _notification(what: int) -> void:
	if native and what == NOTIFICATION_APPLICATION_RESUMED:
		_apply_android.call_deferred()
		_fit.call_deferred()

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
			" arena=",fitted," safe=",safe," logical=",get_window().content_scale_size)

func uses_touch() -> bool:
	return native or preview

# A full render target lets decorative pixels reach outside the logical arena.
# The viewport's inverse final transform also maps touch events in both wings.
var wings:Array[ColorRect]=[]
var last_safe:=Rect2i()
var fitted:=Rect2i()

static func safe_arena(screen:Vector2i, safe:Rect2i) -> Rect2i:
	var usable:=Rect2i(Vector2i.ZERO,screen).intersection(safe)
	var normal:=arena_rect(screen)
	if not usable.has_area() or usable.encloses(normal):return normal
	var region:=arena_rect(usable.size)
	region.position+=usable.position
	return region

func _make_wings() -> void:
	var layer:=CanvasLayer.new()
	layer.layer=WING_LAYER
	add_child(layer)
	var mat:=ShaderMaterial.new()
	mat.shader=load("res://scripts/platform/wings.gdshader")
	for i in 4:
		var panel:=ColorRect.new()
		panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
		panel.material=mat
		layer.add_child(panel)
		wings.append(panel)

var _elapsed:=0.
func _process(delta:float) -> void:
	if wings.is_empty():return
	if fitted.size!=get_window().size:_update_art()
	if not native:return
	_elapsed+=delta
	if _elapsed<0.35:return
	_elapsed=0.
	if last_safe!=DisplayServer.get_display_safe_area():_fit()

func _fit() -> void:
	var window:=get_window()
	var screen:=window.size
	if screen.x<=0 or screen.y<=0:return
	_apply_layout(screen,DisplayServer.get_display_safe_area() if native else Rect2i(Vector2i.ZERO,screen))

func _apply_layout(screen:Vector2i,safe:Rect2i) -> void:
	var window:=get_window()
	last_safe=safe
	fitted=safe_arena(screen,last_safe)
	if not fitted.has_area():fitted=arena_rect(screen)
	if not fitted.has_area():return
	var frac:=Vector2(fitted.size)/Vector2(screen)
	var origin:=Vector2(fitted.position)/Vector2(screen)
	window.global_canvas_transform=Transform2D(Vector2(frac.x,0),Vector2(0,frac.y),origin*Vector2(ARENA))
	var tl:=-origin*Vector2(ARENA)/frac
	var br:=tl+Vector2(ARENA)/frac
	var zones:=[Rect2(tl,Vector2(-tl.x,br.y-tl.y)),Rect2(640,tl.y,br.x-640,br.y-tl.y),
		Rect2(0,tl.y,640,-tl.y),Rect2(0,360,640,br.y-360)]
	wings[0].material.set_shader_parameter("arena",Vector4(origin.x,origin.y,frac.x,frac.y))
	for i in 4:
		var r:Rect2=zones[i]
		wings[i].visible=r.size.x>0.01 and r.size.y>0.01
		if wings[i].visible:
			wings[i].position=r.position
			wings[i].size=r.size
	layout_changed.emit()

# Only scenery is sampled. Never reflect a fighter, a projectile or a HUD.
var source_texture:Texture2D
var source_rect:=Vector4.ZERO
var source_grade:=-1.
var shaded:=false
var _taps:=0
func _update_art() -> void:
	var taps:=7 if options.glow else (3 if options.light or options.motion else 1)
	if _taps!=taps:
		_taps=taps
		wings[0].material.set_shader_parameter("taps",taps)
	var texture:Texture2D
	var region:=Vector4(0,0,1,1)
	var grade:=0.
	var dim:=false
	for node in get_tree().get_nodes_in_group("wing_source"):
		if not node.is_visible_in_tree():continue
		if node is Sprite2D:
			texture=node.texture
			grade=0.43
		elif node is TextureRect:
			texture=node.texture
			var panel:=node.get_parent().get_node_or_null("SettingsOverlay") as Control
			dim=panel!=null and panel.visible
			grade=0.9
			var video:=node.get_parent().get_node_or_null("AnimatedBackground") as VideoStreamPlayer
			if video and video.visible and video.is_playing() and video.get_video_texture():
				texture=video.get_video_texture()
		elif node is Node2D and node.get_script()==preload("res://scripts/presentation/skyline.gd"):
			texture=node.SKY
			grade=.60
		else:
			texture=node.stage_texture
			grade=1.
			var camera:Node2D=node.get_parent()
			var extent:=texture.get_size()*camera.scale
			var ofs:Vector2=-camera.position/extent
			var span:=Vector2(ARENA)/extent
			region=Vector4(ofs.x,ofs.y,span.x,span.y)
	var mat:ShaderMaterial=wings[0].material
	if dim!=shaded:
		shaded=dim
		mat.set_shader_parameter("dimmed",dim)
	if source_texture!=texture:
		source_texture=texture
		mat.set_shader_parameter("scene_art",texture)
	if source_rect!=region:
		source_rect=region
		mat.set_shader_parameter("region",region)
	if source_grade!=grade:
		source_grade=grade
		mat.set_shader_parameter("grade",grade)


func _begin_soak() -> void:
	add_child(load("res://scripts/mobile/soak.gd").new())
