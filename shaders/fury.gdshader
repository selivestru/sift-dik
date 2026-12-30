shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Ярость: огненный вихрь собирается в расплавленную морду зверя, она взрывается и раскаляет карту.
// Координаты p — в пикселях поля от центра карты. HIT совпадает с animations/fury.gd.
uniform float time = 0.0;
uniform vec2 card = vec2(76.0, 70.0); // половины карты с рамкой
uniform float ahead = -1.0;           // куда смотрит соперник: -1 вверх, 1 вниз
uniform float extent = 560.0;         // сторона прямоугольника эффекта
uniform float rail = 32.0;            // высота ячеек атаки и здоровья
uniform float seed = 0.0;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;

float sq(float x) {
	return x * x;
}
float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.53;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 5.3;
		a *= 0.5;
	}
	return v;
}
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}
// Цвет жара: тёмно-красный, оранжевый, жёлтый, белый.
vec3 ember(float h) {
	h = clamp(h, 0.0, 1.3);
	return vec3(smoothstep(0.0, 0.42, h), 0.97 * pow(smoothstep(0.14, 1.28, h), 1.45), 0.88 * pow(smoothstep(0.62, 1.32, h), 1.5));
}
// Числа остаются читаемыми: над ячейками эффект почти прозрачен.
float clear_stats(vec2 p) {
	float d = box(p - vec2(0.0, ahead * (card.y - 2.0 - rail * 0.5)), vec2(43.0, rail * 0.5), 3.0);
	return mix(0.16, 1.0, smoothstep(-2.0, 5.0, d));
}
// Расстояние до края герба в долях его стороны, внутри положительное.
float crest(vec2 q) {
	vec2 uv = q * 0.5 + 0.5;
	vec2 inside = clamp(uv, 0.0, 1.0);
	return (texture(relief, inside).r - 0.5) * 0.25 - length(uv - inside);
}
// Нормаль объёмного герба с гранёной фаской.
vec3 crest_normal(vec2 q, float slope) {
	const float e = 0.018;
	vec2 g = vec2(crest(q + vec2(e, 0.0)) - crest(q - vec2(e, 0.0)), crest(q + vec2(0.0, e)) - crest(q - vec2(0.0, e))) / e;
	return normalize(vec3(-g * slope, 1.0));
}
// Языки пламени вокруг карты: растут вверх по экрану.
vec4 blaze(vec2 p, float power, float t) {
	float up = smoothstep(card.y, -card.y, p.y);
	vec2 w = p + vec2((noise(vec2(p.y * 0.022 + t * 2.2, seed)) - 0.5) * 26.0 * up, 0.0);
	float d = box(w, card, 8.0);
	float reach = mix(5.0, 54.0, up * up) * power + 0.01;
	float tongue = fbm(vec2(w.x * 0.040 + seed, w.y * 0.021 + t * 3.6));
	float fine = noise(vec2(w.x * 0.11, w.y * 0.05 + t * 7.0));
	float body = tongue * mix(1.02, 1.28, up) + fine * 0.28 - max(d, 0.0) / reach - 0.30 - smoothstep(0.0, -15.0, d) * 0.75;
	float h = smoothstep(0.0, 0.55, body) * smoothstep(0.0, 0.15, power);
	vec3 c = ember(0.30 + h * 0.85);
	float a = smoothstep(0.0, 0.16, body) * smoothstep(0.0, 0.15, power);
	return vec4(c * a, a * 0.72);
}
vec4 over(vec4 under, vec4 top) {
	return top + under * (1.0 - top.a);
}
const float HIT = 0.80;

// Кометы идут по наклонной орбите: дальняя половина спрятана за картой.
vec3 swirl(vec2 p, float t) {
	vec3 sum = vec3(0.0);
	float life = smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.34, 0.56, t));
	if (life <= 0.0) { return sum; }
	for (int k = 0; k < 3; k++) {
		float f = float(k);
		float tilt = 0.35 - f * 0.42;
		vec2 q = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * p;
		q /= vec2(card.x * 1.32, card.y * (1.22 - f * 0.12));
		float r = length(q);
		float a = atan(q.y, q.x);
		float head = f * 2.2 + 2.0 + t * 15.0;
		float behind = mod(head - a, TAU);
		float trail = exp(-behind * 0.75) * smoothstep(0.0, 0.10, behind);
		float shrink = mix(1.08, 0.72, smoothstep(0.1, 0.5, t));
		float wide = 0.035 + 0.12 * exp(-behind * 0.55);
		float x = (r - shrink) / wide;
		float hair = 0.45 + 0.9 * noise(vec2(r * 34.0, a * 2.0 - t * 12.0));
		float back = step(sin(a - 0.4), 0.0) * step(box(p, card, 5.0), 0.0);
		sum += (ember(0.45 + trail * 0.6) * exp(-x * x) + vec3(1.0, 0.9, 0.6) * exp(-x * x * 9.0) * 0.6) * trail * hair * (1.0 - back * 0.85);
	}
	return sum * life * 1.25;
}

