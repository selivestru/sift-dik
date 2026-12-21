shader_type canvas_item;
render_mode unshaded;

float rounded(vec2 p, vec2 half_size, float radius) {
	vec2 q=abs(p)-half_size+radius;
	return length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-radius;
}

void fragment() {
	// Vertex color packs the unit dimensions, silhouette ID and fade.
	vec4 data=COLOR;
	float wave=0.5-0.5*cos(TIME*1.84799568);
	float d;
	float radius;
	if (data.b<0.15) {
		vec2 half_size=data.rg*127.5;
		vec2 p=(UV*2.0-1.0)*(half_size+16.0);
		d=rounded(p,half_size,5.0);
		radius=mix(8.0,14.0,wave);
	} else {
		vec2 p=(UV*2.0-1.0)*vec2(220.0,300.0);
		bool spell=data.b>0.85;
		float extra=(!spell && data.b>0.5) ? 24.0 : 0.0;
		if (spell) {
			d=min(length(p-vec2(0,-99))-132.0,rounded(p-vec2(0,119),vec2(168,119),13.0));
		} else {
			d=rounded(p,vec2(165,238),10.0);
		}
		d=min(d,length(p-(spell ? vec2(-113,-184) : vec2(-139,-207)))-40.8);
		vec2 q=abs(p-(spell ? vec2(113,-184) : vec2(141,-209.0+extra)));
		d=min(d,max(q.x-31.0,(q.y+q.x*0.516-34.0-extra)*0.889));
		radius=mix(20.0,33.0,wave);
	}
	float falloff=1.0-smoothstep(0.0,radius,max(0.0,d));
	float alpha=smoothstep(0.0,1.0,data.a)*mix(0.58,0.86,wave);
	COLOR=vec4(0.17,0.79,1.0,alpha*falloff*falloff);
}

