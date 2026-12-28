shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

// Local xz remains fixed at lock time. Progress is simulated, so pause freezes the scan.
uniform bool jump = false;
uniform bool dash = false;
uniform float charge = 0.0;
uniform float extent = 1.0;
varying vec2 plane;

void vertex() {
	plane = VERTEX.xz;
}

void fragment() {
	vec3 alert = dash ? vec3(1.,.04,.24) : vec3(1.,.16,.045);
	vec3 paper = vec3(1.,.86,.46);
	float border;
	float stripe;
	float marker;
	if (jump) {
		float r = length(plane)/extent;
		float sector = atan(plane.y,plane.x+.00001)*3.81972;
		float arc = step(.26,fract(sector));
		border = smoothstep(.96,.975,r);
		stripe = arc*step(.85,r)*step(r,.93);
		float wave = abs(r-(.98-.93*charge));
		marker = 1.-smoothstep(.012,.029,wave);
	} else {
		float edge = abs(plane.x)*2.;
		float along = (.5-plane.y)*extent;
		border = smoothstep(.965,.99,edge);
		stripe = step(.81,edge)*step(edge,.947)*step(.48,fract(along*.33-edge*1.1));
		float v = fract((along+edge*4.)*.136-charge*(dash ? 3. : 2.));
		marker = (1.-smoothstep(.032,.115,abs(v-.5)))*step(edge,.68);
	}
	float pulse = .5+.5*cos(charge*18.85);
	float emphasis = max(marker,max(stripe,border));
	ALBEDO = mix(alert,paper,clamp(stripe*.88+marker*(.42+.45*charge),0.,1.));
	ALPHA = mix(.16+.09*pulse+.12*charge,.89,emphasis);
}
