extends "res://scripts/presentation/qingya_finisher.gd"

const ROOT := "res://assets/characters/xuanyi/finish/"

var reverse_sweep:=false
var lettering:ShaderMaterial

const TITLE_SHADER := """
shader_type canvas_item;
uniform float tick;
uniform bool quiet;
void fragment(){
	vec2 p=(UV-vec2(.05,.125))/vec2(.9,.75);
	float t=tick;
	// Follow the brush across 下, then down its stem and into the dot.
	float first=p.y+.27*p.x<.34 ? 24.+16.*p.x : 29.+5.*p.y+max(0.,p.x-.19)*21.;
	float write=p.x<.354 ? first : (p.x<.679 ? 35.+23.*(p.x-.35) : 44.+8.*p.y);
	if(p.y>.71 && p.x>.38 && p.x<.76){
		write=p.x<.70 ? 53.+21.*(p.x-.45) : 60.;
	}
	float visible=quiet ? 1. : smoothstep(write-1.,write+2.,t)*smoothstep(0.,4.,157.-t-11.*p.x);
	vec4 gold=texture(TEXTURE,UV);
	if(gold.r>gold.g*1.8){gold.rgb=min(vec3(1.),gold.rgb*2.1+vec3(.14,.055,.025));}
	float light=quiet ? 0. : exp(-abs(p.x+.16*p.y-(t-56.)*.045)*16.);
	vec3 pigment=gold.rgb+vec3(.42,.28,.10)*light*gold.g;
	float shade=0.;
	for(int i=0;i<8;i++){
		float a=float(i)*.785398;
		shade+=texture(TEXTURE,UV+vec2(.009*cos(a),.022*sin(a)-.012)).a;
	}
	float shadow=min(.95,shade*.27);
	float alpha=gold.a+shadow*(1.-gold.a);
	vec3 color=mix(vec3(.075,.012,.022),pigment,gold.a/max(.001,alpha));
	COLOR=vec4(color,alpha*visible*COLOR.a);
}
"""

func setup_card(resources:Dictionary,reduced:bool) -> bool:
	name="NextFan"
	_reduced=reduced
	network_clock=false
	duration_ticks=Assets.CARD_TICKS["xuanyi"]
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	poster.texture=resources.get(ROOT+"next.webp")
	sound.stream=resources.get(ROOT+"foley.ogg")
	sound.bus=&"SFX"
	sound.volume_db=-4.
	add_child(sound)
	add_child(movie)
	movie.hide()
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type canvas_item;
uniform sampler2D silk : filter_linear,repeat_disable;
uniform float tick;
uniform bool reverse_sweep;
uniform bool quiet;
void fragment(){
	float t=tick;
	float x=reverse_sweep ? 1.-UV.x : UV.x;
	float a=.5+atan((x-.5)*1.778,1.25-UV.y)/2.6;
	float arrive=smoothstep(10.,33.,t);
	float strength=quiet ? 0. : 1.;
	vec2 drift=vec2(4.*sin(t*.102)+2.4*sin(t*.247),2.6*sin(t*.086)+1.8*sin(t*.214))/vec2(640.,360.);
	vec2 focal=vec2(.634,.22);
	float framing=mix(1.,.947-.135*(1.-arrive),strength);
	vec2 uv=(UV-focal)*framing+focal+strength*drift;
	vec3 col=texture(TEXTURE,uv).rgb;
	vec2 rim=(UV-.5)*vec2(1.38,1.55);
	col*=1.-.46*smoothstep(.17,1.,dot(rim,rim));
	col*=1.-.48*smoothstep(.72,1.,UV.y);
	vec2 under=(UV-vec2(.5,.861))*vec2(4.55,8.2);
	float inkshade=(1.-smoothstep(.12,1.,dot(under,under)))*smoothstep(19.,35.,t)*smoothstep(21.,35.,180.-t);
	col=mix(col,vec3(.048,.008,.018),inkshade*.75);
	float shine=1.-smoothstep(.0,.068,abs(uv.x+.23*uv.y-.38-.015*(t-26.)));
	col+=vec3(.17,.115,.055)*shine*strength*smoothstep(.45,.88,col.r)*smoothstep(.12,.32,col.r-col.b);
	if(quiet){
		COLOR=vec4(col,smoothstep(0.,16.,t)*smoothstep(0.,14.,180.-t));
	}else{
		float u=t<90. ? t : 180.-t;
		float open=-.12+1.24*smoothstep(0.,13.,u);
		float reveal=-.12+1.24*smoothstep(9.,27.,u);
		float alpha=smoothstep(-.05,.05,open-a);
		float edge=smoothstep(-.04,.04,reveal-a);
		vec3 fan=texture(silk,vec2(x,UV.y)).rgb;
		float sheen=exp(-abs(open-a)*13.)+.7*exp(-abs(reveal-a)*18.);
		fan+=vec3(1.,.71,.27)*sheen;
		COLOR=vec4(mix(fan,col,edge),alpha);
	}
}
"""
	var plate=resources.get(ROOT+"fan.webp")
	if not plate:return false
	mat.set_shader_parameter("silk",plate)
	mat.set_shader_parameter("quiet",reduced)
	poster.material=mat
	for item in [poster,caption]:
		add_child(item)
		item.mouse_filter=Control.MOUSE_FILTER_IGNORE
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Artwork reads 下一个. Keep the title independent of camera shake.
	var title:=TextureRect.new()
	title.texture=resources.get(ROOT+"next_title.webp")
	if title.texture:
		caption.add_child(title)
		title.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		title.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title.anchor_left=.345
		title.anchor_right=.655
		title.anchor_top=.751
		title.anchor_bottom=.971
		var ink:=ShaderMaterial.new()
		ink.shader=Shader.new()
		ink.shader.code=TITLE_SHADER
		ink.set_shader_parameter("quiet",reduced)
		title.material=ink
		lettering=ink
	else:
		title.free()
		caption.anchor_top=.73
		caption.text="下一个"
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size",32)
		caption.add_theme_constant_override("outline_size",5)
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
	poster.material.set_shader_parameter("tick",float(clock))
	poster.material.set_shader_parameter("reverse_sweep",reverse_sweep)
	if lettering:lettering.set_shader_parameter("tick",float(clock))
	caption.modulate.a=smoothstep(24.,31.,clock)*smoothstep(19.,25.,left)
