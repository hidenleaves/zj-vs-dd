extends "res://scripts/presentation/qingya_finisher.gd"
const ROOT := "res://assets/characters/yanchi/finish/"

func setup_card(resources:Dictionary,reduced:bool)->bool:
	_reduced=reduced
	duration_ticks=Assets.CARD_TICKS.yanchi
	network_clock=false
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	add_child(movie)
	movie.hide()
	add_child(sound)
	sound.bus=&"SFX"
	sound.volume_db=-5
	sound.stream=resources.get(ROOT+"bell.wav")
	poster.texture=resources.get(ROOT+"pass.png")
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(poster)
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_bottom=-24
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	caption.text="这一枪，替那些没能回来的人。"
	caption.add_theme_font_size_override("font_size",20)
	caption.add_theme_constant_override("outline_size",5)
	caption.add_theme_color_override("font_outline_color",Color("111829"))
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
	poster.pivot_offset=size*.5
	poster.scale=Vector2.ONE if _reduced else Vector2.ONE*(1.0+.055*(1.-smoothstep(0.,24.,clock))+.03*clock/duration_ticks)
	modulate.a=smoothstep(0.,8.,clock)*smoothstep(0.,12.,left)
	caption.modulate.a=smoothstep(14.,32.,clock)
