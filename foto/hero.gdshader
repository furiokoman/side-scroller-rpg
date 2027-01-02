shader_type canvas_item;
// Gives the rendered player other clothes: blue = coat, red = scarf, brown
// near the head = hair. a = how much of the new colour.
uniform vec4 coat : source_color = vec4(0.0);
uniform vec4 scarf : source_color = vec4(0.0);
uniform vec4 hair : source_color = vec4(0.0);
uniform vec4 night : source_color = vec4(0.0);   // the half turned away
uniform vec2 head = vec2(0.0, -76.0);
varying vec2 at;
varying vec4 tone;

void vertex() {
	at = VERTEX;
	tone = COLOR;
}

vec3 tint(vec3 c, vec4 to, float mid) {
	float l = dot(c, vec3(0.3, 0.55, 0.15)) / mid;
	return mix(c, to.rgb * l + vec3(max(l - 1.6, 0.0) * 0.15), to.a);
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = t.rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float red = smoothstep(1.7, 2.3, c.r / max(c.g, 0.01)) * smoothstep(0.35, 0.55, sat) * step(c.b, c.r);
	float blue = smoothstep(1.02, 1.25, c.b / max(c.r, 0.01)) * step(c.g * 0.96, c.b);
	float near = 1.0 - smoothstep(15.0, 21.0, distance(at, head + vec2(-2.0, -3.0)));
	float brown = near * smoothstep(0.24, 0.36, sat) * (1.0 - smoothstep(0.44, 0.56, mx)) * step(c.b, c.r);
	c = mix(c, tint(c, hair, 0.22), brown);
	c = mix(c, tint(c, scarf, 0.33), red * (1.0 - brown));
	c = mix(c, tint(c, coat, 0.24), blue);
	c = mix(c, night.rgb, night.a * (1.0 - smoothstep(-3.0, 2.0, at.x)));
	COLOR = vec4(c, t.a) * tone;      // (COLOR holds the picture already)
}
