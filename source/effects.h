const V strike(-1,.11,208.3);
void tracks(bool rival){
 if(closeup||t<.12||(rival&&(t<6.74||t>34.42)))return;
 auto path=rival?ride:zen;
 float skid=rival?(1.1*smoothpulse(t-10.44,.55)+1.4*smoothpulse(t-12.77,.67)+smoothpulse(t-19.82,.38)+1.54*smoothpulse(t-21.92,.52)+smoothpulse(t-26,.91)+smoothpulse(t-29.62,.65)+1.8*smoothpulse(t-33.12,1)):0;
 V root=rival?boss:driver;
 float pace=sat(len(root-path(t-.025f).p)/.33);
 for(float s:{-1.f,1.f}){
  V offset=rival?V(s*1.91,.068,-2.03):V(s*1.1,.07,-1.15);
  if(rival&&t>21.5&&t<24)offset.z=2.03;
  V contact=path(t).point(offset);
  for(int j=0;j<21;j++){
   int id=837*j+(s>0?187:313);
   float age=fract(t*1.91f+rnd(id))*.521f;
   V base=path(t-age).point(offset);
   if(size2(base-contact)>165||C.local(base).z<1.38)continue;
   V dir=V((rnd(id+1)-.5f)*3.3f,.6f+rnd(id+2)*2.8f,(rnd(id+3)-.5f)*4.1f);
   float rate=age*1.91f,opacity=sq(1-rate);
   V p=base+dir*age;
   float rad=.19f+age*(1.9f+skid);
   if(j%2==0){
    puff(p,rad,V(.36,.47,.59),opacity*(.18f*pace+.56f*skid),false,rnd(id)*7,.94,.87f);
    if(skid>.1)puff(p+Y*.24,rad*1.32,V(.32,.33,.41),opacity*.23f*skid,false,rnd(id+2)*6,.97);
   }
   V p1=p-Y*(6*age*age);
   if(p1.y>.045)line3(p1,p1-dir*.018,V(.66,.93,1.3),.75,pace*opacity);
  }
  if(rival && skid>.2){
   for(int j=0;j<27;j++){
    float a=fract(t*2.7f+rnd(137*j))*.36;
    V pos=path(t-a).point(offset);
    if(len(pos-contact)>9)continue;
    V dir=V(3*(rnd(210*j)-.5),rnd(131*j)*1.8,1.9*(rnd(93*j)-.5));
    V p=pos+dir*a;
    if(j%4==0)line3(p,p+unit(pos-contact)*.26,V(3.8,1.46,.22),1.2,skid*sq(1-a*2.68));
   }
  }
 }
}
void projectiles(){
 auto post=[](float shot,float impact,V p,int side,int seed){
  if(t<shot||t>impact+.67f)return;
  V start=barrelAt(shot,side);
  V top=p+Y*1.35;
  float u=sat((t-shot)/(impact-shot));
  if(t<impact){
    V q=mix(start,top,u)+Y*(3.92*u*(1-u));
    line3(q,mix(q,start,.56),V(3,.8,.08),3,1.6);
    glare(q,.124,amber,5.5);
    glare(start,.19,blue,3.8*(1-u));
  }
  sparks(p+Y*.23,t-impact,9,seed,38);
  if(t>=impact)glare(top,.178,amber,4*(1-S(.012,.32,t-impact)));
 };
 post(15.38,15.63,fenceA,0,45);post(16.25,16.5,fenceB,1,71);
 post(24.14,24.4,peg,0,103);post(27.65,27.83,one,0,141);post(28.53,28.71,two,1,194);
 if(t>=13.46&&t<13.96)guide(localB(A.ml),strike,S(13.46,13.96,t));
 rail(barrelAt(13.951),strike,t-13.951,2113);
 if(t>=16.5&&t<18)guide(fenceA+Y*1.35,fenceB+Y*1.35,(t-16.5)/1.5);
 if(t>=18&&t<18.55){
   float power=1-S(18.14,18.55,t);
   arc(fenceA+Y*1.35,fenceB+Y*1.35,power,144);
   arc(fenceB+Y*.72,fenceA+Y*.72,power*.85f,726);
   for(int j=0;j<6;j++){
    V p=mix(fenceA,fenceB,.11+.151*j);
    sparks(p+Y*.2,t-18-j*.016,7,100+j,11);
    if(j%2==0)arc(p+Y*1.29,p+X*.57,power*.69,124+j);
   }
 }
 if(t>=21.45&&t<22.79)for(int j:{0,1}){
    float age=t-21.45f;
    V target=wall+V(j?-1.24:1.24,1.94,-.12);
    rail(barrelAt(21.45,j),target,age,856+j);
    sparks(target,age,15,99+j,95);
    for(int k=0;k<15;++k){
     int l=k*135+14*j;
     V q=target+V(7*rnd(l)-3.5,4*rnd(l+2)-1.4,-5*rnd(l+3))*age;
     q.y=max(.6f,q.y-2.6f*age*age);
     puff(q,.32+1.66*age,V(.41,.44,.51),.61*(1-S(.35,1.26,age)),false,3*rnd(l),.98);
    }
 }
 auto link=[](V peg,float s,float end){
   if(t<s||t>end)return;
   V start=localB(A.winch),last=peg+Y*1.35;
   float gain=S(s,s+.16,t)*(1-S(end-.11,end,t));
   arc(start,last,.51f*gain,1242);
   if(t<end-.3)glare(last,.119,blue,gain*1.94);
 };
 link(peg,24.59,26.92);link(one,28.86,30.48);
 if(t>31.46&&t<32.77){
  for(int j=0;j<3;j++){
   float shot=31.71f+.131f*j;
   float age=t-shot;
   V muzzle=zen(shot).point(V(0,2.52,1.12));
   V target=two+V((j-1)*.133,1.06+j*.147,0);
   if(age>=0&&age<.128){
     V tip=mix(muzzle,target,sat(age/.062f));
     line3(tip,mix(muzzle,tip,sat((age-.05f)*13)),V(6,2.49,.21),3.12,1.73);
     glare(muzzle,.118,gold,5*(1-S(.05,.13,age)));
   }
   sparks(target,age-.057,7,614+j,22);
  }
  pop(two+Y*1.04,t-32.03,482);pop(two+Y*.28,t-32.079,377);
 }
}
