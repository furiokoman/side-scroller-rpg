shader_type canvas_item;
// Color blind help (Settings.color_filter): works out which part of a color
// the player can't see and moves it into colors they can ("daltonization").
// Simulation matrices: Machado, Oliveira, Fernandes 2009, full severity.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform int kind = 0;   // 1 protan (red), 2 deutan (green), 3 tritan (blue)

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

void fragment() {
	vec3 c = to_linear(texture(screen, SCREEN_UV).rgb);
	vec3 seen = c;
	if (kind == 1) {
		seen = vec3(dot(c, vec3(0.152286, 1.052583, -0.204868)),
				dot(c, vec3(0.114503, 0.786281, 0.099216)),
				dot(c, vec3(-0.003882, -0.048116, 1.051998)));
	} else if (kind == 2) {
		seen = vec3(dot(c, vec3(0.367322, 0.860646, -0.227968)),
				dot(c, vec3(0.280085, 0.672501, 0.047413)),
				dot(c, vec3(-0.011820, 0.042940, 0.968881)));
	} else if (kind == 3) {
		seen = vec3(dot(c, vec3(1.255528, -0.076749, -0.178779)),
				dot(c, vec3(-0.078411, 0.930809, 0.147602)),
				dot(c, vec3(0.004733, 0.691367, 0.303900)));
	}
	vec3 lost = c - seen;
	if (kind == 3) {
		c += vec3(0.7 * lost.b, 0.7 * lost.b, 0.0);
	} else {
		c += vec3(0.0, 0.7 * lost.r, 0.7 * lost.r);
	}
	COLOR = vec4(to_srgb(clamp(c, 0.0, 1.0)), 1.0);
}
