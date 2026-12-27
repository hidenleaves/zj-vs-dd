extends Control
## Only the artwork leaves the safe 640x360 canvas. The caption, including
## brush lettering and animated subtitle sprites, remains its sibling.
const DESIGN := Vector2(preload("res://scripts/platform/mobile_display.gd").ARENA)
# Fraction of excess width/height cropped from the left/top.
const FOCUS := {
	"zj": Vector2(.49,.29), "moqianji": Vector2(.48,.36),
	"qingya": Vector2(.51,.73), "yanqiu": Vector2(.80,.86),
	"shenbaiye": Vector2(.53,.30), "yanchi": Vector2(.81,.01),
	"xuanyi": Vector2(.56,.16), "xuanling": Vector2(.32,.38),
	"boxer": Vector2(.50,.31), "naruto": Vector2(.50,.50)
}
var _id: String
var _movie: VideoStreamPlayer
var _pan := Vector2.ZERO
var _copy: BackBufferCopy
var _bands: Array[ColorRect] = []

func attach(clip: Control, id: String) -> void:
	_id = id
	name = "FinisherFrame"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = DESIGN
	clip.add_child(self)
	clip.move_child(self,0)
	# Preserve all card-specific pivots, zooms and child particles.
	var art: Control = clip.movie if clip.movie.stream != null else clip.poster
	art.reparent(self,false)
	art.mouse_filter = MOUSE_FILTER_IGNORE
	if id in ["yanchi","shenbaiye"]:
		var face := FontVariation.new()
		face.base_font = clip.caption.get_theme_font("font")
		face.variation_embolden = .65
		clip.caption.add_theme_font_override("font",face)
	set_process(false)
	if id == "yanqiu":
		_movie = clip.movie
		visibility_changed.connect(_sync_pan)
	MobileDisplay.layout_changed.connect(_fit)
	_fit()

static func _painter_focus(seconds: float) -> float:
	# The iris gives way to the high horizon before the painter enters.
	return lerpf(FOCUS.yanqiu.y,.01,smoothstep(.74,1.28,seconds))

static func framing(id: String, pixels: Vector2, seconds := 0.) -> Rect2:
	var focus: Vector2 = FOCUS.get(id,Vector2(.5,.5))
	if id == "yanqiu":
		focus.y = _painter_focus(seconds)
	var ratio := pixels.x / pixels.y
	# Bound the crop on unfolded phones and very wide multi-window surfaces.
	var narrow := 1.55 if id == "shenbaiye" else 4./3.
	var composition := clampf(ratio,narrow,2.40)
	var box := Vector2(minf(pixels.x,pixels.y*composition),minf(pixels.y,pixels.x/composition))
	var extent := DESIGN * maxf(box.x/DESIGN.x,box.y/DESIGN.y)
	return Rect2((pixels-box)*.5+(box-extent)*focus,extent)

func _fit() -> void:
	var fitted := Rect2(MobileDisplay.fitted)
	var screen := Vector2(get_window().size)
	if not fitted.has_area() or screen.x<=0 or screen.y<=0:return
	var frame := framing(_id,screen,_movie.stream_position if _movie and _movie.visible else 0.)
	# Control may round a fractional origin to a logical pixel. Bleed
	# one logical pixel per edge without changing a native 16:9 layout.
	var bleed := frame.size/DESIGN.y if fitted.size != screen else Vector2.ZERO
	if _movie:
		_pan = Vector2(-fitted.position.y-bleed.y,screen.y-frame.size.y)*DESIGN.y/fitted.size.y
	frame.position -= bleed
	frame.size += 2.*bleed
	scale = frame.size/fitted.size
	position = (frame.position-fitted.position)*DESIGN/fitted.size
	_fit_edges(screen,frame)
	if _movie:_sync_pan()

func _sync_pan() -> void:
	set_process(is_visible_in_tree() and _pan.y<-.01)

func _process(_delta: float) -> void:
	# Use decoded time, so a paused movie or a stalled decoder cannot drift.
	position.y = _pan.x + _pan.y*_painter_focus(_movie.stream_position)

func _fit_edges(screen: Vector2, frame: Rect2) -> void:
	# On extreme aspect ratios continue the composited image, excluding
	# the captions. No screen copy or second decoder on standard phones.
	var inset := ((screen-frame.size)*.5).max(Vector2.ZERO)
	if inset.x<.01 and inset.y<.01:
		if _copy:_copy.hide()
		return
	if not _copy:
		_copy = BackBufferCopy.new()
		_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		add_child(_copy)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/mobile/finisher_edges.gdshader")
		for i in 2:
			var band := ColorRect.new()
			band.mouse_filter = MOUSE_FILTER_IGNORE
			band.material = mat
			_copy.add_child(band)
			_bands.append(band)
	_copy.show()
	_bands[0].material.set_shader_parameter("inset",inset/screen)
	var extra := inset*DESIGN/frame.size+Vector2(2.,2.)
	var blend := (inset*.5).min(screen*.065)*DESIGN/frame.size
	if inset.x>.01:
		for i in 2:
			_bands[i].position = Vector2(-extra.x if i==0 else DESIGN.x-blend.x,0.)
			_bands[i].size = Vector2(extra.x+blend.x,DESIGN.y)
	else:
		for i in 2:
			_bands[i].position = Vector2(0.,-extra.y if i==0 else DESIGN.y-blend.y)
			_bands[i].size = Vector2(DESIGN.x,extra.y+blend.y)
