shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float direction = 1.;
void fragment() {
	vec2 q = UV*2.-1.;
	float radius = length(q);
	// A short trail follows each of the four physical blades.
	float u = fract(.5+direction*atan(q.x,q.y)*.63661977);
	float wake = pow(1.-u,3.)*smoothstep(.1,.36,radius);
	float tip = smoothstep(.88,.92,radius);
	ALBEDO = mix(vec3(.13,.16,.21),vec3(.99,.52,.11),tip);
	ALPHA = (1.-smoothstep(.982,1.,radius))*wake*(.38+.17*tip);
}
