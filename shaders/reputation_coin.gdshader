shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Толстый жетон: луч пересекает цилиндр, плюс и ободок выпуклые, внутри эмаль.
uniform mat3 rot = mat3(1.0);
uniform float heat = 0.0;
uniform float fade = 1.0;
const float H = 0.17;

float relief(vec2 q) {
	float r = length(q);
	vec2 a = abs(q);
	float plus = min(max(a.x - 0.50, a.y - 0.165), max(a.y - 0.50, a.x - 0.165));
	float rim = smoothstep(0.76, 0.83, r) * (1.0 - smoothstep(0.93, 1.0, r));
	return max(rim, 1.0 - smoothstep(-0.07, 0.035, plus));
}
vec3 env(vec3 d) {
	float top = smoothstep(0.3, 0.8, dot(d, normalize(vec3(-0.5, -0.75, 0.45))));
	float low = smoothstep(0.5, 0.95, dot(d, normalize(vec3(0.6, 0.7, 0.3))));
	return vec3(0.06, 0.08, 0.10) + vec3(1.0, 0.98, 0.9) * top * 1.2 + vec3(0.2, 0.75, 0.55) * low * 0.5;
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.12;
	mat3 inv = transpose(rot);
	vec3 o = inv * vec3(p, 0.0);
	vec3 d = inv * vec3(0.0, 0.0, -1.0);
	float dz = abs(d.z) < 1e-4 ? 1e-4 : d.z;
	float s = sign(dz);
	float slab_in = (-s * H - o.z) / dz;
	float slab_out = (s * H - o.z) / dz;
	float a = max(dot(d.xy, d.xy), 1e-6);
	float b = dot(o.xy, d.xy);
	float c = dot(o.xy, o.xy) - 1.0;
	float disc = b * b - a * c;
	float root = sqrt(max(disc, 0.0));
	float cyl_in = (-b - root) / a;
	float cyl_out = (-b + root) / a;
	float near = max(slab_in, cyl_in);
	float far = min(slab_out, cyl_out);
	float aa = fwidth(p.x) * 2.0;
	float cover = disc > 0.0 ? smoothstep(0.0, aa, far - near) : 0.0;
	if (cover <= 0.0) { COLOR = vec4(0.0); }
	else {
		vec3 hit = o + d * near;
		vec3 n;
		float metal = 1.0;
		if (slab_in > cyl_in) {
			vec2 q = hit.xy;
			const float e = 0.02;
			vec2 g = vec2(relief(q + vec2(e, 0.0)) - relief(q - vec2(e, 0.0)), relief(q + vec2(0.0, e)) - relief(q - vec2(0.0, e))) / (2.0 * e);
			n = normalize(vec3(-g * 0.13, 1.0)) * vec3(1.0, 1.0, -s);
			metal = smoothstep(0.2, 0.6, relief(q));
			// Лучевая насечка под эмалью.
			float ray = sin(atan(q.y, q.x) * 36.0) * (1.0 - metal);
			n = normalize(n + vec3(-q.y, q.x, 0.0) * ray * 0.16);
		} else {
			n = vec3(hit.xy, 0.0);
			n = normalize(n + vec3(-hit.y, hit.x, 0.0) * sin(atan(hit.y, hit.x) * 60.0) * 0.55);
		}
		vec3 wn = rot * n;
		vec3 l = normalize(vec3(-0.5, -0.7, 0.62));
		float lit = max(dot(wn, l), 0.0);
		vec3 r = reflect(vec3(0.0, 0.0, -1.0), wn);
		vec3 gold = vec3(1.0, 0.70, 0.26) * (0.16 + 0.75 * lit + env(r) * 0.85);
		float depth = length(hit.xy);
		vec3 enamel = mix(vec3(0.10, 0.80, 0.52), vec3(0.01, 0.22, 0.18), smoothstep(0.0, 0.85, depth)) * (0.35 + 0.8 * lit) + env(r) * 0.28;
		vec3 color = mix(enamel, gold, metal);
		color = mix(color, vec3(0.88, 1.0, 0.92) * 1.25, heat);
		COLOR = vec4(color, 1.0) * cover * fade;
	}
}
