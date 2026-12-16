shader_type sky;
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
void sky(){
	float h = max(0.,EYEDIR.y);
	vec3 col = mix(vec3(1.,.809,.545),vec3(.118,.351,.547),smoothstep(0.,.61,h));
	vec2 uv = EYEDIR.xz / (h+.08);
	vec2 p = uv*vec2(.036,.104);
	float n = texture(weather,p).r*.86 + texture(weather,p*2.7).r*.14;
	float cover = smoothstep(.536,.56,n)*smoothstep(.08,.27,h);
	vec3 cumulus = mix(vec3(.865,.76,.645),vec3(1.,.953,.829),smoothstep(.578,.6,n));
	col = mix(col,cumulus,cover*.88);
	float sun = max(0.,dot(EYEDIR,normalize(vec3(-.6,.47,-1.))));
	COLOR = col + vec3(1.,.77,.44)*(pow(sun,15.)*.32+smoothstep(.997,.998,sun));
}
