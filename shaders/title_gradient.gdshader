shader_type canvas_item;

// Вертикальный перелив букв итога. Тёмная обводка остаётся тёмной.
uniform vec4 top_color : source_color;
uniform vec4 bottom_color : source_color;
uniform float top_y;
uniform float bottom_y;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	float white = step(0.5, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 tint = mix(top_color.rgb, bottom_color.rgb, smoothstep(top_y, bottom_y, height));
	COLOR.rgb = mix(COLOR.rgb, tint, white);
}
