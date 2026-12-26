shader_type canvas_item;
// Предумноженная прозрачность: тень затемняет поле, жар прибавляет свет, звенья ложатся сверху.
render_mode unshaded, blend_premul_alpha;

// Две кованые цепи между атакующим и целью. Координаты в пикселях поля.
uniform vec2 from_edge; // середина кромки атакующего
uniform vec2 to_edge;   // середина кромки цели
uniform vec2 widths;    // половины ширины карт
uniform vec3 tint : source_color = vec3(1.0, 0.73, 0.24);
uniform float time = -1.0; // секунды после захвата, до него отрицательные
uniform float reach = 0.0; // какая часть цепи уже вылетела
uniform float sway = 0.0;  // время покачивания, пока врага держат мышью
const float STEP = 12.5;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

// Звено с бликом и тенью на округлых боках: плашмя или ребром.
vec4 link(vec2 q, bool edge_on, vec3 metal) {
	vec2 bend = vec2(q.x, max(abs(q.y) - 4.6, 0.0) * sign(q.y));
	float span = length(bend);
	float ring = edge_on ? length(vec2(q.x, max(abs(q.y) - 7.0, 0.0))) : abs(span - 5.0);
	const float THICK = 2.5;
	vec2 away = edge_on ? vec2(q.x, 0.0) / max(abs(q.x), 0.01) : bend / max(span, 0.01) * sign(span - 5.0);
	float k = clamp(ring / THICK, 0.0, 1.0);
	vec3 n = normalize(vec3(away * k, sqrt(1.0 - k * k) + 0.05));
	vec3 l = normalize(vec3(-0.5, -0.7, 0.65));
	float diffuse = max(dot(n, l), 0.0);
	float shine = pow(max(reflect(-l, n).z, 0.0), 22.0);
	float bounce = max(dot(n, normalize(vec3(0.5, 0.8, 0.2))), 0.0);
	vec3 color = metal * (0.10 + 0.85 * diffuse + 0.28 * bounce) + vec3(1.0, 0.96, 0.88) * shine * 0.95;
	return vec4(color, 1.0 - smoothstep(THICK - 0.7, THICK + 0.3, ring));
}

void fragment() {
	bool hit = time >= 0.0;
	float t = max(time, 0.0);
	float f = to_edge.y < from_edge.y ? -1.0 : 1.0;
	float gap = max((to_edge.y - from_edge.y) * f, 1.0);
	float y = (pos.y - from_edge.y) * f;
	float u = y / gap;
	float k = clamp(u, 0.0, 1.0);
	float x = pos.x - mix(from_edge.x, to_edge.x, k);
	float place = mix(widths.x, widths.y, k) * 0.72;
	// После рывка цепь сгорает от цели к атакующему.
	float burn = hit ? 1.0 - 1.12 * smoothstep(0.34, 0.62, t) : 1.0;
	float inside = step(0.0, u) * step(u, min(burn, reach));
	// До рывка цепь провисает, затем натягивается и дрожит.
	float slack = hit ? 9.0 * cos(t * 62.0) * exp(-t * 9.0) : 9.0 + 2.5 * sin(sway * 2.6);
	float along = y - (hit ? 10.0 * (1.0 - exp(-t * 30.0)) : 0.0);
	float heat = hit ? exp(-t * 11.0) : 0.0;
	vec3 metal = mix(tint, vec3(1.0, 0.9, 0.75), 0.12);
	float shade = 0.0;
	vec4 solid = vec4(0.0);
	vec3 glow = vec3(0.0);
	for (int side = -1; side <= 1; side += 2) {
		float s = float(side);
		float qx = x - s * (place + slack * sin(k * PI));
		float shadow = (qx - 9.0) / 8.0;
		shade = max(shade, 0.55 * exp(-shadow * shadow) * inside);
		for (int i = -1; i <= 1; i++) {
			float index = floor(along / STEP) + float(i);
			vec4 one = link(vec2(qx, along - (index + 0.5) * STEP), mod(index, 2.0) > 0.5, metal);
			one.a *= inside;
			solid = mix(solid, vec4(one.rgb, 1.0), one.a);
		}
		float halo = exp(-qx * qx / 210.0) * inside;
		glow += tint * halo * (0.10 + 0.9 * heat);
		if (hit) {
			if (burn < 1.0) {
				float ember = (u - burn) * gap;
				glow += mix(tint, vec3(1.0, 0.95, 0.85), 0.5) * exp(-ember * ember / 121.0 - qx * qx / 60.0) * 1.5 * smoothstep(-0.12, 0.0, burn);
			}
			// Вспышка в месте, где цепь держит край карты.
			vec2 m = pos - to_edge - vec2(s * widths.y * 0.72, 0.0);
			float flash = exp(-dot(m, m) / 130.0) + 0.7 * exp(-m.y * m.y / 5.0 - m.x * m.x / 1100.0);
			glow += mix(tint, vec3(1.0), 0.7) * flash * exp(-t * 13.0) * 1.6;
		}
	}
	solid.rgb += mix(tint, vec3(1.0), 0.6) * heat * 0.8;
	COLOR = vec4(solid.rgb * solid.a + glow, solid.a + shade * (1.0 - solid.a));
}
