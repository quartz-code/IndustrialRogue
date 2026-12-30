shader_type spatial;
render_mode unshaded;

// The shell is lit from the clerestory and the two furnace mouths. Its
// palette stays separate from the polished steel on moving machinery.
uniform sampler2D grit : filter_linear_mipmap,repeat_enable;
uniform float night;
uniform float heat;
uniform bool luminous;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	face = mat3(MODEL_MATRIX)*NORMAL;
}

void fragment() {
	vec3 n = normalize(face);
	vec2 uv = abs(n.y)>.65 ? world.xz : (abs(n.x)>.7 ? world.zy : world.xy);
	float dark = smoothstep(.70,1.,night);
	vec3 paint = COLOR.rgb;
	float v = texture(grit,uv*vec2(.132,.043)).r;
	float dirt = texture(grit,uv*vec2(.43,.29)).r;
	float height = smoothstep(.1,10.,world.y);
	float sky = clamp(.42+.40*n.y+.18*n.z-.21*n.x,0.,1.);
	float trim = max(0.,dot(n,normalize(vec3(-.25,.84,.35))));
	float side = .72+.28*smoothstep(0.,.5,cos(world.z*.523599));
	float wear = smoothstep(.64,.85,.58*dirt+.42*v);
	float soot = .44+.25*height+.22*v+.13*dirt;
	float glint = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	float edge = smoothstep(.64,.97,trim);
	float bay = smoothstep(25.,40.,abs(world.x))*side;
	vec3 steel = paint*soot*(.49+.53*sky+.13*floor(3.*sky));
	steel += vec3(.23,.36,.41)*(.55*edge+.41*glint+.17*wear+bay*.16)*(.31+height*.69);
	steel *= mix(vec3(.84,.94,1.),vec3(.29,.38,.53),night);
	steel *= 1.-.94*dark;
	vec3 delta = world-vec3(0.,11.7,-53.);
	float hot = 1.-smoothstep(8.,20.,length(delta));
	float hit = .22+.78*max(0.,dot(n,-normalize(delta)));
	float rim = max(0.,n.z)*smoothstep(6.,10.,length(delta.xy));
	float pit = min(length(world-vec3(32.,5.,7.)),length(world-vec3(-32.,5.,-23.)));
	steel += vec3(1.,.32,.08)*(.49+.51*soot)*(
		(.21+.37*heat)*hot*(hit+.21*rim)*(1.-.95*dark)
		+.41*(1.-smoothstep(4.,17.,pit)));
	if (luminous) {
		steel = paint*(.78+.22*v)*(1.-.48*night)*(1.-.976*dark);
	}
	ALBEDO = steel;
}
