extends "res://scripts/presentation/qingya_finisher.gd"

const ROOT := "res://assets/characters/xuanling/finish/"

func setup_card(resources:Dictionary,reduced:bool) -> bool:
	name="Ashuang"
	_reduced=reduced
	network_clock=false
	duration_ticks=Assets.CARD_TICKS["xuanling"]
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	poster.texture=resources.get(ROOT+"ashuang.webp")
	sound.stream=resources.get(ROOT+"foley.ogg")
	sound.bus=&"SFX"
	add_child(sound)
	add_child(movie)
	movie.hide()
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type canvas_item;
uniform float gleam;
uniform sampler2D bamboo : filter_linear, repeat_disable;
uniform float wear;
uniform float exposure;
uniform float warmth;
uniform vec2 drift;
uniform float framing;
uniform float wash;
uniform float grain_frame;
float grain(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z)-.5;
}
void fragment(){
	vec2 uv=(UV-.5)*framing+.5+drift;
	COLOR.rgb=texture(TEXTURE,uv).rgb;
	vec2 d=(uv-vec2(.324,.743))*vec2(1672.,941.);
	float k=exp(-dot(d,d)*.004)+exp(-abs(d.x)*.08-abs(d.y)*.7);
	vec2 r=(UV-vec2(.47,.45))*vec2(1.35,1.52);
	float shade=smoothstep(.09,1.,dot(r,r));
	vec3 ink=COLOR.rgb;
	float y=dot(ink,vec3(.299,.587,.114));
	ink=mix(vec3(y),ink,.78)*vec3(1.035,.993,.93)+vec3(.023,.015,.014);
	float border=texture(bamboo,UV*.96+.02+drift*.32).r;
	ink*=mix(.09,1.,border)*(1.-shade*.56)*exposure;
	float gate=floor(grain_frame/3.);
	float anchor=grain(vec2(gate,9.7))+.5;
	float scratch=abs(UV.x-anchor-.0006*grain(vec2(grain_frame,7.))-UV.y*.001);
	float line=(1.-smoothstep(.00028,.0013,scratch))*step(.18,grain(vec2(gate,2.3)));
	float protect=smoothstep(.12,.27,abs(UV.x-.46));
	ink*=1.-line*protect*wear*.64;
	ink+=step(.4988,grain(floor(UV*vec2(510.,285.))+grain_frame))*wear*.095;
	ink+=vec3(.042,.027,.011)*warmth*(1.-UV.x)*(1.-UV.y);
	ink+=grain(floor(UV*vec2(960.,540.))+grain_frame*17.)*mix(.022,.066,wear);
	ink+=vec3(.24,.19,.11)*gleam*k;
	COLOR.rgb=mix(ink,vec3(1.,.961,.879),wash);
}
"""
	mat.set_shader_parameter("bamboo",resources.get(ROOT+"bamboo.webp"))
	mat.set_shader_parameter("wear",0. if reduced else 1.)
	poster.material=mat
	for item in [poster,caption]:
		add_child(item)
		item.mouse_filter=Control.MOUSE_FILTER_IGNORE
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.anchor_top=.797
	caption.text="「那我就天天叫它名字。叫到它回来为止。」"
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var face:=FontVariation.new()
	face.base_font=caption.get_theme_font("font")
	face.variation_embolden=.65
	caption.add_theme_font_override("font",face)
	caption.add_theme_font_size_override("font_size",18)
	caption.add_theme_color_override("font_color",Color("fff5dc"))
	caption.add_theme_color_override("font_outline_color",Color("101b24"))
	caption.add_theme_constant_override("outline_size",2)
	return poster.texture!=null and sound.stream!=null

func begin() -> void:
	held=false
	show()
	caption.show()
	sound.stream_paused=false
	sound.play()
	sync(duration_ticks)

func sync(left:int) -> void:
	if left<=0:
		finish()
		return
	clock=duration_ticks-left
	# Warm exposure peaks on the cut. Reduced flash uses a plain dissolve.
	var wash:=0.
	if _reduced:
		poster.modulate.a=smoothstep(0.,16.,clock)*smoothstep(0.,14.,left)
	else:
		poster.modulate.a=smoothstep(0.,10.,clock)*smoothstep(0.,11.,left)
		wash=.95*maxf(1.-smoothstep(10.,34.,clock),1.-smoothstep(11.,31.,left))
	# A bounded camera drift on the artwork only. Keep captions fixed, with no real-time jitter during pause.
	var shift:=Vector2.ZERO
	var exposure:=1.
	if not _reduced:
		shift.x=_axis(clock,X_BEATS,X_PAN)
		shift.y=_axis(clock,Y_BEATS,Y_PAN)
		exposure+=.016*sin(clock*.37)+.018*sin(floorf(clock*.5)*2.71)
	poster.material.set_shader_parameter("exposure",exposure)
	poster.material.set_shader_parameter("framing",1. if _reduced else .89)
	poster.material.set_shader_parameter("drift",shift/Vector2(640.,360.))
	poster.material.set_shader_parameter("wash",wash)
	poster.material.set_shader_parameter("warmth",sin(PI*clock/duration_ticks))
	poster.material.set_shader_parameter("grain_frame",0. if _reduced else floorf(clock/2.))
	caption.modulate.a=smoothstep(17.,30.,clock)*smoothstep(15.,29.,left)
	poster.material.set_shader_parameter("gleam",exp(-pow((clock-32.)/13.,2.)))


# Independent turnaround times in 60 Hz ticks. Move only the artwork.
const X_BEATS=[0,10,25,34,48,61,72,88,98,109,124,132,146,164,174,186,201,212,229,242,251,265,280,291,300]
const X_PAN=[-13,15,-6,6,-16,11,2,16,-9,3,-15,0,-6,14,-3,10,-13,2,-16,9,-1,13,-10,4,0]
const Y_BEATS=[0,14,23,38,50,60,74,83,99,116,126,141,152,167,177,191,202,214,224,239,255,267,282,294,300]
const Y_PAN=[11,-14,4,-6,12,1,16,-2,9,-15,0,-10,14,-8,3,-14,5,-2,13,-12,8,-4,14,-9,0]

func _axis(frame:int,beats:Array,pan:Array) -> float:
	var i:=clampi(beats.bsearch(frame),1,beats.size()-1)
	return lerpf(pan[i-1],pan[i],smoothstep(beats[i-1],beats[i],frame))
