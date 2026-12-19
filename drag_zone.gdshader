shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 extent;
uniform float elapsed;
uniform vec2 battle_size;
uniform vec2 bench_size;
uniform float bench_y;
uniform float corner_radius;
uniform float margin;
uniform float strength;
uniform float accepted;
uniform bool combat;

float rim_distance(vec2 p, vec2 half_size, float radius) {
	vec2 q=abs(p)-half_size+radius;
	return length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-radius;
}

float bell(float x) {
	return exp(-x*x);
}

void fragment() {
	vec2 p=UV*extent-vec2(margin);
	float height=battle_size.y;
	float x=abs(p.x-battle_size.x*0.5);
	float y=p.y/height;
	float rise=1.0-y;
	float cycle=fract(elapsed*0.57);
	float front=cycle*1.66-0.32;
	float wave=bell((rise-front+0.045*sin(0.013*x+elapsed*3.0))*5.5);
	float breath=0.5+0.5*sin(elapsed*3.2);
	float d=rim_distance(p-battle_size*.5,battle_size*.5,corner_radius);
	float inside=1.0-smoothstep(-4.0,2.0,d);
	float falloff=smoothstep(0.0,0.65,y);
	float rim=bell(d/2.7)*0.76+bell(d/11.0)*0.46+bell(d/32.0)*0.21;
	vec3 base=combat ? vec3(1.0,0.30,0.055) : vec3(0.09,0.51,1.0);
	vec3 edge=combat ? vec3(1.0,0.49,0.23) : vec3(0.24,0.69,1.0);
	float illumination=0.08+0.13*falloff+0.055*breath;
	float emphasis=0.8+0.2*accepted;
	vec3 light=base*inside*(illumination+wave*(combat ? 0.26 : 0.09));
	light+=edge*rim*(0.16+0.56*falloff+0.36*wave);
	light+=vec3(0.49,0.20,0.94)*bell(d/7.0)*falloff*.34;
	// Two softly feathered arrows pointing toward the opponent.
	float line=p.y-height*.735+sin(elapsed*3.2)*5.0-x*.38;
	float arrow=min(abs(line),abs(line-15.0));
	light+=edge*(bell(arrow/3.3)*.57+bell(arrow/10.0)*.32)*(1.0-smoothstep(30.0,93.0,x))*(.75+.25*breath);
	// Fade along each rounded boundary before reaching the rectangular draw surface.
	light*=smoothstep(0.0,.14,y)*(1.0-smoothstep(0.0,margin,d));
	if (!combat) {
		float b=rim_distance(vec2(x,p.y-bench_y-bench_size.y*.5),bench_size*.5,corner_radius);
		float halo=.13*(1.0-smoothstep(-8.0,0.0,b))+.45*bell(b/5.0)+.23*bell(b/16.0);
		light+=vec3(.12,.43,1.0)*halo*(.8+.2*breath)*(1.0-smoothstep(0.0,margin,b));
	}
	COLOR=vec4(light,strength*emphasis);
}
