shader_type spatial;
render_mode unshaded;

uniform float heat;
uniform float night;
uniform float clock;
varying vec2 point;

void vertex() {
	point = VERTEX.xy;
}

void fragment() {
	float r = length(point);
	// A coiled element behind the moving blades. Anti-alias at a distance.
	float wave = sin(1.3*point.x+clock*2.+3.*sin(point.y*.72-clock));
	float stripe = cos(r*8.6);
	float mask = 1.-smoothstep(.07,.38,fwidth(r));
	float core = smoothstep(-.95,.7,stripe)*mask;
	float hot = clamp(.15+.083*r+.077*wave+.24*heat,0.,1.);
	vec3 glow = mix(vec3(.81,.125,.043),vec3(1.,.65,.23),hot*hot);
	glow += vec3(.19,.21,.23)*core;
	glow *= .91+.09*wave;
	ALBEDO = glow*(1.-.13*night)*(1.-.94*smoothstep(.70,1.,night));
}
