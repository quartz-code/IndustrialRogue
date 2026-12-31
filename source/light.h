V horizon(.421,.487,.654), blue(.3,.59,1.1), gold(1,.423,.127),amber(1,.289,.067);
V sunpos;
inline V sky(V D){
 float h=max(.003f,D.y);
 float a=sat(dot(D,sunpos));
 float glow=s4(s4(a));
 float x=D.x/(.14+h),y=D.z/(.14+h);
 float u=n(x*1.29,y*3.1)*.52+n(x*3,7.23*y)*.31+n(x*7.7,y*14)*.17;
 V air=mix(V(.395,.353,.414),V(.019,.065,.145),S(.01,.51,h));
 air=mix(air,V(.0024,.006,.02),S(.41,.94,h));
 V fire=V(1,.309,.094)*glow;
 float field=S(.386,.623,u)*S(.035,.22,h);
 air+=fire*(.73+.55*s4(glow));
 air=mix(air,air*.235+blue*.014,field*.93);
 air+=fire*(.06+.23*smoothpulse(u-.467,.058));
 air+=V(1.0,.62,.27)*S(.99911,.99948,a)*(2.4-1.6*field);
 return air;
}
inline V fog(V c,float dst,V ray){
 float a=sat(dot(ray,sunpos)); float k=.0083+(.011*(1-after));
 float d=1.f-1.f/(1+sq(dst*k*.78)+dst*k*.42);
 V haze=V(.055,.105,.177)+V(.248,.085,.029)*s4(s4(a));
 return mix(c,mix(V(.013,.029,.045),haze,after),d);
}
inline V surf(Pixel px,V p,V D,bool mirror=false){
 V eye=-D;V N=unit(px.N);
 if(dot(N,eye)<0)N=-N;
 float dist=len(p-C.eye);
 float facing=sat(dot(N,eye));
 V r=reflect(N,eye);
 if(mirror){p.y*=-1;r.y*=-1;N.y*=-1;}
 V base=px.c;
 float lambert=dot(N,sun);
 float beamval=sat(dot(r,sun));
 float trim=sq(1.f-facing);
 float glancing=s4(1.f-facing);
 V m=p-(px.role==10?driver:boss);
 float seed=(p.x*.77+p.y*.163+p.z*.64);
 V paint=square(base);
 if(px.role==2||px.role==3){
  V q=p-helm;
  float key=sat(.49+dot(N,V(.36,.34,.24)));
  float mask=1.f;
  float warm=1.-S(-.8,.18,q.x+.43*q.y);
  float scan=sin(t*2.15);
  float cold=S(.04,.77,N.x);
  float grain=n(q.x*344+q.z*82+5*sin(q.y*13+2*q.x),q.y*64+q.z*27+19*sq(q.x))*.58+n(q.x*684+q.z*236,q.y*136)*.42;
  grain=.5+(grain-.5)*.81;
  float c=cold*.81+key*.4;
  float k=after*.64+.37;
  V hue=V(.36,.56,.82)*(.16+.96*key)+gold*(warm*.92+max(.0f,-N.y)*.45);
  V hair=hue*paint*(.35+grain*.8)*(.74+.26*sat(N.y*.69+.41))+V(.0034,.004,.006);
  hair+=trim*(mix(blue*1.35,gold,warm)*(.064+.41*grain)*(.18+.82*key));
  hair+=V(.105,.181,.289)*(cold*sq(key)*grain*.61);
  if(px.role==3){
   bool right=size2(p-eye1)<size2(p-eye2);
   int ref=right?eyeIdx[0]:eyeIdx[1];
   const Mat&m0=mats[frame][ref];
   V l=rotateY(p-boss,-byaw)-m0.p;
   float x=dot(l,m0.a)/size2(m0.a)/.412f;
   float y=dot(l,m0.b)/size2(m0.b)/.412f;
   float rad=sqrtf(x*x+y*y),alpha=atan2f(y,x);
   float pupil=S(.262,.29,x*x*(2.5+1.12*after)+y*y*.714);
   float outer=1-S(.807,.949,rad);
   float amber=S(.54,-.58,y);
   float cells=.43*n(alpha*54,rad*5)+.37*n(alpha*24+1,rad*3)+.2*n(alpha*69.7,rad*7);
   V iris=mix(V(.109,.13,.052),V(.96,1.05,.376),amber);
   iris*=.33+cells*1.41;
   iris+=V(.211,.199,.081)*smoothpulse(rad-.63,.084);
   hair=mix(V(.003,.003,.008),iris,pupil*outer);
   hair*=.635+.421*S(.72,-.34,y);
   hair+=V(.066,.145,.251)*(.27+.66*S(-.3,.67,y))*smoothpulse(rad-.632,.3);
   hair+=V(.43,.64,.91)*smoothpulse(r.y-.572-.13*r.x,.055)*S(.84,.34,fabsf(r.x))*S(-.32,.82,r.z);
   hair+=V(.096,.211,.35)*sq(trim);
   if(base.y>.942)hair=V(2.25,2.4,2.82);
  }else hair*=1-.29*S(.24,.69,q.y)*facing;
  float sweep=(.25+.75*S(1.55,3.77,t))*(.92+.08*scan);
  float lightline=1-S(.021,.235,fabsf(q.x+q.y*.38f-mix(-.83f,.83f,S(3.,4.36,t))));
  float sliceLight=mix(.28f,1.f,S(2.82,3.56,t));
  hair*=sweep*(.72+.23*k+.14*key+.47*lightline)*(.12+.88*sliceLight+.34*lightline);
  hair+=gold*(.17+.47*grain)*trim*warm*.12;
  hair+=V(.57,.30,.103)*(lightline*key);
  return hair;
 }
 float sh=px.role==0?1:shade(p,.064f+.13f*(1.f-sat(lambert)));
 float grad=(.6f+.4f*N.y);
 float material=sat((luma(base)-.11)*1.62);
 float env=px.role==0?.42f:1.f;
 if(px.role==0 && p.z<15)env*=.48;
 float glint=s8(beamval);
 float rim=sat(dot(N,V(.59,.59,-.57)));
 float fine=n(m.x*32+m.y*13,m.z*31+m.y*39);
 float fleck=n(m.x*75+m.y*113,m.z*87+m.y*4);
 float strength=.925+.19*fine+.061*fleck;
 float inYard=S(10.,23.,p.z);
 V mainLight=mix(V(.45,.66,1.02),V(1.46,.69,.335),inYard);
 V diffuse=V(.034,.079,.153)*(1.12*grad+.2);
 diffuse+=V(.177,.34,.59)*sat(dot(N,V(.49,.65,.53)))*env;
 diffuse+=mainLight*(.86*sat(lambert)*sh);
 diffuse+=blue*(sq(rim)*.54);
 float amberedge=sq(sat(dot(N,V(-.88,.16,.41))));
 diffuse+=gold*amberedge*.33;
 if(px.role && t<8.5)diffuse*=.3+.66*door;
 V result=paint*diffuse*strength;
 float metal=.128+.48*material;
 if(px.role==4)metal*=.33;
 if(px.role==0)metal*=.39;
 if(px.role==11)metal*=1.33;
 if(px.role==7&&base.x>.55&&base.z>.45)result*=V(1.16,.957,.78);
 float plate=smoothpulse(r.y-.576,.073)*(.04+.34*s4(sat(r.x*.5f+.5f)));
 float other=smoothpulse(r.y-.26,.036)*smoothpulse(r.x+.39,.34)*.83;
 V spec=blue*(.026+.078*sat(r.y)+plate)+mix(gold,blue,.12)*other;
 spec+=mainLight*(sh*(.16*glint+.68*s4(glint)));
 spec+=mix(V(.5,1.06,1.47),gold,S(.06,.77,-N.x))*trim*(.17+.56*grad);
 spec+=blue*.34*sq(sq(rim))*trim;
 result+=spec*(metal+.38*glancing)*(.77+.36*fleck);
 float light=px.e;
 if(px.role==0)result*=.72;
 if(px.role==7&&base.x>.92&&base.y>.78&&base.z<.6)light=lights*(5.2+1.6*S(8.35,8.05,t));
 if(px.role==7&&base.x>.92&&base.y>.48&&base.z<.25)light=.33*lights;
 if(px.role==7&&base.z>.78&&base.y>.71&&base.x<.7)light=2*lights;
 if(px.role==8&&base.x>.94)light=.3*lights;
 if(px.role==10&&base.x>.96&&base.y>.85)light=3.76;
 if(px.role==10&&base.x>.74&&base.y<.36)light=2.21;
 if(px.role==10)result+=V(.37,.218,.048)*S(.68,.96,base.x)*(.066+.29*grad);
 if(px.role==5&&base.x>.81)light=.9;
 if(px.role==9&&base.x>.85)light=.85*alert;
 if(px.role==7&&m.z>3.34&&m.z<4.2&&m.y>4.195&&m.y<4.255&&fabsf(m.x)<.72)light=base.x>.8?1.42:0;
 if(light>0)result+=paint*light;
 if(px.role&&m.y<1.6&&px.role!=10)result*=.66+.34*sat(m.y);
 if(t<10&&px.role!=0)result+=V(1,.105,.029)*(.63*(paint+ONE*.027))*(alert*S(.15,.55,r.x)*S(-.94,-.32,r.y));
 if(flash>0){
  V L=nowshot-p;result+=V(.28,.65,1.4)*(paint+ONE*.073)*(flash*16*sat(dot(unit(L),N))/(.8+size2(L)));
 }
 if(px.role==11&&base.z>.84&&base.y>.57)result+=V(.08,.51,1.51)*(.5+2*voltage);
 return fog(result,dist,mirror?V(D.x,-D.y,D.z):D);
}
vector<V> img,rev;
inline V sampleNearest(const vector<V>&b,int w,int h,int x,int y){return b[clamp(y,0,h-1)*w+clamp(x,0,w-1)];}
inline V floorMat(V p,V D,int x,int y){
 float dx=p.x,dz=p.z;
 float b=n(dx*.31,dz*.26);
 float r=n(dx*2.66,dz*11);
 float v=n(dx*28,dz*44);
 float grit=n(dx*56,dz*61);
 float pool=sat((b-.322f)*3.2f+.62f*(n(dx*.78,dz*1.8)-.4f));
 float u=dx+.011f*grit,w=dz+.014f*r;
 float groove=(fract(u*.128f)<.0045||fract(w*.142f)<.005)?1:0;
 bool stripe=(fabsf(u)>13.8&&fabsf(u)<14.02)||(fabsf(u)>14.16&&fabsf(u)<14.26)||(fabsf(u)<.19&&fract(w*.085f)<.46);
 bool stripes=dz<40&&dz>28&&(abs(dx)>=3.2&&abs(dx)<12.9&&fract(dx*.646f)>.38);
 float yellow=((fabsf(u)>9.7&&fabsf(u)<9.91)||((fabsf(u)>14.8&&fabsf(u)<16.02)&&fract((w+abs(u))*.45f)>.5))?1.f:0.f;
 V col=V(.018,.028,.05)*(.51+.57*b+.21*r+.21*grit);
 if((stripe||stripes||yellow>0)&&v+grit*.53>.34)col+=mix(V(.182,.196,.222),V(.23,.092,.015),yellow)*(.5+.5*grit);
 float light=shade(p,.098);
 float sh=1.-.87*S(4.5,1.8,len(p-boss))*S(7.f,.1f,alt);
 sh*=1.-.95*S(4.44,1.04,len(V(p.x-driver.x,0,p.z-driver.z)))*S(3.f,0.f,driver.y);
 sh*=.73+.27*light;
 if(useReflect){
  float k=H/648.f;
  int i=x/2+int(k*((v-.5)*8+(r-.5)*6));
  int j=y/2+int(k*((grit-.5)*12+(r-.5)*21+(b-.5)*14));
  V image=sampleNearest(rev,W/2,H/2,i,j);
  image+=sampleNearest(rev,W/2,H/2,i+1,j+3);
  image+=sampleNearest(rev,W/2,H/2,i-1,j-3);
  float fres=1.-fabsf(D.y);
  col+=image*(.036+.22*pool+.074*r)*(.09+.79*fres*fres);
 }
 float xlight=S(17.2,17.69,abs(dx))*S(18.52,17.85,abs(dx));
 col+=V(.082,.216,.33)*xlight*(.4+r);
 V near=rotateY(p-boss,-byaw);
 col+=blue*(lights*.21*(.5+r)*S(0.,2.f,near.z)*smoothpulse(abs(near.x)-1.9f,1.1)*smoothpulse(near.z-4,3.14)*S(9.f,2.f,alt));
 if(flash>0)col+=V(.21,.52,1.7)*(flash*16/(.84+size2(p-nowshot)));
 col*=sh*(1-.59*groove);
 return fog(col,len(p-C.eye),D);
}
void shading(){
 img.resize(W*H);
 sunpos=unit(V(-.47,.157,-1));
 if(useReflect){
  rev.resize(W/2*(H/2));
  for(int j=0;j<H/2;++j)for(int i=0;i<W/2;++i){
   int k=j*W/2+i;Pixel &v=R.g[k];V ray=C.ray(i*2,j*2);V dir=unit(ray);
   rev[k]=v.d>0?surf(v,C.eye+ray/v.d,dir,true):sky(V(dir.x,-dir.y,dir.z));
  }
 }
 for(int j=0;j<H;j++)for(int i=0;i<W;++i){
  int k=j*W+i;Pixel&v=F.g[k];V ray=C.ray(i,j);V D=unit(ray);V c,p;
  float fl=-ray.y/C.eye.y;
  if(fl>v.d){
   v.d=fl;v.role=-1;p=C.eye+ray/v.d;c=floorMat(p,D,i,j);
  }else if(v.d>0){
   p=C.eye+ray/v.d;c=surf(v,p,D);
  }else{c=sky(D);p=C.eye+ray*800.f;}
  if(v.role!=2&&v.role!=3&&v.role!=10&&v.role!=11&&v.role!=7&&v.role!=-1)c*=.91;

  img[k]=c;
 }
}
