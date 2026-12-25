shader_type canvas_item;
render_mode unshaded;

// Волна крика поверх поля: искажает и подсвечивает уже нарисованную картинку.
// time — секунды от главного удара, до него отрицательные.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float time = -1.0;
uniform float front = 0.0;
uniform vec2 center = vec2(640.0, 400.0);
uniform vec2 jolt = vec2(0.0);
varying vec2 pos;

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

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.03 + 7.3) * 0.27 + noise(p * 4.1 - 3.1) * 0.15 + noise(p * 8.3 + 1.7) * 0.08;
}

void vertex() {
	pos = VERTEX;
}

// Толстый вал сжатого воздуха: x — смещение картинки, y — свет и тень на склонах.
vec2 swell(float d, float width) {
	float k = d / width;
	float bump = exp(-k * k * 2.2);
	return vec2(bump, -k * bump * 2.4);
}

void fragment() {
	vec2 unit = vec2(dFdx(SCREEN_UV.x) / dFdx(pos.x), dFdy(SCREEN_UV.y) / dFdy(pos.y));
	vec2 p = pos - center;
	float r = length(p);
	vec2 dir = p / max(r, 0.001);
	float gone = 1.0 - smoothstep(0.35, 1.0, time);
	float charge = smoothstep(-0.95, -0.25, time) * (1.0 - smoothstep(-0.25, -0.12, time));
	vec2 shift = jolt;
	float light = 0.0;
	float split = 0.0;
	float dim = 0.42 * smoothstep(-0.95, -0.3, time) * (1.0 - smoothstep(-0.1, 0.35, time));
	// Гул: воздух у значка мелко дрожит, кольца стягиваются к центру.
	float hum = sin(r * 0.16 + time * 46.0) * exp(-r / 120.0) * charge;
	shift += dir * hum * 7.0;
	light += hum * 0.22;
	if (front > 1.0) {
		float wobble = (fbm(dir * 2.6 + time) - 0.5) * 34.0;
		float strength = (0.35 + 0.65 * smoothstep(0.0, 200.0, front)) * gone;
		// Главный вал и три отголоска за ним.
		for (int i = 0; i < 4; i++) {
			float n = float(i);
			float place = front - n * (74.0 + front * 0.05);
			if (place < 6.0) { continue; }
			float power = strength * (i == 0 ? 1.0 : 0.42 - 0.09 * n);
			vec2 s = swell(r - place - wobble * (i == 0 ? 1.0 : 0.5), i == 0 ? 52.0 : 25.0);
			shift -= dir * s.x * 42.0 * power;
			light += (s.y * 0.30 + s.x * 0.10) * power;
			split += s.x * power;
		}
		float rim = exp(-pow((r - front - wobble - 30.0) / 5.0, 2.0));
		light += rim * 0.34 * strength;
	}
	light += exp(-r * r / 5200.0) * exp(-pow((time + 0.22) / 0.07, 2.0)) * 0.9;
	vec2 uv = SCREEN_UV + shift * unit;
	vec3 color = textureLod(screen, uv, 0.0).rgb;
	if (split > 0.01) {
		vec2 fringe = dir * split * 5.0 * unit;
		color.r = textureLod(screen, uv + fringe, 0.0).r;
		color.b = textureLod(screen, uv - fringe, 0.0).b;
	}
	color *= 1.0 - dim * smoothstep(40.0, 420.0, r + 60.0);
	color += light * vec3(0.86, 0.95, 1.0) * (light > 0.0 ? 0.62 : 0.0) + min(light, 0.0) * color * 1.3;
	COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
