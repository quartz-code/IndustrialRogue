#include "yard.h"
void cylinder(V center,float r,float ht,int col,float e=0,int count=20){
 for(int i=0;i<count/2;i++)box(center,V(2*r*cosf(PI/count),ht,2*r*sinf(PI/count)),col,e,i*2*PI/count);
}
#include "structures.h"
#include "path.h"
#include "cameras.h"
void stage(int f){
 frame=f;t=filmT=f/24.f;A=anim[f];props.clear();lamps.clear();
 alert=.16;lights=S(5,5.4,t);after=wet=door=1;
 voltage=.055+.47*S(5.12,6.6,t)+.48*(smoothpulse(t-13.91,.54)+smoothpulse(t-21.39,.53));
 auto b=ride(t),d=zen(t);boss=b.p;driver=d.p;byaw=b.a;dyaw=d.a;
 eye1=localB(A.eye);eye2=localB(A.eye2);helm=(eye1+eye2)*.5;paw=localB(A.paw2);
 sun=unit(V(-.69,.55,-.76));ax=unit(cross(sun,Y));ay=cross(ax,sun);
 yard(t);
 if(t>=15&&t<19.5){float k=S(16.5,18,t);pin(fenceA,1,t-15.63,k);pin(fenceB,2,t-16.5,k);}
 if(t>=19.5&&t<24){barrier(wall);debris(t-21.47f);}
 if(t>=24&&t<27.5)pin(peg,1,t-24.4,.51);
 if(t>=27.5){pin(one,1,t-27.83,.56);if(t<32.03)pin(two,2,t-28.71,0);}
 flash=1.36*smoothpulse(t-13.99,.081)+2.64*smoothpulse(t-21.52,.092)+1.94*smoothpulse(t-32.096,.089);
 nowshot=t<20?barrelAt(13.951):t<24?wall+Y*1.86-Z*2:two+Y;
 camera();
 float jolt=.028*flash;C.eye+=V(sinf(t*63),cosf(t*75),0)*jolt;
}
