shader_type canvas_item;
render_mode unshaded, blend_add;

// Луч от заклинания к цели. UV.x идёт от значка к цели, цвет задаёт владельца.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying vec4 tint;
varying float span;

void vertex() {
	tint = COLOR;
	span = abs(VERTEX.x) * 2.0;
}

void fragment() {
	float x = UV.x * span;
	float y = (UV.y - 0.5) * 76.0;
	float near = x - 22.0;
	float far = span - 22.0 - x;
	float flow = noise(vec2(x * 0.021 - TIME * 3.1, TIME * 0.8)) - 0.5;
	float curl = noise(vec2(x * 0.055 - TIME * 5.0, y * 0.06 + TIME)) - 0.5;
	float ends = smoothstep(0.0, 70.0, min(near, far));
	float path = y + (flow * 17.0 + curl * 9.0) * ends;
	// Пламя шире у значка и цели, посередине собирается в тонкую нить.
	float width = 5.0 + 11.0 * exp(-max(near, 0.0) / 34.0) + 12.0 * exp(-max(far, 0.0) / 26.0);
	float body = exp(-path * path / (width * width));
	float core = exp(-path * path / 5.0);
	float halo = exp(-path * path / 260.0) * 0.28;
	float grain = 0.62 + 0.75 * noise(vec2(x * 0.045 - TIME * 6.0, y * 0.13));
	float caps = smoothstep(-22.0, 2.0, near) * smoothstep(-22.0, 2.0, far);
	vec3 light = tint.rgb * (body * grain + halo) + vec3(1.0) * core * 0.75;
	COLOR = vec4(light, tint.a * caps);
}
