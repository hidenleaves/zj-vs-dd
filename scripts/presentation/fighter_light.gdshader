shader_type canvas_item;
#include "res://scripts/presentation/thread.gdshaderinc"

// Only the two fighter quads opt in. Everything else on the immediate-mode
// arena canvas (including the weapon and lettering passes) uses normal UVs.
uniform vec4 cell_a;
uniform vec4 cell_b;
uniform vec4 pose_a; // world units / source pixel, key light side, pressure
uniform vec4 pose_b;
uniform vec2 floor_a;
uniform vec2 floor_b;
uniform vec4 key_light : source_color;
uniform vec4 fill_light : source_color;
varying vec4 crop;
uniform sampler2D trial_img : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D trial_alt : source_color,filter_linear_mipmap,repeat_disable;
uniform bool trial_a;
uniform bool trial_b;
varying float handink;
varying vec4 pose;
varying float layer;
varying vec4 tint;
varying vec2 cell_uv;
varying vec2 ledge;

void vertex() {
	handink=0.; layer = 0.;
	tint = COLOR;
	cell_uv = UV;
	crop = vec4(0.);
	pose = vec4(0.);
	ledge = vec2(0.);
	if (UV.x < -6. && UV.y < -6.) {
		bool second = UV.x < -12.;
		layer = floor(-UV.y * .125 + .5);
		cell_uv = UV + vec2(second ? 16. : 8., layer * 8.);
		crop = second ? cell_b : cell_a;
		handink=(second?trial_b:trial_a)?(second?2.:1.):0.;
		pose = second ? pose_b : pose_a;
		vec2 bounds = second ? floor_b : floor_a;
		ledge = vec2(VERTEX.x-bounds.x, bounds.y-VERTEX.x);
		UV = crop.xy + cell_uv * crop.zw;
	}
}

// Native sheets can occupy two or three screen pixels per texel. Resolve
// just the corners of continuous diagonals, keeping single-pixel marks intact.
float difference(vec4 a, vec4 b) {
	vec3 delta = abs(a.rgb * a.a - b.rgb * b.a);
	return max(abs(a.a-b.a),max(delta.r,max(delta.g,delta.b)));
}

vec4 ink_corner(vec4 base, vec4 a, vec4 b, vec4 x, vec4 y, vec2 part) {
	float cross_x = difference(a,x);
	float cross_y = difference(b,y);
	float edge = smoothstep(.16,.49,min(cross_x,cross_y));
	edge *= 1. - smoothstep(.045,.18,difference(a,b));
	edge *= smoothstep(.23,.53,abs(part.x)+abs(part.y));
	// Keep the outer silhouette and single-pixel eyes on the original grid.
	edge *= min(base.a,min(a.a,b.a));
	vec3 detail = base.rgb - (a.rgb+b.rgb+x.rgb+y.rgb)*.25;
	base.rgb += clamp(detail*.22,vec3(-.042),vec3(.042)) * min(min(a.a,b.a),min(x.a,y.a));
	base.rgb = mix(base.rgb,(a.rgb+b.rgb)*.5,edge*.84);
	return base;
}

void fragment() {
	if (layer > .5) {
		vec2 lo = crop.xy + TEXTURE_PIXEL_SIZE * .5;
		vec2 hi = crop.xy + crop.zw - TEXTURE_PIXEL_SIZE * .5;
		vec2 stride = TEXTURE_PIXEL_SIZE * max(vec2(1.), .8 / pose.xy);
		if (layer < 1.5) {
			if(handink>.5){COLOR=(handink>1.5?texture(trial_alt,UV):texture(trial_img,UV))*tint;}
			if (pose.x > .96) {
				vec2 part = fract(UV / TEXTURE_PIXEL_SIZE) - .5;
				vec2 tap = mix(-TEXTURE_PIXEL_SIZE,TEXTURE_PIXEL_SIZE,step(vec2(0.),part));
				vec4 a = texture(TEXTURE,clamp(UV+vec2(tap.x,0.),lo,hi));
				vec4 b = texture(TEXTURE,clamp(UV+vec2(0.,tap.y),lo,hi));
				vec4 x = texture(TEXTURE,clamp(UV-vec2(tap.x,0.),lo,hi));
				vec4 y = texture(TEXTURE,clamp(UV-vec2(0.,tap.y),lo,hi));
				COLOR = ink_corner(texture(TEXTURE,UV),a,b,x,y,part) * tint;
			}
			// Sample the actual ink edge, in source pixels. Never cross a cell seam.
			vec2 toward = stride * vec2(pose.z, -.65);
			float light = texture(TEXTURE,clamp(UV+toward,lo,hi)).a;
			float under = texture(TEXTURE,clamp(UV-toward,lo,hi)).a;
			float sky = texture(TEXTURE,clamp(UV-vec2(0.,stride.y),lo,hi)).a;
			vec3 rgb = COLOR.rgb;
			if (costume>0) rgb=weave(rgb,cell_uv.y,true);
			float value = dot(rgb,vec3(.24,.64,.12));
			float crown = 1. - smoothstep(.18,.92,cell_uv.y);
			float rim = max(1.-light,(1.-sky)*.7);
			float bounce = (1.-under) * (1.-rim);
			// Tone the shadows, keep highlights and cloth hue intact.
			rgb += (rgb - vec3(value)) * .056;
			rgb += fill_light.rgb * (.042 + .022 * (1.-crown)) * (1.-value);
			rgb += key_light.rgb * crown * value * .066;
			rgb += (1.-value) * (key_light.rgb * rim * (.155+.24*crown)
					+ fill_light.rgb * bounce * .2);
			rgb += pose.w * key_light.rgb * (rim * .26 + .042);
			COLOR.rgb = rgb;
		} else if (layer < 2.5) {
			// Projected silhouettes. The five taps soften contact as feet lift.
			vec2 dx = vec2(stride.x*1.8, 0.);
			vec2 dy = vec2(0., stride.y*3.);
			float shade = texture(TEXTURE, UV).a * .4;
			shade += .15 * (texture(TEXTURE, clamp(UV-dx,lo,hi)).a +
					texture(TEXTURE, clamp(UV+dx,lo,hi)).a +
					texture(TEXTURE, clamp(UV-dy,lo,hi)).a +
					texture(TEXTURE, clamp(UV+dy,lo,hi)).a);
			float support = smoothstep(0., 4., min(ledge.x,ledge.y));
			COLOR = vec4(vec3(.018,.019,.06) + fill_light.rgb*.035,shade*tint.a*support);
		} else {
			vec3 echo = mix(fill_light.rgb, key_light.rgb, cell_uv.y);
			COLOR.rgb = mix(echo, COLOR.rgb, .32);
			if (costume>0) COLOR.rgb=weave(COLOR.rgb,cell_uv.y,true);
		}
	} else if (costume>0 && COLOR.a>.01) {
		COLOR.rgb=weave(COLOR.rgb,UV.y,false);
	}
}
