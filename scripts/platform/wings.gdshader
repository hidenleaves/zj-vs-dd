shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene_art : source_color, filter_linear, repeat_disable;
uniform vec4 arena;
uniform vec4 region;
uniform float grade;
uniform bool dimmed;
uniform int taps = 7;

void fragment(){
	vec2 p=(SCREEN_UV-arena.xy)/arena.zw;
	vec2 outside=p-clamp(p,vec2(0.),vec2(1.));
	float d=length(outside*vec2(640.,360.));
	float fade=smoothstep(0.,90.,d);
	float paper=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583))));
	// Return into the visible slice of the painting. Extra-wide arenas
	// must not expose any location beyond the common camera.
	vec2 q=clamp(p-outside*(1.34+0.28*fade),vec2(0.),vec2(1.));
	vec3 ink=vec3(.043,.069,.135);
	vec3 c=ink;
	if(grade>0.){
		vec2 r=vec2(.013,.021)*smoothstep(0.,52.,d);
		vec3 sum=vec3(0.);
		for(int i=0;i<taps;i++){
			float a=float(i)*2.39996;
			vec2 uv=clamp(q+r*vec2(cos(a),sin(a))*sqrt(float(i)/float(max(1,taps-1))),vec2(0.),vec2(1.));
			// Match the reflected outer bays when the camera passes a stage edge.
			vec2 paint=region.xy+uv*region.zw;
			paint=1.-abs(mod(paint,2.)-1.);
			sum+=texture(scene_art,paint).rgb;
		}
		c=sum/float(taps);
		if(grade>0.85 && grade<0.95){
			float shade=.45*max(0.,1.-q.y/.32)+.95*max(0.,(q.y-.52)/.48);
			c=mix(mix(c,ink,.16),ink,shade);
		}else if(grade>.5 && grade<.75){
			c=mix(c,vec3(.05,.07,.15),.61);
		}else if(grade<.5){
			c=mix(c*vec3(.66,.70,.82),vec3(.018,.032,.085),.40);
			c=mix(c,ink,mix(.08,.42,q.y*2.)+max(0.,q.y-.5)*.15);
		}
	}else{
		c+=vec3(.03,.055,.088)*sin(3.14159*clamp(p.y,0.,1.));
	}
	c=mix(c,ink,.015+.735*fade);
	c+=(paper-.5)*.025;
	if(dimmed){c=mix(c,vec3(.005,.008,.015),.64);}
	COLOR=vec4(c,1.);
}
