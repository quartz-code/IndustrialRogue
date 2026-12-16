shader_type spatial;
render_mode unshaded, cull_back, depth_prepass_alpha;
uniform vec3 tint : source_color = vec3(0.30,0.84,0.82);
void fragment(){
	float edge = 1.0 - abs(dot(normalize(NORMAL),normalize(VIEW)));
	float rim = smoothstep(.54,.89,edge);
	ALBEDO = mix(tint, vec3(.82,1.,.96), rim*.68);
	ALPHA = .25 + .16 * edge + .53 * rim;
}
