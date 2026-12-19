shader_type spatial;
render_mode specular_disabled;
#include "res://assets/shaders/coat.gdshaderinc"
uniform sampler2D grit : filter_linear_mipmap,repeat_enable;
uniform vec4 paint : source_color = vec4(1.);
uniform int finish = 0;
uniform bool facility = false;
uniform bool grid = false;
uniform bool scenery = false;
uniform int detail = 2;
uniform float bands : hint_range(2.,6.,1.) = 3.;
uniform float softness : hint_range(.01,.45) = .15;
varying vec3 local;
varying vec3 axis;
varying float height;

void vertex(){
	local = VERTEX;
	axis = NORMAL;
	height = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
}

// The baked meshes retain separate flat vertex colours for each mechanical part.
int family(vec3 c){
	if(finish!=0) return finish;
	if(scenery) return c.r-c.b>.125 ? 8 : 2;
	if(c.b-c.r>.07 && c.g>c.r+.055) return 4;
	if(c.r-c.b>.12) return 1;
	if(c.g<.17) return 3;
	if(c.g<.25) return 5;
	return 2;
}

void fragment(){
	vec3 base = finish==0 ? COLOR.rgb : paint.rgb;
	int f = family(base);
	int zone = int(round((1.-COLOR.a)*8.));
	if(design>=0 && zone>0){
		base = enamel(zone,local,axis);
		f = zone==4 ? 2 : 1;
	}
	vec2 uv = abs(axis.y) > .65 ? local.xz : (abs(axis.x)>.7 ? local.zy : local.xy);
	float cloud = texture(grit,uv*.056).r;
	float grain = detail>0 ? texture(grit,uv*.74).r : .5;
	float dist = length(VERTEX);
	float glancing = 1.-max(0.,dot(NORMAL,VIEW));
	float rim = smoothstep(.71,.91,glancing)*(1.-smoothstep(8.,24.,dist));
	float spec = .1;
	vec3 emission = vec3(0.);
	if(f==11){
		uv=local.xz;
		float core=min(abs(uv.x+5.*sin(uv.y*.08)),abs(uv.y+18.-.22*uv.x));
		float north=length(vec2(uv.x,max(0.,abs(uv.y+43.)-18.)));
		float ridge=length(vec2(uv.x-45.-2.8*cos((uv.y+4.)*.093),max(0.,abs(uv.y)-42.)));
		float basin=length(vec2(uv.x+45.-4.0*sin(uv.y*.105),max(0.,abs(uv.y)-32.)));
		float bypass=length(vec2(uv.y-38.+.09*uv.x,max(0.,abs(uv.x)-49.)));
		float road=min(min(core,north),min(min(ridge,basin),bypass));
		float dust=texture(grit,uv*.063).r;
		float pebble=detail>0 ? texture(grit,uv*.93).r : .5;
		vec3 soil=mix(vec3(.24,.144,.097),vec3(.39,.268,.170),smoothstep(.20,2.9,height)*.58+dust*.42);
		vec3 asphalt=mix(vec3(.105,.126,.140),vec3(.197,.174,.160),dust);
		float edge=smoothstep(3.0,5.8,road+(dust-.5)*.8);
		float wheel=1.-smoothstep(.16,.47,abs(road-1.42));
		float fleck=smoothstep(.70,.80,pebble)*.12-smoothstep(.68,.77,1.-pebble)*.14;
		base=mix(asphalt*(1.-wheel*.25),soil,edge)*(1.+fleck);
		float paint_dash=step(.49,fract(uv.y*.235))*(1.-smoothstep(.044,.094,abs(uv.x+5.*sin(uv.y*.08))));
		base=mix(base,vec3(.45,.32,.115),paint_dash*.74*smoothstep(.28,.62,pebble));
		spec=0.;
	}else if(f==6 || f==7){
		// Darken wheel runs and introduce long, wind-streaked dunes between them.
		float soil = texture(grit,uv*vec2(.016,.039)).r;
		vec2 bay = grid ? mod(uv,14.)-7. : uv;
		float road = f==7 ? abs(length(uv)-25.) : abs(bay.x);
		float tire = min(abs(road-1.09),abs(road+1.09));
		float marks = (1.-smoothstep(.2,.37,tire)) * smoothstep(.27,.65,cloud);
		base *= (.63+.22*soil+.18*cloud+.13*grain)*(1.-marks*.43);
		if (f==6){
			float pit=1.-smoothstep(0.,.78,length(max(abs(bay)-vec2(1.22,1.96),0.)));
			float spill=length((bay-vec2(-1.41,-2.36))*vec2(.84,1.4));
			float oil=1.-smoothstep(.59,.66,spill+.43*grain+.2*cloud);
			base*=1.-.41*pit-.32*oil;
			base*=1.-.32*smoothstep(3.,7.4,length(bay));
			vec2 joint = abs(fract(uv/3.+.5)-.5);
			float seam = min(joint.x,joint.y);
			base *= .57+.43*smoothstep(.001,.006,seam);
			base *= 1.-.19*smoothstep(.61,.78,cloud*.65+grain*.35);
		}else{
			float waves = texture(grit,uv*vec2(.012,.13)).r;
			base *= 1.+.11*smoothstep(.54,.55,waves) - .13*smoothstep(.6,.65,soil);
			base = mix(base,vec3(.39,.255,.19),.38*smoothstep(.67,.75,grain));
		}
		spec = 0.;
	}else if(f==8){
		float strata = texture(grit,uv*vec2(.004,.068)).r;
		base *= .88+.13*smoothstep(.4,.42,strata)+.15*cloud;
		base *= 1.-.22*smoothstep(.62,.67,grain);
		spec = 0.;
	}else if(f==4){
		// A single reflected strip of sky instead of a reflective environment map.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
		float slope = ray.y + .19*ray.x;
		base = mix(base*.8,vec3(.375,.55,.586),smoothstep(.13,.21,slope));
		emission = vec3(.13,.21,.23)*(rim+step(.19,slope)-step(.29,slope));
		spec=.32;
	}else if(f>=9){
		emission = base*(f==9 ? .48 : .86);
		if(f==9) emission *= .94+.06*sin(uv.y*310.);
		spec=.02;
	}else{
		float wear = grain;
		if(detail==2 && (f==1 || f==2)){
			// Directional paint chips. Only strong, close marks survive.
			float chip = texture(grit,uv*vec2(.51,7.36)).r;
			wear = .37*grain+.63*chip;
			float exposed = smoothstep(.7,.78,wear)*(1.-smoothstep(3.,9.,dist));
			base = mix(base,vec3(.28,.29,.315),exposed*.81);
		}
		base *= .91 + .14*cloud + .1*wear;
		spec = f==2 ? .39 : (f==1 ? .19 : (f==5 ? .105 : .023));
		if(f==3) base *= vec3(.84,.9,1.);
		if(f==2) base *= vec3(.91,.97,1.07);
		emission = vec3(.92,.9,.76)*(.5*spec*rim);
	}
	float contact = smoothstep(.01,.37,height);
	if(f<=5) base *= mix(vec3(.64,.66,.72),vec3(1.),contact);
	if(facility){
		float strip=step(.79,COLOR.r)*step(.94,COLOR.b);
		float skylight=step(.59,COLOR.b)*step(.14,COLOR.b-COLOR.r);
		emission+=strip*vec3(.69,.85,.96)+skylight*vec3(.055,.122,.18);
		base*=.82+.18*smoothstep(.15,2.,height);
	}
	ALBEDO = base;
	EMISSION = emission;
	ROUGHNESS = 1.-spec;
}

void light() {
	// Diffuse bands are softened within each step, independent of lamp attenuation.
	float x = clamp(dot(NORMAL,LIGHT)*.91+.09,0.,1.)*bands;
	float toon = (floor(x)+smoothstep(.5-softness,.5+softness,fract(x)))/bands;
	vec3 lamp = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += mix(vec3(.09,.125,.23),vec3(1.,.96,.89),toon)*lamp;
	if(ROUGHNESS<.998){
		float ndh = dot(NORMAL,normalize(LIGHT+VIEW));
		float shine = smoothstep(.949,.963,ndh)*.3+smoothstep(.986,.993,ndh)*.7;
		SPECULAR_LIGHT += shine * (1.-ROUGHNESS) * lamp * toon;
	}
}
