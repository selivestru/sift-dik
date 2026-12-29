shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Металлический шприц с карты «На двоих». Игла смотрит вправо, четверть высоты поля равна единице UV.y.
// COLOR.r — непрозрачность, COLOR.g — насколько вдавлен поршень, COLOR.b = 1 рисует тень.
varying vec4 data;

float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 steel(float y, float half_h) {
	float t = clamp(y / half_h, -1.0, 1.0);
	float up = sqrt(1.0 - t * t);
	vec3 c = mix(vec3(0.13, 0.14, 0.20), vec3(0.72, 0.74, 0.80), up * (0.55 - 0.45 * t));
	c += vec3(1.0, 0.96, 0.94) * exp(-pow((t + 0.48) * 6.0, 2.0)) * 0.75;
	c += vec3(0.75, 0.22, 0.24) * exp(-pow((t - 0.62) * 5.0, 2.0)) * 0.45;
	return c;
}

void vertex() {
	data = COLOR;
}

void fragment() {
	// Прямоугольник 4:1, x от −4 до 4.
	vec2 p = (UV * 2.0 - 1.0) * vec2(4.0, 1.0);
	float aa = fwidth(p.y) * 1.3;
	float push = data.g * 1.05;
	float needle = box(p - vec2(2.85, 0.0), vec2(1.12, 0.045 * smoothstep(4.0, 3.6, p.x) + 0.012), 0.01);
	float hub = min(box(p - vec2(1.62, 0.0), vec2(0.16, 0.15), 0.04), box(p - vec2(1.42, 0.0), vec2(0.10, 0.26), 0.05));
	float barrel = box(p - vec2(0.0, 0.0), vec2(1.40, 0.40), 0.10);
	float grip = box(p - vec2(-1.42, 0.0), vec2(0.09, 0.80), 0.08);
	float rod = box(p - vec2(-2.05 + push, 0.0), vec2(0.95, 0.09), 0.04);
	vec2 r = p - vec2(-3.25 + push, 0.0);
	float ring = abs(length(r) - 0.46) - 0.11;
	float d = min(min(min(needle, hub), min(barrel, grip)), min(rod, ring));
	if (data.b > 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, (1.0 - smoothstep(-0.10, 0.16, d)) * 0.36 * data.r);
	} else {
		vec3 c = steel(p.y, 0.09);
		if (ring < aa) c = steel((length(r) - 0.46) * (r.y < 0.0 ? -1.0 : 1.0), 0.11);
		if (grip < aa) c = steel(p.x + 1.42, 0.10);
		if (hub < aa) c = steel(p.y, 0.26);
		if (needle < aa) c = steel(p.y, 0.05) * 1.15;
		if (barrel < aa) {
			c = steel(p.y, 0.42);
			float glass = box(p - vec2(0.05, 0.0), vec2(1.12, 0.23), 0.12);
			if (glass < 0.0) {
				// Жидкость занимает место перед поршнем.
				float level = -1.05 + push * 1.95;
				vec3 liquid = mix(vec3(0.20, 0.36, 0.66), vec3(0.62, 0.84, 1.0), 0.5 - p.y * 1.7);
				vec3 empty = mix(vec3(0.16, 0.18, 0.26), vec3(0.42, 0.46, 0.55), 0.5 - p.y * 1.7);
				c = p.x > level ? liquid : empty;
				if (abs(p.x - level) < 0.07) c = vec3(0.07, 0.08, 0.12);
				float mark = abs(fract(p.x * 6.0) - 0.5);
				if (mark > 0.42 && p.y > 0.06) c *= 0.35;
				c += vec3(0.9) * exp(-pow((p.y + 0.13) * 22.0, 2.0)) * 0.55;
				c *= smoothstep(0.0, 0.05, -glass) * 0.5 + 0.5;
			}
		}
		c *= mix(0.4, 1.0, smoothstep(0.0, 0.05, -d));
		float a = (1.0 - smoothstep(-aa, aa, d)) * data.r;
		COLOR = vec4(c * a, a);
	}
}
