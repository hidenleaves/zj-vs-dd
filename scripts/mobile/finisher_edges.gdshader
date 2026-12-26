shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D picture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 inset;
void fragment() {
	// Feather into a defocused continuation of this frame. Keep even
	// coarse mip samples away from the gameplay pixels outside the frame.
	bool sides = inset.x > inset.y;
	float margin = max(inset.x,inset.y);
	float d = abs((sides ? SCREEN_UV.x : SCREEN_UV.y)-.5) - .5 + margin;
	float inside = min(margin*.5,.065);
	float mix_in = smoothstep(-inside,0.,d);
	float depth = smoothstep(-inside,.15,d);
	float radius = clamp((.001+.026*depth)/max(SCREEN_PIXEL_SIZE.x,SCREEN_PIXEL_SIZE.y),1.,36.);
	vec2 pad = min(vec2(.499),inset+SCREEN_PIXEL_SIZE*(7.*radius+4.));
	vec2 at = clamp(.5+(SCREEN_UV-.5)*(1.-depth*.10),pad,1.-pad);
	vec3 wash = textureLod(picture,at,log2(radius)).rgb;
	vec2 inner = min(vec2(.499),inset+5.*SCREEN_PIXEL_SIZE);
	vec3 base = textureLod(picture,clamp(SCREEN_UV,inner,1.-inner),0.).rgb;
	COLOR = vec4(mix(base,wash*(1.-.54*depth),mix_in),1.);
}
