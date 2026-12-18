shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec2 p = abs(UV-.5)*2.;
	ALBEDO=vec3(.055,.045,.066);
	ALPHA=.60*(1.-smoothstep(.42,.98,length(max(p-.28,vec2(0.)))*1.32));
}
