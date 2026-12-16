shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width_px : hint_range(0.,3.) = 1.58;

void vertex() {
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	vec3 n = MODELVIEW_NORMAL_MATRIX * NORMAL;
	// Restore apparent thickness under perspective, tapering before distant details alias.
	vec2 line = n.xy + n.z * p.xy / max(.1,-p.z);
	float fade = 1. - smoothstep(13.,35.,-p.z);
	float width = width_px * clamp(VIEWPORT_SIZE.y / 800., .85,1.8);
	vec4 clip = PROJECTION_MATRIX * p;
	clip.xy += line * (width * fade * 2. * clip.w / VIEWPORT_SIZE);
	// Reverse-Z, keep the shell behind the coloured facets.
	clip.z -= .000007 * clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = vec3(.064,.074,.11);
}
