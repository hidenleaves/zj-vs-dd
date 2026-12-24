extends "res://scripts/presentation/qingya_finisher.gd"

const ROOT := "res://assets/characters/boxer/finish/"
const HIT := ROOT+"punchline.ogg"
const CUT := 66.
const PANEL_SHADER := """
shader_type canvas_item;
uniform sampler2D stunned : filter_linear,repeat_disable;
uniform sampler2D impact : filter_linear,repeat_disable;
uniform float tick;
uniform bool reduced;
void fragment(){
	float t=tick;
	vec2 uv=UV;
	vec3 color;
	float mask=1.;
	if(reduced){
		color=mix(texture(stunned,uv).rgb,texture(TEXTURE,uv).rgb,smoothstep(60.,72.,t));
		mask=smoothstep(0.,12.,t)*smoothstep(0.,14.,180.-t);
	}else{
		vec2 eyes=vec2(.5,.42);
		vec2 focus=vec2(.63,.33);
		float kick=exp(-max(0.,t-12.)*.28);
		vec2 glance=eyes+(uv-eyes)*(.94-.08*smoothstep(16.,58.,t));
		glance+=vec2(.014*sin(2.*t),.016*cos(1.7*t))*kick;
		vec3 face=texture(stunned,glance).rgb;
		if(t<16.){
			vec2 fist=.5+(uv-.5)*(.98-.30*smoothstep(0.,14.,t));
			vec3 strike=texture(impact,fist).rgb;
			float spread=length((uv-vec2(.4,.53))*vec2(1.25,1.))+.12*strike.r;
			mask=smoothstep(spread-.10,spread+.02,t*.18);
			color=mix(strike,face,smoothstep(10.,15.,t+1.4*strike.b));
		}else if(t<59.){
			color=face;
		}else{
			float age=max(0.,t-66.);
			float shock=exp(-age*.16);
			vec2 wide=focus+(uv-focus)*(.957-.17*shock-.045*smoothstep(18.,112.,age));
			wide+=vec2(.018*sin(1.8*age),.024*cos(1.45*age))*shock;
			vec3 grin=texture(TEXTURE,wide).rgb;
			// The printed speed lines break up the diagonal panel edge.
			float edge=uv.x+.24*uv.y+.12*texture(impact,uv).r;
			float sweep=(t-59.)*.137-edge;
			color=mix(face,grin,smoothstep(-.02,.02,sweep));
			color=mix(color,vec3(1.,.71,.07),1.-smoothstep(.024,.054,abs(sweep)));
			mask=smoothstep(-.04,.05,(180.-t)*.108-edge);
		}
	}
	COLOR=vec4(color,mask);
}
"""
var panels:=ShaderMaterial.new()
var beats:Array[TextureRect]=[]

func setup_card(resources:Dictionary,reduced:bool) -> bool:
	name="BoxerLanded"
	_reduced=reduced
	network_clock=false
	duration_ticks=Assets.CARD_TICKS["boxer"]
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	add_child(movie)
	movie.hide()
	add_child(sound)
	sound.stream=resources.get(HIT)
	sound.bus=&"SFX"
	sound.volume_db=-6.
	poster.texture=resources.get(ROOT+"landed.webp")
	var reaction:Texture2D=resources.get(ROOT+"stunned.webp")
	var impact:Texture2D=resources.get(ROOT+"impact.webp")
	if not reaction or not impact:return false
	panels.shader=Shader.new()
	panels.shader.code=PANEL_SHADER
	panels.set_shader_parameter("stunned",reaction)
	panels.set_shader_parameter("impact",impact)
	panels.set_shader_parameter("reduced",reduced)
	poster.material=panels
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	for node in [poster,caption]:
		add_child(node)
		node.mouse_filter=Control.MOUSE_FILTER_IGNORE
		node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var words:Texture2D=resources.get(ROOT+"words.webp")
	if not words or not poster.texture:return false
	# 不会吧，真打中了
	for i in 2:
		var ink:=AtlasTexture.new()
		ink.atlas=words
		ink.region=Rect2(0,0,1000,258) if i==0 else Rect2(0,258,1000,238)
		ink.filter_clip=true
		var beat:=TextureRect.new()
		beat.mouse_filter=Control.MOUSE_FILTER_IGNORE
		beat.texture=ink
		beat.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		beat.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		caption.add_child(beat)
		beats.append(beat)
	return true

func begin() -> void:
	held=false
	show()
	caption.show()
	sound.stream_paused=false
	if sound.stream:sound.play()
	sync(duration_ticks)

func sync(left:int) -> void:
	if left<=0:
		finish()
		return
	clock=duration_ticks-left
	var t:=float(clock)
	var power:=0. if _reduced else 1.
	panels.set_shader_parameter("tick",t)
	var shift:=smoothstep(CUT-2.,CUT+5.,t)
	for i in 2:
		var age:=t-(23. if i==0 else CUT+2.)
		var beat:=beats[i]
		beat.visible=age>0.
		if not beat.visible:continue
		var width:=size.x*(lerpf(.263,.207,shift*power) if i==0 else .36)
		beat.size=Vector2(width,width*(.258 if i==0 else .238))
		beat.pivot_offset=beat.size*.5
		var center:=Vector2(.515,.70) if i==0 else Vector2(.653,.846)
		if i==0:
			center=center.lerp(Vector2(.257,.736),power*(1.-shift))
		beat.position=size*center-beat.pivot_offset
		beat.rotation=power*deg_to_rad(-4.-(6.*exp(-age*.2)))
		var snap:=.17 if i==0 else .62
		beat.scale=Vector2.ONE*(1.+power*snap*exp(-age*.24)*cos(age*.39))
		beat.modulate.a=smoothstep(0.,5. if i==0 else 3.,age)*smoothstep(12.,21.,left)
