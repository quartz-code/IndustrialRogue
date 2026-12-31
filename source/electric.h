#pragma once
// Draw in scene linear colour before the lens/bloom pass. All distances are
// metres. The leader, its forks and the pulse share one perpendicular frame.
namespace discharge {
constexpr V gas(.055f,.55f,4.7f), ice(.57f,2.4f,5.9f), hot(3.2f,6.1f,8.7f);
struct Span {
 V d,x,y;
 Span(V a,V b): d(unit(b-a)),x(unit(cross(d,fabsf(d.y)>.9f?X:Y))),y(cross(d,x)){}
 V radial(float a)const{return x*cosf(a)+y*sinf(a);}
};
inline float pulse(float u,int seed,float freq){
 float f=u*freq;
 unsigned key=unsigned(seed)+unsigned(floorf(f))*19937u;
 return mix(rnd(key),rnd(key+19937u),smooth(fract(f)))*2.f-1.f;
}
inline void filament(V a,V b,float gain,float width){
 // Keep the secondary glow narrower than a pair of neighbouring rails.
 line3(a,b,gas,width*3.1f,.35f*gain);
 line3(a,b,ice,width*1.52f,.73f*gain);
 line3(a,b,hot,width*.72f,gain);
}
void leader(V a,V b,float gain,float width,float spread,unsigned seed,bool fork){
 float length=len(b-a);
 if(length<.012f||gain<.01f)return;
 Span path(a,b);
 int count=clamp(int(7.f+length*2.35f),9,68);
 V prev=a;
 for(int k=1;k<=count;++k){
  float u=float(k)/count;
  unsigned j=seed+k*991u;
  float amp=spread*sat(8*u*(1-u));
  V q=mix(a,b,u)+amp*(path.x*(.51f*pulse(t,j,12)+.49f*sinf(18*u+t*11+seed%31))
                     +path.y*(.62f*pulse(t,j+73,16)+.38f*cosf(27*u-t*13+seed%17)));
  filament(prev,q,gain,width);
  if(fork&&k>1&&k<count&&k%6==2){
   V out=path.radial(6.283f*rnd(j)+.48f*pulse(t,j,8));
   float reach=spread*(1.55f+1.81f*rnd(j+1));
   V tip=q+(out+path.d*(.35f+.33f*pulse(t,j,7)))*reach;
   V mid=mix(q,tip,.45f)+path.d*reach*.26f;
   line3(q,mid,ice,width*.74f,gain);
   line3(mid,tip,ice,.87f,gain*.62f);
   line3(mid,tip+path.d*.43f*reach,gas,.78f,gain*.38f);
  }
  prev=q;
 }
}
}

void arc(V a,V b,float power,int seed){
 using namespace discharge;
 power=sat(power);
 if(power<.005f)return;
 float length=len(b-a);
 float reach=min(length*.063f,.11f+.45f*power);
 float gain=(.82f+.18f*pulse(t,seed,19))*power;
 leader(a,b,1.3f*gain,1.3f+2.6f*power,reach,seed,true);
 if(power>.48f)leader(a,b,gain*.6f,1.15f,1.72f*reach,seed+231,false);
 // Tether the source visually even at low current. A traveller indicates
 // which end of the tether is drawing the buggy through the corner.
 if(power<.65f){
  line3(a,b,ice,1.26f,gain*1.5f);
  float u=fract(t*2.4f);
  V q=mix(a,b,u);
  glare(q,.08f,ice,3.8f*gain);
  line3(q,mix(a,b,max(0.f,u-.12f)),hot,2.6f,gain*2.2f);
 }
 for(V p:{a,b}) {
  puff(p,.42f+.48f*power,gas,.39f*gain,true,seed%127,.2f);
  glare(p,.075f+.071f*power,ice,gain*2.9f);
 }
}

void windup(V a,V b,float amount,int seed){
 using namespace discharge;
 float w=sat(amount);
 if(w<=.001f)return;
 float k=w*(.81f+.19f*pulse(t,seed,16));
 leader(a,b,.94f*k,1.09f+1.34f*w,.018f+.051f*w,seed,false);
 line3(a,b,gas,4.3f,1.17f*k);
 float u=fract(t*2.7f+.36f*w+.17f*(seed%97));
 glare(mix(a,b,u),.025f+.027f*w,ice,1.3f*k);
 glare(b,.043f,ice,1.39f*k*k);
}

