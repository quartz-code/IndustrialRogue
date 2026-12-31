shader_type spatial;
render_mode specular_disabled;

// The mesh batches use the blue channel for the value of the steel,
// with green dominant only on coolant indicators. Preserve the painted marks.
uniform sampler2D grit : filter_linear_mipmap,repeat_enable;
uniform bool knife = false;
uniform float night = 0.;
uniform int detail = 2;
varying vec3 local;
varying vec3 face;

void vertex() {
	local = VERTEX;
	face = NORMAL;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float alloy = smoothstep(.40,.73,base.r);
	float shell = smoothstep(.13,.41,base.b);
	float indicator = smoothstep(.02,.09,base.g-base.b);
	float facing = max(0.,dot(NORMAL,VIEW));
	float rim = smoothstep(.55,.95,1.-facing);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	// Long fluorescent strips interrupt a broader reflection of the skylights.
	float slope = ray.y + .21*ray.x;
	float edge = min(.19,.035+fwidth(slope));
	float strip = 1.-smoothstep(.043,.043+edge,abs(slope-.38));
	float panel = smoothstep(.12,.37,slope)*(1.-smoothstep(.57,.84,slope));
	float wear = 0.;
	if (detail>0) {
		vec2 uv = abs(face.y)>.65 ? local.xz : (abs(face.x)>.7 ? local.zy : local.xy);
		float grain = texture(grit,uv*.62).r;
		base *= .82+.29*grain;
		if (detail==2) {
			float scratches = texture(grit,uv*vec2(.31,5.6)).r;
			wear = smoothstep(.66,.80,.62*scratches+.38*grain)*(1.-smoothstep(8.,36.,length(VERTEX)));
		}
	}
	float gloss = mix(.13,.73,alloy)*shell+.28*wear;
	vec3 ice = mix(vec3(.63,.86,1.),vec3(.31,.67,1.),night);
	vec3 reflection = ice*((strip*.68+panel*.23)*gloss*(1.-.73*night)+rim*shell*.19);
	EMISSION = reflection + indicator*vec3(.12,.55,.44);
	if (knife) {
		float wedge = smoothstep(.32,.98,local.z);
		EMISSION += vec3(.24,.71,1.) * wedge * (.26+.65*alloy+.34*rim);
	}
	ALBEDO = mix(base,vec3(.42,.54,.67),wear*.63);
	ROUGHNESS = 1.-gloss;
}

void light() {
	float x = clamp(dot(NORMAL,LIGHT)*.91+.09,0.,1.)*3.;
	float band = (floor(x)+smoothstep(.34,.66,fract(x)))/3.;
	vec3 lamp = LIGHT_COLOR*ATTENUATION/PI;
	DIFFUSE_LIGHT += mix(vec3(.10,.12,.19),vec3(.96,.98,1.),band)*lamp;
	float h = dot(NORMAL,normalize(LIGHT+VIEW));
	float shine = smoothstep(.936,.962,h)*.26+smoothstep(.988,.996,h)*.74;
	SPECULAR_LIGHT += shine*(1.-ROUGHNESS)*lamp*band;
}
