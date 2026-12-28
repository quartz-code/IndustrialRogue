shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Two crossed rows per patch. The simulation owns the clock, including pause.
uniform float clock;
varying vec3 ground;
varying float height;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = VERTEX.y;
}

void fragment() {
	vec2 p = ground.xz;
	float h = height;
	float t = clock*5.;
	float wind = .52*sin(p.x*2.7 + p.y*3.1 + t - h*1.9);
	float lick = sin(5.2*p.x - 4.7*p.y + wind + t*.58);
	float small = cos(p.x*9.4 + p.y*7.9 - t*1.3 + 2.4*h);
	float heat = .94-h + .38*wind + .38*lick + .17*small;
	float spark = sin(19.*p.x + 23.*p.y + wind)*cos(h*14. - 4.*t);
	if (heat < 0. && spark < .965) discard;
	vec3 red = vec3(1.,.049,.009);
	vec3 gold = vec3(1.,.43,.017);
	ALBEDO = heat < 0. ? gold : mix(mix(red,gold,step(.21,heat)),vec3(1.,.93,.48),step(.58,heat));
}
