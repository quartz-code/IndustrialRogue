shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

// Plane coordinates are in metres. The driver can cross either bright edge
// of the annulus. Progress only changes with the combat clock.
uniform float radius;
uniform float half_width = 0.0;
uniform float charge = 0.0;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

float pad(vec2 p, vec2 scale) {
	return 1.0 - smoothstep(.96, 1.0, length(p / scale));
}

void fragment() {
	float r = length(point);
	float edge;
	float icon;
	if (half_width > 0.0) {
		edge = abs(r - radius) / half_width;
		float sector = atan(point.y, point.x + .00001) * 7.63944;
		icon = step(.41, fract(sector + edge * .45)) * step(.67, edge) * step(edge, .88);
	} else {
		edge = r / radius;
		vec2 p = point / radius;
		p.x = abs(p.x);
		icon = max(pad(p - vec2(.127, .226), vec2(.25, .201)),
			pad(p - vec2(0., .1), vec2(.26, .21)));
		icon = max(icon, pad(p - vec2(.176, -.367), vec2(.128, .18)));
		icon = max(icon, pad(p - vec2(.448, -.148), vec2(.12, .164)));
	}
	if (edge > 1.) { discard; }
	float scan = 1. - smoothstep(.012, .044, abs(edge - .98 + charge * .93));
	float rim = smoothstep(.93, .97, edge);
	float ink = max(icon, scan);
	ALBEDO = mix(vec3(1., .07, .23), vec3(1., .92, .68), ink);
	ALPHA = mix(.16 + charge * .18, .92, max(ink, rim));
}
