shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

// Single batch for clerestory light and the two hot updrafts.
// Coordinates are world metres. Everything follows the plant's paused clock.
uniform sampler2D grit : filter_linear_mipmap,repeat_enable;
uniform float night;
uniform float clock;
varying vec3 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	float y = world.y;
	float facing = smoothstep(.02,.43,abs(dot(NORMAL,VIEW)));
	float near_fade = smoothstep(1.,8.,length(VERTEX));
	float density;
	if (COLOR.r > .5) {
		float offset = world.z - (world.x>0. ? 7. : -23.);
		vec2 uv = vec2(offset + sin(y*1.6-clock*2.+world.x)*.38, y-clock*1.43);
		float plume = texture(grit,uv*.049).r;
		float curl = texture(grit,uv*.084+vec2(clock*.05,0.)).r;
		float steam = smoothstep(.26,.76,plume*.73+curl*.52);
		density = (1.-smoothstep(1.,5.72,abs(offset))) * (1.-smoothstep(1.,7.3,y));
		density *= (.072+.26*steam)*smoothstep(0.,.77,y);
		ALBEDO = mix(vec3(1.,.38,.064),vec3(.69,.35,.23),smoothstep(.7,5.,y));
	} else {
		float offset = mod(world.z,12.)-6.;
		float windows = smoothstep(.03,.41,abs(mod(offset,1.95)-.975));
		vec2 uv = vec2(world.z,y)*.022+vec2(clock*.007,-clock*.012);
		float haze = texture(grit,uv).r;
		float beam = smoothstep(-.4,22.,y+.94)*(1.-smoothstep(22.8,25.,y));
		float scattering = .46+.54*haze;
		density = (.13+.24*windows)*scattering*beam*(1.-smoothstep(3.9,5.34,abs(offset)));
		density *= 1.-smoothstep(.16,.88,night);
		ALBEDO = vec3(.55,.79,.92);
	}
	ALPHA = density*facing*near_fade;
}
