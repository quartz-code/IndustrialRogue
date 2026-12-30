// Two square dies, then the moving circular drop zone. World XZ, extent in
// metres, phase (-2 offline, -1 reset, 0 ready, 0..1 lock, 1..2 impact).
uniform vec4 rig_zones[3];

float press_band(float d, float half_width, float aa) {
	return 1.-smoothstep(half_width-aa,half_width+aa,abs(d));
}

// Solid paint goes under the walker and tip shadows. Keep the grooved plate
// and its edge stripes visible even when the press is cooling down.
vec3 press_bed(vec2 p, vec4 die, vec3 base, float grain, float aa) {
	vec2 q = abs(p-die.xy);
	float outer = max(q.x,q.y);
	float inset = die.z-outer;
	if (die.z<=0. || inset<0.) return base;
	float along = min(q.x,q.y);
	vec3 iron = vec3(.155,.205,.26)*(.88+.21*grain);
	vec3 cut = vec3(.031,.055,.084);
	float groove = mod(q.x+.68,1.36)-.68;
	iron = mix(iron,cut,press_band(groove,.072,aa));
	iron += vec3(.105,.13,.15)*press_band(groove-.11,.037,aa);
	if (inset<1.12) {
		iron = mix(cut,vec3(.27,.34,.41),press_band(inset-.9,.19,aa));
		// Recessed fasteners at the ends of each clamping rail.
		float bolt = length(vec2(inset-.9,abs(along-2.95)-.48));
		iron = mix(iron,cut,press_band(bolt,.115,aa));
		float teeth = mod(along+.85*inset,1.19)-.595;
		float paint = press_band(inset-.37,.25,aa)*press_band(teeth,.31,aa);
		vec3 amber = vec3(.86,.56,.14)*(.82+.18*grain);
		iron = mix(iron,amber,paint*(die.w<0. ? .38 : 1.));
	} else {
		// Two stamped chevrons facing inwards on each of the four sides.
		float v = outer-.61*along;
		float arrows = max(press_band(v-1.95,.16,aa),press_band(v-2.78,.16,aa));
		iron = mix(iron,vec3(.71,.79,.8),.54*arrows*(1.-smoothstep(1.38,1.54,along)));
	}
	return iron;
}

// The edge stays fixed throughout the countdown. Only the inner scan moves.
// The controller owns the clock, so a pause also freezes the warning lights.
vec3 shop_signals(vec2 p, vec4 die, vec3 base, float aa) {
	vec2 q = abs(p-die.xy);
	float r = max(q.x,q.y);
	bool crane = r>die.z || die.z<=0.;
	vec4 zone = crane ? rig_zones[2] : die;
	if (zone.z<=0. || zone.w<0.) return base;
	if (crane) {
		q = abs(p-zone.xy);
		r = length(q);
		if (r>zone.z) return base;
	}
	float inset = zone.z-r;
	float along = min(q.x,q.y);
	if (zone.w==0.) {
		if (!crane || p.x>=limits.x) return base;
		// Four open brackets track the magnet without obscuring belt direction.
		float reticle = press_band(inset-.16,.105,aa)*step(along,1.58);
		reticle = max(reticle,press_band(along,.08,aa)*step(inset,.73));
		return mix(base,vec3(.98,.79,.39),reticle*.68);
	}
	float lock_in = min(zone.w,1.);
	float fade = max(0.,zone.w-1.);
	float flash = smoothstep(.96,1.,lock_in)*(1.-smoothstep(0.,.39,fade));
	float radius = zone.z*(1.-lock_in+fade);
	float scan = press_band(r-radius,.115+.13*flash,aa);
	float edge = 1.-smoothstep(.19,.28,inset);
	float ticks = press_band(inset-.57,.16,aa)*step(.49,fract(along*.91));
	vec3 light = vec3(1.,.064,.135);
	vec3 hot = vec3(1.,.88,.59);
	vec3 color = mix(base,light,.17+.18*lock_in);
	color = mix(color,light,edge);
	color = mix(color,hot,max(ticks,scan)+flash*(1.-max(ticks,scan))*.6);
	return mix(base,color,1.-smoothstep(.09,.99,fade));
}
