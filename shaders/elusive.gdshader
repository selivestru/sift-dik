shader_type canvas_item;
render_mode unshaded;

// Два мягких потока и тонкая светлая нить вдоль закруглённой рамки.
void fragment() {
	vec2 half_size = COLOR.rg * 127.5;
	float badge_half = COLOR.b * 127.5;
	float side = COLOR.a > 0.75 ? -1.0 : 1.0;
	vec2 p = (UV * 2.0 - 1.0) * (half_size + 12.0);
	vec2 q = abs(p) - half_size + 6.0;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x,q.y),0.0) - 6.0;
	float t = TIME * 1.18;
	float phase = p.y * 0.083 + p.x * 0.049 + t;
	float wave = sin(phase) + 0.6 * sin(phase * 1.6 + t * 0.7);
	float veil = edge + 2.8 + wave * 3.2;
	float strand = edge + 1.4 + 2.8 * sin(p.y * 0.13 - p.x * 0.067 - t * 1.4);
	float light = 0.55 + 0.45 * sin(phase - t * 2.4);
	float fog = exp(-veil * veil * 0.022);
	float ribbon = exp(-strand * strand * 0.26) * light;
	float glint = exp(-veil * veil * 0.76) * (1.0 - light);
	float mask = smoothstep(badge_half - 3.0, badge_half + 6.0, abs(p.x))
		+ 1.0 - smoothstep(half_size.y - 24.0, half_size.y - 17.0, p.y * side);
	float rail = smoothstep(half_size.x - 11.0, half_size.x - 2.0, abs(p.x));
	mask = min(1.0, mask) * mix(1.0, rail, smoothstep(half_size.y - 33.0, half_size.y - 22.0, -p.y * side));
	float alpha = (fog * 0.47 + ribbon * 0.62 + glint * 0.74) * mask;
	vec3 tint = mix(vec3(0.72,0.51,1.0), vec3(1.0,0.96,1.0), min(1.0, ribbon + glint + 0.15));
	COLOR = vec4(tint, min(0.95, alpha) * (1.0 - smoothstep(8.0,12.0,edge)));
}
