shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

// A shallow broken film of water. Grazing angles catch the sky and the lights
// along the edge of the strip. Keep the centre line and attack marks readable.
uniform float clearance = -1.0;
float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float water(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),
	           mix(grain(i+vec2(0,1)),grain(i+1.),f.x),f.y);
}
void fragment() {
	vec2 p = (UV-.5)*vec2(34.,120.);
	float ripple = water(p*vec2(2.,21.));
	float wet = smoothstep(.44,.67,water(p*vec2(.35,.91))+.19*ripple);
	vec3 dir = mat3(INV_VIEW_MATRIX)*VIEW;
	float horizon = pow(1.-clamp(dir.y,0.,1.),2.);
	float sun = smoothstep(.94,1.,dot(normalize(dir.xz),vec2(.64,.7684))+.017*ripple);
	float edge = 1.-smoothstep(.15,1.8,abs(abs(p.x)-16.69));
	float lamp = 1.-smoothstep(0.,2.15,abs(mod(p.y,6.)-3.));
	float sweep = max(0.,1.-abs(p.y-clearance*120.+60.)*.086);
	float light = edge*(.34+.66*lamp)*(.48+sweep);
	vec3 sky = mix(vec3(.44,.65,.79),vec3(1.,.76,.49),sun);
	ALBEDO = mix(sky,vec3(1.,.64,.18),min(light*2.,1.));
	ALPHA = (.067+.31*horizon+.21*sun)*wet+light*(.28+.41*ripple);
}
