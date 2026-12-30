shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/foundry.gdshaderinc"
#include "res://assets/shaders/press_shop.gdshaderinc"
uniform float night = 0.;
uniform vec3 spider;
uniform vec4 prints[8];
varying vec3 world;

void vertex(){ world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float lamp(vec2 p, vec2 at, vec2 size) {
	vec2 d = (p-at)/size;
	return 1./(1.+dot(d,d)*2.);
}
void fragment(){
	vec2 p = world.xz;
	vec2 tile = abs(fract(p/vec2(4.,6.))-.5);
	float seam = smoothstep(.49,.50,max(tile.x,tile.y));
	float scratch = fract(sin(dot(floor(p*vec2(17.,62.)),vec2(26.,31.)))*2367.);
	vec3 base = mix(vec3(.096,.147,.207),vec3(.012,.029,.068),night);
	base += vec3(.015,.02,.027)*scratch;
	float paint = step(abs(abs(p.x)-14.),.12)+step(abs(abs(p.x)-15.),.09)*step(.45,fract(p.y*.2));
	paint += step(abs(abs(p.x)-6.),.1)*step(.45,fract(p.y*.12));
	float rail = abs(abs(p.x)-24.);
	base *= mix(1.,.51,step(rail,3.8));
	base += step(rail,3.8)*step(.86,fract(p.y*1.1))*vec3(.066,.095,.124);
	base += step(abs(rail-3.85),.1)*vec3(.23,.31,.36);
	paint += step(abs(abs(p.x)-33.),1.2)*step(.53,fract((p.y+abs(p.x))*.39));
	base += vec3(.38,.57,.64)*paint*(1.-.52*night);
	vec2 q = vec2(abs(p.x),mod(p.y+6.,12.)-6.);
	q.x += (scratch-.5)*.8;
	base += vec3(.19,.62,.75)*lamp(q,vec2(18.,0.),vec2(1.7,5.))*(.84-.69*night);
	base += vec3(.89,.047,.1)*lamp(q,vec2(35.,0.),vec2(2.,6.))*(.33+.63*night);
	base *= 1.-.65*seam;
	vec4 die = abs(p.y-rig_zones[0].y)<abs(p.y-rig_zones[1].y) ? rig_zones[0] : rig_zones[1];
	float aa = clamp(.5*max(fwidth(p.x),fwidth(p.y)),.014,.1);
	base = press_bed(p,die,base,scratch,aa);
	base *= 1.-.93*lamp(p,spider.xz,vec2(10.,11.)+spider.y*.22);
	// Contact shadows and hot streaks follow the actual eight blade tips.
	for (int i=0; i<8; i++) {
		vec4 tip = prints[i];
		float contact = tip.z*lamp(p,tip.xy,vec2(1.34,1.97));
		base *= 1.-.89*contact;
		base += vec3(.23,.66,.92)*contact*tip.w;
	}
	float dark = smoothstep(.71,1.,night);
	base *= 1.-.917*dark;
	ALBEDO = shop_signals(p,die,plant_floor(p,base,scratch,dark),aa);
}
