#include <bits/stdc++.h>
using namespace std;
constexpr float PI=3.14159265359f;
inline float sat(float x){return min(1.f,max(0.f,x));}
inline float sat1(float x){return max(0.f,x);}
inline float sq(float x){return x*x;}
inline float s4(float x){return sq(sq(x));}
inline float s8(float x){return sq(s4(x));}
inline float fract(float x){return x-floorf(x);}
inline float smooth(float u){return u*u*(3-2*u);}
inline float S(float a,float b,float x){return smooth(sat((x-a)/(b-a)));}
inline float invsqrt(float a){return 1.f/sqrtf(max(1.e-13f,a));}
inline float smoothpulse(float x,float w){return 1.f/(1.f+s4(x/w));}
struct V{
 float x,y,z;
 constexpr V(float a=0,float b=0,float c=0):x(a),y(b),z(c){}
 V operator-()const{return V(-x,-y,-z);}
 V operator+(V a)const{return V(x+a.x,y+a.y,z+a.z);}
 V operator-(V a)const{return V(x-a.x,y-a.y,z-a.z);}
 V operator*(V a)const{return V(x*a.x,y*a.y,z*a.z);}
 V operator*(float f)const{return V(x*f,y*f,z*f);}
 V operator/(float f)const{return *this*(1.f/f);}
 V& operator+=(V a){return *this=*this+a;}
 V& operator-=(V a){return *this=*this-a;}
 V& operator*=(float f){return *this=*this*f;}
 V& operator*=(V a){return *this=*this*a;}
};
inline V operator*(float f,V a){return a*f;}
constexpr V X(1,0,0),Y(0,1,0),Z(0,0,1),ONE(1,1,1);
inline V color(int h){return V(h>>16&255,h>>8&255,h&255)*(1/255.f);}
inline V square(V a){return a*a;}
inline V lin(int h){return square(color(h));}
inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
inline float size2(V a){return dot(a,a);}
inline float len(V a){return sqrtf(dot(a,a));}
inline V unit(V a){return a*invsqrt(dot(a,a));}
inline V cross(V a,V b){return V(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
inline float hi(V a){return max(max(a.x,a.y),a.z);}
inline V mix(V a,V b,float w){return a+(b-a)*w;}
inline float mix(float a,float b,float w){return a+(b-a)*w;}
inline float luma(V c){return .27f*c.x+.62f*c.y+.11f*c.z;}
inline V reflect(V n,V eye){return 2.f*dot(n,eye)*n-eye;}
inline V rotateY(V v,float a){return V(v.x*cosf(a)+v.z*sinf(a),v.y,v.z*cosf(a)-v.x*sinf(a));}
inline float rnd(uint32_t n){n^=n>>16; n*=0x7feb352d; n^=n>>15;n*=0x846ca68b;n^=n>>16;return (n&0xffffff)*5.960464478e-8f;}
float tab[256*256];
inline float n(float x,float y){
 int i=floorf(x),j=floorf(y);
 float a=smooth(x-i),b=smooth(y-j);
 int k=(i+j*256)&65535;
 return mix(mix(tab[k],tab[(k+1)&65535],a),mix(tab[(k+256)&65535],tab[(k+257)&65535],a),b);
}
struct Mat {
 V a,b,c,p;
 V rot(V x)const{return a*x.x+b*x.y+c*x.z;}
 V pt(V x)const{return p+rot(x);}
 Mat nor()const{return {a/max(1e-8f,size2(a)),b/max(1e-8f,size2(b)),c/max(1e-8f,size2(c)),{}};}
};
struct Mesh {vector<V>p,n,c;vector<int> idx;V center;float rad;};
struct Anim{Mat ship;V ml,mr,winch,rl,rr,eye,eye2,paw,paw2;};
struct Node{int mesh,role;};
vector<Mesh> meshes;
vector<Node> nodes;
vector<Mat> mats[864];
Anim anim[864];
int eyeIdx[2];
void load(){
 for(int i=0;i<65536;i++) tab[i]=rnd(i+119);
 ifstream f("geo",ios::binary);
 auto get=[&](){int i;f.read((char*)&i,4);return i;};
 meshes.resize(get());
 for(auto &m:meshes){
  int nv=get(),ni=get();
  m.p.resize(nv);m.n.resize(nv);m.c.resize(nv);m.idx.resize(ni);
  f.read((char*)m.p.data(),12*nv);f.read((char*)m.n.data(),12*nv);
  for(V&v:m.c){f.read((char*)&v,12);get();}
  f.read((char*)m.idx.data(),4*ni);
  m.center={};for(V v:m.p)m.center+=v;m.center=m.center/float(nv);
  m.rad=0;for(V v:m.p)m.rad=max(m.rad,len(v-m.center));
 }
 nodes.resize(get());f.read((char*)nodes.data(),nodes.size()*8);
 assert(f.good());
 int cnt=0;for(int u=0;u<int(nodes.size());u++)if(nodes[u].role==3)eyeIdx[cnt++]=u;assert(cnt==2);
 ifstream g("motion",ios::binary);
 for(int j=0;j<864;j++){
  mats[j].resize(nodes.size());
  g.read((char*)mats[j].data(),nodes.size()*48);g.read((char*)&anim[j],sizeof(Anim));
 }
 assert(g.good());
}
float t,zpos,alt,door,lights,engine,after,wet,alert,flash;
int frame,W,H,action;float steer,carlean,filmT;
V origin,boss,driver,winch,mag,nowshot,hit;
Anim A;
struct Cam {
 V eye,right,up,fwd;
 float focal,focus,dof,blur,ev;
 void setup(V pos,V target,float fov,float roll=0,float depth=0,float defocus=1,float move=0,float exp=1){
  eye=pos;fwd=unit(target-pos);
  right=unit(cross(fwd,Y));up=cross(right,fwd);
  right=right*cosf(roll)+up*sinf(roll);up=cross(right,fwd);
  focus=depth>0?depth:len(target-eye);dof=defocus;blur=move;ev=exp;
  focal=.5f*H/tanf(fov*(PI/360));
 }
 V local(V p)const{V v=p-eye;return V(dot(v,right),dot(v,up),dot(v,fwd));}
 V scr(V v)const{float d=1.f/v.z;return V(W*.5f+focal*d*v.x,H*.5f-focal*d*v.y,d);}
 V project(V p)const{return scr(local(p));}
 V ray(float x,float y)const{return fwd+(right*(x-W*.5f)+up*(H*.5f-y))/focal;}
} C;
struct Prism{Mat m; V c;float e;};
struct Light{V p,c;float r,e;};
vector<Prism> props;
vector<Light> lamps;
void box(V p,V size,int col,float e=0,float yaw=0){
 props.push_back({{rotateY(X*size.x,yaw),Y*size.y,rotateY(Z*size.z,yaw),p},color(col),e});
}
void beam(V a,V b,float w,int col,float e=0){
 V z=b-a; V x=unit(cross(z,fabsf(z.y)>len(z)*.94?X:Y));
 props.push_back({{x*w,unit(cross(z,x))*w,z,(a+b)*.5f},color(col),e});
}
void lamp(V p,float r,int rgb,float power){lamps.push_back({p,lin(rgb),r,power});}
float byaw,dyaw,closeup,voltage;
V helm,eye1,eye2,paw;
V localB(V p){return boss+rotateY(p,byaw);}
V localD(V p){return driver+rotateY(p,dyaw);}
