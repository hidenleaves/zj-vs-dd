shader_type canvas_item;
render_mode unshaded;

// Soft edges keep the streams inside the painted cascades. Driven by
// battle frames so pausing, hit stops and accessibility settings have no drift.
uniform float seconds = 0.0;

void fragment() {
	vec2 p = floor(UV * vec2(292.0,136.0));
	float h = p.y / 136.0;
	float x = p.x + (p.x-146.0) * (0.09*h*h);
	float lane = floor(x*0.33);
	float bias = fract(sin(lane * 1.372 + 4.0)*75.03);
	float stripe = fract((p.y - seconds * (81.0 + 51.0*bias))*0.017 + bias*8.0);
	float streak = smoothstep(0.22,0.85,bias) * smoothstep(0.38,0.99,stripe);
	float froth = smoothstep(0.74,1.0,h + 0.045*sin(x*0.18+seconds*4.2)+0.024*cos(x*0.41-seconds*3.0));
	float mist = smoothstep(0.95,1.0,sin(x*.37+cos(p.y*.18-seconds*4.5))) * froth;
	float alpha = smoothstep(0.,.17,min(UV.x,1.-UV.x))*(1.-smoothstep(.87,1.,h))*smoothstep(.0,.15,h) * (.42*streak+froth*.46+mist*.17);
	COLOR = vec4(mix(vec3(.69,.82,1.),vec3(1.,.997,.908),max(streak,froth)),alpha);
}
