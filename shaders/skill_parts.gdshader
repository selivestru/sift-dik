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

// Две половины сходятся над здоровьем, затем герб сжимается до размера ячейки.
vec4 armor(vec2 uv, float t) {
	vec2 p=(uv-.5)*vec2(160.,118.);
	float join= smoothstep(.13,.34,t);
	float shrink=smoothstep(.62,.81,t);
	float gap=36.*(1.-join);
	vec2 q=vec2(abs(p.x)-gap,p.y)/mix(1.,.4,shrink);
	float edge=min(1.,q.x);
	float bottom=35.-q.x*.60;
	float outer=23.+8.*(1.-smoothstep(-22.,-13.,q.y));
	float notch=step(5.,q.x)*step(q.x,14.);
	float top=-34.+notch*10.;
	float d=min(min(outer-q.x,edge),min(q.y-top,bottom-q.y));
	float mask=smoothstep(-.65,.65,d)*smoothstep(.08,.17,t)*(1.-smoothstep(.73,.82,t));
	float shade=clamp(.58-q.y*.016+.12*sign(p.x),0.,1.);
	vec3 col=mix(vec3(.39,.17,.015),vec3(1.,.81,.16),shade);
	col+=.17*(1.-smoothstep(0.,2.,outer-q.x));
	float sweep=q.y-.33*p.x-mix(55.,-58.,smoothstep(.36,.65,t));
	col+=vec3(.95,.79,.34)*(1.-smoothstep(4.,8.,abs(sweep)));
	float pulse=1.-smoothstep(.0,.095,abs(t-.34));
	float seam=exp(-.14*abs(q.x))*pulse*(1.-smoothstep(29.,53.,abs(p.y)));
	float halo=exp(-dot(p,p)*.00085)*smoothstep(.1,.3,t)*(1.-smoothstep(.64,.85,t));
	float flare=exp(-dot(p,p)*.002)*max(0.,1.-abs(t-.78)*14.);
	float sparks=0.;
	for(int i=0;i<12;i++){
		float angle=float(i)*.523599;
		vec2 dir=vec2(cos(angle),sin(angle));
		vec2 spark=p-dir*vec2(21.,11.)*(1.+max(0.,t-.75)*(5.+hash(float(i))*5.));
		sparks+=exp(-dot(spark,spark)*.42)*smoothstep(.74,.8,t)*(1.-smoothstep(.81,1.,t));
	}
	vec3 light=mix(vec3(1.,.72,.17),vec3(1.,1.,.86),clamp(seam+sparks+flare,0.,1.));
	return vec4(mix(light,col,mask)+seam+flare,clamp(mask+seam+halo*.47+flare+sparks,0.,1.));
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
	if(kind==0) { COLOR=bolt(UV,data.a*512.0,data.g,data.b); }
	else if(kind==1) { COLOR=armor(UV,data.g); }
	else if(kind==4) {
		float phase=UV.y*21.0-TIME*5.5+data.b*6.28;
		float heat=0.62+0.22*sin(phase)+0.16*sin(phase*1.7);
		float edge=abs(UV.x-0.55-0.1*sin(phase));
		float fade=smoothstep(0.0,0.2,UV.y)*(1.0-smoothstep(0.65,1.0,UV.y));
		COLOR=vec4(1.0,0.15+0.35*heat,0.025,data.g*fade*heat*(1.0-smoothstep(0.0,0.48,edge)));
	}
	else if(kind==5) {
		float glow=1.0-smoothstep(0.26,0.5,length(UV-0.5));
		COLOR=vec4(1.0,0.08,0.02,glow*(0.6+0.35*sin(TIME*5.0)));
	}
	else { COLOR=links(UV,data.a*512.0,data.g,kind==3); }
}
