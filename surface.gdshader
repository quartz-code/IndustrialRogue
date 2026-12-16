shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grit : filter_linear_mipmap,repeat_enable;
uniform vec4 paint : source_color = vec4(1.);
uniform bool painted_mesh = false;
uniform bool yard = false;
uniform bool concrete = false;
varying vec3 local;
varying vec3 axis;
void vertex(){
	local = VERTEX;
	axis = NORMAL;
}
void fragment(){
	vec2 uv = abs(axis.y) > .65 ? local.xz : (abs(axis.x)>.7 ? local.zy : local.xy);
	float cloud = texture(grit,uv*.067).r;
	float dust = texture(grit,uv*.68).r;
	float grain = texture(grit,uv*3.1).r;
	float chips = smoothstep(.71,.81,grain*.62+dust*.38);
	vec3 base = painted_mesh ? COLOR.rgb : paint.rgb;
	base *= .79 + .18*cloud + .14*dust + .09*grain;
	if (painted_mesh) {
		base = mix(base,vec3(.17,.13,.09),chips*.61);
		base *= .86+.16*clamp(axis.y+.6,0.,1.);
	} else if (concrete || yard) {
		float stains = texture(grit,uv*.026).r;
		base *= .52 + .42*stains+.18*dust;
		float road = yard ? abs(length(uv)-25.) : abs(uv.x);
		float tire = min(abs(road-1.09),abs(road+1.09));
		float marks = (1.-smoothstep(.2,.37,tire)) * smoothstep(.27,.65,cloud);
		base *= 1.-marks*.52;
		if (concrete){
			vec2 joint = abs(fract(uv/3.+.5)-.5);
			float seam = min(joint.x,joint.y);
			base *= .64+.36*smoothstep(.001,.006,seam);
		}
	}
	ALBEDO = base;
	ROUGHNESS = .64 + dust*.31;
}
