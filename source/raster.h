struct Pixel{float d=0; int role=0; V c,N; float e=0;};
struct VT {V p,N,c;};
struct PV {V p,N,c;};
struct Buf{
 int w,h; vector<Pixel> g;
 void reset(int a,int b){w=a;h=b;g.resize(a*b);memset(g.data(),0,a*b*sizeof(Pixel));}
 Pixel&at(int x,int y){return g[y*w+x];}
 float depth(int x,int y)const{return g[y*w+x].d;}
} F,R;
V sun,ax,ay;
constexpr int SH=896;
float shadow[SH*SH];
inline V shproj(V p){
 V rel=p-(mix(driver,boss,.5f)+Y*2);
 return V(dot(rel,ax)*19+SH*.5f,dot(rel,ay)*19+SH*.5f,dot(rel,sun));
}
inline float shade(V p,float bias){
 V u=shproj(p);int x=u.x,y=u.y;
 if(unsigned(x)>=SH-1||unsigned(y)>=SH-1)return 1;
 float a=u.x-x,b=u.y-y;
 auto v=shadow+x+y*SH;
 return mix(mix(float(u.z+bias>=v[0]),float(u.z+bias>=v[1]),a),mix(float(u.z+bias>=v[SH]),float(u.z+bias>=v[SH+1]),a),b);
}
template<int mode>
inline void tri(Buf& buf,const PV&a,const PV&b,const PV&c,int role,float e){
 const int w=mode==2?SH:buf.w,h=mode==2?SH:buf.h;
 V p=a.p,v=b.p-p,u=c.p-p;
 float area=v.x*u.y-v.y*u.x;
 if(fabsf(area)<.005f)return;
 int x0=max(0,(int)ceilf(min(p.x,min(b.p.x,c.p.x)))),x1=min(w-1,(int)floorf(max(p.x,max(b.p.x,c.p.x))));
 if(x0>x1)return;
 int y0=max(0,(int)ceilf(min(p.y,min(b.p.y,c.p.y)))),y1=min(h-1,(int)floorf(max(p.y,max(b.p.y,c.p.y))));
 if(y0>y1)return;
 float iv=1.f/area;
 float i1=u.y*iv,j1=-u.x*iv,i2=-v.y*iv,j2=v.x*iv;
 float jx=(x0-p.x)*i1+(y0-p.y)*j1,jy=(x0-p.x)*i2+(y0-p.y)*j2;
 for(int y=y0;y<=y1;++y,jx+=j1,jy+=j2){
  float w1=jx,w2=jy;
  for(int x=x0;x<=x1;++x,w1+=i1,w2+=i2){
   if(min(w1,w2)<-.000012f||w1+w2>1.000012f)continue;
   float d=p.z+w1*v.z+w2*u.z;
   int k=y*w+x;
   if constexpr(mode==2){shadow[k]=max(shadow[k],d);continue;}
   Pixel&px=buf.g[k];
   if(d<=px.d)continue;
   float inv=1.f/d;
   float yb=w1*b.p.z*inv,yc=w2*c.p.z*inv,ya=1-yb-yc;
   V col=a.c*ya+b.c*yb+c.c*yc;
   V N=a.N*ya+b.N*yb+c.N*yc;
   px={d,role,col,N,e};
  }
 }
}
inline PV project(VT v,float sc){return {C.scr(v.p)*V(sc,sc,1),v.N,v.c};}
template<int mode>
void drawpoly(Buf& buf,const VT* v,int count,int role,float e){
 constexpr float NEAR=.065;
 int mask=0;for(int i=0;i<count;i++)mask+=int(v[i].p.z>NEAR);
 if(!mask)return;
 float sc=mode==1?.5f:1.f;
 PV r[9];int k=0;
 for(int i=0;i<count;i++){
  const VT&a=v[i],&b=v[(i+1)%count];
  if(a.p.z>=NEAR)r[k++]=project(a,sc);
  if((a.p.z>=NEAR)!=(b.p.z>=NEAR)){
   float u=(NEAR-a.p.z)/(b.p.z-a.p.z);
   VT t={mix(a.p,b.p,u),mix(a.N,b.N,u),mix(a.c,b.c,u)};
   r[k++]=project(t,sc);
  }
 }
 for(int j=2;j<k;j++)tri<mode>(buf,r[0],r[j-1],r[j],role,e);
}
inline bool visible(V v,float r){
 if(v.z<.055f-r||v.z>215+r)return false;
 return fabsf(v.x)*C.focal<=v.z*W*.5f+r*(C.focal+W*.46f) && fabsf(v.y)*C.focal<=v.z*H*.5f+r*(C.focal+H*.45f);
}
template<int mode>
void drawmesh(Buf&buf,const Mesh&m,Mat M,int role){
 V center=M.pt(m.center);
 float rad=m.rad*sqrtf(max(size2(M.a),max(size2(M.b),size2(M.c))));
 if constexpr(mode==1){
  if(center.y<-rad)return;
  M.a.y*=-1;M.b.y*=-1;M.c.y*=-1;M.p.y*=-1;center.y*=-1;
 }
 V local=C.local(center);
 if constexpr(mode!=2){
  if(!visible(local,rad))return;
  if constexpr(mode==1)if(role==2||role==3||role==11||role==5)return;
 }
 Mat NM=M.nor();
 static vector<PV> r(100000);static vector<VT> vv(100000);
 if(r.size()<m.p.size()){r.resize(m.p.size());vv.resize(m.p.size());}
 for(int i=0;i<(int)m.p.size();++i){
  V p=M.pt(m.p[i]);
  if constexpr(mode==2){r[i].p=shproj(p);continue;}
  vv[i]={C.local(p),NM.rot(m.n[i]),m.c[i]};
  if(vv[i].p.z>.065)r[i]=project(vv[i],mode==1?.5:1);
  else r[i].p.z=-1;
 }
 for(int j=0;j<(int)m.idx.size();j+=3){
  int i=m.idx[j],l=m.idx[j+1],k=m.idx[j+2];
  if constexpr(mode!=2){
   if(min(r[i].p.z,min(r[l].p.z,r[k].p.z))<0){
    VT s[]={vv[i],vv[l],vv[k]};
    drawpoly<mode>(buf,s,3,role,0);continue;
   }
  }
  tri<mode>(buf,r[i],r[l],r[k],role,0);
 }
}
template<int mode> void drawbox(Buf&buf,const Prism &pr){
 Mat M=pr.m;
 if(mode==1){M.a.y*=-1;M.b.y*=-1;M.c.y*=-1;M.p.y*=-1;}
 V p=C.local(M.p);
 float rad=sqrtf(size2(M.a)+size2(M.b)+size2(M.c))*.5f;
 if(!visible(p,rad))return;
 V d[]={M.a*.5f,M.b*.5f,M.c*.5f,M.a*.5f,M.b*.5f};
 for(int s=0;s<3;s++){
  V N=d[s];
  if(dot(N,C.eye-M.p)<0)N=-N;
  V nrm=unit(N);
  if(size2(nrm)<.1f)continue;
  V q=M.p+N,x=d[s+1],y=d[s+2];
  VT v[4]={{C.local(q+x+y),nrm,pr.c},{C.local(q+x-y),nrm,pr.c},{C.local(q-x-y),nrm,pr.c},{C.local(q-x+y),nrm,pr.c}};
  drawpoly<mode>(buf,v,4,0,pr.e);
 }
}
bool useReflect;
void geometry(){
 F.reset(W,H);useReflect=!closeup;
 if(useReflect)R.reset(W/2,H/2);
 fill(shadow,shadow+SH*SH,-1e4f);
 for(auto &pr:props){drawbox<0>(F,pr);if(useReflect)drawbox<1>(R,pr);}
 for(int j=0;j<(int)nodes.size();++j){
  auto node=nodes[j];int r=node.role;
  const auto&m=meshes[node.mesh];Mat M=mats[frame][j];
  float a=r==10?dyaw:byaw;
  M.p=r==10?localD(M.p):localB(M.p);
  M.a=rotateY(M.a,a);M.b=rotateY(M.b,a);M.c=rotateY(M.c,a);
  drawmesh<0>(F,m,M,r);
  if(useReflect)drawmesh<1>(R,m,M,r);
  if(r!=2&&r!=3&&r!=11&&r!=5)drawmesh<2>(F,m,M,r);
 }
}
