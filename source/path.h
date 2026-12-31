const V fenceA(-6,0,226),fenceB(6,0,226),wall(6,0,271),peg(1,0,228),one(8,0,253),two(-8.8,0,262.6);
V polar(float u,float r){return V(cosf(u),0,sinf(u))*r;}
struct Pose{ V p;float a;
 V point(V v){return p+rotateY(v,a);}
};
Pose ride(float s){
 if(s<12){
  float x=5+3*S(9.18,9.79,s)-12.9*S(9.85,10.94,s);
  float q=max(0.f,s-6.75f),v=min(1.f,q);
  return {{x,0,102+19.6f*(v*v*.5f+q-v)},.144f*sinf(6.11f*(s-9.16f))*S(9,9.3,s)*(1-S(10.27,11,s))};
 }
 if(s<15)return {{-4.9f+10.9f*S(12.19,13.85,s),0,195.1f+(s-12)*11.3f},3.14159f*S(12.13,13.45,s)+.26f*S(13.45,13.79,s)};
 if(s<19.5)return {{6+5.33f*sinf(PI*S(15.05,19.5,s)),0,229+34*S(16.35,20.05,s)},3.4f+2.883f*S(16.82,19.47,s)};
 if(s<24){
   float q=max(s-21.45f,0.f);
   return {{6+4.4f*S(21.54,22.94,s),0,262+3.45f*S(19.45,20.22,s)-12.16f*q*S(21.45,22.05,s)},-.16f*S(21.52,22.44,s)};
 }
 if(s<24.95)return {{10.4f-3.4f*S(24,24.94,s),0,228+(24.95f-s)*6.8f},3.14159f+.34f*sinf(PI*S(24,24.95,s))};
 if(s<26.92){float u=PI*(s-24.95f)/1.97f;return {peg+polar(-u,6),PI+u};}
 if(s<27.5)return {{-5,0,228+14*(s-26.92f)},0};
 if(s<29){
  float u=(s-27.5f)/1.5f;
  return {{-5+13*u*u,0,236.12f+11.88f*(2*u-u*u)},1.571f*S(27.5,29,s)};
 }
 if(s<30.3){float u=(s-29.f)*2.617994f/1.3f;return {one+polar(-PI*.5f+u,5),PI*.5f-u};}
 float q=s-30.3f;
 float length=q<1.73f?q*11.4f:19.722f+6.35f*(1-sq(1-sat((q-1.73f)/1.54f)));
 return {one+polar(PI/3,5)+V(-.866025,0,.5)*length,-PI/3+1.6f*S(32.04,33.96,s)};
}
Pose zen(float s){
 if(s<3)return {{-.4f,0,66.4f+s*12},0};
 if(s<9)return {{-.4f,0,102.4f+(s-3)*10.33f},0};
 if(s<15)return {{-.4f+2.7f*S(13.37,14.23,s),0,164.38f+(s-9)*7.8f},.25f*sinf(PI*S(13.37,14.23,s))};
 if(s<24)return {{2.3f-5.8f*S(15.38,17.64,s)+4.3f*S(18.14,19.97,s)-5.8f*S(19.97,21.36,s)+11.15f*S(21.41,23.5,s),0,211.18f+(s-15)*6.34f},-.22f*sinf(PI*S(15.38,17.64,s))+.24f*sinf(PI*S(18.14,19.97,s))+.49f*sinf(PI*S(21.41,23.5,s))};
 if(s<27.5)return {{-10,0,217+(s-24)*6.27f},0};
 float drift=S(31.98,33.2,s);
 return {{-12.8f+10*drift,0,276+1.6f*(31.78f-s)-9.8f*S(32.4,34.36,s)},PI-.34f*S(29.3,31.72,s)-.95f*sinf(PI*drift)};
}
V barrelAt(float s,int side=0){
 Anim &u=anim[clamp(int(roundf(s*24)),0,863)];
 return ride(s).point(side?u.mr:u.ml);
}
