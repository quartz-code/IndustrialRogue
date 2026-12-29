shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock;
varying vec3 local;
void vertex() {
	local = VERTEX;
	VERTEX.x += .048*sin(5.2*VERTEX.y+4.*clock);
}
void fragment() {
	float t = local.y*3.+clock*8.;
	float wave = sin(6.*local.z+sin(t*.72))+.49*sin(t+local.z*15.);
	float core = smoothstep(-1.2,1.3,wave);
	ALBEDO = mix(vec3(1.,.247,.018),vec3(1.,.96,.51),core)+vec3(.16,.06,.02)*sin(2.3*t);
}
