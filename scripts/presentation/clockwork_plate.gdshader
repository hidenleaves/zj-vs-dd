shader_type canvas_item;
uniform bool bird = false;
uniform bool quiet = false;
uniform float frame = 0.;

// The printed highlights are the mask. No generated shapes or extra lamps.
void fragment() {
	vec3 src = COLOR.rgb;
	float dusk = smoothstep(.67,.98,UV.y);
	float lit = 0.;
	if (!quiet) {
		float lac = dot(src, vec3(.22,.67,.11));
		if (bird) {
			float call = 1.-smoothstep(0.,12.,abs(frame-52.));
			float reply = 1.-smoothstep(0.,13.,abs(frame-88.));
			float brass = smoothstep(.18,.52,src.r-src.b);
			float band = 1.-smoothstep(0.,.15,abs(UV.x+.14*UV.y-(frame-26.)*.008));
			src += vec3(.082,.071,.063)*brass*band;
			lit = smoothstep(.04,.28,src.g-src.r)*(.15+call+.64*reply);
			src += vec3(.16,.38,.23)*lit;
		} else {
			float surge = 1.-smoothstep(0.,9.,abs(frame-8.));
			float sweep = 1.-smoothstep(0.,.16,abs(UV.x+.3*UV.y-(frame-12.)*.024));
			float diode = smoothstep(.13,.4,src.g-src.r)*smoothstep(.3,.78,src.b);
			lit = diode*(surge+.65*sweep+.1+.075*sin(frame*.19));
			src += vec3(.35,.38,.41)*lit + vec3(.1,.12,.16)*(surge+.55*sweep)*lac;
		}
	}
	COLOR.rgb = mix(src,vec3(.021,.034,.074),.60*dusk);
}
