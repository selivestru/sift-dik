shader_type canvas_item;
// Предумноженная прозрачность: тень затемняет поле, жар прибавляет свет, металл ложится сверху.
render_mode unshaded, blend_premul_alpha;

// Кованые скобы Щита по углам карты и силовая линия между ними.
uniform vec2 half_size = vec2(70.0);
uniform vec2 mid = vec2(100.0);
uniform float flip = 1.0;   // 1 у игрока (числа сверху), -1 у соперника
uniform float age = 0.0;    // от посадки Щита, до неё отрицательное
uniform float gone = -1.0;  // от разрушения или снятия
uniform float expire = 0.0; // 1 — спокойное снятие
uniform float seed = 0.0;
uniform vec4 corner[4];     // сдвиг, поворот, непрозрачность
uniform float high = 0.0;    // высота сорванных скоб над полем
uniform float melt = 0.0;    // какая часть металла уже сгорела
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}
float cover(float d) { return 1.0 - smoothstep(-0.6, 0.6, d); }
float bump(float x, float w) { return exp(-x * x / (w * w)); }

vec3 gold(vec3 n, float grain) {
	vec3 l = normalize(vec3(-0.5, -0.72, 0.62));
	float diff = max(dot(n, l), 0.0);
	vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
	// Отражение условной комнаты: светлый верх, тёмный горизонт, тёплый низ.
	float sky = smoothstep(-0.05, -0.75, r.y);
	float floor_light = smoothstep(0.25, 0.95, r.y) * 0.35;
	float spec = pow(max(dot(reflect(-l, n), vec3(0.0, 0.0, 1.0)), 0.0), 26.0);
	vec3 col = mix(vec3(0.20, 0.085, 0.012), vec3(0.98, 0.66, 0.17), clamp(diff * 0.95 + grain, 0.0, 1.0));
	col += vec3(1.0, 0.80, 0.42) * sky * 0.42 + vec3(0.9, 0.38, 0.08) * floor_light;
	return col + vec3(1.0, 0.96, 0.82) * spec;
}

