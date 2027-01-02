shader_type canvas_item;
render_mode blend_premul_alpha;
// Light, fire and water of the skills. COLOR: tint, its alpha = strength.
// mode 0 beam   UV.x along it (in half heights), UV.y -1..1 across
//      1 whirl  UV -1..1 around its middle
//      2 orb    the same
//      3 fire   UV.x -1..1 (+ 4 * n: another pattern), UV.y 0 ground .. 1 top
//      4 wave   UV.x -1 back .. 1 front, UV.y 0 ground .. 1 top
//      5 ring   UV -1..1, UV goes with the size, so the line stays thin
//      6 tear   UV.x along the flight, UV.y along the tear
uniform int mode = 0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float n(vec2 p) {
	return texture(noise, p).r;
}

void fragment() {
	vec3 c = tint.rgb;
	float k = tint.a;
	vec3 light = vec3(0.0);
	float solid = 0.0;
	if (mode == 0) {
		float wob = (n(vec2(UV.x * 0.05 - TIME * 1.3, 0.3)) - 0.5) * 0.3;
		float y = abs(UV.y * 2.1 + wob);
		float s1 = n(vec2(UV.x * 0.035 - TIME * 1.9, UV.y * 0.55));
		float s2 = n(vec2(UV.x * 0.11 - TIME * 3.1, UV.y * 1.1 + 0.4));
		float body = smoothstep(1.06 + (s2 - 0.5) * 0.5, 0.55, y);
		float core = smoothstep(0.62, 0.08, y + (s1 - 0.5) * 0.45);
		float halo = exp(-max(y - 0.5, 0.0) * 2.2) * smoothstep(2.1, 1.2, y);
		float start = smoothstep(-0.2, 0.6, UV.x);
		light = (c * halo * 0.55 + c * body * (0.55 + s1 * 0.8) + vec3(1.0, 0.97, 0.9) * core * 1.1 + mix(c, vec3(1.0), 0.5) * smoothstep(0.62, 0.95, s2) * halo * 0.9) * start;
		solid = max(body, core) * 0.75 * start;
	} else if (mode == 1) {
		float r = length(UV);
		float a = atan(UV.y, UV.x);
		float turn = a + log(r + 0.05) * 2.6 + TIME * 11.0;
		float warp = n(UV * 0.35 + vec2(TIME * 0.4, -TIME * 0.3)) - 0.5;
		float arms = 0.5 + 0.5 * sin(turn * 4.0 + warp * 5.0);
		float fine = n(vec2(turn * 0.318, r * 0.9 - TIME * 0.6));
		float disc = smoothstep(0.80, 0.66, r + warp * 0.10);
		float eye = smoothstep(0.24, 0.13, r);
		float rim = exp(-abs(r - 0.70 - warp * 0.08) * 16.0);
		float foam = smoothstep(0.55, 1.0, arms * (0.55 + fine * 0.9)) * disc;
		float lit = 0.75 + 0.45 * dot(normalize(UV + 0.0001), vec2(-0.45, -0.75));
		vec3 deep = c * 0.16;
		light = mix(deep, c * (0.45 + arms * 0.5), 0.35 + 0.5 * arms) * disc * lit;
		light += mix(c, vec3(1.0), 0.72) * foam * 0.95 * lit;
		light = mix(light, c * 0.04, eye * disc);
		light += mix(c, vec3(1.0), 0.45) * rim * 0.85 + c * exp(-abs(r - 0.22) * 30.0) * 0.8;
		light += c * exp(-max(r - 0.66, 0.0) * 6.5) * smoothstep(1.0, 0.72, r) * 0.55;
		solid = disc * 0.96;
	} else if (mode == 2) {
		float r = length(UV);
		float a = atan(UV.y, UV.x);
		float f = n(vec2(a * 0.318 + TIME * 0.21, r * 0.6 - TIME * 1.1));
		float g = n(UV * 0.5 + vec2(-TIME * 0.5, TIME * 0.37));
		float body = smoothstep(0.55 + (f - 0.5) * 0.24, 0.30, r);
		float core = smoothstep(0.34, 0.06, r + (g - 0.5) * 0.18);
		light = c * body * (0.65 + g * 0.8) + vec3(1.0, 0.97, 0.92) * core + c * pow(max(0.0, 1.0 - r), 2.2) * 0.8;
		light += mix(c, vec3(1.0), 0.4) * smoothstep(0.66, 0.9, f) * smoothstep(0.95, 0.4, r) * smoothstep(0.2, 0.5, r) * 0.8;
		solid = body * 0.7;
	} else if (mode == 3) {
		float part = floor((UV.x + 2.0) / 4.0);
		float x = UV.x - part * 4.0;
		float h = UV.y;
		float a = n(vec2(x * 0.28 + part * 0.37, h * 0.30 + TIME * 0.9));
		float b = n(vec2(x * 0.62 - part * 0.21, h * 0.55 + TIME * 1.6));
		float shape = (1.0 - x * x) * 1.15 - h * 1.05 + (a - 0.5) * 1.5 * (0.35 + h) + (b - 0.5) * 0.7 * h;
		shape *= smoothstep(1.0, 0.75, h) * smoothstep(0.0, 0.03, h + 0.02);
		float hot = smoothstep(0.02, 0.5, shape);
		light = c * smoothstep(0.0, 0.22, shape) * 0.95 + vec3(1.0, 0.75, 0.35) * hot * 0.7 + vec3(1.0, 0.9, 0.7) * smoothstep(0.5, 0.95, shape) * 0.7;
		light += c * exp(-length(vec2(x * 0.9, h - 0.2)) * 2.6) * 0.25 * smoothstep(1.0, 0.6, abs(x)) * smoothstep(1.0, 0.5, h);
		solid = hot * 0.45;
	} else if (mode == 4) {
		float w1 = n(vec2(UV.x * 0.30 - TIME * 0.35, UV.y * 0.40 + TIME * 0.22));
		float w2 = n(vec2(UV.x * 0.85 - TIME * 0.8, UV.y * 1.1 + TIME * 0.5));
		float back = clamp((UV.x + 1.0) * 0.62, 0.0, 1.0);
		float top = pow(back, 1.7) * 0.95 + 0.03 + (w1 - 0.5) * 0.10;
		float front = 0.55 + 0.42 * pow(UV.y, 3.0) - 0.30 * sin(UV.y * 3.0) * 0.6 + (w2 - 0.5) * 0.08;
		float in_w = smoothstep(0.0, 0.03, top - UV.y) * smoothstep(0.0, 0.05, front - UV.x);
		float crest = smoothstep(0.16, 0.0, top - UV.y) * in_w + smoothstep(0.14, 0.0, front - UV.x) * in_w * smoothstep(0.25, 0.7, UV.y);
		float veins = smoothstep(0.50, 0.72, w2) * 0.55 + smoothstep(0.55, 0.8, w1) * 0.4;
		light = (mix(c * 0.16, c * 0.85, UV.y * 0.8 + w1 * 0.3) + vec3(0.75, 0.92, 1.0) * veins * (0.25 + UV.y * 0.5)) * in_w + vec3(0.92, 0.98, 1.0) * clamp(crest * (0.55 + w2 * 0.9), 0.0, 1.2);
		float spray = smoothstep(0.70, 0.86, n(UV * vec2(0.9, 1.3) + vec2(-TIME * 1.1, TIME * 0.3))) * smoothstep(0.30, 0.0, abs(UV.y - top)) * smoothstep(0.2, 0.9, back) * smoothstep(1.0, 0.8, abs(UV.x));
		light += vec3(0.85, 0.95, 1.0) * spray * 0.7;
		solid = in_w * 0.86;
	} else if (mode == 5) {
		float r = length(UV);
		float a = atan(UV.y, UV.x);
		float f = n(vec2(a * 0.955, r * 0.35 - TIME * 0.7));
		float d = r - 0.86 - (f - 0.5) * 0.07;
		light = mix(c, vec3(1.0), 0.45) * exp(-abs(d) * 34.0) + c * exp(-max(-d, 0.0) * 5.0) * step(d, 0.0) * 0.42 * (0.4 + f) + c * exp(-max(d, 0.0) * 22.0) * 0.4;
		light *= smoothstep(1.0, 0.95, r);
	} else {
		float n1 = n(vec2(UV.y * 0.35, TIME * 0.25)) - 0.5;
		float n2 = n(vec2(UV.y * 1.3 - TIME * 0.5, UV.x * 0.3)) - 0.5;
		float n3 = n(vec2(UV.x * 0.5 + TIME * 1.3, UV.y * 0.55));
		float body = max(0.0, 1.0 - UV.y * UV.y);
		float x = UV.x - (0.28 - 0.42 * UV.y * UV.y) - n1 * 0.3 - n2 * 0.12;
		float d = abs(x) - 0.11 * pow(body, 0.8);
		float inside = smoothstep(0.02, -0.02, d) * step(0.001, body);
		float rim = exp(-abs(d) * 24.0) * smoothstep(0.0, 0.25, body);
		float halo = exp(-max(d, 0.0) * 6.0) * smoothstep(0.0, 0.5, body);
		float tail = smoothstep(-0.95, 0.1, UV.x) * step(x, 0.0) * smoothstep(0.52, 0.9, n3) * pow(body, 1.5) * exp(x * 1.6);
		light = mix(c, vec3(1.0), 0.6) * rim * 1.3 + c * halo * 0.5 + mix(c, vec3(1.0), 0.2) * tail * 0.8 + vec3(0.02, 0.0, 0.03) * inside;
		light *= smoothstep(1.0, 0.8, abs(UV.x)) * smoothstep(1.0, 0.92, abs(UV.y));
		solid = inside * 0.95;
	}
	float m = max(light.r, max(light.g, light.b));       // too bright turns white, not another color
	light = mix(light / max(m, 1.0), vec3(1.0), clamp((m - 1.05) * 0.42, 0.0, 0.92));
	COLOR = vec4(light * k, clamp(solid * k, 0.0, 1.0));
}
