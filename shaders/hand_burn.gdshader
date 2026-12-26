shader_type canvas_item;
// Сгорание целой карты. Карта состоит из многих слоёв, поэтому считаем в её координатах, а не в UV.
// Рисуем только половину по одну сторону трещины: половины расходятся отдельно.
uniform float side = 1.0;
// Расстояние от трещины, до которого дошёл огонь, и до которого карта уже исчезла.
uniform float front = 0.0;
uniform float hole = 0.0;
uniform float cold = 0.0;
// Насколько огонь заходит за трещину, чтобы между половинами не было тёмной щели.
uniform float seam = 0.0;
varying vec2 place;

const vec2 ALONG = vec2(-0.533, 0.846);
const vec2 ACROSS = vec2(0.846, 0.533);

void vertex() {
	place = VERTEX;
}

float hash(float n) {
	return fract(sin(n * 78.233) * 43758.5453);
}

float noise(float x) {
	float f = fract(x);
	return mix(hash(floor(x)), hash(floor(x) + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	vec4 c = COLOR;
	float u = dot(place, ALONG);
	float bend = 30.0 * sin(u * 0.0125 + 0.5) + 16.0 * (noise(u * 0.03 + 7.0) - 0.5);
	float d = (dot(place, ACROSS) - bend) * side;
	if (d < -seam) discard;
	// Языки огня вытянуты поперёк трещины и растут вместе с ней.
	float tongue = pow(noise(u * 0.036 + side * 31.0), 3.0) + 0.4 * pow(noise(u * 0.10 + side * 17.0), 3.0);
	float reach = d - tongue * front * 0.75;
	// Середина сначала сплошь горит и только потом исчезает.
	if (hole > 0.0 && d - tongue * hole * 0.5 < hole) discard;
	c.rgb = mix(c.rgb, c.rgb * vec3(0.42, 0.85, 1.35) + vec3(0.0, 0.10, 0.30), cold);
	// Перед огнём карта успевает раскалиться докрасна.
	float heat = (1.0 - smoothstep(front, front + 10.0 + front * 0.28, reach)) * step(0.01, front);
	c.rgb = mix(c.rgb, vec3(1.0, 0.62, 0.42), heat * 0.65);
	float fire = (1.0 - smoothstep(front - 2.0, front + 1.5, reach)) * step(0.01, front);
	c.rgb = mix(c.rgb, mix(vec3(1.0, 0.98, 0.78), vec3(1.0, 0.84, 0.25), smoothstep(front * 0.35, front, reach)), fire);
	COLOR = c;
}
