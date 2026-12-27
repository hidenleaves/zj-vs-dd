shader_type canvas_item;
#include "res://scripts/presentation/thread.gdshaderinc"

// Artwork only. Typography and the painted border are different draw items.
void fragment() {
	if (costume > 0 && COLOR.a > .01) {
		vec3 original = COLOR.rgb;
		vec3 dyed = weave(original, UV.y, true);
		// The forehead and topknot are higher in the cropped entrance art.
		float mask = costume == 1 ? 1. : .12+.88*smoothstep(.14,.35,UV.y);
		COLOR.rgb = mix(original,dyed,mask);
	}
}
