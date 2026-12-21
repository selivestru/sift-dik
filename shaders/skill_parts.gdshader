shader_type canvas_item;
render_mode unshaded;

float hash(float x) {
	return fract(sin(x * 127.1) * 4375.5453);
}

float jag(float x, float seed) {
	return mix(hash(floor(x) + seed), hash(floor(x) + 1.0 + seed), fract(x)) - 0.5;
}

// Редкие развилки расходятся от основного разряда.
vec4 bolt(vec2 uv, float power, float seed) {
	float t = TIME * 1.45 + seed * 13.0;
	float cycle = floor(t);
	float time = fract(t);
	float phase = hash(cycle + seed * 41.0);
	float burst = smoothstep(0.0, 0.1, time) * (1.0 - smoothstep(0.36, 0.92, time));
	float pulse = 0.42 + burst * (0.36 + 0.38 * phase);
	float key = floor(t * 2.0) * 47.0 + floor(seed * 73.0);
	float y = uv.y + 0.009 * sin(t * 8.0);
	float x = (uv.x - 0.5) * 30.0 - 1.0;
	float path = 10.0 * jag(y * 9.0,key) + 5.0 * jag(y * 21.0,key + 8.0) + 2.5 * jag(y * 46.0,key);
	float d = abs(x - path);
	float split = fract(y * 3.0 + seed);
	float branch = abs(x - path - (split - 0.25) * 16.0);
	float fork = (1.0 - smoothstep(0.25,0.82,split)) * smoothstep(0.22,0.28,split) * exp(-branch * branch);
	float flash = exp(-pow(abs(y - fract(t * 1.6)), 2.0) * 65.0);
	float glow = exp(-0.073 * d * d);
	float core = 1.0 - smoothstep(0.32,1.65,d);
	float fade = smoothstep(0.0,0.09,min(uv.y,1.0-uv.y));
	vec3 color = mix(vec3(1.0,0.30,0.005),vec3(1.0,0.81,0.06),core);
	color = mix(color,vec3(1.0,1.0,0.83),core * (0.47+flash*0.5));
	return vec4(color,fade * power * min(1.0,(pulse + flash*.39)*(glow*.64+core+fork*.8)));
}

// Накладка с фаской, стальным бликом и круглой заклёпкой.
vec4 plate(vec2 uv, float seed) {
	vec2 p = uv * 32.0 - 12.0;
	float lo = min(p.x,p.y);
	float hi = max(p.x,p.y);
	float d = max(max(-lo,hi-22.0),max(4.0-p.x-p.y, min(lo-6.5,p.x+p.y-16.0)));
	d = max(d,hi+lo*.8-22.0);
	float bevel = 1.0-smoothstep(0.35,1.9,abs(d+1.9));
	float band = 0.5+0.5*cos((p.x+p.y)*.46);
	float sweep = fract(TIME*.31+seed)*70.0-14.0;
	float sheen = exp(-0.055*pow(abs(p.x+p.y-sweep),2.0));
	vec3 steel = mix(vec3(.19,.26,.36),vec3(.76,.84,.94),.23+band*.65);
	steel += vec3(.5)*bevel + vec3(.62)*sheen;
	float r = length(p-vec2(5.7));
	steel = mix(steel,vec3(.045,.065,.11),1.0-smoothstep(3.15,3.9,r));
	steel = mix(steel,mix(vec3(.24,.32,.43),vec3(1.0),clamp((14.2-p.x-p.y)*.2,0.0,1.0)),1.0-smoothstep(2.0,2.9,r));
	steel = mix(steel,vec3(.055,.08,.145),smoothstep(-1.1,-.22,d));
	return vec4(steel,1.0-smoothstep(-.6,.6,d));
}

vec4 links(vec2 uv, float span, float power, bool gold) {
	float n=max(2.0,round(span/7.0)-1.0);
	vec2 p=vec2((uv.x-.5)*(n+.8)+n*.5, (uv.y-.5)*19.0);
	float d=20.0;
	float shine=0.0;
	for (int i=-1;i<=1;i++) {
		float k=floor(p.x)+float(i);
		if (k<0.0 || k>=n) {continue;}
		float x=(p.x-k-.5)*7.0;
		float y=p.y;
		float thin=mod(k,2.0);
		vec2 q=vec2(max(abs(x)-2.5,0.0),y);
		float ring=abs(length(q)-mix(3.3,1.5,thin))-1.48;
		if (ring<d) {
			d=ring;
			shine=.5+.5*cos(y*1.24+x*.49+.7);
		}
	}
	float pulse=.5+.5*sin(TIME*2.2+p.x*.85);
	vec3 light=gold ? vec3(1.0,.73,.13) : vec3(.72,.20,1.0);
	vec3 metal=mix(vec3(.074,.038,.14),light,shine*.81+.13);
	metal+=vec3(.6,.49,.72)*pow(shine,6.0)*(.5+.5*pulse);
	metal=mix(metal,vec3(.048,.018,.09),smoothstep(-.75,.0,d));
	float shape=1.0-smoothstep(-.25,.65,d);
	float halo=(.38+.35*pulse)*exp(-.13*d*d);
	return vec4(mix(light,metal,shape),power*max(shape,halo));
}

void fragment() {
	int kind=int(round(COLOR.r*10.0));
	vec4 data=COLOR;
	if(kind==0) { COLOR=bolt(UV,data.g,data.b); }
	else if(kind==1) { COLOR=plate(UV,data.b); }
	else { COLOR=links(UV,data.a*512.0,data.g,kind==3); }
}