void rail(V a,V b,float age,int seed){
 using namespace discharge;
 if(age<0.f||age>.43f||size2(b-a)<.001f)return;
 Span barrel(a,b);
 float exit=1-S(0,.15f,age);
 float travel=min(.076f,len(b-a)/430.f);
 float u=sat((age+.021f)/max(.001f,travel));
 V tip=mix(a,b,u);
 if(exit>.001f){
  glare(a,.17f,ice,exit*5.1f);
  puff(a,.81f+age*2,gas,exit*.68f,true,seed%173,.53f);
  for(int j=0;j<12;++j) {
   V ray=barrel.radial(2*PI*j/12.f);
   line3(a,a+(ray*.68f+barrel.d*.54f)*(.38f+rnd(seed+j)+age*3),ice,2.15f,exit);
  }
 }
 if(age<.34f){
  float k=1-S(.027f,.265f,age);
  // Subdivide for depth tests and shots passing obliquely by the camera.
  V start=a;
  for(int j=1;j<=16;++j){
   V p=mix(a,tip,j/16.f);
   float w=(1.03f-.48f*sat(age*4))*(.8f+.2f*sin(t*16+j*.44f));
   if(k>.001f)filament(start,p,k,5.9f*w);
   start=p;
  }
  leader(a,tip,.81f*(1-S(.054f,.34f,age)),1.54f,.11f+.96f*age,seed,true);
 }
 float hitAge=age-travel+.021f;
 if(hitAge<0){
  glare(tip,.114f,hot,3.6f);
  return;
 }
 float k=1-S(.005f,.21f,hitAge);
 glare(b,.21f,ice,k*4.2f);
 if(k>.001f)puff(b,.8f+hitAge*3.3f,ice,k*.75f,true,seed%101,.64f);
 sparks(b,hitAge,13.f,seed%8192,31);
}

void pop(V p,float age,int seed){
 using namespace discharge;
 if(age<0||age>.72f)return;
 float k=1-S(.025f,.244f,age);
 glare(p,.18f,hot,k*3.6f);
 if(k>.001f)puff(p,.54f+age*4.2f,gas,k*.81f,true,seed%137,.4f);
 sparks(p,age,11,seed%8192,42);
 for(int j=0;j<22;++j){
  int id=j*331+seed%911;
  float angle=2*PI*rnd(id);
  V vel=V(cosf(angle),rnd(id+1)*1.44f-.33f,sinf(angle))*(2.3f+5.7f*rnd(id+2));
  V debris=p+vel*(age+.012f)-Y*(10.7f*age*age);
  if(debris.y<.03f)continue;
  float spin=angle+age*(16.f+31.f*rnd(id+3));
  V delta=V(sinf(spin),cosf(spin),cosf(spin*.8f))*(.046f+.16f*rnd(id+4));
  float f=1-S(.29f,.68f,age);
  line3(debris,debris+delta,V(3.2f,.81f,.17f),2.6f,f);
  if(j%3==0&&k>.005f)leader(p,debris,k,1.23f,.16f,id,false);
 }
}

void guide(V a,V b,float progress){
 float length=len(b-a);
 if(length<.03f)return;
 float u=sat(progress);
 V side=unit(cross(b-a,Y));
 int count=clamp(int(length/1.26f),5,32);
 float strength=.59f+.4f*u+.22f*sinf(17*t+u*5);
 for(int j=0;j<count;++j){
  V p=mix(a,b,float(j)/count),q=mix(a,b,(j+.62f)/count);
  line3(p,q,V(2.8f,.019f,.009f),2.04f,strength);
  p.y=q.y=.084f;
  line3(p,q,V(2.f,.024f,.008f),3.7f,strength);
 }
 for(int j=0;j<2;++j){
  V p=mix(j?b:a,j?a:b,.087f+.401f*u);
  V back=unit(j?b-a:a-b);
  for(int s:{1,-1}){
   V q=p+back*.56f;
   line3(p,q+Y*(s*.32f),V(4.2f,1.44f,.42f),2.2f,strength);
   q.y=.11f;
   line3(V(p.x,.11f,p.z),q+side*(s*.52f),V(4.1f,1.76f,.48f),3.3f,strength);
  }
 }
}
