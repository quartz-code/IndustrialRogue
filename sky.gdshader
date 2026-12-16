shader_type sky;
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
void sky(){
	float h = max(0.,EYEDIR.y);
	vec3 col = mix(vec3(1.,.844,.605),vec3(.165,.459,.634),smoothstep(.0,.68,h));
	vec2 uv = EYEDIR.xz / (h+.08);
	float n = texture(weather,uv*vec2(.042,.095)).r;
	float cover = smoothstep(.53,.69,n)*smoothstep(.08,.27,h);
	col = mix(col,vec3(1.,.96,.862),cover*.84);
	float sun = max(0.,dot(EYEDIR,normalize(vec3(-.6,.47,-1.))));
	COLOR = col + vec3(1.,.77,.44)*(pow(sun,15.)*.32+smoothstep(.997,.998,sun));
}
