#pragma once
// The contact is at the centre of the glowing top insulator. Keep all six
// turns, the four sprung feet and the broken ground ring of shustrik_fx.gd.
void pin(V p,int num,float age,float danger){
 if(age<0)return;
 constexpr int iron=0x374754,ink=0x121b25,steel=0x8da1a7,gold=0xf49e25,
               copper=0xea762e,ceramic=0xffdfa6,oxide=0x772f21;
 constexpr float scale=1.35f/2.17f;
 danger=sat(danger);
 const float pulse=.5f+.5f*cosf(age*12.f+num*.45f);
 const float kick=1-S(0,.19f,age);
 const int light=danger>0.f?0x95f8ff:0xff8126;
 const int accent=danger>0.f?0x087dfd:0x9b491a;
 const float glow=.9f+danger*(2.25f+1.53f*pulse)+kick*1.72f;
 auto disc=[&](float lo,float hi,float r,int c,float e=0,int n=12){
  cylinder(p+Y*((hi+lo)*.5f*scale),r*scale,(hi-lo)*scale,c,e,n);
 };
 disc(.001,.023,.82,ink,0,8);
 disc(0,.17,.72,ink,0,8);
 disc(.17,.3,.62,iron,0,8);
 disc(.29,.44,.58,copper,.26,8);
 disc(.43,.54,.47,light,glow);
 disc(.54,.65,.52,ink);
 disc(.64,.77,.45,iron);
 disc(.70,1.76,.38,oxide,.18);
 for(int i=0;i<6;++i){
  float y=.79f+i*.15f;
  disc(y,y+.116f,.486,copper,.34f+.12f*danger);
  disc(y,y+.026f,.496,ceramic,.23);
 }
 disc(1.67,1.76,.47,ceramic);
 disc(1.76,1.87,.56,ceramic);
 disc(1.87,2.025,.589,ink);
 disc(2.025,2.05,.588,steel);
 disc(2.05,2.296,.524,light,glow);
 disc(2.29,2.41,.61,ink);
 disc(2.41,2.47,.515,copper,.36);
 disc(2.47,2.5,.4,copper,.26);
 disc(2.5,2.518,.325,iron);
 disc(2.518,2.533,.205,accent,.65f*glow);
 for(int j=0;j<4;++j){
  float a=j*.5f*PI;
  V out=rotateY(Z,a);
  auto at=[&](float h,float d){return p+scale*(Y*h+out*d);};
  auto pad=[&](float h,float d,V size,int c,float e=0.f){
   box(at(h,d),size*scale,c,e,a);
  };
  pad(1.2,.51,V(.147,1.36,.138),ink);
  pad(1.22,.58,V(.075,.71,.032),gold,.36);
  // Feet lock out in the first few frames without moving the contact.
  float r=.718f-.126f*kick;
  pad(.085,r,V(.33,.17,.35),ink);
  beam(at(.12,r),at(.647,.504),.248f*scale,steel);
  pad(.27,r+.084f,V(.143,.143,.1),ink);
  pad(.27,r+.136f,V(.073,.073,.023),steel);
  pad(1.95,.578,V(.088,.09,.04),steel);
  pad(2.175,.522,V(.058,.262,.064),iron);
  lamp(at(2.17,.54),.069f,light,glow*.52f);
 }
 float radius=scale*mix(1.05f,1.32f+.14f*pulse,danger);
 for(int j=0;j<32;++j){
  if(j%8>=6)continue;
  float a=(j+.5f)*PI/16+age*2.8f*danger;
  box(p+rotateY(Z,a)*(.935f*radius)+Y*.021f,V(.19f*radius,.015f,.13f*radius),
      accent,.13f+danger*(2.4f+pulse),a);
 }
}

