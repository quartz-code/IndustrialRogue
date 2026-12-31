#include "fx.h"
struct Mip{
 int w,h; vector<V> img;
 void set(int x,int y){w=x;h=y;img.resize(w*h);}
 V get(float x,float y)const{
  x=max(.0f,min(w-1.001f,x));y=max(.0f,min(h-1.001f,y));
  int i=int(x),j=int(y),k=i+j*w;
  return mix(mix(img[k],img[k+1],x-i),mix(img[k+w],img[k+w+1],x-i),y-j);
 }
 template<class Source>
 void down(const Source&src,int x,int y){
  set(x/2,y/2);
  for(int j=0;j<h;++j)for(int i=0;i<w;++i){
   int k=2*(j*x+i);
   img[j*w+i]=.25*(src[k]+src[k+1]+src[k+x]+src[k+x+1]);
  }
 }
};
Mip layer[6];
vector<V> tmp;
void post(){
 particles();
 layer[0].down(img,W,H);
 for(int i=1;i<6;i++)layer[i].down(layer[i-1].img,layer[i-1].w,layer[i-1].h);
 tmp.resize(W*H);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){
  int k=y*W+x;
  const auto&px=F.g[k];V c=img[k];
  float focus=abs(C.focus*px.d-1.f);
  float circle=sat((focus-.036)*1.31*C.dof);
  float blur=px.role<1?sat((.87+C.blur*3)*circle+C.blur*.627f):circle;
  if(!closeup&&px.role>0)blur*=.42;
  float radius=blur*(closeup?10.3:4.83)*qpx;
  if(px.role<1 && t>10.23&&t<11.917)radius*=2.3;
  if(radius>.23){
   V a;
   float x0=x*.5f-.25,y0=y*.5f-.25;
   int li=radius>7?2:(radius>3?1:0); float scale=1.f/(1<<li);
   float b=radius*scale*.29;
   x0*=scale;y0*=scale;
   const auto& l=layer[li];
   a=(l.get(x0-b,y0)+l.get(x0+b,y0)+l.get(x0,y0-b)+l.get(x0,y0+b))*.25;
   c=mix(c,a,S(.23,1.52,radius)*.95);
  }
  if(C.blur>0&&px.role<1){
   float speed=C.blur*sat(.28+C.focus*px.d);
   float b=speed*.034;
   float dx=(x-W*.51f)*b,dy=(y-H*.54f)*b;
   if(t>10.25&&t<11.92)dx+=.047*W;
   V a;
   for(int i=1;i<6;i++)a+=layer[0].get((x+dx*i*.21)*.5,(y+dy*i*.21)*.5);
   c=mix(c,a*.2,sat(speed*2.15)*.64);
  }
  if(px.d>0&&px.role>0&&px.role!=3&&px.role!=2){
   float occ=0;
   int rad=3*qpx+1;
   constexpr int d[8][2]={{0,1},{1,0},{0,-1},{-1,0},{2,2},{2,-2},{-2,2},{-2,-2}};
   for(auto&a:d){
    int i=x+a[0]*rad,j=y+a[1]*rad;
    if(!onframe(i,j))continue;
    float depth=F.depth(i,j);
    float diff=(depth-px.d)/px.d;
    occ+=S(.008,.045,diff)*(1-S(.12,.41,diff));
   }
   c*=1-.063*occ;
  }
  V bloom=layer[1].get(x*.25-.375,y*.25-.375)*.043+layer[2].get(x*.125-.44,y*.125-.44)*.056+layer[3].get(x*.0625-.46,y*.0625-.46)*.058+layer[4].get(x*.03125-.5,y*.03125-.5)*.069;
  float l=luma(bloom);
  float vignette=1-sat(.51*(sq(x*2.f/W-1)+sq(y*2.f/H-1)));
  c+=bloom*(.56+.72*S(.05,.46,l))+.033*layer[5].get(x*.015625-.5,y*.015625-.5);
  tmp[k]=c*mix(.48f,1.07f,vignette);
 }
 tmp.swap(img);
}
inline float aces(float x){
 x=sat1(x);return sqrtf(sat((x*(2.51f*x+.03f))/(x*(2.43f*x+.59f)+.14f)));
}
inline int ch(float x,float noise){return clamp(int(255*x+noise+.5f),0,255);}
void output(){
 vector<unsigned char> data(3*W*H);
 float ev=C.ev*(.865+.061*after);
 float fade=S(0.,.39,t);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){
  int k=y*W+x;
  V p=img[k]*ev;
  p=mix(V(1,1,1)*luma(p),p,1.025);
  p*=V(1.11,1.006,.982);
  V a(aces(p.x),aces(p.y),aces(p.z));
  float h=sat(1.f-1.38f*luma(a));
  a+=V(.009,.021,.036)*h*h;
  float grain=(rnd(k+frame*71933)-.5)*4.45f;
  data[k*3]=ch(fade*a.x,fade*grain);data[k*3+1]=ch(fade*a.y,fade*grain);data[k*3+2]=ch(fade*a.z,fade*grain);
 }
 fwrite(data.data(),1,data.size(),stdout);
}
