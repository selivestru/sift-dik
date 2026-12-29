shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Красный водяной пистолет с карты. Ствол смотрит вправо, форма задана картой высот.
uniform float angle = 0.0;
uniform float flip = 1.0;
uniform float fade = 1.0;
uniform float shadow = 0.0;
uniform float squeeze = 0.0;

// Возвращает высоту, запас до края и материал: 0 корпус, 1 курок, 2 сопло.
vec3 shape(vec2 p) {
	float u = (p.x - 0.12) / (p.x > 0.12 ? 0.74 : 1.05);
	float half_h = 0.35 * pow(max(0.0, 1.0 - u * u), 0.62);
	float body = sqrt(max(0.0, half_h * half_h - p.y * p.y));
	vec3 best = vec3(body, half_h - abs(p.y) - (abs(u) > 1.0 ? 1.0 : 0.0), 0.0);
	// Боковое крыло лежит на корпусе.
	vec2 w = (p - vec2(0.10, 0.02)) / vec2(0.27, 0.075);
	best.x += 0.09 * sqrt(max(0.0, 1.0 - dot(w, w)));
	// Рукоять немного отклонена назад.
	vec2 g = p - vec2(-0.16, -0.58);
	g.x += g.y * -0.13;
	vec2 gd = vec2(0.155, 0.36) - abs(g);
	float grip = min(gd.x, gd.y);
	if (grip > 0.0 && best.y < 0.02) {
		float gh = 0.17 * sqrt(max(0.0, 1.0 - pow(g.x / 0.155, 2.0))) * smoothstep(0.0, 0.05, gd.y);
		if (gh > best.x) { best = vec3(gh, max(best.y, grip), 0.0); }
	}
	// Курок утапливается при выстреле.
	vec2 t = p - vec2(0.10 - 0.07 * squeeze, -0.42);
	vec2 td = vec2(0.05, 0.12) - abs(t);
	float tr = min(td.x, td.y);
	if (tr > 0.0 && best.y < 0.01) { best = vec3(0.06 + min(tr, 0.03), tr, 1.0); }
	// Ребристый киль наверху.
	vec2 f = p - vec2(-0.30, 0.38);
	f.x += f.y * 0.45;
	vec2 fd = vec2(0.17, 0.20) - abs(f);
	float fin = min(fd.x, fd.y);
	if (fin > 0.0 && best.y < 0.03) {
		float fh = 0.09 + 0.035 * cos(f.y * 62.0) * smoothstep(0.0, 0.04, fd.x) + min(fin, 0.04);
		if (fh > best.x) { best = vec3(fh, max(best.y, fin), 0.0); }
	}
	vec2 nd = vec2(0.085, 0.085) - abs(p - vec2(0.87, 0.0));
	float nz = min(nd.x, nd.y);
	if (nz > 0.0) { best = vec3(0.10 + sqrt(max(0.0, 0.0072 - p.y * p.y)), max(best.y, nz), 2.0); }
	return best;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.12;
	p.y = -p.y;
	vec3 s = shape(p);
	float aa = fwidth(p.x) * 1.3;
	float cover = smoothstep(0.0, aa, s.y);
	if (shadow > 0.5) {
		float soft = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785;
			soft += smoothstep(-0.02, 0.06, shape(p + vec2(cos(a), sin(a)) * 0.07).y);
		}
		COLOR = vec4(0.0, 0.0, 0.0, 0.40 * soft / 8.0 * fade);
	} else {
		const float e = 0.014;
		vec2 grad = vec2(shape(p + vec2(e, 0.0)).x - shape(p - vec2(e, 0.0)).x, shape(p + vec2(0.0, e)).x - shape(p - vec2(0.0, e)).x) / (2.0 * e);
		vec3 n = normalize(vec3(-clamp(grad, vec2(-4.0), vec2(4.0)), 1.0));
		// Свет неподвижен, а пистолет крутится, поэтому нормаль переводим в экран.
		n.y *= flip;
		float c = cos(angle);
		float d = sin(angle);
		n.xy = vec2(n.x * c + n.y * d, -n.x * d + n.y * c);
		vec3 l = normalize(vec3(-0.45, 0.75, 0.65));
		float lit = max(dot(n, l), 0.0);
		vec3 r = reflect(vec3(0.0, 0.0, -1.0), n);
		float spec = pow(max(dot(r, l), 0.0), 40.0);
		float window = smoothstep(0.72, 0.80, dot(r, normalize(vec3(-0.25, 0.80, 0.55)))) * 0.38;
		float rim = pow(1.0 - n.z, 2.5);
		vec3 base = s.z > 1.5 ? vec3(1.0, 0.82, 0.12) : (s.z > 0.5 ? vec3(0.90, 0.95, 0.98) : vec3(0.93, 0.13, 0.15));
		vec3 color = base * (0.22 + 0.88 * lit) + vec3(1.0, 0.92, 0.88) * (spec + window) + vec3(0.45, 0.65, 0.95) * rim * 0.22;
		COLOR = vec4(color, 1.0) * cover * fade;
	}
}
