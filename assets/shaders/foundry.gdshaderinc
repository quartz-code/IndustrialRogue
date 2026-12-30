// The same coordinates drive the conveyor physics, lamps, cargo and markings.
uniform vec2 parts[12]; // two rows of Plant.COUNT, in local belt coordinates
uniform vec4 belts[2]; // z, direction, travel, speed
uniform vec2 service[2];
uniform vec3 limits; // feed lip, half belt width, half pit width
uniform float plant_time;
uniform float charge;
uniform float service_radius;
uniform bool blackout;

vec3 melt(vec2 p, float aa) {
	float t = plant_time;
	// Impact ripples propagate from the spout, with islands of cooled slag
	// at the perimeter and bright exposed metal between them.
	float d = length((p-vec2(31.9,0.))*vec2(1.,.79));
	float ripple = sin(6.6*d-5.8*t+sin(p.y*2.+t));
	vec2 flow = p+.28*vec2(sin(1.7*p.y+t),cos(1.41*p.x-1.6*t));
	float curl = sin(flow.x*2.7+t)+cos(2.4*flow.y-t*1.12)+sin(dot(flow,vec2(4.5,2.1))+.71*t);
	float hot = smoothstep(-1.6,2.,curl);
	float line = 1.-smoothstep(.06,.27+aa,abs(curl+.53));
	float rim = smoothstep(3.,6.2,d);
	vec3 lava = mix(vec3(.63,.078,.016),vec3(1.,.57,.087),hot);
	lava *= 1.-rim*.66*(1.-smoothstep(-1.2,-.55,curl));
	lava += vec3(.76,.52,.16)*(.76+.24*ripple)*(1.-rim);
	return lava+vec3(1.,.74,.22)*line*.85+vec3(.38,.16,.03)*pow(hot,4.);
}

vec3 slats(vec2 p, vec2 belt, float grain, float light, float aa) {
	float u = p.x-belt.x;
	float tooth = mod(u,1.15)-.575;
	float side = abs(p.y);
	// The dark split and highlight travel together as one bevel.
	float top = 1.-smoothstep(.485-aa,.485+aa,abs(tooth));
	vec3 steel = vec3(.153,.213,.256)*(.81+.43*grain);
	steel *= .19+.81*top;
	steel += vec3(.18,.22,.24)*(1.-smoothstep(.058-aa,.058+aa,abs(tooth-.41)));
	float track = abs(side-2.85);
	steel += vec3(.075)*(1.-smoothstep(.12-aa,.12+aa,track));
	vec3 stripe = belt.y<.01 ? vec3(.17,.95,.81) : (belt.y>7. ? vec3(1.,.092,.17) : vec3(.94,.68,.22));
	float arrow = 1.-smoothstep(.24-aa,.24+aa,abs(mod(u+.69*side,3.45)-1.725));
	float stud = length(vec2(tooth,side-3.63));
	steel *= .54+.46*smoothstep(.15-aa,.15+aa,stud);
	steel += vec3(.35)*(1.-smoothstep(.09-aa,.09+aa,stud));
	steel = mix(steel,stripe,arrow*.93*top*(1.-smoothstep(2.39-aa,2.39+aa,side)));
	if (side>3.97) {
		float stripe_dist = abs(mod(p.x+.85*side+.36,1.44)-.72);
		steel = mix(stripe,vec3(.03,.055,.077),1.-smoothstep(.36-aa,.36+aa,stripe_dist));
	}
	float led = 1.-smoothstep(.054-aa,.054+aa,abs(side-3.13));
	vec3 led_color = stripe*(.6+.3*sin(plant_time*6.));
	return mix(steel*light+stripe*(.081*arrow*step(side,2.39)),led_color,led);
}

vec3 plant_floor(vec2 p, vec3 base, float grain, float darkness, float aa) {
	for(int i=0; i<2; i++) {
		vec4 belt = belts[i];
		vec2 q = vec2(p.x*belt.y,p.y-belt.x);
		float side = abs(q.y);
		float edge = q.x-limits.x;
		float glow = 1./(1.+dot(vec2(edge-4.,side)*vec2(.17,.145),vec2(edge-4.,side)*vec2(.17,.145)));
		vec3 fire = vec3(1.,.288,.057)*glow*(.60+.054*sin(plant_time*5.7+side));
		if(edge>=0. && side<limits.z) {
			float lip = min(edge,limits.z-side);
			vec3 lava = melt(q,aa);
			// Project the inner wall of the vat just inside the danger edge.
			float rim = smoothstep(.44-aa,.44+aa,lip);
			float ribs = smoothstep(.13-aa,.13+aa,abs(mod(q.x+side,1.32)-.66));
			vec3 brick = vec3(.61,.124,.026)*(.53+.47*ribs)*(.44+lip);
			return mix(brick,lava,rim);
		}
		if(edge<0. && side<limits.y) {
			float nearest = 8.;
			for (int j=0; j<6; j++) {
				vec2 offset = q-parts[i*6+j];
				nearest = min(nearest,dot(offset,offset));
			}
			float occlusion = .33+.67*smoothstep(.22,2.4,nearest);
			return (slats(q,belt.zw,grain,1.-.89*darkness,aa)+fire*.88)*occlusion;
		}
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
