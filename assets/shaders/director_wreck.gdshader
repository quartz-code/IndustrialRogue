shader_type spatial;
render_mode unshaded;

// Charred metal, with a thinning orange edge around the hot patches.
// Anchor the pattern to each part so it travels with the falling wreck.
uniform float cooling : hint_range(0.0, 1.0) = 0.0;
varying vec3 local;
void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 p = local * 2.4;
	float edge = sin(dot(p, vec3(1.,.51,.18)) + 1.8*cos(p.y-.7*p.z));
	edge += .39*sin(p.y*3.1-p.z*1.1 + sin(p.x*3.5));
	edge += .09*cos(7.5*p.x-4.1*p.y+9.3*p.z);
	float rim = pow(1.0 - max(0., dot(NORMAL, VIEW)), 3.0);
	float light = smoothstep(.18,.24,dot(NORMAL,normalize(vec3(-.43,.78,.46))));
	vec3 ash = mix(vec3(.095,.076,.106), vec3(.24,.205,.226), light);
	vec3 plate = mix(ash, COLOR.rgb, .16 + .34*(1.-smoothstep(-1.05,-.8,edge)));
	float glow = smoothstep(.62, .83, edge) * (1.-smoothstep(.85,1.08,edge));
	float core = smoothstep(.63+.27*cooling,.95+.14*cooling,edge);
	vec3 hot = mix(vec3(.66,.088,.012),vec3(1.,.66,.08),glow);
	ALBEDO = plate + rim*vec3(.31,.18,.1) + hot*(core+.25*glow)*(1.2-.67*cooling);
}
