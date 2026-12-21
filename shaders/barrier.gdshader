shader_type canvas_item;
render_mode unshaded;

// Размер рамки, ширина плашки и сторона кодируются так же, как для Изворотливости.
void fragment() {
	vec2 half_size = COLOR.rg * 127.5;
	float badge_half = COLOR.b * 127.5;
	vec2 p = (UV * 2.0 - 1.0) * (half_size + 12.0);
	p.y *= COLOR.a > 0.75 ? -1.0 : 1.0;
	vec2 q = abs(p) - half_size + 7.0;
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 7.0;
	float t = TIME * 1.65;
	float sweep = 0.5 + 0.5 * sin(t + p.x * 0.054 + p.y * 0.036);
	float corner = smoothstep(0.75, 1.35, length(p / half_size));
	float rim = 1.0 - smoothstep(1.3, 3.2, abs(d + 1.0));
	float outside = exp(-0.036 * d * d);
	float inside = exp(min(d, 0.0) / (6.0 + 8.0 * corner + 2.0 * sweep));
	float glow = mix(inside, outside, smoothstep(-1.0, 1.0, d));
	// Янтарная дуга над панелью характеристик.
	float crest = exp(-0.00095 * p.x * p.x);
	float arc = p.y + half_size.y + crest * (5.0 + sweep);
	float flare = exp(-0.09 * arc * arc) * crest;
	float bright = clamp(rim * 0.58 + corner * sweep * 0.84 + flare, 0.0, 1.0);
	vec3 gold = mix(vec3(1.0, 0.43, 0.015), vec3(1.0, 0.84, 0.12), 0.36 * glow + 0.55 * rim);
	gold = mix(gold, vec3(1.0, 0.99, 0.74), bright * bright);
	float alpha = max(rim, glow * (0.78 + 0.41 * corner + 0.16 * sweep)) + flare * 0.78;
	// Оставляем цифры и всю шестигранную плашку открытыми.
	float by = abs(p.y - half_size.y);
	float badge = max(by - 13.0, abs(p.x) + by * (10.0 / 13.0) - badge_half);
	float rail = smoothstep(half_size.y - 34.0, half_size.y - 26.0, -p.y);
	float digits = rail * (1.0 - smoothstep(33.0, 46.0, abs(p.x))) * smoothstep(3.0, 9.0, p.y + half_size.y);
	alpha *= smoothstep(0.3, 1.8, badge) * (1.0 - digits) * (1.0 - smoothstep(9.0, 12.0, d));
	COLOR = vec4(gold, min(alpha, 1.0));
}
