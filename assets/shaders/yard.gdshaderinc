// The distance/paint/contact atlas is baked from the same paths used by the drive tests.
uniform sampler2D roads : filter_linear_mipmap_anisotropic, repeat_disable;

vec3 yard_surface(vec3 p, float dust, float grain, sampler2D noise_map) {
	vec2 xz=p.xz;
	vec3 route=texture(roads,xz/128.+.5).rgb;
	float d=route.r*7.;
	float chips=texture(noise_map,xz*1.9).r;
	float gust=texture(noise_map,xz*vec2(.028,.13)+dust*.11).r;
	float wash=smoothstep(.39,.65,gust);
	float shelf=smoothstep(-.4,3.8,p.y);
	float flats=(1.-smoothstep(-1.85,-.35,p.y))*(1.-smoothstep(-43.,-29.,p.x));
	vec3 sand=mix(vec3(.415,.24,.142),vec3(.646,.42,.253),shelf*.56+dust*.44);
	sand=mix(sand,vec3(.23,.39,.39)+.13*wash,flats);
	sand*=.87+.16*wash+.12*smoothstep(.54,.57,dust);
	sand*=1.-.19*smoothstep(.69,.74,grain)+.12*smoothstep(.72,.79,chips);
	float drift=(dust-.51)*1.6+(gust-.5)*.81+(grain-.5)*.28;
	float shoulder=smoothstep(3.75,4.92,d+drift);
	vec3 bed=mix(vec3(.139,.15,.167),vec3(.245,.224,.205),dust);
	float tracks=1.-smoothstep(.15,.55,abs(d-1.19));
	float rut=1.-smoothstep(.015,.083,abs(abs(d-1.19)-.18));
	bed*=1.-.18*tracks-.09*rut+.14*(grain-.5);
	bed=mix(bed,sand,.36*smoothstep(2.7,4.5,d+drift)+.13*smoothstep(.57,.7,gust));
	vec3 line=mix(vec3(.99,.57,.093),vec3(.94,.82,.59),step(2.,d));
	bed=mix(bed,line,route.g*smoothstep(.31,.58,.5*grain+.5*chips)*mix(.87,.64,step(2.,d))*(1.-smoothstep(.50,.73,gust)*.93));
	return mix(bed,sand,shoulder)*(1.-.58*route.b);
}
