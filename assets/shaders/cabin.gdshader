shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/coat.gdshaderinc"
varying vec3 local;
varying vec3 axis;
void vertex(){
	local=VERTEX;
	axis=NORMAL;
}
void fragment(){
	int zone=int(round((1.-COLOR.a)*8.));
	ALBEDO=zone>0 && design>=0 ? enamel(zone,local,axis) : COLOR.rgb;
}