void fragment() {
	vec2 p = (UV - 0.5) * extent;
	float t = time;
	float late = t - HIT;
	float keep = clear_stats(p);
	float d = box(p, card, 5.0);
	float in_card = 1.0 - smoothstep(-1.0, 0.5, d);
	vec4 col = vec4(0.0);
	// Портрет темнеет, чтобы раскалённая морда читалась поверх него.
	float gather = smoothstep(0.16, 0.52, t) * (1.0 - smoothstep(0.0, 0.06, late));
	col = over(col, vec4(vec3(0.10, 0.012, 0.0) * 0.74, 0.74) * in_card * gather * keep);
	// Пламя вокруг карты нарастает и срывается при взрыве.
	float power = 1.1 * smoothstep(0.24, 0.76, t) * (1.0 - smoothstep(0.02, 0.36, late)) + 0.65 * exp(-sq(late / 0.08));
	col = over(col, blaze(p, power, t) * keep);
	// Морда всплывает из портрета, набухает и разлетается.
	float born = smoothstep(0.20, 0.50, t);
	float swell = smoothstep(0.48, HIT, t);
	float gone = smoothstep(0.0, 0.15, late);
	float size = mix(36.0, 58.0, born) + 13.0 * swell * swell + 2.0 * sin(t * 48.0) * swell + 46.0 * gone;
	vec2 c = vec2(0.0, -ahead * 13.0);
	vec2 q = (p - c) / size;
	if (t > 0.18 && gone < 1.0) {
		vec2 drop = vec2(8.0, 13.0) / size;
		float shade = smoothstep(-0.07, 0.03, crest(q - drop)) * born * (1.0 - gone);
		col = over(col, vec4(0.0, 0.0, 0.0, shade * 0.55 * keep));
		float s = crest(q);
		float edge = 1.2 / size;
		float grain = fbm(q * 4.2 + vec2(seed, t * 1.6));
		float melt = smoothstep(gone * 1.25 - 0.12, gone * 1.25 + 0.02, grain + 0.10) * smoothstep(1.0 - born * 1.3, 1.12 - born * 1.3, grain + 0.12);
		float solid = smoothstep(-edge, edge, s) * melt;
		vec3 n = crest_normal(q, 1.15 * (1.0 - smoothstep(0.045, 0.085, s)) + 0.12);
		n.xy += (vec2(fbm(q * 7.0 + 3.0), fbm(q * 7.0 + 9.0)) - 0.48) * 0.7;
		n = normalize(n);
		vec3 l = normalize(vec3(-0.45, -0.75, 0.55));
		float lit = max(dot(n, l), 0.0);
		float shine = pow(max(reflect(-l, n).z, 0.0), 18.0);
		float vein = 1.0 - smoothstep(0.0, 0.13, abs(fbm(q * 3.1 + vec2(4.0, -t * 0.9)) - 0.47));
		float heat = 0.32 + 0.30 * born + 0.45 * swell + 0.5 * gone;
		vec3 crust = vec3(0.55, 0.17, 0.035) * (0.18 + 1.15 * lit) + vec3(1.0, 0.75, 0.42) * shine * 0.8;
		vec3 metal = mix(crust, ember(heat + 0.25 * lit), clamp(vein * 0.9 + swell * 0.45 + gone, 0.0, 1.0));
		// Кромка светится: расплав просвечивает по ребру.
		metal += ember(heat + 0.2) * (1.0 - smoothstep(0.0, 0.028, s)) * 0.75;
		col = over(col, vec4(metal, 1.0) * solid * keep);
		// Жар из пасти и глаз.
		float core = exp(-dot(q * vec2(1.25, 1.0), q * vec2(1.25, 1.0)) * mix(9.0, 2.6, swell));
		col.rgb += ember(0.55 + 0.6 * swell) * core * (0.45 * born + 0.95 * swell) * (1.0 - gone) * keep;
		float halo = smoothstep(-0.32, 0.0, s) * (1.0 - smoothstep(-0.01, 0.01, s));
		col.rgb += vec3(1.0, 0.42, 0.08) * halo * halo * (0.25 + 0.55 * swell) * born * (1.0 - gone) * keep;
	}
	col.rgb += swirl(p, t) * keep;
	// Карта раскалена добела, остывает прожилками.
	if (late > 0.0) {
		float cool = exp(-late * 5.2);
		float crack = pow(1.0 - clamp(abs(fbm(p * 0.030 + seed) - 0.48) * 9.0, 0.0, 1.0), 3.0) * (1.0 - smoothstep(0.25, 0.62, late));
		float a = in_card * clamp(cool * 1.05 + crack * 0.8, 0.0, 0.94) * mix(0.55, 1.0, smoothstep(0.16, 1.0, keep));
		col = over(col, vec4(ember(0.55 + cool * 0.75 + crack * 0.35), 1.0) * a);
		col.rgb += vec3(1.0, 0.55, 0.16) * exp(-max(d, 0.0) / (9.0 + 26.0 * cool)) * cool * 0.85 * (1.0 - in_card);
		col.rgb += vec3(1.0, 0.8, 0.45) * exp(-abs(d) / 2.2) * exp(-late * 3.4) * 0.9;
	}
	// Свечение гаснет до края прямоугольника, иначе виден его контур.
	vec2 rim = abs(UV - 0.5) * 2.0;
	COLOR = col * (1.0 - smoothstep(0.70, 1.0, max(rim.x, rim.y)));
}
