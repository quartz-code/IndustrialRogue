shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/foundry.gdshaderinc"
#include "res://assets/shaders/press_shop.gdshaderinc"
uniform float night = 0.;
uniform vec3 spider;
uniform vec4 driver;
uniform vec4 prints[8];
varying vec3 world;

void vertex(){ world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float lamp(vec2 p, vec2 at, vec2 size) {
	vec2 d = (p-at)/size;
	return 1./(1.+dot(d,d)*2.);
}

// Stable world-space grain. Fade the two finest frequencies at grazing angles.
float steel_hash(vec2 cell) {
	vec3 v = fract(cell.xyx*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

vec3 deck(vec2 p, float grain, float aa, float detail) {
	// Staggered cast slabs with chamfered joints and recessed pairs of pins.
	vec2 q = p + vec2(3.2+mod(floor((p.y+3.)/5.),2.)*3.2,3.);
	vec2 span = vec2(6.4,5.);
	vec2 edge = span*.5-abs(mod(q,span)-span*.5);
	float joint = min(min(edge.x,edge.y),edge.x+edge.y-.18);
	float plate = steel_hash(floor(q/span));
	float wear = steel_hash(floor(p*vec2(1.7,8.)));
	float rough = .68*grain+.32*wear;
	vec3 base = vec3(.108,.137,.17)*(.79+.28*plate+.26*rough);
	base *= 1.-.77*press_band(joint,.042,aa);
	base += vec3(.049,.065,.067)*press_band(joint-.086,.025,aa)*detail;
	vec2 pin = edge-vec2(.51,.28);
	float r = length(vec2(abs(pin.x)-.16,pin.y));
	base *= 1.-.74*press_band(r,.084,aa)*detail;
	base += vec3(.14)*press_band(r,.045,aa)*detail;

	float x = abs(p.x);
	float bay = mod(p.y+6.,12.)-6.;
	float rail = abs(x-22.6);
	// Recessed trolley track. Only the raised steel crowns catch white light.
	if (rail<2.8) {
		float tie = abs(mod(p.y,.92)-.46);
		vec3 bed = vec3(.035,.05,.067);
		bed += vec3(.06,.069,.074)*press_band(tie,.112,aa);
		float crown = rail-1.82;
		bed *= 1.-.7*press_band(crown,.47,aa);
		bed += vec3(.28,.32,.36)*press_band(crown,.17,aa)*(.6+.4*rough);
		bed += vec3(.38,.4,.4)*press_band(crown+.105,.038,aa)*detail;
		base = mix(base,bed,press_band(rail,2.52,aa));
		base += vec3(.13,.14,.15)*press_band(rail-2.6,.063,aa);
	}
	// A maintenance grate at each side wall; leave the central span unpainted.
	if (x>30.) {
		float slot = abs(mod(p.y,.64)-.32);
		float drain = press_band(x-32.,1.05,aa);
		base *= 1.-drain*(.23+.61*press_band(slot,.18,aa));
		base += vec3(.16,.18,.19)*press_band(abs(x-32.)-1.09,.064,aa);
	}
	float paint = press_band(x-18.7,.12,aa);
	float stop = press_band(bay,.85,aa)*press_band(x-18.26,.23,aa);
	float tooth = mod(p.y+.82*x,1.56)-.78;
	float caution = press_band(x-29.7,.63,aa)*press_band(tooth,.36,aa);
	paint = max(max(paint,stop),caution);
	vec3 ochre = vec3(.82,.52,.153)*(.65+.4*rough);
	base = mix(base,ochre,paint*smoothstep(.04,.31,rough));

	// Broken pools of clerestory light across the aisles and a warm spill
	// from the northern furnace. Keep black steel between the bays.
	float skew = bay-.22*(x-20.);
	float pane = abs(mod(skew+6.,12.)-6.);
	float window = 1.-smoothstep(2.7,5.6,pane);
	float bars = 1.-.73*press_band(mod(skew+.8,1.6)-.8,.17,.15);
	float shine = lamp(vec2(x,p.y),vec2(20.,p.y),vec2(10.,1.));
	base += vec3(.158,.24,.286)*shine*window*bars*(.61+.82*rough);
	base *= 1.-.64*smoothstep(29.,38.,x);
	base += vec3(.65,.231,.054)*lamp(p,vec2(0.,-52.),vec2(11.,16.))*(.51+.91*rough);
	return base*(1.-.67*night);
}

void fragment(){
	vec2 p = world.xz;
	float footprint = max(fwidth(p.x),fwidth(p.y));
	float aa = clamp(.5*footprint,.014,.1);
	float detail = 1.-smoothstep(.064,.32,footprint);
	float scratch = mix(.5,steel_hash(floor(p*vec2(7.,23.))),detail);
	vec3 base = deck(p,scratch,aa,detail);
	vec4 die = abs(p.y-rig_zones[0].y)<abs(p.y-rig_zones[1].y) ? rig_zones[0] : rig_zones[1];
	base = press_bed(p,die,base,scratch,aa);
	float dark = smoothstep(.71,1.,night);
	base = plant_floor(p,base*(1.-.917*dark),scratch,dark,aa);
	// The perimeter follows the four chamfered crash rails.
	vec2 side = abs(p);
	float wall = min(min(38.-side.x,54.-side.y),(76.-side.x-side.y)*.707);
	base *= .37+.63*smoothstep(-.3,2.34,wall);
	vec2 local = p-driver.xy;
	if (dot(local,local)<25. && dot(driver.zw,driver.zw)>.5) {
		vec2 car = abs(vec2(dot(local,driver.zw),dot(local,vec2(-driver.w,driver.z))));
		float edge = max(car.x-1.11,car.y-1.94);
		base *= .16+.84*smoothstep(-.29,.87,edge);
	}
	base *= 1.-.87*lamp(p,spider.xz,vec2(9.,10.)+spider.y*.22);
	// Contact shadows and hot streaks follow the actual eight blade tips.
	for (int i=0; i<8; i++) {
		vec4 tip = prints[i];
		float contact = tip.z*lamp(p,tip.xy,vec2(1.34,1.97));
		base *= 1.-.89*contact;
		base += vec3(.23,.66,.92)*contact*tip.w;
	}
	ALBEDO = shop_signals(p,die,base,aa);
}
