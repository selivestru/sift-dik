shader_type canvas_item;
// Предумноженная прозрачность: тень затемняет карту, жар прибавляет свет, металл ложится сверху.
render_mode unshaded, blend_premul_alpha;

// Стойкость: герб из двух половин и золотая пластина на здоровье.
uniform vec2 mid = vec2(100.0);
uniform vec2 cell;            // центр ячейки здоровья от центра карты
uniform vec2 cell_half = vec2(21.0, 12.0);
uniform vec2 home;            // где собирается герб
uniform float age = 9.0;      // от посадки пластины, до неё отрицательное
uniform float gone = 9.0;     // от разрыва металла, до него отрицательное
uniform vec4 pose = vec4(0.0, 0.0, 1.0, 0.0); // сдвиг, масштаб, высота
uniform vec2 turn;            // поворот и наклон
uniform float ink = 1.0;
uniform float shine = 0.0;    // 1 — только блик на готовой пластине
uniform float seed = 0.0;
const float JOIN = -0.25;     // половины сомкнулись, совпадает с JOIN в armor_plate.gd
const float BURST = 0.18;     // от толчка до разрыва, совпадает с BURST там же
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
void over(inout vec4 dst, vec3 col, float a) { dst = vec4(mix(dst.rgb, col, a), a + dst.a * (1.0 - a)); }

vec3 gold(vec3 n, float grain) {
	vec3 l = normalize(vec3(-0.5, -0.72, 0.62));
	float diff = max(dot(n, l), 0.0);
	vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
	// Отражение условной комнаты: светлый верх, тёмный горизонт, тёплый низ.
	float sky = smoothstep(-0.05, -0.75, r.y);
	float low = smoothstep(0.25, 0.95, r.y) * 0.35;
	float spec = pow(max(dot(reflect(-l, n), vec3(0.0, 0.0, 1.0)), 0.0), 26.0);
	vec3 col = mix(vec3(0.20, 0.085, 0.012), vec3(0.98, 0.66, 0.17), clamp(diff * 0.95 + grain, 0.0, 1.0));
	col += vec3(1.0, 0.80, 0.42) * sky * 0.42 + vec3(0.9, 0.38, 0.08) * low;
	return col + vec3(1.0, 0.96, 0.82) * spec;
}
vec3 fire(float t) {
	vec3 c = mix(vec3(0.30, 0.03, 0.0), vec3(1.0, 0.30, 0.03), smoothstep(0.0, 0.45, t));
	c = mix(c, vec3(1.0, 0.74, 0.20), smoothstep(0.35, 0.75, t));
	return mix(c, vec3(1.0, 0.98, 0.80), smoothstep(0.75, 1.0, t));
}

