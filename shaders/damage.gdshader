shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// COLOR.r выбирает деталь: 0 — хвост, 0.5 — ядро снаряда, 1 — попадание.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.29 + noise(p * 4.3 - 3.1) * 0.16;
}

// От тёмно-багрового через алый к раскалённому белому.
vec3 heat(float h) {
	vec3 color = mix(vec3(0.20, 0.0, 0.03), vec3(0.95, 0.06, 0.12), smoothstep(0.0, 0.42, h));
	color = mix(color, vec3(1.0, 0.47, 0.20), smoothstep(0.42, 0.72, h));
	return mix(color, vec3(1.0, 0.96, 0.86), smoothstep(0.72, 1.0, h));
}

vec4 trail(vec2 uv, float power) {
	float x = uv.x;
	float y = abs(uv.y - 0.5) * 2.0;
	float flame = fbm(vec2(x * 5.0 - TIME * 7.0, uv.y * 3.4));
	float width = mix(0.62, 0.10, x) * (0.70 + 0.75 * flame);
	float body = 1.0 - smoothstep(width * 0.35, width, y);
	body *= 1.0 - smoothstep(0.30 + 0.55 * flame, 0.62 + 0.55 * flame, x);
	float value = body * (1.12 - x * 0.95) * (0.70 + 0.5 * flame);
	float alpha = clamp(body * 1.25, 0.0, 1.0) * power;
	return vec4(heat(value) * alpha, alpha * 0.72);
}

vec4 head(vec2 p) {
	float r = length(p);
	float angle = atan(p.y, p.x);
	float edge = 0.42 + 0.17 * (noise(vec2(cos(angle), sin(angle)) * 2.3 + TIME * 5.0) - 0.5);
	float body = 1.0 - smoothstep(edge * 0.75, edge, r);
	float value = 1.15 - r * 1.55;
	float glow = pow(max(0.0, 1.0 - r), 3.0) * 0.75;
	return vec4(heat(value) * body + vec3(1.0, 0.13, 0.14) * glow, body);
}

vec4 blast(vec2 p, float t, float seed) {
	float r = length(p);
	float angle = atan(p.y, p.x);
	vec2 around = vec2(cos(angle), sin(angle));
	float open = 1.0 - pow(1.0 - t, 3.0);

	// Рваные клочья огня расширяются и выгорают изнутри.
	float cloud = fbm(p * 3.4 / (0.45 + open * 0.6) + seed * 40.0 - p * t);
	float size = 0.16 + 0.44 * open;
	float body = 1.0 - smoothstep(size * 0.55, size, r + (cloud - 0.5) * 0.34);
	float burn = smoothstep(t * 1.25 - 0.22, t * 1.25 + 0.05, cloud);
	float fire = body * burn;
	float value = (1.12 - t * 1.15) * (0.62 + 0.7 * cloud) - r * 0.35;

	// Длинные лучи видны только в первый момент.
	float ray = pow(noise(around * 5.2 + seed * 19.0), 3.0) * 2.4;
	float spikes = ray * exp(-r * 3.4) * (1.0 - smoothstep(0.05, 0.42, t));
	float flash = exp(-r * r * 17.0) * (1.0 - smoothstep(0.0, 0.26, t)) * 1.6;

	float wobble = (noise(around * 3.0 + seed * 11.0) - 0.5) * 0.05;
	float ring_radius = 0.12 + 0.78 * open;
	float thickness = mix(0.075, 0.012, open);
	float ring = exp(-pow((r + wobble - ring_radius) / thickness, 2.0)) * pow(1.0 - t, 1.5);

	vec3 light = heat(value) * fire;
	light += vec3(1.0, 0.45, 0.27) * spikes + vec3(1.0, 0.92, 0.80) * flash;
	light += mix(vec3(1.0, 0.85, 0.7), vec3(1.0, 0.10, 0.18), smoothstep(0.0, 0.5, t)) * ring;
	float border = 1.0 - smoothstep(0.86, 1.0, r);
	return vec4(light, clamp(fire * 0.85 + ring * 0.25, 0.0, 1.0)) * border;
}

void fragment() {
	vec4 data = COLOR;
	vec2 p = UV * 2.0 - 1.0;
	if (data.r < 0.25) { COLOR = trail(UV, data.a); }
	else if (data.r < 0.75) { COLOR = head(p); }
	else { COLOR = blast(p, data.g, data.b); }
}
