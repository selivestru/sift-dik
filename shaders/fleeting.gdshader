shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Мимолётная карта — призрак: холодная, полупрозрачная, с дымкой по краям. veil — дымка позади карты.
uniform bool veil = false;
uniform bool spell = true;
uniform int badges = 1;
uniform float seed = 0.0;
varying vec2 pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float smoke(vec2 p) {
	return value(p) * 0.52 + value(p * 2.1 + 7.3) * 0.28 + value(p * 4.3 + 3.1) * 0.20;
}

// Расстояние до края карты, внутри отрицательное. Размеры повторяют рамки spell.png и fighter.png.
float card(vec2 p) {
	if (!spell) {
		vec2 q = abs(p) - vec2(168.0, 238.0);
		return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	}
	float x = abs(p.x);
	float body = max(max(x - 168.0, p.y - 238.0), (-30.0 + (x - 105.0) * 0.667 - p.y) * 0.832);
	return min(length(p - vec2(0.0, -99.0)) - 132.0, body);
}

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec2 p = pos;
	float t = TIME + seed;
	float d = card(p);
	if (veil) {
		// Языки дымки тянутся вверх, у нижнего края их почти нет.
		float lick = smoke(vec2(p.x * 0.022, p.y * 0.016 + t * 0.34) + smoke(p * 0.018 - t * 0.09) * 1.6);
		float reach = 12.0 + 58.0 * lick * smoothstep(170.0, -160.0, p.y);
		float a = (1.0 - smoothstep(0.0, reach, d)) * smoothstep(0.22, 0.62, lick) * 0.80;
		a = max(a, 0.55 * exp(-max(d, 0.0) / 9.0));
		COLOR = vec4(mix(vec3(0.42, 0.46, 0.95), vec3(0.80, 0.92, 1.0), lick) * a, a * 0.45);
	} else {
		vec4 c = COLOR;
		// Стоимость и значки фракций сохраняют цвет: красная цена должна остаться красной.
		float price = length(p - (spell ? vec2(-113.0, -184.0) : vec2(-139.0, -207.0)));
		float mark = 1000.0;
		for (int i = 0; i < badges; i++) mark = min(mark, length(p - (spell ? vec2(113.0, -176.0) : vec2(141.0, -199.0)) - vec2(0.0, 56.0 * float(i))));
		float keep = smoothstep(33.0, 36.0, price) * smoothstep(25.0, 28.0, mark);
		float gold = smoothstep(0.05, 0.30, c.r - c.b) * smoothstep(0.25, 0.5, c.r);
		float rim = smoothstep(-26.0, -12.0, d);
		// Кольца внутри карты: низ круга с картинкой, стоимость и щиток фракции.
		if (spell) rim = max(rim, 1.0 - smoothstep(8.0, 11.0, abs(length(p - vec2(0.0, -99.0)) - 125.0)));
		rim = max(rim, max(1.0 - smoothstep(42.0, 45.0, price), 1.0 - smoothstep(46.0, 52.0, mark)));
		vec3 ice = mix(vec3(0.16, 0.20, 0.42), vec3(0.88, 0.94, 1.0), smoothstep(0.05, 0.85, dot(c.rgb, vec3(0.30, 0.59, 0.11))));
		c.rgb = mix(c.rgb, ice, max(gold * rim, 0.34) * keep);
		float wave = 0.5 + 0.5 * sin(p.y * 0.020 + smoke(p * 0.012 + t * 0.12) * 7.0 - t * 1.1);
		c.rgb += vec3(0.16, 0.24, 0.42) * pow(wave, 4.0) * 0.55 * keep;
		float solid = min(smoothstep(40.0, 46.0, price), smoothstep(44.0, 50.0, mark));
		c.a *= mix(0.97, 0.66 + 0.18 * wave, smoothstep(-46.0, 0.0, d) * solid);
		COLOR = vec4(c.rgb * c.a, c.a);
	}
}
