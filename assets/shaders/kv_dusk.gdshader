shader_type sky;
uniform sampler2D weather : filter_linear_mipmap,repeat_enable;
void sky() {
	float h = max(0.,EYEDIR.y);
	float sun = max(0.,dot(EYEDIR,normalize(vec3(-.6,.33,-1.))));
	vec3 shade = mix(vec3(.68,.45,.43),vec3(.17,.295,.46),smoothstep(.0,.39,h));
	shade = mix(shade,vec3(.051,.108,.21),smoothstep(.3,.84,h));
	vec2 uv = EYEDIR.xz/(h+.1)*vec2(.036,.104);
	float n = texture(weather,uv).r*.76+texture(weather,uv*2.7).r*.24;
	float cover = smoothstep(.54,.56,n)*smoothstep(.044,.27,h);
	vec3 clouds = mix(vec3(.97,.672,.493),vec3(.35,.38,.54),smoothstep(.52,.61,n));
	COLOR = mix(shade,clouds,.86*cover) + vec3(1.,.51,.23)*(pow(sun,21.)*.47+smoothstep(.999,.9993,sun));
}
