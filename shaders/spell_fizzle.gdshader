shader_type canvas_item;
render_mode unshaded;
// Значок заклинания целиком: рисунок, золотой ободок и кольцо владельца.
// COLOR: r — остывание, g — свет, b — сторона, a — прозрачность.
varying vec4 v;
void vertex() { v = COLOR; }
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 36.0;
	float r = length(p);
	float enemy = step(0.5, v.b);
	vec3 c = texture(TEXTURE, clamp(p / 56.0 + 0.5, 0.0, 1.0)).rgb;
	// Выпуклый край: сверху слева блик, снизу справа тень.
	float slope = dot(p / max(r, 0.01), normalize(vec2(-0.5, -0.8)));
	c *= 1.0 + 0.45 * slope * smoothstep(17.0, 28.0, r);
	vec3 gold = vec3(0.86, 0.73, 0.48) * (0.85 + 0.6 * slope);
	vec3 owner = mix(vec3(0.40, 0.87, 0.95), vec3(1.0, 0.51, 0.55), enemy) * (0.85 + 0.35 * slope);
	c = mix(c, vec3(0.04, 0.07, 0.13), smoothstep(27.6, 28.4, r));
	c = mix(c, gold, smoothstep(27.8, 28.6, r) * (1.0 - smoothstep(29.6, 30.4, r)));
	c = mix(c, owner, smoothstep(30.0, 30.8, r));
	float mono = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(mono) * vec3(0.55, 0.60, 0.70), v.r);
	c *= v.g * 2.0;
	float a = v.a * (1.0 - smoothstep(32.6, 33.6, r));
	COLOR = vec4(c, a);
}
