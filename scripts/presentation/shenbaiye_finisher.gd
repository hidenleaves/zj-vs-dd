extends "res://scripts/presentation/qingya_finisher.gd"
## Shared 180-tick finisher clock. No wall-clock animation during a paused match.
const ROOT:="res://assets/characters/shenbaiye/"
var plum:=TextureRect.new()
var butterflies:Array[TextureRect]=[]

func setup_card(resources:Dictionary,reduced:bool)->bool:
	_reduced=reduced
	duration_ticks=Assets.CARD_TICKS.shenbaiye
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
	sound.stream=resources.get(ROOT+"finish/rain.wav")
	poster.texture=resources.get(ROOT+"finish/duet.webp")
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(poster)
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ink:Texture2D=resources.get(ROOT+"blossom.png")
	for i in 3:
		var sprite:=TextureRect.new() if i else plum
		var tile:=AtlasTexture.new()
		tile.atlas=ink
		tile.region=Rect2(256 if i==2 else 0,256 if i else 0,256,256)
		sprite.texture=tile
		sprite.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.mouse_filter=Control.MOUSE_FILTER_IGNORE
		poster.add_child(sprite)
		if i:butterflies.append(sprite)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_bottom=-15
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	caption.text="你不敢做的事，我替你做。"
	caption.add_theme_font_size_override("font_size",20)
	caption.add_theme_color_override("font_color",Color("fffaed"))
	caption.add_theme_constant_override("outline_size",6)
	caption.add_theme_color_override("font_outline_color",Color("1b0e17"))
	return poster.texture!=null and sound.stream!=null and ink!=null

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
	var t:=float(clock)/duration_ticks
	poster.pivot_offset=size*Vector2(.58,.45)
	poster.scale=Vector2.ONE if _reduced else Vector2.ONE*(1.+.085*(1.-smoothstep(0,17,clock))+.036*t)
	modulate.a=smoothstep(0.,7.,clock)*smoothstep(0.,14.,left)
	caption.modulate.a=smoothstep(14.,35.,clock)
	var travel:=smoothstep(6.,41.,clock)
	plum.size=Vector2(103,29)
	plum.position=size*Vector2(.70-.46*travel,.582-.018*travel)-plum.size*.5
	plum.modulate.a=0. if _reduced else .94*sin(travel*PI)
	for i in 2:
		var wing:=butterflies[i]
		wing.size=Vector2.ONE*(22 if i else 16)
		wing.pivot_offset=wing.size*.55
		var phase:=.15*clock+2.6*i
		var path:=Vector2(.075+.155*t+.055*i,.47-.21*t+.08*i+.024*sin(phase*.43))
		wing.position=size*path
		wing.rotation=sin(phase*.65)*.30
		wing.scale.x=.74+.26*cos(phase)
		wing.modulate.a=0. if _reduced else .85*smoothstep(.06,.29,t)*(1.-smoothstep(.68,1.,t))
