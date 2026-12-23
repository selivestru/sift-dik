shader_type canvas_item;
render_mode unshaded, blend_add;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = dot(p, p);
	COLOR.a *= max(0.0, exp(-4.8 * d) - 0.009);
}
