// The alternate pass is bound to a single actor, never to the camera.
// No output touches alpha or the source images sampled by the hit tests.
uniform int costume = 0;
uniform bool after_dark = false;
uniform vec4 thread_dark : source_color;
uniform vec4 thread_light : source_color;
uniform vec4 thread_edge : source_color;

vec3 weave(vec3 c, float body_y, bool body) {
	float high = max(c.r,max(c.g,c.b));
	float low = min(c.r,min(c.g,c.b));
	float y = dot(c,vec3(.267,.605,.128));
	float contrast = high-low;
	float chroma = contrast/max(.05, high);
	float cool = smoothstep(-.02,.062,max(c.g,c.b)-c.r);
	float plum = smoothstep(.006,.07,c.b-c.g) * smoothstep(-.09,.018,c.b-c.r);
	float red = smoothstep(.04,.18,c.r-c.g)*smoothstep(-.055,.06,c.b-c.g*.71);
	float yellow = smoothstep(.22,.38,chroma)*smoothstep(.03,.19,c.g-c.b)*smoothstep(-.10,.06,c.r-c.b);
	float skin = smoothstep(.012,.063,c.r-c.g)*smoothstep(-.025,.07,c.g-c.b);
	skin *= (1.-smoothstep(.51,.81,chroma))*smoothstep(.22,.46,y);
	float cloth = smoothstep(.07,.20,y)*(1.-smoothstep(.82,.98,y));
	float veil = body ? smoothstep(.19,.54,body_y) : .96;
	float shade = (1.-smoothstep(.33,.55,y))*veil;
	float marked = max(cool,plum)*smoothstep(.045,.174,chroma);
	float warm_skin=smoothstep(.015,.057,c.r-c.g)*smoothstep(-.016,.034,c.g-c.b);
	warm_skin*=smoothstep(.27,.42,c.b)*smoothstep(.52,.74,c.r);
	skin=max(skin,warm_skin);
	float primary = marked;
	float trim = red;
	float lightness = clamp(y*1.31+.12,0.,1.);
	// The modes correspond to individually inspected material groups.
	if (costume==1) {
		primary = max(marked,smoothstep(.095,.28,y)*.78);
		trim = smoothstep(.12,.35,c.g-c.r);
		skin=0.;
	} else if (costume==2) {
		primary = max(marked,shade);
		trim = yellow;
		if (body) primary*=.12+.88*smoothstep(.23,.48,body_y);
	} else if (costume==3) {
		primary = max(marked,shade*.85);
		trim = red*smoothstep(.055,.24,c.r-c.b);
		if (body) primary*=.15+.85*smoothstep(.31,.55,body_y);
	} else if (costume==5) {
		primary = max(max(shade,red),veil * (1.-smoothstep(.65,.95,y)));
		trim = max(cool,yellow*.59);
	} else if (costume==6) {
		primary = max(red,max(marked,max(shade,.72*veil)));
		trim = max(yellow,red*.56);
		lightness=clamp(y*1.45+.15,0.,1.);
		if (body) {
			primary*=.07+.93*smoothstep(.19,.43,body_y);
			trim*=smoothstep(.16,.38,body_y);
		}
	} else if (costume==7) {
		primary = max(marked,veil*.78);
		trim = cool*smoothstep(.46,.72,chroma);
		lightness=y*.93;
		if (body) primary*=.17+.83*smoothstep(.24,.50,body_y);
	} else if (costume==8) {
		primary=max(marked,max(veil*.66,red));
		trim=max(red,yellow*.55);
		if (body) primary*=max(red,smoothstep(.29,.55,body_y));
	} else if (costume==9) {
		primary=max(marked,max(red,veil*.94));
		trim=yellow*.85;
		lightness=after_dark ? y*1.32+.14 : y*.78;
		if (!after_dark) cloth=smoothstep(.10,.21,y)*(1.-smoothstep(.89,1.,y));
	} else if (costume==10) {
		// Brass has a much wider green/blue separation than skin or brown hair.
		float brass=smoothstep(.036,.14,c.g-c.b)*smoothstep(.12,.30,c.r-c.b);
		primary=max(brass,marked);
		trim=marked*smoothstep(.28,.62,chroma);
		skin=max(warm_skin,skin*(1.-brass));
		lightness=y*1.25+.1;
	} else {
		primary=max(marked, max(red,yellow)*veil);
		trim=marked;
		if (body) {
			primary*=smoothstep(.32,.48,body_y);
			trim*=smoothstep(.32,.48,body_y);
		}
	}
	float protection=1.-skin;
	if (body) {
		// Leave eyes, skin and most natural hair above the collar alone.
		float face=smoothstep(.12,.52,y)*(1.-smoothstep(.33,.55,body_y));
		if (costume!=1) protection*=1.-face*max(skin,.82*(1.-smoothstep(.20,.46,chroma)));
	}
	vec3 textile=mix(thread_dark.rgb,thread_light.rgb,clamp(lightness,0.,1.));
	textile=mix(textile,vec3(1.),smoothstep(.72,.99,y)*.67);
	vec3 edge=mix(thread_dark.rgb,thread_edge.rgb,clamp(y*1.25+.14,0.,1.));
	vec3 ink=mix(textile,edge,clamp(trim,0.,1.));
	// Retain fold contrast and the original specular colours.
	ink+=.13*(c-vec3(y));
	return mix(c,ink,clamp(max(primary,trim)*cloth*protection,0.,1.));
}
