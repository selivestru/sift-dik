shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Монета: луч пересекает толстый цилиндр, на гранях лежат стороны из рендеров автора.
uniform sampler2D front : source_color, filter_linear_mipmap;
uniform sampler2D back : source_color, filter_linear_mipmap;
// Центр и полуоси монеты на рендере в долях его размера.
uniform vec4 front_area = vec4(0.5, 0.5, 0.1, 0.1);
uniform vec4 back_area = vec4(0.5, 0.5, 0.1, 0.1);
uniform mat3 rot = mat3(1.0);
uniform vec3 tint : source_color = vec3(1.0, 0.77, 0.32);
uniform float heat = 0.0;
uniform float fade = 1.0;
const float H = 0.11;

vec3 env(vec3 d) {
	float top = smoothstep(0.25, 0.85, dot(d, normalize(vec3(-0.5, -0.75, 0.45))));
	float low = smoothstep(0.5, 0.95, dot(d, normalize(vec3(0.6, 0.7, 0.3))));
	return vec3(0.05, 0.06, 0.08) + vec3(1.0, 0.97, 0.9) * top + vec3(0.35, 0.55, 0.8) * low * 0.45;
}
vec3 face(vec2 q, float side, vec2 dx, vec2 dy) {
	if (side > 0.0) return textureGrad(front, front_area.xy + q * front_area.zw, dx * front_area.zw, dy * front_area.zw).rgb;
	return textureGrad(back, back_area.xy + q * back_area.zw, dx * back_area.zw, dy * back_area.zw).rgb;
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
	// Производные плоскости грани считаем до ветвлений, иначе на ребре видны швы.
	vec2 plane = (o + d * slab_in).xy;
	plane.y *= -s;
	vec2 dx = clamp(dFdx(plane), vec2(-0.2), vec2(0.2));
	vec2 dy = clamp(dFdy(plane), vec2(-0.2), vec2(0.2));
	float cover = disc > 0.0 ? smoothstep(0.0, aa, far - near) : 0.0;
	if (cover <= 0.0) { COLOR = vec4(0.0); }
	else {
		vec3 hit = o + d * near;
		vec3 base;
		vec3 n;
		if (slab_in > cyl_in) {
			vec2 q = vec2(hit.x, -s * hit.y);
			float side = -s;
			float r = length(q);
			base = face(q, side, dx, dy);
			// Рельеф берём из яркости рендера: блик бежит по нему при вращении.
			const float e = 0.018;
			float gx = dot(face(q + vec2(e, 0.0), side, dx, dy) - face(q - vec2(e, 0.0), side, dx, dy), vec3(0.33));
			float gy = dot(face(q + vec2(0.0, e), side, dx, dy) - face(q - vec2(0.0, e), side, dx, dy), vec3(0.33));
			float rim = smoothstep(0.90, 0.95, r);
			n = normalize(vec3(-gx * 1.3 + q.x * rim * 0.7, (-gy * 1.3 + q.y * rim * 0.7) * -s, -s));
			base = mix(base * 1.45, vec3(0.30, 0.32, 0.36), rim);
		} else {
			n = normalize(vec3(hit.xy, 0.0));
			n = normalize(n + vec3(-hit.y, hit.x, 0.0) * sin(atan(hit.y, hit.x) * 48.0) * 0.4);
			base = vec3(0.26, 0.28, 0.32);
		}
		vec3 wn = rot * n;
		float lit = max(dot(wn, normalize(vec3(-0.5, -0.7, 0.62))), 0.0);
		vec3 r3 = reflect(vec3(0.0, 0.0, -1.0), wn);
		vec3 color = base * (0.45 + 0.95 * lit) + env(r3) * (0.12 + base * 0.55);
		color = mix(color, tint * (0.55 + dot(color, vec3(0.6))), heat);
		COLOR = vec4(color, 1.0) * cover * fade;
	}
}
