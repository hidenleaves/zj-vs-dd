shader_type canvas_item;
render_mode unshaded;

uniform vec4 upper_color : source_color = vec4(0.025, 0.040, 0.078, 1.0);
uniform vec4 lower_color : source_color = vec4(0.070, 0.055, 0.105, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.075, 0.225, 0.260, 1.0);
uniform vec4 warm_color : source_color = vec4(0.930, 0.665, 0.360, 1.0);

float hash21(vec2 point) {
	point = fract(point * vec2(123.34, 456.21));
	point += dot(point, point + 45.32);
	return fract(point.x * point.y);
}

void fragment() {
	vec2 uv = UV;
	float vertical = smoothstep(0.02, 0.96, uv.y);
	vec3 color = mix(upper_color.rgb, lower_color.rgb, vertical);

	float horizon = exp(-42.0 * abs(uv.y - 0.56));
	color += horizon_color.rgb * horizon * 0.08;

	float centre_aura = exp(-8.0 * distance(uv, vec2(0.5, 0.49)));
	color += warm_color.rgb * centre_aura * 0.035;

	vec2 grid_uv = uv * vec2(44.0, 26.0);
	vec2 grid_distance = abs(fract(grid_uv) - 0.5);
	float grid = max(
		1.0 - smoothstep(0.475, 0.5, grid_distance.x),
		1.0 - smoothstep(0.475, 0.5, grid_distance.y)
	);
	float grid_fade = smoothstep(0.20, 0.90, uv.y) * (1.0 - smoothstep(0.94, 1.0, uv.y));
	color += vec3(0.13, 0.20, 0.24) * grid * grid_fade * 0.035;

	vec2 star_cell = floor(uv * vec2(180.0, 96.0));
	float star_noise = hash21(star_cell);
	float star = step(0.9935, star_noise) * (0.25 + 0.75 * hash21(star_cell + 3.7));
	float star_fade = smoothstep(0.0, 0.36, uv.y) * (1.0 - smoothstep(0.72, 1.0, uv.y));
	color += mix(vec3(0.62, 0.85, 1.0), warm_color.rgb, hash21(star_cell + 7.1)) * star * star_fade * 0.52;

	float scanline = 0.5 + 0.5 * sin(uv.y * 360.0);
	color -= scanline * 0.004;

	float vignette = smoothstep(0.92, 0.28, distance(uv, vec2(0.5, 0.48)));
	color *= mix(0.58, 1.0, vignette);

	COLOR = vec4(color, 1.0);
}
