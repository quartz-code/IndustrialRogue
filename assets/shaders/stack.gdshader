shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D clouds : filter_linear_mipmap,repeat_enable;
varying float seed;

void vertex() {
	seed = MODEL_MATRIX[3].x*.171;
	VERTEX.x += 8.*pow(max(0.,1.-UV.y),1.6);
}

void fragment() {
	float h=1.-UV.y;
	vec2 scroll=vec2(UV.x*.22+seed,h*.61-TIME*.042);
	float vapor=texture(clouds,scroll).r;
	float edge=abs(UV.x-.5)*2.0;
	float width=.32+.54*h+.65*(vapor-.5);
	float falloff=1.-smoothstep(.06,1.,h);
	ALBEDO=mix(vec3(.20,.20,.27),vec3(.69,.58,.52),smoothstep(.47,.55,vapor));
	ALPHA=(1.-smoothstep(width-.10,width+.03,edge))*falloff*.73*smoothstep(0.,.04,h);
}
