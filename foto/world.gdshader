shader_type canvas_item;
// Gives the painted shapes of the world the surface of photos. MeshBrush sends
// UV.x < 0 for plain shapes; everything else is a picture of the region's atlas.
uniform sampler2D details : repeat_enable, filter_linear_mipmap;
uniform vec4 brown = vec4(0.0, 1.0, 0.0, 0.0);   // what brown stands for here
uniform float force = 0.0;                       // 1 = shapes drawn without MeshBrush
varying vec2 at;
varying vec4 tone;
varying flat vec2 pic;

void vertex() {
	at = VERTEX;
	tone = COLOR;
	pic = UV;
}

void fragment() {
	if (UV.x < -0.6 && UV.x > -0.8) {
		// Cloth: long fibres downwards, stains.
		float fibre = texture(details, vec2(at.y / 1500.0, at.x / 330.0)).g;
		float stain = texture(details, at / 1700.0 + 0.2).r;
		COLOR = vec4(tone.rgb * (0.62 + fibre * 0.55) * (0.72 + stain * 0.6), tone.a);
	} else if (UV.x < -0.5 || force > 0.5) {
		vec3 c = tone.rgb;
		float mx = max(c.r, max(c.g, c.b));
		float mn = min(c.r, min(c.g, c.b));
		float sat = (mx - mn) / max(mx, 0.001);
		float warm = smoothstep(0.02, 0.1, (c.r - c.b) / max(mx, 0.001) - 0.12) * step(c.g, c.r * 1.02);
		float green = smoothstep(0.0, 0.12, (c.g - max(c.r, c.b)) / max(mx, 0.001));
		vec4 w = mix(vec4(1.0, 0.0, 0.0, 0.0), brown, warm);
		w = mix(w, vec4(0.0, 0.0, 0.0, 1.0), green);
		float solid = smoothstep(0.55, 0.9, tone.a) * (1.0 - smoothstep(0.72, 0.95, mx) * (0.4 + 0.6 * sat));
		solid *= 1.0 - smoothstep(2.0, 3.0, min(c.g, c.b) / max(c.r, 0.02)) * smoothstep(0.1, 0.2, mx);   // teal = water
		float fine = dot(texture(details, at / 430.0), w);
		float dirt = texture(details, at / 2900.0 + 0.37).r;
		c *= mix(1.0, fine * 2.0, solid * 0.9) * mix(1.0, 0.45 + dirt * 1.1, solid * 0.75);
		COLOR = vec4(c, tone.a);
	} else if (UV.x < 0.0) {
		COLOR = tone;
	}
}
