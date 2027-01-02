shader_type canvas_item;
// Leerenschnitt: a tear in the air. The world behind it bends, the edge burns
// violet, inside it is dark with a few far lights.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float dir = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;          // x along the flight, y along the tear
	p.x *= dir;
	float n1 = texture(noise, vec2(p.y * 0.35 + seed, TIME * 0.25)).r - 0.5;
	float n2 = texture(noise, vec2(p.y * 1.3 - TIME * 0.5, seed + p.x * 0.3)).r - 0.5;
	float n3 = texture(noise, vec2(p.x * 0.5 + TIME * 1.3, p.y * 0.55 + seed)).r;
	float body = max(0.0, 1.0 - p.y * p.y);
	float bend = 0.28 - 0.42 * p.y * p.y;              // leads in the middle
	float x = p.x - bend - n1 * 0.3 - n2 * 0.12;
	float half_w = 0.13 * pow(body, 0.8) + 0.004;
	float d = abs(x) - half_w;
	float inside = smoothstep(0.02, -0.02, d) * step(0.001, body);
	float rim = exp(-abs(d) * 26.0) * smoothstep(0.0, 0.25, body);
	float halo = exp(-max(d, 0.0) * 6.0) * smoothstep(0.0, 0.5, body);
	// torn streaks of light trailing behind
	float tail = smoothstep(-0.95, 0.1, p.x) * step(x, 0.0) * smoothstep(0.52, 0.9, n3) * pow(body, 1.5) * exp(x * 1.6);
	vec2 push = vec2(-dir * sign(x) * 0.02, n2 * 0.02) * halo * fade;
	vec3 back = texture(screen, SCREEN_UV + push).rgb;
	float stars = smoothstep(0.80, 0.95, texture(noise, p * vec2(1.3, 2.1) + vec2(seed, TIME * 0.05)).r);
	vec3 void_c = vec3(0.015, 0.005, 0.04) + vec3(0.5, 0.35, 1.0) * stars * 0.7;
	vec3 c = mix(back, void_c, inside * fade);
	c += (vec3(1.0, 0.86, 1.0) * rim * rim * 1.5 + vec3(0.55, 0.22, 1.0) * rim * 1.1 + vec3(0.30, 0.10, 0.75) * halo * 0.55 + vec3(0.62, 0.38, 1.0) * tail * 0.8) * fade;
	float edge = smoothstep(1.0, 0.8, abs(p.x)) * smoothstep(1.0, 0.92, abs(p.y));
	COLOR = vec4(c, edge);
}
