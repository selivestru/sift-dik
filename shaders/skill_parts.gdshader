shader_type canvas_item;
render_mode unshaded;

float hash(float x) {
	return fract(sin(x * 127.1) * 4375.5453);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 d=b-a;
	return length(p-a-d*clamp(dot(p-a,d)/max(dot(d,d),.001),0.0,1.0));
}

// Узлы ломаной. Начало у ячейки характеристики, конец за краем карты.
// Положительный Y направлен в портрет.
vec2 bolt_node(int i, float key, float span) {
	float k=float(i);
	float a=hash(key+k*3.1);
	float b=hash(key+k*7.9+1.3);
	if(i==4) { return vec2(span-3.0,3.0*b-1.5); }
	if(i==0) { return vec2(1.0,mix(-9.0,17.0,b)); }
	// Шаг неровный: рядом встречаются почти отвесные и пологие отрезки.
	return vec2(span*(k+1.05*(a-.5))/4.0,mix(-13.0,25.0,b));
}

// Молния Быстрой атаки бьёт от характеристик к краю карты.
// Новая форма вспыхивает сразу, прежние истончаются и гаснут.
vec4 bolt(vec2 uv, float width, float power, float seed) {
	const float HEIGHT=68.0;
	// Слева остаётся место для слабых нитей вокруг ячейки.
	const float INSET=20.0;
	float span=width-INSET;
	vec2 p=vec2(uv.x*width-INSET,(uv.y-.5)*HEIGHT);
	float t=TIME*8.5+seed*17.0;
	float light=0.0;
	float white=0.0;
	for(int age=0;age<3;age++) {
		float life=fract(t);
		float key=hash(mod(floor(t)-float(age),512.0)*.37+seed*41.0)*97.0;
		float fade=age==0 ? 1.0-.25*life : (age==1 ? .62-.34*life : .28*(1.0-life));
		// Разряд слегка дрожит, пока держит форму.
		vec2 q=p+vec2(0.0,1.6*(hash(floor(TIME*30.0)+floor(p.x/9.0))-.5));
		float d=99.0;
		for(int i=0;i<4;i++) { d=min(d,segment(q,bolt_node(i,key,span),bolt_node(i+1,key,span))); }
		vec2 root=bolt_node(1+int(hash(key+4.0)*3.0),key,span);
		vec2 tip=root+vec2(16.0*(hash(key+6.0)-.5),(root.y>5.0 ? -1.0 : 1.0)*(8.0+8.0*hash(key+8.0)));
		float twig=segment(q,root,tip);
		// Нить обходит ячейку со стороны портрета.
		vec2 start=bolt_node(0,key,span);
		vec2 bend=vec2(-2.0,14.0+4.0*hash(key+2.0));
		float wisp=min(segment(q,start,bend),segment(q,bend,vec2(-INSET*(.5+.45*hash(key+5.0)),15.0)));
		float thick=mix(.2,1.2,fade);
		float core=(1.0-smoothstep(thick-.45,thick+.65,d))*fade;
		float thin=(1.0-smoothstep(.1,1.0,min(twig,wisp+.2)))*fade*.55;
		light=max(light,max(core,thin));
		white=max(white,core*fade);
		light+=fade*(.40*exp(-d*d*.10)+.09*exp(-d*d*.02));
	}
	// Короткая вспышка там, где разряд выходит за рамку.
	vec2 e=p-vec2(span-7.0,0.0);
	light+=.55*exp(-e.y*e.y*.9-e.x*e.x*.035);
	vec2 border=min(uv,1.0-uv)*vec2(width,HEIGHT);
	float edge=smoothstep(0.0,3.0,min(border.x,border.y));
	vec3 color=mix(vec3(.10,.78,.86),vec3(.86,1.0,1.0),clamp(white*1.1,0.0,1.0));
	return vec4(color,clamp(light,0.0,1.0)*edge*power);
}

void fragment() {
	int kind=int(round(COLOR.r*10.0));
	vec4 data=COLOR;
	if(kind==0) { COLOR=bolt(UV,data.a*512.0,data.g,data.b); }
}
