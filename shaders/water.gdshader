shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Вода. COLOR.r*10 — деталь: 0 капля, 1 струя, 2 всплеск, 3 мокрый портрет, 4 кольцо.
// COLOR.g — время детали, COLOR.b — случайное число, COLOR.a — видимость.
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.6 + noise(p * 2.2 + 7.3) * 0.28 + noise(p * 4.6 - 3.1) * 0.12; }

// Свет сверху слева, внутри прозрачно, у края плотнее, снизу собирается блик.
vec4 water(vec3 n, float cover) {
	vec3 l = normalize(vec3(-0.45, -0.75, 0.6));
	float spec = pow(max(dot(reflect(vec3(0.0, 0.0, -1.0), n), l), 0.0), 28.0);
	float edge = pow(1.0 - clamp(n.z, 0.0, 1.0), 1.6);
	float glow = pow(max(dot(n, normalize(vec3(0.5, 0.75, 0.35))), 0.0), 3.0);
	vec3 body = mix(vec3(0.30, 0.66, 0.88), vec3(0.06, 0.24, 0.46), edge);
	vec3 color = body + vec3(0.45, 0.80, 0.95) * glow * 0.75;
	float a = clamp(mix(0.42, 0.92, edge) + glow * 0.3, 0.0, 1.0) * cover;
	return vec4(color * a + vec3(1.0) * spec * cover, clamp(a + spec * cover, 0.0, 1.0));
}

vec4 drop(vec2 p) {
	float r = length(p) / 0.92;
	return water(vec3(p / 0.92, sqrt(max(0.0, 1.0 - r * r))), 1.0 - smoothstep(0.86, 1.0, r));
}

// UV.x идёт вдоль струи в долях её толщины, узор бежит вперёд.
vec4 stream(vec2 uv, float seed) {
	float along = uv.x - TIME * 13.0;
	float v = uv.y * 2.0 - 1.0;
	float edge = 0.62 + 0.30 * noise(vec2(along * 0.75, seed * 9.0));
	v += (noise(vec2(along * 0.55, 4.0 + seed * 7.0)) - 0.5) * 0.24;
	float y = v / edge;
	float inner = clamp(1.0 - y * y, 0.0, 1.0);
	float ripple = (noise(vec2(along * 1.8, y * 2.2)) - 0.5) * 1.1;
	vec3 n = normalize(vec3(ripple, y + ripple * 0.35, sqrt(inner) + 0.05));
	return water(n, 1.0 - smoothstep(0.82, 1.0, abs(y)));
}

float crown(vec2 p, float t, float seed) {
	float r = length(p);
	vec2 around = p / max(r, 0.001);
	float open = 1.0 - pow(1.0 - t, 2.6);
	float jets = noise(around * 3.4 + seed * 23.0);
	float reach = 0.14 + open * (0.26 + 0.62 * jets * jets);
	float hole = open * 0.62 * reach;
	float web = fbm(p * 5.0 - around * open * 1.6 + seed * 31.0);
	float sheet = smoothstep(reach, reach * 0.72, r) * smoothstep(hole * 0.5, hole + 0.06, r);
	return clamp(sheet - smoothstep(t * 1.35 - 0.35, t * 1.35, 1.0 - web) * smoothstep(0.1, 0.5, t), 0.0, 1.0);
}
vec4 splash(vec2 p, float t, float seed) {
	const float e = 0.03;
	float h = crown(p, t, seed);
	vec2 g = vec2(crown(p + vec2(e, 0.0), t, seed) - crown(p - vec2(e, 0.0), t, seed), crown(p + vec2(0.0, e), t, seed) - crown(p - vec2(0.0, e), t, seed)) / (2.0 * e);
	vec4 w = water(normalize(vec3(-g * 0.22, 1.0)), smoothstep(0.08, 0.35, h));
	float flash = exp(-dot(p, p) * 26.0) * (1.0 - smoothstep(0.0, 0.18, t));
	return w * (1.0 - smoothstep(0.65, 1.0, t)) + vec4(vec3(flash), flash * 0.6);
}

