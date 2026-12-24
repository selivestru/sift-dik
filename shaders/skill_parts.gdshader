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

// Цепь охватывает рамку от плашки навыков и гаснет к противоположной стороне.
// Верх прямоугольника всегда совпадает с плашкой, нижнюю сторону переворачивает поле.
vec4 shackles(vec2 uv, vec2 size, float power) {
	const float PITCH=7.6;
	vec2 half_size=size*.5-vec2(12.0);
	vec2 p=(uv-.5)*size;
	vec2 q=vec2(abs(p.x),p.y+half_size.y);
	bool top=abs(q.y)<abs(q.x-half_size.x) && q.x<half_size.x || q.y<0.0;
	float along=top ? q.x : half_size.x+q.y;
	float across=top ? q.y : q.x-half_size.x;
	float reach=half_size.x+half_size.y*1.25;
	float fade=1.0-smoothstep(reach*.72,reach,along);
	float d=20.0;
	float shine=0.0;
	for(int i=-1;i<=1;i++) {
		float k=floor(along/PITCH)+float(i);
		float x=along-(k+.5)*PITCH;
		float thin=mod(k,2.0);
		vec2 c=vec2(max(abs(x)-2.8,0.0),across);
		float ring=abs(length(c)-mix(2.7,.9,thin))-1.15;
		if(ring<d) { d=ring; shine=.5+.5*cos(across*1.5+x*.5+.7); }
	}
	// Заклёпка закрывает поворот цепи на углу.
	vec2 stud=abs(q-vec2(half_size.x,0.0));
	float gem=stud.x+stud.y-7.0;
	float pulse=.5+.5*sin(TIME*2.0-along*.045);
	vec3 violet=vec3(.70,.25,1.0);
	vec3 metal=mix(vec3(.13,.05,.24),vec3(.86,.62,1.0),shine*.85);
	metal+=vec3(.5,.35,.6)*pow(shine,6.0)*pulse;
	// За углом верхняя сторона заканчивается.
	float corner=1.0-smoothstep(1.0,5.0,top ? q.x-half_size.x : -q.y);
	float link=(1.0-smoothstep(-.35,.55,d))*corner;
	vec3 jewel=mix(vec3(.95,.80,1.0),vec3(.42,.08,.72),smoothstep(-7.0,-1.0,gem));
	float cut=1.0-smoothstep(-.6,.6,gem);
	// Мягкое свечение уходит внутрь портрета и чуть наружу.
	float inner=max(0.0,-across);
	if(top) { inner=max(0.0,across); }
	float outer=top ? max(0.0,-across) : max(0.0,across);
	float mist=(exp(-inner/9.0)*.46+.08*exp(-inner/26.0))*exp(-outer*outer*.045)*(.72+.28*pulse);
	float rim=(1.0-smoothstep(1.6,3.2,abs(across)))*.9;
	vec3 color=mix(violet,vec3(.075,.028,.14),rim);
	rim*=corner;
	float alpha=max(mist*corner,rim);
	color=mix(color,metal,link);
	alpha=max(alpha,link)*fade;
	color=mix(color,jewel,cut);
	alpha=max(alpha,cut);
	return vec4(color,alpha*power);
}

void fragment() {
	int kind=int(round(COLOR.r*10.0));
	vec4 data=COLOR;
	if(kind==0) { COLOR=bolt(UV,data.g,data.b); }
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
	else if(kind==6) { COLOR=shackles(UV,vec2(data.a,data.b)*512.0,data.g); }
	else { COLOR=links(UV,data.a*512.0,data.g,kind==3); }
}
