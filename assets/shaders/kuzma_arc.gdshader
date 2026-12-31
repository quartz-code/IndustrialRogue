shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;

// A narrow hot sheath with a soft fringe. Fade head-on views of the tube.
void fragment() {
	float facing = max(dot(NORMAL,VIEW),0.);
	float intensity = facing*facing;
	intensity *= intensity*intensity;
	ALBEDO = vec3(1.,.04,.12);
	ALPHA = .95*intensity;
}
