// Opaque meshes encode the panel ID in vertex alpha. Local coordinates
// follow each rigid panel through steering, suspension and hinge motion.
uniform vec4 coat_primary : source_color;
uniform vec4 coat_secondary : source_color;
uniform vec4 coat_accent : source_color;
uniform vec4 coat_rims : source_color;
uniform int design = -1;

vec3 enamel(int zone, vec3 p, vec3 n) {
	if(zone==4) return coat_rims.rgb;
	if(zone==3) return coat_accent.rgb;
	vec3 base = zone==2 ? coat_secondary.rgb : coat_primary.rgb;
	if(design<=0) return base;
	bool side = abs(n.x)>.7;
	vec2 q = side ? vec2(p.z,p.y) : vec2(p.x,abs(n.y)>.65 ? p.z : -p.y);
	float d = abs(q.x);
	float edge = max(.002, fwidth(q.x)*.6);
	float mask = 0.;
	if(design==1 || design==2) {
		float band = design==1 ? d-.135 : abs(d-.29)-.072;
		mask = 1.-smoothstep(-edge,edge,band);
	} else if(design==3) {
		float t = (q.x+q.y*.72)*3.1;
		float aa = min(.24,fwidth(t)*.55);
		mask = 1.-smoothstep(.20-aa,.20+aa,abs(fract(t)-.5));
	} else if(design==4) {
		float v = abs(q.x+.52*q.y-.10);
		if(v<.49) base = coat_secondary.rgb;
		mask = 1.-smoothstep(.12-edge,.12+edge,abs(v-.31));
		if(v<.04) mask=1.;
	} else {
		vec2 cell = vec2(q.x+.48*q.y,q.y)*vec2(3.2,4.6);
		vec2 id = floor(cell);
		if(fract(cell.x)+fract(cell.y)>1.) id.x+=1.;
		float a = fract(dot(id,vec2(.618,.377))+.24);
		if(a<.34) base = coat_secondary.rgb;
		if(a>.73) mask=1.;
	}
	return mix(base,coat_accent.rgb,mask);
}
