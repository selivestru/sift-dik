shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// COLOR.r*10 — деталь: 0 снежок, 1 снежная пыль, 2 брызги, 3 налипший снег, 4 волна удара, 5 след удара, 6 волна по всему полю.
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

vec4 cover(vec3 color, float alpha) {
	alpha = clamp(alpha, 0.0, 1.0);
	return vec4(color * alpha, alpha);
}

// Комок крутится, а свет остаётся сверху слева.
vec4 ball(vec2 p, float spin) {
	float a = spin * 6.28318;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	float lumps = fbm(q * 3.2 + 11.0);
	float edge = 0.76 + (lumps - 0.5) * 0.30;
	float r = length(p);
	float body = 1.0 - smoothstep(edge - 0.07, edge, r);
	float light = 0.62 - dot(p, vec2(0.38, 0.50)) + (lumps - 0.5) * 0.85;
	vec3 snow = mix(vec3(0.47, 0.60, 0.80), vec3(1.0), smoothstep(0.15, 0.85, light));
	return cover(snow, body) + vec4(vec3(0.55, 0.75, 1.0) * 0.16 * max(0.0, 1.0 - r) * (1.0 - body), 0.0);
}

vec4 puff(vec2 p, float t, float seed) {
	float cloud = fbm(p * 2.2 + seed * 37.0);
	float r = length(p);
	float body = 1.0 - smoothstep(0.25, 0.95, r + (cloud - 0.5) * 0.7);
	return cover(vec3(0.87, 0.94, 1.0), body * (1.0 - t) * 0.62);
}

vec4 splash(vec2 p, float t, float seed) {
	float r = length(p);
	vec2 around = p / max(r, 0.001);
	float open = 1.0 - pow(1.0 - t, 3.0);
	// Неровные струи разлетающегося снега и облако пыли за ними.
	float jets = noise(around * 4.5 + seed * 23.0);
	float reach = 0.16 + open * (0.30 + 0.62 * jets * jets);
	float grain = fbm(p * 7.0 - around * open * 2.0 + seed * 31.0);
	float body = 1.0 - smoothstep(reach * 0.6, reach, r + (grain - 0.5) * 0.22);
	body *= smoothstep(t * 1.15 - 0.2, t * 1.15 + 0.1, grain);
	float flash = exp(-r * r * 22.0) * (1.0 - smoothstep(0.0, 0.2, t));
	vec3 snow = mix(vec3(0.62, 0.76, 0.95), vec3(1.0), smoothstep(0.3, 0.65, grain));
	return cover(snow, body * (1.0 - t * 0.6)) + vec4(vec3(flash), 0.0);
}

// Клякса держится, затем сползает и тает неровными краями.
vec4 smear(vec2 p, float t, float seed) {
	float slide = smoothstep(0.25, 1.0, t);
	vec2 q = p - vec2(0.0, slide * 0.20);
	float drip = noise(vec2(q.x * 5.0 + seed * 20.0, seed * 9.0));
	q.y -= max(0.0, q.y) * drip * slide * 0.55;
	float lumps = fbm(q * 3.4 + seed * 29.0);
	float angle = noise(normalize(q + 0.0001) * 3.1 + seed * 13.0);
	float edge = 0.44 + angle * 0.32;
	float grow = smoothstep(0.0, 0.06, t);
	float d = length(q) + (lumps - 0.5) * 0.28;
	float melt = smoothstep(0.35, 1.0, t);
	float body = 1.0 - smoothstep(edge * grow - 0.05, edge * grow, d + melt * 0.42 * (0.5 + lumps));
	float light = lumps + (fbm((q + vec2(0.05, 0.07)) * 3.4 + seed * 29.0) - lumps) * -3.0;
	vec3 snow = mix(vec3(0.70, 0.81, 0.95), vec3(1.0), smoothstep(0.12, 0.55, light));
	return cover(snow, body * (1.0 - smoothstep(0.82, 1.0, t)) * 0.96);
}

