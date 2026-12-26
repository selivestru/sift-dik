shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Гранёный кристалл: луч пересекает выпуклый многогранник, внутри преломляется.
uniform mat3 rot = mat3(1.0);
uniform float heat = 0.0;

vec3 env(vec3 d) {
	float top = smoothstep(0.35, 0.75, dot(d, normalize(vec3(-0.5, -0.75, 0.45))));
	float rim = smoothstep(0.55, 0.9, dot(d, normalize(vec3(0.8, 0.35, 0.2))));
	float gold = smoothstep(0.6, 0.95, dot(d, normalize(vec3(0.1, 0.9, 0.3))));
	return vec3(0.02, 0.09, 0.17) + vec3(0.95, 1.0, 1.0) * top * 1.25 + vec3(0.15, 0.7, 0.85) * rim + vec3(1.0, 0.68, 0.25) * gold * 0.8;
}

vec4 plane(int i) {
	float a = (float(i % 6) + 0.5) * 1.0471976;
	if (i < 6) { return vec4(cos(a), 0.0, sin(a), 0.50); }
	float s = i < 12 ? 1.0 : -1.0;
	return vec4(normalize(vec3(cos(a), 0.62 * s, sin(a))), i < 12 ? 0.56 : 0.62);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.15;
	vec3 o = transpose(rot) * vec3(p, 0.0);
	vec3 d = transpose(rot) * vec3(0.0, 0.0, -1.0);
	float near = -9.0; float second = -9.0; float far = 9.0; vec3 n = vec3(0.0);
	float miss = 0.0;
	for (int i = 0; i < 18; i++) {
		vec4 f = plane(i);
		float k = dot(d, f.xyz); float t = (f.w - dot(o, f.xyz)) / (abs(k) < 1e-4 ? 1e-4 : k);
		if (k < 0.0) { if (t > near) { second = near; near = t; n = f.xyz; } else { second = max(second, t); } }
		else { far = min(far, t); }
	}
	float aa = fwidth(p.x) * 1.5;
	float cover = smoothstep(0.0, aa * 2.0, far - near);
	if (cover <= 0.0) { COLOR = vec4(0.0); }
	else {
		vec3 hit = o + d * near;
		vec3 r = refract(d, n, 0.68);
		float out_t = 9.0; vec3 m = n;
		for (int i = 0; i < 18; i++) {
			vec4 f = plane(i);
			float k = dot(r, f.xyz);
			if (k > 1e-4) { float t = (f.w - dot(hit, f.xyz)) / k; if (t < out_t) { out_t = t; m = f.xyz; } }
		}
		vec3 wn = rot * n;
		vec3 inner = rot * reflect(r, m);
		vec3 body = mix(vec3(0.03, 0.30, 0.46), vec3(0.25, 0.93, 1.0), exp(-out_t * 0.9)) * (0.35 + env(inner));
		body += vec3(1.0, 0.72, 0.3) * pow(max(1.0 - length(hit + r * out_t * 0.5) * 1.7, 0.0), 1.5) * 1.3;
		vec3 l = normalize(vec3(-0.5, -0.7, 0.6));
		float fresnel = 0.10 + 0.75 * pow(1.0 - max(wn.z, 0.0), 3.0);
		vec3 color = body * (0.35 + 0.8 * max(dot(wn, l), 0.0)) + env(reflect(vec3(0.0, 0.0, -1.0), wn)) * fresnel;
		// Фаски ловят свет.
		float bevel = 1.0 - smoothstep(0.015, 0.05, near - second);
		color += vec3(0.75, 0.98, 1.0) * bevel * (0.25 + 0.5 * max(dot(wn, l), 0.0));
		color = mix(color, vec3(0.9, 1.0, 1.0) * 1.3, heat);
		COLOR = vec4(color, 1.0) * cover * COLOR.a;
	}
}
