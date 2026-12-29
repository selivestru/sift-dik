shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Толстое сердце: золотой ободок, внутри выпуклая мятная эмаль. Поворачивается вокруг вертикали.
uniform float yaw = 0.0;
uniform float heat = 0.0;
uniform float fade = 1.0;
const float DEPTH = 0.17;
const float RIM = 0.085;

float dot2(vec2 v) { return dot(v, v); }

// Расстояние до края сердца, внутри отрицательное.
float heart(vec2 p) {
	p.x = abs(p.x);
	if (p.y + p.x > 1.0) { return sqrt(dot2(p - vec2(0.25, 0.75))) - sqrt(2.0) / 4.0; }
	return sqrt(min(dot2(p - vec2(0.0, 1.0)), dot2(p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 0.74;
	p.y = 0.56 - p.y;
	float c = cos(yaw);
	float turn = sin(yaw) * (c < 0.0 ? -1.0 : 1.0);
	float narrow = max(abs(c), 0.06);
	float aa = fwidth(p.y) * 1.2;
	// Боковая стенка — след переднего контура, уходящий вглубь.
	float side = 0.0;
	for (int i = 0; i <= 8; i++) {
		float shift = turn * DEPTH * (float(i) / 4.0 - 1.0) * 0.5;
		float d = heart(vec2((p.x - shift) / narrow, p.y));
		side = max(side, 1.0 - smoothstep(-aa, aa, d));
	}
	vec2 q = vec2((p.x - turn * DEPTH * 0.5) / narrow, p.y);
	float d = heart(q);
	float front = 1.0 - smoothstep(-aa / narrow, aa / narrow, d);
	const float e = 0.012;
	vec2 out_dir = vec2(heart(q + vec2(e, 0.0)) - heart(q - vec2(e, 0.0)), heart(q + vec2(0.0, e)) - heart(q - vec2(0.0, e))) / (2.0 * e);
	float metal = smoothstep(-RIM - 0.012, -RIM + 0.008, d);
	// Ободок круглый в сечении, эмаль — пологий купол.
	float bevel = clamp((d + RIM * 0.5) / (RIM * 0.5), -1.0, 1.0);
	float dome = 0.85 * (1.0 - smoothstep(0.0, 0.34, -d - RIM));
	vec3 n = normalize(vec3(out_dir * mix(dome, bevel * 1.3, metal), 1.0));
	n = vec3(n.x * c + n.z * turn, n.y, n.z * abs(c));
	vec3 l = normalize(vec3(-0.5, 0.72, 0.62));
	float lit = max(dot(n, l), 0.0);
	float shine = pow(max(dot(reflect(-l, n), vec3(0.0, 0.0, 1.0)), 0.0), 26.0);
	float low = pow(max(dot(n, normalize(vec3(0.6, -0.7, 0.35))), 0.0), 4.0);
	vec3 gold = vec3(1.0, 0.72, 0.28) * (0.20 + 0.95 * lit) + vec3(1.0, 0.95, 0.8) * shine + vec3(0.2, 0.7, 0.5) * low * 0.3;
	vec3 enamel = mix(vec3(0.02, 0.34, 0.25), vec3(0.16, 0.95, 0.60), lit) + vec3(1.0) * shine * 0.9 + vec3(0.25, 0.9, 0.6) * low * 0.35;
	vec3 wall = vec3(0.62, 0.38, 0.12) * (0.35 + 0.65 * clamp(p.y, 0.0, 1.0));
	vec3 color = mix(wall, mix(enamel, gold, metal), front);
	color = mix(color, vec3(0.90, 1.0, 0.94) * 1.2, heat);
	COLOR = vec4(color, 1.0) * side * fade;
}