float bracket(vec2 l) {
	// l смотрит наружу угла по обеим осям.
	vec2 arm = vec2(min(42.0, half_size.x * 0.62), min(40.0, half_size.y * 0.58));
	float outer = box(l - (vec2(7.0) - arm) * 0.5, (vec2(7.0) + arm) * 0.5, 6.0);
	float inner = box(l + vec2(105.0), vec2(100.0), 5.0);
	float tail = max(-(l.x + arm.x) + (l.y + 5.0) * 0.55, -(l.y + arm.y) + (l.x + 5.0) * 0.55);
	return max(max(outer, -inner), tail - 1.5);
}
float bracket_h(vec2 l) {
	float d = bracket(l);
	float h = smoothstep(0.0, 1.0, clamp(-d / 3.6, 0.0, 1.0)) * 3.4;
	h -= 0.9 * bump(d + 4.3, 0.8);
	float r = length(l - vec2(0.2)) / 3.9;
	if (r < 1.0) { h = 2.2 + 3.6 * sqrt(1.0 - r * r); }
	return h;
}
void brackets(vec2 p, inout vec4 solid, inout vec3 glow, inout float shade) {
	bool broken = gone >= 0.0 && expire < 0.5;
	float zoom = 1.0 + high / 210.0;
	// Сорванная скоба поворачивается вокруг своей середины, остальные вокруг угла.
	vec2 pivot = broken ? vec2(-9.0) : vec2(0.0);
	// Доля пути от точки удара: ближние скобы сгорают раньше.
	float away = length(p - vec2(0.0, -half_size.y * flip)) / (length(half_size) * 2.0);
	for (int i = 0; i < 4; i++) {
		vec2 s = vec2(i % 2 == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0);
		vec4 c = corner[i];
		if (c.w <= 0.0) { continue; }
		vec2 base = p - s * (half_size + pivot) - c.xy;
		vec2 l = base + vec2(0.0, high * 0.35);
		float a = -c.z;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		vec2 u = (rot * l * s) / zoom + pivot;
		float slide = broken ? 0.0 : min(length(c.xy), 60.0);
		vec2 lift = vec2(3.0, 5.0) + slide * vec2(0.16, 0.26) + high * vec2(0.35, 0.30);
		float shadow = 0.6 / (1.0 + high * 0.012) * (1.0 - smoothstep(-3.0, 3.0 + length(lift) * 0.5, bracket(rot * (base - lift) * s + pivot)));
		shade = max(shade, shadow * c.w * (1.0 - smoothstep(0.0, 0.30, melt * 1.12 - 0.62 * away)));
		float d = bracket(u);
		if (d < 1.0) {
			const vec2 e = vec2(0.7, 0.0);
			float hx = bracket_h(u + (rot * e.xy) * s) - bracket_h(u - (rot * e.xy) * s);
			float hy = bracket_h(u + (rot * e.yx) * s) - bracket_h(u - (rot * e.yx) * s);
			vec3 n = normalize(vec3(-hx, -hy, 1.25));
			float grain = 0.13 * (noise(vec2(u.x * 0.22, u.y * 2.6) + seed * 9.0) - 0.5) - 0.12 * smoothstep(0.62, 0.95, noise(u * 0.33 + seed * 31.0));
			vec3 col = gold(n, grain);
			float hot = age < 0.0 ? 0.0 : exp(-age * 7.0);
			if (broken) { hot = max(hot, exp(-gone * 9.0)); }
			col += vec3(1.0, 0.62, 0.22) * hot * 0.55;
			float m = cover(d * zoom) * c.w;
			if (melt > 0.0) {
				// Металл раскаляется от точки удара и сгорает хлопьями.
				float left = away * 0.62 + 0.42 * (noise(u * 0.24 + seed * 5.0) * 0.65 + noise(u * 0.7) * 0.35) - melt * 1.12;
				float warm = 1.0 - smoothstep(0.0, 0.42, left);
				vec3 ember = mix(vec3(0.95, 0.20, 0.02), vec3(1.0, 0.80, 0.30), smoothstep(0.5, 1.0, warm));
				col = mix(col, ember, warm * 0.85) + vec3(1.0, 0.9, 0.6) * bump(left, 0.05);
				m *= smoothstep(-0.015, 0.015, left);
				glow += vec3(1.0, 0.36, 0.05) * warm * m * 0.25;
			}
			float t = fract(TIME / 3.6 + seed) * 3.6;
			float sweep = p.x + p.y * 0.45 - mix(-220.0, 220.0, t / 1.3);
			col += vec3(1.0, 0.92, 0.66) * bump(sweep, 13.0) * 0.75 * step(0.3, age) * step(gone, 0.0);
			solid = vec4(mix(solid.rgb, col, m), max(solid.a, m));
		}
	}
	// Силовая линия замыкает скобы в раму.
	if (age > 0.0) {
		float d = box(p, half_size + 1.0, 6.0);
		float live = gone < 0.0 ? 1.0 : exp(-gone * 16.0);
		float shut = smoothstep(0.07, 0.24, age);
		float run = min(abs(p.x) / half_size.x, 1.0) + min(abs(p.y) / half_size.y, 1.0);
		float reach = smoothstep(2.0 - shut * 1.15, 2.05 - shut * 1.15, run);
		float flash = exp(-max(age - 0.2, 0.0) * 6.0);
		float beat = 0.8 + 0.2 * sin(TIME * 2.4 + p.x * 0.05 + p.y * 0.04);
		glow += vec3(1.0, 0.70, 0.22) * (bump(d, 1.5) * (0.85 + flash) + bump(d, 7.0) * (0.34 + 0.7 * flash)) * reach * live * beat;
	}
}

void fragment() {
	vec2 p = pos - mid;
	vec4 solid = vec4(0.0);
	vec3 glow = vec3(0.0);
	float shade = 0.0;
	brackets(p, solid, glow, shade);
	if (gone >= 0.0 && expire < 0.5) {
		vec2 at = p - vec2(0.0, -half_size.y * flip);
		float r = length(at * vec2(0.55, 1.0));
		glow += vec3(1.0, 0.78, 0.36) * exp(-r * r / 700.0) * exp(-gone * 15.0) * 1.5;
	}
	COLOR = vec4(solid.rgb * solid.a + glow, solid.a + shade * (1.0 - solid.a));
}
