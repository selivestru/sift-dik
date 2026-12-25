shader_type canvas_item;
uniform float sweep = -1.0;
// Карта белеет точно по своему силуэту.
uniform float glow = 0.0;
uniform vec3 glow_color : source_color = vec3(0.75, 0.91, 1.0);
void fragment(){
    vec4 c = COLOR;
    if (abs(TEXTURE_PIXEL_SIZE.x * 800.0 - 1.0) < 0.001) {
        float d = UV.x + 0.46 * UV.y - sweep;
        float gleam = 0.38 * exp(-d*d*100.0) + 0.56 * exp(-d*d*1800.0);
        c.rgb += vec3(1.0,0.96,0.83)*gleam*smoothstep(0.24,0.86,max(c.r,c.b));
    }
    c.rgb = mix(c.rgb, glow_color, glow);
    COLOR = c;
}
