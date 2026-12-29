shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock;
varying float heat;
void vertex() {
	vec2 cell = floor(VERTEX.xz*vec2(1.234568,.8)+vec2(.5,0.));
	float seed = fract(sin(dot(cell,vec2(48.37,71.81)))*377.8);
	float t = fract(clock*(.39+seed*.59)+seed*7.);
	VERTEX.y += t*(1.-t)*(8.+seed*11.);
	VERTEX.xz += vec2(sin(29.*seed),cos(19.*seed))*t*2.8;
	heat = (1.-t)*(.61+seed*.64);
}
void fragment() {
	ALBEDO = vec3(1.,.34+.42*heat,.18)*heat;
}
