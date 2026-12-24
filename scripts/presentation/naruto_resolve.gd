extends "res://scripts/presentation/qingya_finisher.gd"

const ART := "res://assets/characters/naruto/finish/resolve.webp"
const WIND := "res://assets/audio/combat/wind.wav"

# The two original subtitle lines share a translucent strip in the source.
# Keep that strip and the cinema bars still while the exposed frame moves.
const FILM := """
shader_type canvas_item;
uniform float tick;
uniform bool reduced;

uniform sampler2D underlay : filter_linear,repeat_disable;
uniform vec2 gate;

float hash(vec2 p){
	vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void fragment(){
	vec2 size_px=vec2(821.,463.);
	vec2 p=UV*size_px;
	float t=tick;
	float age=min(t,180.-t);
	vec3 base=texture(TEXTURE,UV).rgb;
	vec3 col=base;
	float alpha=smoothstep(0.,10.,age);
	if(!reduced){
		float f=floor(t*.5);
		float mask=smoothstep(46.,48.,p.y)*(1.-smoothstep(414.,416.,p.y));
		float row=hash(vec2(f,floor(p.y/2.)));
		float ripple=exp(-abs(p.y-mod(9.*f+142.,418.))*.073);
		vec2 q=(p-vec2(410.,231.))*.965+vec2(410.,231.)-gate;
		q.x+=(row-.5)*(.24+1.35*ripple);
		q.y=clamp(q.y,47.,420.);
		col=texture(TEXTURE,q/size_px).rgb;
		// Reconstruct only what was hidden by the stationary subtitles.
		float fill=(1.-smoothstep(178.,194.,abs(q.x-420.)))*
			(1.-smoothstep(25.,34.,abs(q.y-354.)));
		col=mix(col,texture(underlay,(q-vec2(220.,310.))/vec2(400.,84.)).rgb,fill);
		float fine=hash(floor(p*1.42)+f*11.)-.5;
		float coarse=hash(floor(p*.47)+f*23.)-.5;
		float dust=hash(floor(p*.32)+f*6.);
		float exposure=.024*(hash(vec2(f,7.))-.5);
		col*=1.+exposure;
		col+=.047*fine+.028*coarse+.013*(row-.5)+.028*ripple;
		float speck=1.-smoothstep(.11,.5,length(fract(p*.32)-.5));
		col*=1.-.39*speck*smoothstep(.997,1.,dust);
		// Short, intermittent emulsion scratches, along the film path.
		float seed=floor(f/3.);
		float x=80.+654.*hash(vec2(seed,3.))+.32*mod(f,3.)+.22*row;
		float scratch=(1.-smoothstep(.12,1.15,abs(p.x-x)))*step(.68,hash(vec2(seed,8.)));
		col*=1.-scratch*(.23+.27*row);
		float strip=(1.-smoothstep(162.,183.,abs(p.x-410.)))*
			(1.-smoothstep(20.,26.,abs(p.y-354.)));
		col=mix(col,base,strip);
		col*=mask;
		float edge=abs(UV.y-.498)+.07*abs(UV.x-.5);
		alpha=smoothstep(edge,edge+.11,.73*smoothstep(0.,10.,age));
	}
	COLOR=vec4(col,alpha);
}
"""

func setup_card(resources:Dictionary,reduced:bool) -> bool:
	name="NarutoResolve"
	_reduced=reduced
	network_clock=false
	duration_ticks=Assets.CARD_TICKS["naruto"]
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	add_child(movie)
	movie.hide()
	add_child(caption)
	caption.hide()
	add_child(sound)
	sound.stream=resources.get(WIND)
	sound.bus=&"SFX"
	sound.volume_db=-9.
	poster.texture=resources.get(ART)
	poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	poster.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=FILM
	var patch:Texture2D=resources.get("res://assets/characters/naruto/finish/underlay.webp")
	_reduced=reduced or patch==null
	mat.set_shader_parameter("underlay",patch)
	mat.set_shader_parameter("reduced",_reduced)
	poster.material=mat
	add_child(poster)
	poster.mouse_filter=Control.MOUSE_FILTER_IGNORE
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return poster.texture!=null

func begin() -> void:
	held=false
	show()
	sound.stream_paused=false
	if sound.stream:sound.play()
	sync(duration_ticks)

# Irregular registration shifts in source pixels at five-tick intervals.
const GATE := [Vector2(0,0),Vector2(-6,4),Vector2(2,0),Vector2(4,2),
	Vector2(4,-1),Vector2(-2,-8),Vector2(-4,-9),Vector2(0,-2),
	Vector2(-6,-2),Vector2(-5,-3),Vector2(-14,-8),Vector2(-16,-5),
	Vector2(-5,-1),Vector2(4,-4),Vector2(12,0),Vector2(13,4),
	Vector2(10,3),Vector2(-4,-2),Vector2(-12,-5),Vector2(-11,-1),
	Vector2(2,-2),Vector2(3,2),Vector2(0,5),Vector2(4,0),
	Vector2(4,2),Vector2(-12,-5),Vector2(-12,-4),Vector2(-9,0),
	Vector2(6,-3),Vector2(0,5),Vector2(3,1),Vector2(4,0),
	Vector2(4,1),Vector2(-12,-5),Vector2(-11,-2),Vector2(0,0),Vector2(3,1)]

func sync(left:int) -> void:
	if left<=0:
		finish()
		return
	clock=duration_ticks-left
	poster.material.set_shader_parameter("tick",float(clock))
	if not _reduced:
		var i:=mini(floori(clock/5.),GATE.size()-2)
		var offset:Vector2=GATE[i].lerp(GATE[i+1],smoothstep(0.,5.,clock%5))
		poster.material.set_shader_parameter("gate",offset)
