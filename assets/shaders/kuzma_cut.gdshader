shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

uniform float radius;
uniform float length_m;
uniform float front;
uniform float clock;
uniform float heat;
varying vec2 plane;

void vertex() {
	plane = vec2(VERTEX.x*radius,-VERTEX.z*(length_m*.5+radius)+length_m*.5);
}

void fragment() {
	float x = abs(plane.x);
	float y = plane.y;
	float aa = clamp(fwidth(x),.025,.22);
	float border = length(vec2(x,y-clamp(y,0.,length_m)));
	float mask = 1.-smoothstep(radius-aa,radius+aa,border);
	float live = length(vec2(x,y-clamp(y,0.,max(0.,front))));
	float cut = step(0.,front)*(1.-smoothstep(radius-aa,radius+aa,live));
	float rim = smoothstep(radius-.22-aa,radius-.16+aa,border);
	float arrow = step(.67,fract(.3*(y+.72*x)-clock*1.35));
	float dash = step(.34,fract(y*.49));
	vec3 cold = mix(vec3(1.,.026,.22),vec3(1.,.79,.56),arrow*.56);
	float scale = max(.16+.27*arrow,rim*dash);
	float grit = .07*sin(y*13.+clock*14.)+.1*cos(6.*y-clock*3.);
	float width = max(.1,.23+grit)+heat*.15;
	float seam = 1.-smoothstep(width-aa,width+aa,live);
	vec3 steel = mix(vec3(.64,.02,.025),vec3(1.,.28,.018),exp(-live*1.4)*1.75);
	vec3 weld = mix(steel,vec3(1.,.96,.68),seam*(.48+.52*heat));
	ALBEDO = mix(cold,weld,cut);
	ALPHA = mask*mix(scale,max(rim,.38+.62*exp(-live*.84))*(.62+.38*heat),cut);
}
