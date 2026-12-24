extends Control
## A local rendering of the cinematic window owned by Duel. Decoding and
## local pausing never advance a match, and the video does not own the audio.
const Assets=preload("res://scripts/characters/roster.gd")
const TEXT:="乱世之中，唯有一剑。"
const TICKS:=preload("res://scripts/combat/duel.gd").FINISHER_TICKS
# First breath and final consonant of the spoken take, at 60 Hz.
const SUBTITLE_IN:=20
const SUBTITLE_OUT:=146
var movie:=VideoStreamPlayer.new()
var sound:=AudioStreamPlayer.new()
var poster:=TextureRect.new()
var caption:=Label.new()
var clock:=0
var held:=false
var network_clock:=true
var shown_frames:=0
var _last_position:=-1.
var _stalled:=0.
var _fade_age:=0.
var _audio_resume_at:=-1.
var _seek_after:=0
var _ended:=false
var _reduced:=false


var river:=false
var duration_ticks:=TICKS

func prepare(resources:Dictionary,reduced:bool,is_river:=false) -> bool:
	river=is_river
	if river:duration_ticks=preload("res://scripts/combat/duel.gd").RIVER_TICKS
	name="River" if river else "Solitude"
	hide()
	_reduced=reduced
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base:=Assets.RIVER_ROOT if river else Assets.FINALE_ROOT
	poster.texture=resources.get(base+"opening.webp")
	movie.stream=resources.get(base+("river.ogv" if river else "solitude.ogv"))
	sound.stream=resources.get(base+"foley.ogg")
	var face:Font=resources.get(base+"solitude.ttf")
	if not movie.stream or not sound.stream or not poster.texture or (not river and not face):return false
	if not network_clock:
		sound.volume_db=-5.
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	movie.expand=true
	movie.loop=false
	movie.volume_db=-80.
	movie.finished.connect(_movie_done)
	sound.bus=&"SFX"
	add_child(sound)
	for player in [poster,movie]:
		add_child(player)
		player.mouse_filter=Control.MOUSE_FILTER_IGNORE
		player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(caption)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.anchor_top=.81
	caption.anchor_bottom=.965
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if face:caption.add_theme_font_override("font",face)
	caption.add_theme_font_size_override("font_size",21)
	caption.add_theme_color_override("font_color",Color("f5f5f5"))
	caption.add_theme_color_override("font_outline_color",Color("151515df"))
	caption.add_theme_constant_override("outline_size",3)
	caption.text=TEXT
	caption.hide()
	return true


func begin() -> void:
	clock=0
	held=false
	shown_frames=0
	_last_position=-1.
	_fade_age=0.
	movie.self_modulate.a=0.
	_stalled=0.
	_ended=false
	_audio_resume_at=-1.
	_seek_after=0
	show()
	caption.hide()
	poster.hide()
	movie.modulate=Color.WHITE
	movie.hide()
	movie.paused=false
	movie.play()
	sound.stream_paused=false
	sound.play()
	set_process(true)
	if OS.has_feature("web"):print("FINISHER_BEGIN ", "yanqiu" if river else "qingya")


func _movie_done() -> void:
	_ended=true


func sync(left:int) -> void:
	if not visible:return
	if left<=0:
		finish()
		return
	clock=duration_ticks-left
	caption.visible=not river and clock>=SUBTITLE_IN and clock<SUBTITLE_OUT
	if caption.visible:
		caption.modulate.a=minf(smoothstep(SUBTITLE_IN,SUBTITLE_IN+6,clock),1.-smoothstep(SUBTITLE_OUT-5,SUBTITLE_OUT,clock))
	if _reduced and not river:
		var amount:=1.-.38*smoothstep(140,153,clock)*(1.-smoothstep(168,215,clock))
		movie.modulate=Color(amount,amount,amount)
	if network_clock:_align_tracks()


func _align_tracks() -> void:
	# Audio advances on the mixer thread. A blocked frame, e.g. when
	# saving a screenshot or waiting for packets, must not move the slash
	# or the footfalls ahead of the actual picture. Never rewind a transient.
	var position_s:=clock/60.
	if held:
		_pause_media(true)
		return
	var image_s:=position_s if _ended else movie.stream_position
	if _audio_resume_at>image_s:return
	_audio_resume_at=-1.
	if sound.stream_paused:sound.stream_paused=false
	if not sound.playing:return
	var audio_s:=sound.get_playback_position()
	if audio_s>image_s+.055:
		_audio_resume_at=audio_s-.016
		sound.stream_paused=true
	elif image_s-audio_s>.076 and clock>=_seek_after and image_s<duration_ticks/60.-.14:
		sound.seek(image_s)
		_seek_after=clock+6


func hold(value:bool) -> void:
	held=value
	if visible:_pause_media(value)


func _pause_media(value:bool) -> void:
	if movie.paused!=value:movie.paused=value
	if sound.stream_paused!=value:sound.stream_paused=value


func _process(delta:float) -> void:
	if not visible or held:return
	# Never cover the arena with an opening still or a stuck decoder.
	var pos:=movie.stream_position
	if pos>_last_position:
		_stalled=0.
		_last_position=pos
		if pos>0. and movie.get_video_texture()!=null:
			shown_frames+=1
			movie.show()
	else:
		_stalled+=delta
		if _stalled>.15:
			movie.hide()
			_fade_age=0.
	if movie.visible:
		# Dissolve only decoded frames. Relay fade remains on the parent.
		_fade_age+=minf(delta,1./30.)
		var entry:=smoothstep(0.,.14 if river else .10,_fade_age)
		var exit_alpha:=smoothstep(0.,9.,float(duration_ticks-clock))
		movie.self_modulate.a=entry*exit_alpha*(1.-smoothstep(.08,.15,_stalled))
	caption.visible=movie.visible and caption.visible


func finish() -> void:
	if not visible:return
	if OS.has_feature("web"):
		if movie.stream:print("FINISHER_END ticks=",clock+1," shown=",shown_frames)
		else:print("FINISHER_CARD_END name=",name," ticks=",clock+1)
	hide()
	set_process(false)
	_pause_media(false)
	movie.stop()
	sound.stop()
	caption.hide()
	held=false
