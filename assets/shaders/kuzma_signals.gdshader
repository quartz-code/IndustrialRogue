shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

uniform int phase;
uniform float half_span;
uniform float progress;
uniform bool alternate;
varying vec2 plane;

const vec3 ALERT = vec3(1.,.045,.16);
const vec3 HOT = vec3(1.,.9,.68);

void vertex() {
	// One unit equals a damage radius. +Y on the stencil points downrange.
	plane = vec2(VERTEX.x,-VERTEX.z*(1.+half_span));
}

float band(float d, float width, float aa) {
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

vec4 listen_mark(float r, float angle, float aa) {
	// Only the wavefronts and the four groups of receiver pips catch light.
	float d = r-.97*progress;
	float wave = band(d,.015,aa)+.56*band(d+.32,.012,aa);
	float glow = .18*band(d,.079,aa);
	float pip = band(r-.93,.046,aa)*step(.38,fract(24.*angle+.31));
	pip *= step(.31,cos(4.*TAU*angle));
	float echo = max(.7*pip,wave+glow);
	vec3 ice = alternate ? vec3(.51,.91,1.) : vec3(.13,.63,.94);
	return vec4(ice,echo*(alternate ? .86 : .56));
}

vec4 blade_mark(float r, float angle, float aa) {
	float hurry = smoothstep(.62,1.,progress);
	float rim = band(r-.972,.028,aa);
	float target = .83-.7*progress;
	float tick = step(.23,fract(angle*16.+.41));
	float scan = band(r-target,.036,aa)*tick;
	if (alternate) {
		rim = max(rim,band(r-.871,.023,aa));
		scan = max(scan,band(r-target-.095,.023,aa)*tick);
	}
	// Four inward teeth advance on a fixed central crosshair.
	float arc = abs(fract(4.*angle+.5)-.5);
	float tooth = band(r-target+.15-.99*arc,.05,aa)*step(arc,.13);
	float crosshair = band(arc,.033,aa)*band(r-.176,.115,aa);
	float bright = max(max(tooth,crosshair),scan);
	vec3 tint = mix(ALERT,HOT,bright*(.62+.38*hurry));
	return vec4(tint,mix(.16+.19*progress,1.,max(rim,bright)));
}

vec4 ram_mark(vec2 p, float r, float aa) {
	float side = abs(p.x);
	float rim = band(r-.965,.035,aa);
	float treads = band(r-.836,.064,aa)*step(.42,fract(2.6*(p.y+.87*side)));
	// The chevrons accelerate along the locked centreline. A return pass
	// always shows double teeth, even when the scene is desaturated.
	float travel = progress*(.51+1.79*progress);
	float pitch = alternate ? 1.64 : 1.28;
	float v = (p.y+.76*side-travel)/pitch;
	float arrow = band((fract(v+.5)-.5)*pitch,alternate ? .105 : .081,aa);
	if (alternate) arrow = max(arrow,band((fract(v+.73)-.5)*pitch,.105,aa));
	arrow *= 1.-smoothstep(.59,.68,side);
	float brakes = band(r-.68,.038,aa)*step(half_span,abs(p.y));
	float accent = max(max(arrow,brakes),treads*.75);
	vec3 tint = mix(ALERT,HOT,accent*(.68+.32*progress));
	return vec4(tint,mix(.2+.15*progress,1.,max(rim,accent)));
}

void fragment() {
	// Distance to the closest point of the centreline. With no span this
	// becomes the same circle used by the blade and the listening pass.
	float r = length(vec2(plane.x,max(abs(plane.y)-half_span,0.)));
	float aa = clamp(.5*length(fwidth(plane)),.003,.045);
	vec4 paint;
	if (phase==2) {
		paint = ram_mark(plane,r,aa);
	} else {
		float angle = atan(plane.y,plane.x+.00001)/TAU;
		paint = phase==0 ? listen_mark(r,angle,aa) : blade_mark(r,angle,aa);
	}
	ALBEDO = paint.rgb;
	ALPHA = paint.a*(1.-smoothstep(1.-aa,1.,r));
}
