float qpx;
inline bool onframe(int x,int y){return unsigned(x)<W&&unsigned(y)<H;}
inline bool projectPt(V p,V&pp,float rad){
 V q=C.local(p);if(q.z<.09||!visible(q,rad))return false;
 pp=C.scr(q);return true;
}
void line2(V p,V q,V tint,float radius=1.1,float opacity=1){
 V delta=q-p;
 float length=max(fabsf(delta.x),fabsf(delta.y));int ct=int(min(length,1600.f))+1;
 if(ct<1||length>W*1.6f)return;
 float w=max(.62f,radius*qpx);
 int gap=min(14,(int)(w+1));
 for(int j=0;j<=ct;j++){
  float u=float(j)/ct;
  V s=p+delta*u;int ix=roundf(s.x),iy=roundf(s.y);
  if(!onframe(ix,iy)||F.depth(ix,iy)>s.z*1.028)continue;
  float k=opacity*(.42+.58*(1-u));
  for(int m=max(0,iy-gap);m<=min(H-1,iy+gap);m++)for(int l=max(0,ix-gap);l<=min(W-1,ix+gap);l++){
   float b=sat(1.f-(sq(m-s.y)+sq(l-s.x))/(sq(w)+.91f));
   img[m*W+l]+=tint*(b*k/max(1.f,w));
  }
 }
}
void line3(V p,V q,V tint,float rad=1,float opacity=1){
 V a,b;if(projectPt(p,a,len(q-p))&&projectPt(q,b,len(q-p)))line2(a,b,tint,rad,opacity);
}
void puff(V p,float size,V tint,float opacity,bool add=false,float seed=0,float noise=.44f,float stretch=1.f){
 V q;if(!projectPt(p,q,size*1.4))return;
 float w=max(1.f,size*C.focal*q.z);float h=w*stretch;
 if(w>W*.94f)return;
 for(int y=max(0,int(q.y-h));y<=min(H-1,int(q.y+h));++y){
  float b=(y-q.y)/h;
  for(int x=max(0,int(q.x-w));x<=min(W-1,int(q.x+w));++x){
   float a=(x-q.x)/w;float r=a*a+b*b;if(r>=1)continue;
   int k=y*W+x;
   float z=F.g[k].d;
   if(z>q.z*(1+size*q.z*.23f))continue;
   float ring=sq(1-r);
   float d=noise>0?mix(1.f,.21f+n(2.78*a+seed,2.52*b)*.81f+n(a*7.7+seed,b*7.7)*.57f,noise):1;
   float f=sat(opacity*d*ring);
   if(add)img[k]+=tint*f;
   else img[k]=mix(img[k],tint,f);
  }
 }
}
void glare(V p,float size,V c,float power){
 V q;
 if(!projectPt(p,q,size*2.1)||power<=.005||!onframe(q.x,q.y))return;
 if(F.depth(int(q.x),int(q.y))>q.z*(1.f+(size+.04)*q.z))return;
 float rad=clamp(size*C.focal*q.z,.65f*qpx,.093f*W);
 float w=rad*9.5+qpx*3;
 float gain=power*sat(.28+rad*.31)*sat(130*q.z);
 for(int y=max(0,int(q.y-w));y<=min(H-1,int(q.y+w));y++){
  float dy=sq((y-q.y)/rad);
  for(int x=max(0,int(q.x-w));x<=min(W-1,int(q.x+w));x++){
   float d2=dy+sq((x-q.x)/rad);
   img[y*W+x]+=c*(gain*sat((.25f/(.26f+d2)+.32f/(8.f+d2)-.0058f)));
  }
 }
 if(power<1.6||rad<2.1f*qpx)return;
 float tail=clamp(rad*15.f,12.f*qpx,.36f*W);
 float width=qpx+rad*.034f;
 for(int y=max(0,int(q.y-width*3));y<=min(H-1,int(q.y+width*3));++y){
  float strength=.11*gain/(1+sq((y-q.y)/width));
  for(int x=max(0,int(q.x-tail));x<=min(W-1,int(q.x+tail));x++){
   img[y*W+x]+=c*(strength*sq(1-fabsf(q.x-x)/tail));
  }
 }
}
void sparks(V pos,float l,float speed,int seed,int count){
 if(l<-.018||l>.65)return;
 float age=max(l,0.f);
 for(int i=0;i<count;++i){
  int j=seed*1309+i*461;
  float a=rnd(j)*2*PI;
  V v=V(cosf(a),rnd(j+1)*1.38-.19f,sinf(a))*((.25+.75*rnd(j+2))*speed);
  float ttl=.125+.425*rnd(j+3);
  if(age>ttl)continue;
  V p=pos+v*(age+.01f)-Y*(12*age*age);
  if(p.y<0)p.y*=-.23;
  line3(p,p-v*(.014+.021*rnd(j+4)),V(6.7,2.51,.59),1.25,1-age/ttl);
 }
}
#include "electric.h"
#include "effects.h"
void particles(){
 qpx=H/648.f;
 tracks(false);tracks(true);projectiles();
 if(!closeup)for(float s:{-1.f,1.f}){V p=localD(V(.861*s,1.078,2.007));glare(p,.102,V(1,.724,.357),1.15+11*smoothpulse(t-2.79,.139));}
 if(!closeup)for(const auto& l:lamps)glare(l.p,l.r,l.c,l.e);
 for(V p:{A.ml,A.mr}){
  windup(localB(p-Z*1.52),localB(p+Z*.02),voltage,p.x>0?222:44);
  glare(localB(p),.118,V(.12,.52,1.25),.68+1.6*voltage);
 }
}
