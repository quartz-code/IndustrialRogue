// The same coordinates drive the conveyor physics, lamps, cargo and markings.
uniform vec4 belts[2]; // z, direction, travel, speed
uniform vec2 service[2];
uniform vec3 limits; // feed lip, half belt width, half pit width
uniform float plant_time;
uniform float charge;
uniform float service_radius;
uniform bool blackout;

vec3 melt(vec2 p) {
	float t = plant_time;
	vec2 flow = p + .28*vec2(sin(1.7*p.y+t),cos(1.41*p.x-1.6*t));
	float curl = sin(flow.x*2.7+t)+cos(2.4*flow.y-t*1.12)+sin(dot(flow,vec2(4.5,2.1))+.71*t);
	float hot = smoothstep(-1.6,2.,curl);
	float line = 1.-smoothstep(.06,.27,abs(curl+.53));
	vec3 lava = mix(vec3(.48,.037,.019),vec3(1.,.51,.045),hot);
	return lava+vec3(1.,.74,.22)*line*.85 + vec3(.38,.16,.03)*pow(hot,4.);
}

vec3 slats(vec2 p, vec2 belt, float grain, float light) {
	float u = p.x-belt.x;
	float tooth = fract(u/1.15);
	float side = abs(p.y);
	vec3 steel = mix(vec3(.105,.145,.19),vec3(.23,.292,.35),grain);
	steel *= .54+.46*smoothstep(.04,.11,tooth);
	steel += vec3(.18,.22,.24)*step(.92,tooth);
	steel *= 1.-.52*step(.979,tooth);
	float track = abs(side-2.85);
	steel += vec3(.075)*step(track,.12);
	vec3 stripe = belt.y<.01 ? vec3(.17,.95,.81) : (belt.y>7. ? vec3(1.,.092,.17) : vec3(.94,.68,.22));
	float arrow = 1.-smoothstep(.056,.09,abs(fract((u+.69*side)/3.45)-.5));
	vec2 stud = vec2((tooth-.48)*1.15,side-3.63);
	steel += vec3(.42)*step(length(stud),.12);
	if (side<2.39) steel = mix(steel,stripe,arrow*.93);
	if (side>3.97) {
		steel = mix(vec3(.03,.055,.077),stripe,step(.49,fract((p.x+.85*side)/1.44)));
	}
	if (abs(side-3.13)<.049) return stripe*(.6+.3*sin(plant_time*6.));
	return steel*light + stripe*(.081*arrow*step(side,2.39));
}

vec3 plant_floor(vec2 p, vec3 base, float grain, float darkness) {
	for(int i=0; i<2; i++) {
		vec4 belt = belts[i];
		vec2 q = vec2(p.x*belt.y,p.y-belt.x);
		float side = abs(q.y);
		float edge = q.x-limits.x;
		float glow = 1./(1.+dot(vec2(edge-4.,side)*vec2(.17,.145),vec2(edge-4.,side)*vec2(.17,.145)));
		vec3 fire = vec3(1.,.288,.057)*glow*(.60+.054*sin(plant_time*5.7+side));
		if(edge>=0. && side<limits.z) {
			vec3 lava = melt(q);
			lava += vec3(.76,.42,.13)*smoothstep(3.,7.,edge);
			return lava;
		}
		if(edge<0. && side<limits.y)
			return slats(q,belt.zw,grain,1.-.89*darkness)+fire*.88;
		if(edge>=-.76 && side<limits.z+.76) {
			base = mix(vec3(.054,.028,.018),vec3(1.,.45,.12),step(.51,fract((q.x-side)*.54)));
		}
		base += fire*(.78+grain*.36);
		vec2 pad = p-service[i];
		float r = length(pad);
		if(r<service_radius+.55) {
			vec3 mint = vec3(.17,.98,.85);
			vec3 tint = blackout ? mint : vec3(.27,.60,.67)*.56;
			base = mix(base,vec3(.046,.085,.114),.76);
			if(abs(r-service_radius)<.135) return tint;
			float a = fract(atan(pad.x,pad.y)/6.2831853+1.);
			if(abs(r-service_radius+.51)<.22 && fract(a*24.)>.11)
				return a<charge ? mint : .32*tint;
			// Two halves of a lightning bolt beneath the service gantry.
			if(abs(pad.y)<2.57 && abs(pad.x+.47*pad.y-sign(pad.y)*.45)<.47-.123*abs(pad.y)) return tint;
			base += tint*.17*(1.-r/service_radius);
		}
	}
	return base;
}