// Направление удара — вправо по UV. Волна раскрывается дугой вперёд.
vec4 wave(vec2 p, float t, float seed) {
	float open = 1.0 - pow(1.0 - t, 3.0);
	vec2 q = p + vec2(0.32, 0.0);
	float r = length(q);
	float angle = abs(atan(q.y, q.x));
	float cone = 1.0 - smoothstep(0.55, 1.25, angle);
	float radius = 0.20 + open * 0.92;
	float width = mix(0.16, 0.025, open);
	float arc = smoothstep(radius - width * 2.6, radius, r) * (1.0 - smoothstep(radius, radius + 0.018, r));
	float streak = pow(noise(vec2(atan(q.y, q.x) * 9.0, seed * 17.0)), 2.0);
	float lines = streak * smoothstep(radius * 0.45, radius, r) * (1.0 - smoothstep(radius, radius + 0.02, r)) * 0.75;
	float flash = exp(-dot(p, p) * 60.0) * (1.0 - smoothstep(0.0, 0.24, t)) * 1.2;
	float fade = pow(1.0 - t, 1.4);
	float light = (arc + lines) * cone * fade + flash;
	return vec4(mix(vec3(1.0, 0.86, 0.66), vec3(1.0), 0.6) * light, light * 0.35) * (1.0 - smoothstep(0.88, 1.0, max(abs(p.x), abs(p.y))));
}

// Голова следа справа, хвост слева.
vec4 rush(vec2 uv, float power) {
	float y = abs(uv.y - 0.5) * 2.0;
	float lines = noise(vec2(uv.x * 2.0 - TIME * 9.0, uv.y * 17.0));
	float shape = 1.0 - smoothstep(0.55 * uv.x + 0.2, 0.75 * uv.x + 0.3, y);
	float light = shape * pow(uv.x, 1.6) * (1.0 - smoothstep(0.84, 1.0, uv.x + y * y * 0.10)) * (0.25 + 0.75 * smoothstep(0.35, 0.8, lines)) * power;
	return vec4(vec3(1.0, 0.91, 0.78) * light, light * 0.4);
}

// Кольцо расходится от центра рваным огненным фронтом. seed = 1 — сбор энергии перед ним.
vec4 shock(vec2 p, float t, float seed) {
	float r = length(p);
	vec2 around = p / max(r, 0.001);
	if (seed > 0.5) {
		float ring = mix(0.95, 0.22, t * t * t);
		float streak = 0.45 + 0.55 * noise(around * 7.0 + TIME * 2.0);
		float light = exp(-pow((r - ring) / 0.05, 2.0)) * 0.9;
		light += smoothstep(ring, 1.0, r) * (1.0 - smoothstep(0.82, 1.0, r)) * pow(streak, 3.0) * 0.8;
		light += exp(-r * r * 14.0) * t * 0.8;
		return vec4(mix(vec3(1.0, 0.22, 0.12), vec3(1.0, 0.82, 0.5), t * 0.7) * light, light * 0.4);
	}
	float rough = fbm(around * 5.0 + vec2(t * 3.0, -t * 2.0));
	float front = t + (rough - 0.5) * 0.05;
	float d = r - front;
	float line = exp(-pow(d / 0.012, 2.0));
	float glow = exp(-abs(d) / 0.035) * 0.6;
	// За фронтом тянутся языки жара, перед ним воздух чист.
	float tail = (1.0 - smoothstep(0.0, 0.01, d)) * exp(d / (0.10 + 0.10 * rough));
	float tongues = tail * smoothstep(0.30, 0.75, fbm(vec2(r * 9.0 - t * 14.0, 0.0) + around * 6.0));
	float light = line + glow + tongues * 0.75;
	light *= smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.92, 1.0, r));
	vec3 tint = mix(vec3(1.0, 0.16, 0.10), vec3(1.0, 0.90, 0.68), clamp(line + tongues * 0.35, 0.0, 1.0));
	return vec4(tint * light, clamp(light * 0.5, 0.0, 1.0));
}

void fragment() {
	vec4 data = COLOR;
	int kind = int(round(data.r * 10.0));
	vec2 p = UV * 2.0 - 1.0;
	if (kind == 0) { COLOR = ball(p, data.g); }
	else if (kind == 1) { COLOR = puff(p, data.g, data.b); }
	else if (kind == 2) { COLOR = splash(p, data.g, data.b); }
	else if (kind == 3) { COLOR = smear(p, data.g, data.b); }
	else if (kind == 4) { COLOR = wave(p, data.g, data.b); }
	else if (kind == 6) { COLOR = shock(p, data.g, data.b); }
	else { COLOR = rush(UV, data.g); }
	COLOR *= data.a;
}
