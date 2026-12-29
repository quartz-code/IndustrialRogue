shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock;
varying vec3 local;
void vertex() {
	local = VERTEX;
	float fall = clamp(.5-local.y/5.31,0.,1.);
	float t = clock*7.+local.y*2.;
	VERTEX.x -= .94*fall+.061*sin(t*1.77+local.z*7.);
	VERTEX.z *= 1.-.17*sin(fall*3.)+.035*cos(t*1.23);
	VERTEX.xz += .07*fall*vec2(sin(t+local.z*6.),cos(t*2.7));
}
void fragment() {
	float t = local.y*1.42+clock*8.;
	float u = local.z+.13*sin(t*.71+local.z*1.5)+.056*sin(t*2.1);
	float wave = sin(6.7*u+.61*sin(t))+.49*sin(t+u*16.)+.42*cos(2.7*t+u*31.);
	float core = smoothstep(-1.3,1.42,wave);
	float heat = .49*core+.28+.28*pow(abs(local.y)*.375,4.)-.13*abs(local.z);
	ALBEDO = vec3(1.,.165,.008)+vec3(.3,1.,.52)*max(0.,heat)+vec3(.21,.13,.06)*smoothstep(1.,1.9,wave);
}