// Four precast panels. The impact plane is z=0. Preserve the uncluttered
// middle of each panel for the two impacts in Отбой.
void barrier(V p){
 constexpr int ink=0x141b24,iron=0x374754,silver=0x8da1a7,
               paint=0xffb52b,reflector=0xf3dfb2,amber=0xff7822;
 auto b=[&](float x,float y,float z,float w,float h,float d,int c,float e=0.f){
  box(p+V(x,y,z),V(w,h,d),c,e);
 };
 auto face=[&](float x,float y,float z,float w,float h,float a,int col,float e=0.f){
  V side=X*cosf(a)+Y*sinf(a),up=Y*cosf(a)-X*sinf(a);
  props.push_back({{side*w,up*h,Z*.008f,p+V(x,y,z)},color(col),e});
 };
 // Recessed expansion joints, dark steel shoe and a capped drip edge.
 b(0,1.59,.77,15.92,3.12,1.42,ink);
 constexpr int concrete[]={0x8d9394,0x939797,0x848e91,0x8b9094};
 for(int i=0;i<4;++i){
  float x=i*4.f-6.f;
  b(x,1.56,.75,3.938,3.11,1.5,concrete[i]);
  b(x,3.122,.75,3.91,.146,1.42,0xa8afb0);
  b(x,.212,.72,3.976,.424,1.44,iron);
  b(x,.086,-.013,3.96,.171,.035,ink);
  b(x,.406,-.018,3.948,.046,.039,silver);
  b(x,2.605,-.012,3.954,.677,.034,ink);
  // Safety bands lean into the firing lane from both sides. A thin facing
  // keeps stripes flush, even when the camera travels along the wall.
  for(int j=-2;j<=2;++j){
   face(x+.712f*j,2.605,-.036,.306,.673,x>0?-.59f:.59f,paint,.29f);
  }
  b(x,2.253,-.028,3.972,.136,.047,ink);
  b(x,2.957,-.028,3.972,.136,.047,ink);
  b(x,3.012,-.052,3.932,.04,.027,reflector,.18);
  b(x,2.202,-.052,3.932,.04,.027,iron);
  for(int side:{-1,1}){
   float edge=x+1.78f*side;
   for(float h:{.68f,1.99f}){
    b(edge,h,-.007,.122,.122,.02,iron);
    b(edge,h,-.024,.071,.071,.018,silver);
   }
   for(float h:{2.255f,2.95f})b(edge,h,-.056,.053,.053,.021,silver);
   // Forklift sockets at the base.
   b(x+side*1.09f,.275,-.019,.535,.169,.028,ink);
   b(x+side*1.09f,.193,-.032,.531,.023,.011,silver);
  }
  // Aggregate chips along the bottom, a few spalled spots across the face.
  for(int k=0;k<29;++k){
   int id=i*241+k*19+41;
   float u=x+3.68f*(rnd(id)-.5f);
   float v=.47f+1.61f*sq(rnd(id+1));
   float r=.016f+.069f*rnd(id+2);
   face(u,v,-.006,r,r*(.27f+.26f*rnd(id+3)),.8f*rnd(id+4)-.4f,
        rnd(id+5)>.5f?0x646e75:0xacafb0);
  }
 }
 for(int s:{-1,1}){
  float x=s*7.65f;
  b(x,1.59,.72,.687,3.18,1.53,ink);
  b(x,1.56,-.064,.497,3.11,.072,iron);
  b(x,1.47,-.104,.356,2.36,.038,ink);
  for(int j=0;j<3;++j)b(x,.61f+j*.244f,-.131,.31,.141,.032,paint,.27f);
  b(x,2.795,-.128,.425,.55,.073,ink);
  b(x,2.805,-.176,.27,.39,.032,amber,1.84f);
  for(int j=-1;j<=1;++j)b(x,2.805f+j*.127f,-.197,.37,.025,.02,iron);
  lamp(p+V(x,2.805,-.225),.116,amber,1.6);
  for(int i=0;i<2;++i){
   V tip=p+V(s*(5.07f+.72f*i),1.35,-.034);
   for(int dir:{-1,1})beam(tip,tip+V(.376f*s,.46f*dir,0),.137f,reflector,.11f);
  }
 }
}
void debris(float age){
 if(age<0||age>1.36)return;
 for(int sign:{-1,1})for(int i=1;i<=38;i++){
    int n=i*493+sign*238;
    float b=age+.015f;
    float r=.026+.092*rnd(n);
    V p=V(6+sign*1.24,1.94,270.85)+b*V(6*rnd(n+1)-3,7.3*rnd(n+2)-2,-.6-7.5*rnd(n+3))-Y*(10*b*b);
    if(p.y<r)p.y=r;
    box(p,V(1.7*r,r,1.13*r),rnd(n+4)>.4?0x929195:0x575766,0,9*b+i);
 }
}
