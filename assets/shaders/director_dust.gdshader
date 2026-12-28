shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

// Per-particle tint and lifetime come from the MultiMesh. Break the sphere
// outline into lobes and soften the rim without sampling a noise texture.
varying float shape;
void vertex() {
	vec3 n = normalize(NORMAL);
	shape = sin(n.x*8.0+n.z*3.0)*cos(n.y*7.0-n.x*2.0);
	VERTEX *= 1.0+.19*shape;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = max(dot(n,VIEW),0.);
	float light = dot(n,vec3(-.34,.83,.44))+.23*shape;
	vec3 tint = COLOR.rgb*mix(.68,1.12,smoothstep(.03,.16,light));
	ALBEDO = mix(tint,vec3(1.,.79,.52),smoothstep(.59,.68,light)*.36);
	ALPHA = COLOR.a*smoothstep(.0,.54,edge)*(.8+.19*shape);
}
