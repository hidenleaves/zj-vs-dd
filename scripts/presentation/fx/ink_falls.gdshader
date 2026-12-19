shader_type canvas_item;
render_mode unshaded;
uniform float age;
uniform float facing;
uniform float intensity;
uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D strokes : source_color, filter_nearest, repeat_disable;

float hash(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float wash(vec2 p){
	vec2 k=floor(p), t=fract(p);
	t=t*t*(3.-2.*t);
	return mix(mix(hash(k),hash(k+vec2(1.,0.)),t.x),
		mix(hash(k+vec2(0.,1.)),hash(k+1.),t.x),t.y);
}
void fragment(){
	vec2 px=floor(UV*vec2(800.,420.))-vec2(80.,30.);
	vec2 uv=px/vec2(640.,360.);
	vec4 bg=texture(painting,(px+vec2(50.-age*.7*intensity,18.))/vec2(720.,405.));
	bg.a*=.94*smoothstep(1.,17.,age)*(1.-smoothstep(46.,58.,age));
	if(age>=24. && age<49.){
		float t=(age-24.)/17.;
		float x=facing<0.?1.-uv.x:uv.x;
		float y=uv.y;
		float front=-.32+1.86*t;
		float d=front-x;
		float curl=.12*sin(y*4.9)+.22*y*y;
		vec2 fall=vec2(x+curl-.44*t,y-2.65*t);
		float body=wash(fall*vec2(22.,3.));
		float bristle=wash(fall*vec2(127.,8.)+body*1.4);
		float grain=wash(fall*vec2(313.,23.));
		float ink=body*.52+bristle*.34+grain*.14;
		float edge=d-curl*.5+.16*(body-.5)+.055*(bristle-.5);
		float curtain=smoothstep(-.09,.025,edge)*(1.-smoothstep(.44,1.12,edge));
		float white=smoothstep(.56,.74,ink)+.48*(1.-smoothstep(.0,.085,abs(edge)));
		vec3 tone=mix(vec3(.018,.086,.135),vec3(.025,.59,.58),smoothstep(.22,.63,ink));
		tone=mix(tone,vec3(.91,.985,.925),min(1.,white));
		float gilt=smoothstep(.69,.78,bristle)*(1.-smoothstep(.002,.009,abs(ink-.52)));
		tone=mix(tone,vec3(1.,.785,.33),gilt*.86);
		float mist=wash(vec2(x*12.-t*22.,y*17.-t*6.));
		float crest=.64+.12*sin(9.*d)-.14*mist;
		float foam=smoothstep(crest-.08,crest+.08,y)*smoothstep(-.14,.045,d)*(1.-smoothstep(.62,1.14,d));
		tone=mix(tone,vec3(.68,.94,.91),foam*mist*.72);
		float strength=max(curtain*.91,foam*.66)*intensity;
		vec2 tile=vec2((.27-d)/.94+1.,(y-.024)/1.09);
		tile.x-=.29;
		vec4 wave=texture(strokes,(vec2(3.,1.)+.012+.976*clamp(tile,0.,1.))*.25);
		float w=wave.a*smoothstep(0.,.21,tile.x)*(1.-smoothstep(.91,1.,tile.x))*smoothstep(0.,.09,tile.y)*(1.-smoothstep(.89,1.,tile.y))*intensity;
		bg.rgb=mix(mix(bg.rgb,tone,strength),wave.rgb,w);
		bg.a=max(bg.a,max(strength,w));
	}
	COLOR=bg;
}
