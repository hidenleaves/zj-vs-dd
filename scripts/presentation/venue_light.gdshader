shader_type canvas_item;
// Grade the original pixel painting in place. COLOR includes Godot's texture
// sample. No screen grab, extra samples, TIME, warp or new silhouettes.
uniform int venue;
uniform float elapsed;

void fragment() {
	vec3 ink = COLOR.rgb;
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	float lum = dot(ink, vec3(.24, .64, .12));
	float key = smoothstep(.48, .91, lum);
	float lamps = smoothstep(.075, .39, ink.r - ink.b) * smoothstep(.43, .92, ink.r);
	float sides = smoothstep(.26, .50, abs(UV.x - .5));
	// Soften fine detail behind the fighters, retaining the painted lip at y=277.
	float depth = smoothstep(85., 220., p.y) * (1. - smoothstep(260., 277., p.y));
	float dark = (1. - smoothstep(0., 87., p.y)) * .14 + sides * .085;
	vec3 rgb = ink * (1. - dark);
	vec3 glow = vec3(0.);
	float t = elapsed;
	if (venue == 0) {
		// Rooftop. Breathing amber lettering, shutters and the sunset reflected in the river.
		float current = sin(3.1*t - p.x*.031);
		float water = smoothstep(226., 252., p.y) * (1. - smoothstep(268., 277., p.y));
		float ripple = water * sin(p.y*1.72 + current + 3.7*t);
		rgb *= vec3(1.01, .96, 1.02);
		glow = vec3(1., .64, .24) * lamps * (.045 + .036*current + .09*ripple);
	} else if (venue == 1) {
		// One source per painted lantern column. The wet street reads the
		// same light from its column, broken up only on the warm paving pixels.
		float candle = sin(3.5*t + floor(p.x*.035)) + .38*sin(7.7*t + p.x*.03);
		float wet = smoothstep(204., 252., p.y) * (1. - smoothstep(273., 288., p.y));
		float broken = sin(p.y*2.31 + p.x*.055 + candle + 2.15*t);
		rgb *= vec3(.94, .985, 1.04);
		glow = vec3(1., .57, .21) * lamps * (.105 + .042*candle + .15*wet*broken);
	} else if (venue == 2) {
		// The existing violet lightning and the shards carry the same slow pulse.
		float glass = smoothstep(.10, .32, ink.b - ink.g) * smoothstep(.32, .85, lum);
		float wave = .5 + .5*sin(2.6*t + p.y*.038 - p.x*.018);
		rgb *= vec3(.96, .96, 1.04);
		glow = vec3(.71, .52, 1.) * glass * (.035 + .115*wave*wave)
				+ vec3(1., .65, .24) * lamps * (.095 - .04*wave);
	} else if (venue == 3) {
		// Cool cloud edges, warm lanterns. Preserve the full moon's crater detail.
		float mist = smoothstep(.07, .29, ink.b - ink.r) * smoothstep(.16, .46, lum) * (1. - key);
		float drift = sin(1.07*t + p.x*.023 - p.y*.036);
		rgb *= vec3(.975, 1., 1.025);
		glow = vec3(.40, .70, 1.) * mist * (.028 + .026*drift)
				+ vec3(1., .64, .25) * lamps * (.12 + .064*sin(t*3.8 + p.x*.023));
	} else if (venue == 4) {
		// The separate altar stream pass handles the falling water. Only the
		// lake and the existing bands of sunlight in the mist catch this light.
		float pool = smoothstep(236., 246., p.y) * (1. - smoothstep(270., 276., p.y));
		float water = smoothstep(.03, .19, ink.g - ink.r) * smoothstep(.4, .86, lum);
		float glint = sin(p.y*1.93 + 4.2*t + 1.6*sin(p.x*.043 + 1.37*t));
		float sun = sin(.83*t + p.x*.037 - p.y*.022);
		rgb *= vec3(.943, .98, 1.);
		glow = vec3(.61, .97, 1.) * water * pool * (.048 + .137*glint)
				+ vec3(1., .94, .68) * key * (.028 + .024*sun);
	} else {
		// Terminal. A travelling current in the jade conduits, astrolabe and aurora.
		float jade = smoothstep(.12, .41, min(ink.g, ink.b) - ink.r) * smoothstep(.53, .87, ink.g);
		float pulse = .5 + .5*sin(2.45*t - p.x*.028 + p.y*.012);
		rgb *= vec3(.985, .977, 1.01);
		glow = vec3(.43, 1., .9) * jade * (.035 + .19*pulse*pulse)
				+ vec3(1., .69, .3) * lamps * .065;
	}
	rgb = mix(rgb, vec3(.105, .113, .234), depth * (.12 + .065*key));
	COLOR.rgb = rgb + glow;
}