// Капли и потёки на портрете: высота слоя воды.
float film(vec2 uv, float t, float seed) {
	vec2 q = uv * vec2(5.0, 5.0);
	float h = 0.0;
	for (int i = 0; i < 2; i++) {
		float f = float(i);
		vec2 g = q * (1.0 + f * 0.7) + seed * 17.0 + f * 5.3;
		vec2 id = floor(g);
		vec2 c = vec2(0.5) + (vec2(hash(id), hash(id + 7.7)) - 0.5) * 0.5;
		vec2 d = (fract(g) - c) * vec2(1.0, 0.8);
		float size = 0.14 + 0.22 * hash(id + 3.1);
		h = max(h, clamp(1.0 - length(d) / size, 0.0, 1.0) * step(0.25, hash(id + 9.0)));
	}
	// Ручейки стекают неровными дорожками с каплей на конце.
	float column = floor(uv.x * 7.0);
	float lane = hash(vec2(column, seed * 40.0));
	float bend = (noise(vec2(uv.y * 3.5, column * 5.0 + seed * 9.0)) - 0.5) * 0.55;
	float x = abs(fract(uv.x * 7.0) - 0.5 - bend);
	float tip = 0.12 + 0.2 * lane + t * (0.55 + 0.9 * lane);
	float trail = clamp(1.0 - x / 0.17, 0.0, 1.0) * step(uv.y, tip) * smoothstep(tip - 0.75, tip, uv.y) * step(0.3, lane);
	float bead = clamp(1.0 - length(vec2(x / 0.27, (uv.y - tip) * 11.0)), 0.0, 1.0) * step(0.3, lane);
	return max(h, max(trail * 0.8, bead));
}
vec4 wet(vec2 uv, float t, float seed) {
	const float e = 0.012;
	float h = film(uv, t, seed);
	vec2 g = vec2(film(uv + vec2(e, 0.0), t, seed) - film(uv - vec2(e, 0.0), t, seed), film(uv + vec2(0.0, e), t, seed) - film(uv - vec2(0.0, e), t, seed)) / (2.0 * e);
	vec4 w = water(normalize(vec3(-g * 0.11, 1.0)), smoothstep(0.02, 0.22, h));
	vec2 b = min(uv, 1.0 - uv);
	float mask = smoothstep(0.0, 0.03, min(b.x, b.y)) * (1.0 - smoothstep(0.5, 1.0, t));
	float sheen = 0.16 * (1.0 - smoothstep(0.0, 0.7, t));
	return (w * 0.9 + vec4(vec3(0.25, 0.5, 0.65) * sheen, sheen) * (1.0 - w.a)) * mask;
}

// Плоское кольцо брызг от попадания пули.
vec4 ring(vec2 p, float t, float seed) {
	float r = length(p);
	float open = 1.0 - pow(1.0 - t, 3.0);
	float radius = 0.14 + 0.76 * open;
	float width = mix(0.17, 0.03, open) * (0.6 + 0.8 * noise(p / max(r, 0.001) * 4.0 + seed * 11.0));
	float d = (r - radius) / width;
	float inner = clamp(1.0 - d * d, 0.0, 1.0);
	return water(normalize(vec3(p / max(r, 0.001) * d, sqrt(inner) + 0.05)), smoothstep(0.0, 0.3, inner)) * (1.0 - smoothstep(0.5, 1.0, t));
}

void fragment() {
	vec4 data = COLOR;
	int kind = int(round(data.r * 10.0));
	vec2 p = UV * 2.0 - 1.0;
	if (kind == 0) { COLOR = drop(p); }
	else if (kind == 1) { COLOR = stream(UV, data.b); }
	else if (kind == 2) { COLOR = splash(p, data.g, data.b); }
	else if (kind == 3) { COLOR = wet(UV, data.g, data.b); }
	else { COLOR = ring(p, data.g, data.b); }
	COLOR *= data.a;
}
