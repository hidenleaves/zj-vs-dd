shader_type canvas_item;
render_mode unshaded;
uniform sampler2D stage_view : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D night : source_color, filter_nearest, repeat_disable;
uniform float strength = 0.0;
uniform float progress = 0.0;
uniform float motion_scale = 1.0;
uniform int stage_id = 0;
uniform bool painted_versus = false;
uniform float height_pad = 0.;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.37,83.21)))*4536.31);
}

float band(float x, float a, float b) {
	return smoothstep(a-1.0,a+1.0,x)*(1.0-smoothstep(b-1.0,b+1.0,x));
}

void fragment() {
	vec3 base = texture(stage_view, SCREEN_UV).rgb;
	vec2 world = UV*vec2(1920.,360.+2.*height_pad)-vec2(640.,height_pad);
	vec2 p = floor(vec2(mod(world.x,painted_versus && stage_id==5 ? 960. : 640.),world.y))+0.5;
	float x = p.x;
	float y = p.y;
	float light = dot(base,vec3(0.30,0.58,0.12));
	vec2 center = vec2(320.,125.);
	float r = 62.;
	float sky = 1.-smoothstep(135.,188.,y);
	float silhouette = smoothstep(0.31,0.48,light);
	if(stage_id==0) {
		sky = max(sky, (1.-smoothstep(65.,70.,distance(p,vec2(320.,157.))))*smoothstep(.59,.79,light));
		sky *= mix(1.,silhouette,smoothstep(100.,158.,y))*(1.-smoothstep(149.,183.,y));
	} else if(stage_id==1) {
		center = vec2(284.,114.);
		r = 53.;
		sky = (1.-smoothstep(132.,166.,y))*mix(1.,smoothstep(.54,.77,light),smoothstep(92.,131.,y));
		sky *= 1.-band(x,21.,73.)*smoothstep(35.,60.,y);
		sky *= 1.-band(x,475.,591.)*smoothstep(142.,147.,y);
	} else if(stage_id==2) {
		center = vec2(329.,125.);
		r = 44.;
		sky = smoothstep(81.,87.,y)*(1.-smoothstep(149.,193.,y));
		sky *= mix(smoothstep(.34,.55,light),1.,band(x,253.,382.))*(1.-band(x,236.,251.))*(1.-band(x,570.,587.))*(1.-band(x,28.,45.));
	} else if(stage_id==3) {
		center = vec2(166.,108.);
		r = 52.;
		sky = 1.-smoothstep(122.,178.,y);
		sky *= 1.-(1.-band(x,95.,545.))*smoothstep(119.,165.,y);
	} else if(stage_id==4) {
		center = vec2(320.,91.);
		r = 39.;
		sky = smoothstep(180.,226.,x)*(1.-smoothstep(416.,455.,x))*(1.-smoothstep(99.,125.,y));
	} else {
		sky = 1.-smoothstep(134.,175.,y);
		sky *= 1.-(1.-band(x,215.,516.))*smoothstep(123.,154.,y);
	}
	if(painted_versus) {
		center = vec2(320.,150.);
		r = 47.;
		if(stage_id==0) { center.y=164.; r=42.; }
		if(stage_id==1) { center.y=101.; r=38.; }
		if(stage_id==2) { center.y=104.; r=32.; }
		if(stage_id==4) { center.y=90.; r=40.; }
		if(stage_id==5) { center=vec2(496.,118.); r=50.; }
		sky=1.-smoothstep(r*.91,r*1.37,distance(p,center));
		sky=max(sky,(1.-smoothstep(92.,185.,y))*band(x,95.,545.)*.67);
		// Keep one-way surfaces legible in front of the apparition.
		if(stage_id==2)sky*=1.-band(y,132.,152.)*band(x,247.,393.);
		if(stage_id==3)sky*=1.-band(y,185.,202.)*band(x,144.,496.);
		if(stage_id==4)sky*=1.-band(y,145.,161.)*band(x,310.,398.);
	}
	// The sky is behind roofs, columns and distant terrain. Keep the moon circular.
	vec2 delta = p-center;
	float radius = length(delta)/r;
	vec2 st = delta/(r*vec2(5.30,3.04))+vec2(.496,.337);
	st.x = .5+sign(st.x-.5)*.24*(1.-exp(-max(abs(st.x-.5)-.25,0.)*4.))+clamp(st.x-.5,-.25,.25);
	float upper = 1.-smoothstep(-.22,.012,st.y);
	st.y = max(st.y,0.);
	vec3 clouds = texture(night,clamp(st,vec2(0.),vec2(1.))).rgb;
	clouds = mix(clouds,vec3(.081,.018,.102),upper);
	float mist = smoothstep(.24,1.18,radius);
	clouds = clouds*vec3(.85,.82,.86)+vec3(.034,.009,.048);
	clouds += base*vec3(.105,.049,.10)*mist;
	float pool = exp(-pow(abs(x-center.x)/132.,2.));
	float ground = smoothstep(270.,288.,y);
	vec3 scene = vec3(.04,.023,.076)+light*vec3(.28,.071,.151)+base*vec3(.14,.08,.14);
	scene *= 1.-.34*ground;
	scene += vec3(.2,.026,.034)*pool*(.16+light)*(.62+.23*ground);
	scene += vec3(.12,.012,.018)*exp(-abs(radius-1.)*3.)*sky;
	float horizon = 1.-smoothstep(110.,260.,y);
	scene = mix(scene,clouds,sky);
	scene += vec3(.07,.01,.014)*horizon*pool*(1.-sky);
	vec2 wind = p/19.+vec2(-1.6,3.8)*progress*motion_scale;
	float seed = hash(floor(wind));
	float spark = (1.-smoothstep(.0,.075,length((fract(wind)-.5)*vec2(1.6,.9))))*step(.89,seed);
	scene += vec3(.83,.25,.06)*spark*motion_scale;
	scene *= 1.-.26*smoothstep(.35,.76,length(SCREEN_UV-.5));
	COLOR = vec4(mix(base,scene,strength),1.);
}