// Щит с зубцами, как на значке навыка. Точки правой половины.
float crest(vec2 p) {
	p.x = abs(p.x);
	vec2 v[12] = vec2[12](vec2(-9.0, -26.0), vec2(5.0, -26.0), vec2(5.0, -34.0), vec2(13.0, -34.0), vec2(13.0, -26.0), vec2(19.0, -26.0),
		vec2(19.0, -34.0), vec2(29.0, -34.0), vec2(29.0, -21.0), vec2(24.0, -15.0), vec2(24.0, 11.0), vec2(-9.0, 43.0));
	float d = dot(p - v[0], p - v[0]);
	float s = 1.0;
	int j = 11;
	for (int i = 0; i < 12; i++) {
		vec2 e = v[j] - v[i];
		vec2 w = p - v[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		bvec3 c = bvec3(p.y >= v[i].y, p.y < v[j].y, e.x * w.y > e.y * w.x);
		if (all(c) || all(not(c))) { s = -s; }
		j = i;
	}
	return s * sqrt(d);
}
// s — сторона половины. 0 — цельный герб: ни грани, ни борозды посередине.
float crest_d(vec2 q, float s) {
	float d = crest(q);
	return s == 0.0 ? d : max(d, -q.x * s);
}
float crest_h(vec2 q, float s) {
	return smoothstep(0.0, 1.0, clamp(-crest_d(q, s) / 3.6, 0.0, 1.0)) * 3.6 - 1.4 * bump(crest(q) + 7.0, 1.1);
}
void emblem(vec2 p, inout vec4 solid, inout vec3 glow, inout float shade) {
	if (age < -0.43 || age >= 0.02) { return; }
	bool whole = age >= JOIN;
	// Половины разгоняются и сталкиваются на полной скорости, в лязг.
	float k = clamp((JOIN - age) / 0.18, 0.0, 1.0);
	float apart = (1.0 - (1.0 - k) * (1.0 - k)) * 40.0;
	// После блика герб отводится назад и бьёт в ячейку.
	float wind = smoothstep(-0.21, -0.08, age);
	float go = clamp((age + 0.08) / 0.08, 0.0, 1.0);
	go *= go;
	vec2 at = mix(home + normalize(home - cell) * 7.0 * wind, cell, go);
	float clash = whole ? exp(-(age - JOIN) * 14.0) : 0.0;
	float z = mix(0.92 + 0.12 * wind + 0.06 * clash, 0.42, go);
	float high = 10.0 + 14.0 * wind * (1.0 - go) + 14.0 * k;
	float a = smoothstep(-0.43, -0.34, age);
	for (int i_side = 0; i_side < (whole ? 1 : 2); i_side++) {
		float s = whole ? 0.0 : (i_side == 0 ? -1.0 : 1.0);
		float an = -s * k * 0.55;
		mat2 rot = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an)));
		vec2 l = p - at - vec2(s * apart, -k * 8.0);
		vec2 q = rot * l / z;
		shade = max(shade, 0.55 * a * (1.0 - smoothstep(-3.0, 5.0 + high * 0.2, crest_d(rot * (l - high * vec2(0.35, 0.55)) / z, s) * z)));
		// Толщина: срезы под лицевой стороной.
		for (int i = 4; i > 0; i--) {
			over(solid, vec3(0.24, 0.10, 0.015), cover(crest_d(q - vec2(0.35, 1.0) * float(i) * 1.1, s) * z) * a);
		}
		float d = crest_d(q, s);
		if (d < 1.0) {
			vec2 e = vec2(0.7, 0.0);
			vec3 n = normalize(vec3(crest_h(q - e.xy, s) - crest_h(q + e.xy, s), crest_h(q - e.yx, s) - crest_h(q + e.yx, s), 1.3));
			vec3 col = gold(n, 0.06 + 0.14 * (noise(vec2(q.x * 0.3, q.y * 1.6) + seed * 9.0) - 0.5));
			col += vec3(1.0, 0.94, 0.72) * bump(q.x + q.y * 0.6 - mix(-62.0, 62.0, clamp((age + 0.23) / 0.16, 0.0, 1.0)), 7.0) * 0.9;
			// Стык скрывает широкая вспышка, линии посередине не остаётся.
			col += vec3(1.0, 0.62, 0.22) * bump(q.x, 15.0) * clash * 0.9;
			over(solid, col, cover(d * z) * a);
		}
	}
	vec2 w = (p - at) / z;
	glow += vec3(1.0, 0.76, 0.35) * bump(w.x, 17.0) * bump(w.y - 2.0, 34.0) * clash * 0.9;
}

