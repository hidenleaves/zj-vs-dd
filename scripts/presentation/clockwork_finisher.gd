extends "res://scripts/presentation/qingya_finisher.gd"
## Two mechanical codas. One strikes on the fourth relay click, the other
## tracks the bird's chirp. Playhead is the referee's confirmed 60 Hz frame.
const Print=preload("res://scripts/presentation/manga.gd")
const PLATE=preload("res://scripts/presentation/clockwork_plate.gdshader")
const CAPTIONS={"zj":"威胁解除。","moqianji":"修好了。飞给我瞧瞧？"}
var hero:=""
var ink:=ShaderMaterial.new()

func select_plate(id:String):
	hero=id


func setup_card(resources:Dictionary,reduced:bool)->bool:
	hide()
	set_process(false)
	if hero not in CAPTIONS:return false
	_reduced=reduced
	duration_ticks=Assets.CARD_TICKS[hero]
	network_clock=false
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var files:=Assets.card_resources(hero)
	poster.texture=resources.get(files[0])
	sound.stream=resources.get(files[1])
	add_child(movie)
	movie.hide()
	add_child(sound)
	sound.bus=&"SFX"
	sound.volume_db=-3.8 if hero=="zj" else -2.5
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	poster.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(poster)
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.shader=PLATE
	ink.set_shader_parameter("bird",hero=="moqianji")
	ink.set_shader_parameter("quiet",_reduced)
	poster.material=ink
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	caption.offset_bottom=-23.
	caption.text=CAPTIONS[hero]
	caption.add_theme_font_override("font",Print.face(755))
	caption.add_theme_font_size_override("font_size",19)
	caption.add_theme_constant_override("outline_size",6)
	caption.add_theme_color_override("font_outline_color",Color("0b1228"))
	caption.add_theme_color_override("font_color",Color("fef5da" if hero=="moqianji" else "edffff"))
	return poster.texture!=null and sound.stream!=null


func begin()->void:
	held=false
	show()
	caption.show()
	sound.stream_paused=false
	sound.play()
	sync(duration_ticks)


func sync(left:int)->void:
	if left<=0:
		finish()
		return
	clock=duration_ticks-left
	var bird:=hero=="moqianji"
	ink.set_shader_parameter("frame",float(clock))
	var tilt:=0.
	if not _reduced:
		if bird:tilt=.067*(1.-smoothstep(0.,75.,clock))+.028*smoothstep(75.,161.,clock)
		else:tilt=.014+.125*(1.-smoothstep(0.,16.,clock))+.044*smoothstep(28.,171.,clock)
	poster.pivot_offset=Vector2(.43,.37)*poster.size if bird else Vector2(.56,.46)*poster.size
	poster.scale=Vector2.ONE*(1.+tilt)
	var impact:=float(clock-8)
	poster.position=Vector2.ZERO
	if not _reduced and not bird and impact>=0. and impact<12.:
		poster.position=Vector2(-2.2,1.65)*cos(impact*2.8)*(1.-smoothstep(0.,11.,impact))
	modulate.a=smoothstep(0.,7.,clock)*smoothstep(0.,13.,left)
	var cue:=56. if bird else 36.
	caption.modulate.a=smoothstep(cue,cue+12.,clock)*smoothstep(9.,27.,left)
	caption.offset_bottom=-23.+(0. if _reduced else 7.*(1.-smoothstep(cue-3.,cue+18.,clock)))