float plate_h(vec2 q) {
	float d = box(q, cell_half, 2.5);
	return smoothstep(0.0, 1.0, clamp(-d / 2.8, 0.0, 1.0)) * 2.8 - 0.7 * bump(d + 4.4, 0.7);
}
void plate(vec2 p, inout vec4 solid, inout vec3 glow, inout float shade) {
	if (age < 0.0) { return; }
	float a = -turn.x;
	mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec2 squeeze = vec2(1.0, cos(turn.y)) * pose.z;
	vec2 at = cell + pose.xy;
	float high = pose.w;
	shade = max(shade, 0.65 * smoothstep(0.0, 1.5, high) * (1.0 - smoothstep(-2.0, 2.5 + high * 0.3, box(rot * (p - at - high * vec2(0.45, 0.65) - 0.6) / squeeze, cell_half, 2.5))));
	for (int i = 5; i > 0 && high > 0.3; i--) {
		vec2 q = rot * (p - at - vec2(0.25, 1.0 + sin(turn.y) * 0.7) * high * 0.12 * float(i)) / squeeze;
		over(solid, vec3(0.34, 0.15, 0.025) * (1.3 - float(i) * 0.12), cover(box(q, cell_half, 2.5)));
	}
	vec2 q = rot * (p - at) / squeeze;
	float d = box(q, cell_half, 2.5);
	if (d < 1.0) {
		vec2 e = vec2(0.6, 0.0);
		vec3 n = normalize(vec3(plate_h(q - e.xy) - plate_h(q + e.xy), plate_h(q - e.yx) - plate_h(q + e.yx) + sin(turn.y) * 1.3, 1.25));
		vec3 col = gold(n, 0.10 + 0.13 * (noise(vec2(q.x * 0.28, q.y * 2.8)) - 0.5) - q.y / cell_half.y * 0.10);
		// Под цифрой металл темнее, чтобы число читалось.
		vec2 c = q * vec2(0.9, 1.0);
		col *= 1.0 - 0.34 * exp(-dot(c, c) / 95.0);
		// Раскалённая вмятина у кромки, обращённой к противнику.
		vec2 w = q - vec2(0.0, sign(cell.y) * cell_half.y);
		// Под нажимом кромка наливается жаром, после разрыва остывает вместе со звоном.
		float press = smoothstep(-BURST, -0.06, gone);
		float late = max(gone, 0.0);
		float dent = exp(-dot(w, w) / 110.0);
		col *= 1.0 - 0.5 * dent * smoothstep(0.6, 0.2, gone) * press * step(0.0, gone);
		col += fire(clamp(mix(0.25, 0.75, press) + 0.25 * step(0.0, gone) - late * 1.5, 0.0, 1.0)) * dent * press * exp(-late * 4.0) * 1.6 + fire(1.0) * exp(-age * 4.5) * 0.75;
		over(solid, col, cover(d));
		vec2 v = (abs(q) - cell_half + 4.6) * sign(q + 0.001);
		solid.rgb *= 1.0 - 0.55 * cover(d) * exp(-dot(v - vec2(0.8, 1.3), v - vec2(0.8, 1.3)) / 6.2);
		float k = length(v) / 2.1;
		if (k < 1.4) { over(solid, gold(normalize(vec3(v / 2.1, sqrt(max(0.05, 1.0 - k * k)))), 0.2), cover(length(v) - 2.1)); }
	}
	glow += vec3(1.0, 0.72, 0.3) * exp(-max(box(p - cell, cell_half, 2.5), 0.0) / 9.0) * exp(-age * 8.0);
	vec2 w = (p - cell - vec2(0.0, sign(cell.y) * cell_half.y)) * vec2(0.6, 1.0);
	glow += vec3(1.0, 0.75, 0.35) * exp(-dot(w, w) / 380.0) * (gone < 0.0 ? 0.35 * exp(-(gone + BURST) * 30.0) + 0.8 * smoothstep(-0.16, -0.04, gone) : 1.6 * exp(-gone * 10.0));
}

void fragment() {
	vec2 p = pos - mid;
	if (shine > 0.5) {
		// Редкий блик движется сам, поле для него не перерисовывается.
		vec2 q = p - cell;
		float t = fract(TIME / 4.2 + seed) * 4.2;
		float ray = bump(q.x + q.y * 0.45 - mix(-60.0, 60.0, min(t / 0.6, 1.0)), 7.0) * step(t, 0.6);
		COLOR = vec4(vec3(1.0, 0.94, 0.72) * ray * 0.55 * cover(box(q, cell_half, 2.5)), 0.0);
	} else {
		vec4 solid = vec4(0.0);
		vec3 glow = vec3(0.0);
		float shade = 0.0;
		plate(p, solid, glow, shade);
		emblem(p, solid, glow, shade);
		// Края прямоугольника не должны быть видны.
		vec2 rim = mid - abs(p);
		COLOR = vec4(solid.rgb * solid.a + glow, solid.a + shade * (1.0 - solid.a)) * ink * smoothstep(0.0, 8.0, min(rim.x, rim.y));
	}
}
