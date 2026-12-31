#pragma once
#include <cmath>

// KВ-02 flight line. Axes in metres, departure to +Z. Road and paint are separate.
inline void yard(float t) {
    constexpr int ink=0x131a24, tar=0x202737, cold=0x344458, iron=0x495767,
                  steel=0x758594, zinc=0x9ca7b1, bone=0xe6dfc9,
                  ochre=0xf09a2b, copper=0xb45523, soot=0x242931,
                  ice=0xacd7ff, amber=0xff872c, red=0xff3220, sodium=0xffbf67;
    constexpr float tau=6.28318530718f;
    auto b=[&](float x,float y,float z,float w,float h,float d,int c,float g=0.f){
        box(V(x,y,z),V(w,h,d),c,g);
    };
    auto rod=[&](float x,float y,float z,float x1,float y1,float z1,float d,int c,float g=0.f){
        beam(V(x,y,z),V(x1,y1,z1),d,c,g);
    };
    auto pulse=[&](float seed){
        // A brief flash rather than a sinusoidal bank of LEDs.
        float x=t*.94f+seed;
        x-=std::floor(x);
        return .12f+.88f*sat(2.f-12.f*std::abs(x-.17f));
    };
    auto beacon=[&](float x,float y,float z,float scale){
        float p=pulse(x*.046f+z*.008f);
        b(x,y,z,.29f*scale,.35f*scale,.29f*scale,red,2.f+7.f*p);
        lamp(V(x,y,z),.22f*scale,red,1.9f*p);
    };
    auto truss=[&](V a,V d,float h,float w,int c,int n){
        V up(0,h,0);
        beam(a,a+d,w,c);
        beam(a+up,a+d+up,w,c);
        for(int i=0;i<n;++i){
            V p=a+d*(float(i)/n), q=a+d*(float(i+1)/n);
            if(i%2) p=p+up; else q=q+up;
            beam(p,q,w*.57f,c);
        }
    };
    // Hand-painted industrial lettering, made as raised channel strokes. +Z is the face.
    auto stripe=[&](float x,float y,float z,float h,int c,float power){
        rod(x-.51f*h,y+.96f*h,z,x-.06f*h,y+.075f*h,z,h*.23f,c,power);
        rod(x+.51f*h,y+.96f*h,z,x+.06f*h,y+.075f*h,z,h*.23f,c,power);
    };
    auto number=[&](float x,float y,float z,float h,int c,float p){
        auto stroke=[&](float x0,float y0,float x1,float y1){
            float shift=x0>0.f?.073f:-.073f;
            rod(x+(shift+x0+.095f*y0)*h,y+y0*h,z,x+(shift+x1+.095f*y1)*h,y+y1*h,z,h*.132f,c,p);
        };
        stroke(-.635,.145,-.635,.855);
        stroke(-.65,.83,-.53,.95);
        stroke(-.56,.935,-.185,.935);
        stroke(-.218,.95,-.1,.83);
        stroke(-.115,.855,-.115,.145);
        stroke(-.1,.17,-.218,.05);
        stroke(-.185,.065,-.56,.065);
        stroke(-.53,.05,-.65,.17);
        stroke(.07,.73,.07,.852);
        stroke(.05,.81,.185,.95);
        stroke(.15,.935,.51,.935);
        stroke(.47,.95,.6,.82);
        stroke(.58,.85,.58,.635);
        stroke(.58,.68,.44,.51);stroke(.44,.51,.58,.36);stroke(.22,.51,.48,.51);stroke(.58,.36,.58,.18);stroke(.58,.18,.45,.065);stroke(.45,.065,.09,.065);
    };
    auto sign=[&](float cx,float base,float z,float h){
        stripe(cx-3.39f*h,base-.12f*h,z,1.25f*h,ochre,1.15f);
        auto s=[&](int i,float x0,float y0,float x1,float y1){
            float x=cx+(-2.31f+i*.906f)*h;
            rod(x+(x0+.09f*y0)*h,base+y0*h,z,x+(x1+.09f*y1)*h,base+y1*h,z,.145f*h,bone,.62f);
        };
        auto upright=[&](int i){s(i,.07f,.01f,.07f,.993f);};
        auto cap=[&](int i,float y,float end){s(i,.03f,y,end,y);};
        // В Е К Т О Р
        upright(0); cap(0,.923f,.56f); cap(0,.53f,.535f); cap(0,.08f,.57f);
        s(0,.515,.945,.63,.835);s(0,.603,.87,.603,.61);s(0,.62,.65,.51,.51);
        s(0,.49,.55,.646,.44);s(0,.623,.47,.623,.15);s(0,.65,.18,.52,.06);
        upright(1); cap(1,.924f,.655f);cap(1,.53f,.57f);cap(1,.076f,.655f);
        upright(2); s(2,.079,.35,.64,.96);s(2,.29,.581,.67,.04);
        s(3,-.03,.921,.74,.921);s(3,.36,.91,.36,.004);
        s(4,.052,.13,.052,.862);s(4,.03,.81,.175,.958);
        s(4,.13,.93,.52,.93);s(4,.474,.954,.619,.824);
        s(4,.597,.86,.597,.123);s(4,.619,.167,.473,.045);
        s(4,.522,.066,.132,.066);s(4,.177,.045,.026,.172);
        upright(5);cap(5,.923,.546);s(5,.49,.943,.641,.808);
        s(5,.618,.842,.618,.545);s(5,.64,.588,.491,.443);cap(5,.465,.538);
    };
    auto drum=[&](float x,float y,float z,float r,float h,int c,int sides=12,float g=0.f){
        float a=tau*.5f/sides;
        V dims(2*r*std::sin(a),h,2*r*std::cos(a));
        for(int i=0;i<sides/2;++i) box(V(x,y,z),dims,c,g,2*i*a);
    };
    auto rail=[&](V a,V d,int n,int paint){
        V top=a+V(0,1.02f,0);
        beam(top,top+d,.082f,paint);
        beam(a+V(0,.53f,0),a+d+V(0,.53f,0),.056f,iron);
        for(int j=0;j<=n;++j) beam(a+d*(float(j)/n),top+d*(float(j)/n),.077f,iron);
    };

    // The machinery hall. Three layers of depth behind the pilot's seat:
    // a dark central shutter, the maintenance catwalk, and the travelling roof bridge.
    b(0,11,-24,62,22,.55,tar);
    b(0,21.6,-5,62,1,39,ink);
    b(0,6.6,-23.55,24,13.2,.52,ink);
    for(int i=0;i<17;++i)b(0,.39f+i*.74f,-23.24f,23.2,.642,.14,i%4?tar:cold);
    b(0,13.08,-23.12,24.8,.75,.73,iron);
    b(0,13.1,-22.73,23,.102,.1,sodium,1.92);
    b(0,16.98,-23.23,57,3.54,.9,ink);
    for(int i=-18;i<=18;++i){
        b(i*1.49f,16.99,-22.754,1.341,2.88,.18,i%5==1?iron:ice,i%5==1?0.f:.245f);
    }
    b(0,17.1,-22.61,56,.19,.16,tar);
    stripe(0,14.93,-22.1,4.35,ochre,.59f);
    for(float a : {-1.f,1.f}){
        b(a*12.44,6.6,-23,.86,13.2,1.51,cold);
        b(a*12.09,6.6,-22.15,.236,12.76,.2,copper);
        for(int i=0;i<3;++i){
            float y=2.53f+i*4.25f;
            b(a*12.43,y,-22.13,.221,3.61,.14,red,3.45);
            lamp(V(a*12.43f,y,-21.99f),.275f,red,1.14f);
        }
        b(a*20.8,7.19,-23.1,14.19,14.38,1.17,cold);
        for(int j=-3;j<=3;++j)b(a*20.8+1.86*j,7.15,-22.46,.096,14.28,.14,tar);
        number(a*16.53f,7.66,-21.72,4.52,bone,.145);
        for(int j=0;j<4;++j)b(a*20.8,1.51+j*.68,-22.35,12.32,.366,.25,ink);
        b(a*20.8,5.47,-21.24,15.1,.36,3.32,iron);
        rail(V(a*20.8f-7.5f,5.61f,-19.63f),V(15,0,0),5,ochre);

        // Raised service floor and longitudinal pipework.
        b(a*30.4,10.55,-5,.8,21.1,38,tar);
        b(a*24.4,4.94,-4.32,6.4,.51,33.66,iron);
        rail(V(a*21.31f,5.1f,-21.05f),V(0,0,33.5f),12,ochre);
        for(int i=0;i<3;++i) b(a*(28.03-.78*i),7.51+.7*i,-5,.42,.42,36.57,i==1?copper:steel);
        for(int i=0;i<4;++i){
            float z=-16.1f+8*i;
            b(a*28.62,13.79,z,1.5,4.8,7.6,ink);
            b(a*27.84,14.04,z,.2,3.41,6.31,ice,.25f);
            b(a*27.67,14.4,z,.17,.24,7.61,tar);
            for(int j=-1;j<=1;++j)b(a*27.67,14.2,z+1.56*j,.19,4.1,.134,cold);
            b(a*26.22,2.36,z,3.73,4.72,5.92,cold);
            b(a*24.29,2.58,z,.11,3.16,4.79,tar);
            b(a*21.2,4.94,z,.099,.144,4.25,sodium,2.8);
            truss(V(a*21.04f,14.52f,z-4),V(0,0,8),1.7,.28,iron,5);
        }
        for(int j=0;j<5;++j){
            float z=-20.1f+j*8;
            b(a*21.1,9.58,z,1.28,19.16,.52,iron);
            for(int k: {-1,1}) b(a*21.1,9.54,z+k*.39,1.72,19.08,.245,cold);
            b(a*21.1,1.36,z,2.02,2.72,1.78,soot);
            b(a*20,1.52,z,.21,2.38,1.4,ochre);
            rod(a*21,11.86,z,a*14.1,18.79,z,.815,iron);
            rod(a*21,15,z,a*17.53,18.65,z,.218,steel);
            b(a*20.13,8.52,z,.32,4.52,.47,ink);
            b(a*19.89,8.52,z,.19,4.2,.297,ice,2.93f);
            b(a*16.36,13.65,z,2.26,.292,1.13,tar);
            b(a*16.36,13.41,z,1.938,.18,.81,ice,4.4f);
            lamp(V(a*16.36f,13.33f,z),.36,ice,1.3f);
        }
        b(a*14.25,17.61,-4.21,.84,.88,35.6,tar);
        b(a*14.25,17.14,-4.21,.47,.184,35.6,copper);
        for(int j=0;j<4;++j){
            b(a*8.15,17.7,-16.1+8*j,.89,.41,6.7,tar);
            b(a*8.15,17.44,-16.1+8*j,.527,.114,6.12,ice,3.12f);
        }
    }
    for(int j=0;j<5;++j)truss(V(-21,18.58,-20.1f+j*8),V(42,0,0),2.33,.442,iron,18);
    // Warm lifter bridge with a parked hoist drum.
    for(float z:{-15.15f,-12.4f}){
        b(0,15.87,z,35.4,1.43,.68,copper);
        b(0,16.59,z,35.4,.16,.95,ochre);
        b(0,15.18,z,35.4,.183,.88,ochre);
        for(int j=-6;j<=6;++j)b(j*2.7,15.89,z,.147,1.44,.869,tar);
    }
    b(-10.8,14.99,-13.6,4.22,2.3,4.58,iron);
    b(-10.8,14.42,-11.12,3.62,.39,.45,amber,1.57);
    for(int s:{-1,1})rod(-10.8+s,14,-13.7,-10.8+s*.29,10.15,-13.7,.11,ink);
    b(-10.8,9.89,-13.7,1.26,.979,1.1,ochre);

    // Telescoping side doors. Full clearance is 28 by 15 m.
    float q=sat((t-6.f)/3.f);
    float open=q*q*(3.f-2.f*q);
    b(0,18.51,13.59,62.32,7.02,.81,cold);
    for(int k=-30;k<=30;++k)b(k,18.47,14.04,.089,6.72,.091,iron);
    b(0,21.91,13.74,63.15,.497,1.2,ink);
    b(0,15.37,13.94,62.9,.45,1.44,ink);
    b(0,18.51,14.147,29.9,5.12,.364,tar);
    sign(0,16.89,14.69,3.18);
    b(0,15.23,14.79,28.17,.23,.26,ochre);
    for(float a:{-1.f,1.f}){
        b(a*22.48,7.52,13.808,16.97,15.04,.811,cold);
        b(a*22.42,12.47,14.26,14.9,2.44,.385,ink);
        for(int j=-5;j<=5;++j){
            b(a*22.46+j*1.303,12.47,14.462,1.13,1.911,.21,sodium,j%3==2?.28f:.549f);
        }
        b(a*22.45,12.79,14.618,15.2,.138,.176,ink);
        b(a*22.4,10.88,14.49,15.8,.39,.79,tar);
        for(int j=-6;j<=6;++j)b(a*22.5+j*1.11,5.36,14.3,.102,10.64,.154,iron);
        number(a*22.23,3.04,14.96,6.36,bone,.36f);
        b(a*14.86,7.53,14.28,1.68,15.06,2.08,ink);
        b(a*14.92,7.51,15.42,.97,15.02,.36,iron);
        b(a*14.18,7.51,15.61,.265,15.02,.13,ochre);
        for(int j=0;j<7;++j)rod(a*14.45,1.3*j+.04,15.7,a*15.42,1.3*j+.96,15.7,.377,ochre);
        for(int j=0;j<3;++j){
            b(a*14.86,11.1+1.34*j,15.67,.67,.688,.18,red,2.1f+2.f*(1-open));
            lamp(V(a*14.86f,11.1f+1.34f*j,15.88f),.23,red,1.07f);
        }
        for(float x:{17.f,27.8f}){
            b(a*x,1.15,15.37,.78,2.3,.98,ochre);
            for(int j=0;j<2;++j)b(a*x,.72+j*.89,15.37,.806,.327,1.01,ink);
            b(a*x,2.42,15.37,.61,.233,.811,sodium,2.27f);
        }
        b(a*29.55,10.8,14.5,1.9,21.6,1.76,tar);
        b(a*29.55,11.25,15.35,.96,20.8,.22,iron);
        b(a*29.55,17.17,15.57,.246,4.83,.24,amber,2.65f);
        rail(V(15.f*a,22.07f,14.f),V(a*15.31f,0,0),5,iron);
        for(float x:{10.f,25.5f}){
            b(a*x,22.63,13.66,.33,1.55,.46,iron);
            b(a*x,23.6,13.76,3.34,1.11,1.32,ink);
            for(int j=-1;j<=1;++j)b(a*x+j,23.51,14.51,.819,.71,.18,ice,5.6f);
            lamp(V(a*x,23.5f,14.84f),.56,ice,2.12f);
        }
        // Door leaf details on both faces. Pockets inside the wall clear the side beams.
        float mid=a*(7.f+open*14.1f);
        b(mid,7.5,12.97,13.99,15,.517,tar);
        for(int k=-3;k<=3;++k)b(mid+k*1.97,7.66,12.97,1.87,14.52,.625,k%2?cold:iron);
        for(int k=0;k<4;++k)b(mid,.781+k*4.42,12.97,13.94,.37,.747,ink);
        b(mid-a*6.66,7.51,12.97,.627,14.94,.791,ochre);
        b(mid-a*6.38,7.51,12.97,.147,14.94,.807,amber,2.4f+open*1.84f);
        for(int j=0;j<6;++j) {
            float x=mid+a*(j*2.04f-5.3f);
            for(float v:{-1.f,1.f})rod(x,.27,12.97+v*.39,x+a,1.8,12.97+v*.39,.51,ochre);
        }
    }

    // Beyond the threshold: reservoirs, twin service pipes and a maintenance bridge.
    auto farm=[&](float a,float z0){
        constexpr float step=15.61f;
        const float x=a*51.5f;
        for(int i=0;i<3;++i){
            float z=z0+step*i;
            float h=i==1 ? 23.6f : i==0 ? 20.1f : 17.9f;
            drum(x,h*.5f,z,7.24f,h,i==1?iron:steel);
            drum(x,.97,z,7.43,1.94,tar);
            drum(x,h-2.36,z,7.31,.92,copper);
            drum(x,h-.16,z,7.53,.47,ink);
            drum(x,h+.33,z,6.8,.61,iron);
            for(int j=0;j<7;++j){
                float alpha=j*tau/12.f;
                float px=x-a*7.35f*std::sin(alpha),pz=z+7.35f*std::cos(alpha);
                float nx=x-a*7.35f*std::sin(alpha+tau/12.f),nz=z+7.35f*std::cos(alpha+tau/12.f);
                b(px,h+.58,pz,.114,1.18,.114,iron);
                rod(px,h+1.11,pz,nx,h+1.11,nz,.126,iron);
            }
            float edge=x-a*7.51f;
            for(float q:{-.53f,.53f})b(edge,h*.52f,z+q,.157,h*1.03f,.152,tar);
            for(int j=0;j<11;++j)b(edge-a*.07,h*(j+.41f)/11,z,.13,.087,1.178,zinc);
            b(edge-a*.16,h-1.11,z,.51,.37,1.85,sodium,1.24f);
            if(i==1)beacon(x,h+1.31,z+7.38f,1.5f);
        }
        float e=a*37.13f;
        b(e,7.49,z0+step,2.1,.4,step*3.71,ink);
        for(int j=0;j<2;++j)b(e+a*(j-.5),8.09,z0+step,.747,.824,step*3.72,j?steel:copper);
        truss(V(e-a,6.02,z0-step*.85f),V(0,0,step*3.7f),1.31,.19,iron,25);
        for(int i=0;i<=6;++i){
            float z=z0+step*(-.84f+.611f*i);
            b(e,3.8,z,1.1,7.58,.65,iron);
            b(e,1.34,z,2.21,2.68,1.47,cold);
            for(float d:{-1.f,1.f})rod(e,4.51,z,e,7.26,z+2.55f*d,.3,iron);
            b(e,8.85,z,2.42,.23,.43,ink);
            b(e-a*1.25,7.44,z,.38,.38,.6,amber,4.88);
            if(i%2==0)lamp(V(e-a*1.53f,7.44f,z),.25,amber,1.5);
        }
        // Low transformers below the gantry with grouped ventilation fins.
        for(int j=0;j<3;++j) {
            float z=z0-6.f+step*j;
            b(a*32,1.72,z,5.23,3.44,10.64,j==0?tar:cold);
            b(a*32,3.51,z,5.74,.22,10.9,iron);
            b(a*29.31,1.81,z,.27,2.24,7.13,ink);
            for(int k=0;k<4;++k)b(a*29.16,1.1+.44*k,z,.16,.13,7.12,steel);
        }
    };
    auto tower=[&](float x,float z,float h){
        b(x,3.4,z,15.2,6.8,20.42,cold);
        b(x,6.78,z,16.3,.51,21.21,ink);
        b(x,3.77,z,15.5,1.02,20.68,sodium,.387);
        drum(x,h*.5f,z,4.2,h,iron,8);
        for(float d:{-1.f,1.f}){
            b(x+d*2.35,h*.48f,z+3.46,.65,h*.96f,.75,cold);
            b(x+d*2.31,h*.49f,z+3.91,.236,h*.766f,.163,ice,.61);
            b(x+3.47,h*.47f,z+2.17*d,.82,h*.94f,.7,tar);
        }
        drum(x,h-3.86,z,5.34,.83,copper,8);
        drum(x,h-2.4,z,6.25,2.36,cold,8);
        drum(x,h-1.56,z,7.78,.44,ink,8);
        drum(x,h-1.18,z,7.51,.29,amber,8,2.85f);
        drum(x,h-.24,z,7.92,.93,iron,8);
        drum(x,h+2.f,z,7.27,3.59,0x597686,8,.52f);
        for(int i=0;i<16;++i){
            float alpha=tau*i/16.f;
            float u=std::sin(alpha), v=std::cos(alpha);
            rod(x+u*6.62f,h+.195f,z+v*6.62f,x+u*7.72f,h+3.71f,z+v*7.72f,.249,ink);
            if(i%2==0){
                rod(x+u*7.65f,h+.1f,z+v*7.65f,x+u*7.65f,h+1.13f,z+v*7.65f,.081,iron);
                float u1=std::sin(alpha+tau/8),v1=std::cos(alpha+tau/8);
                rod(x+u*7.65f,h+1.13f,z+v*7.65f,x+u1*7.65f,h+1.13f,z+v1*7.65f,.088,iron);
            }
        }
        drum(x,h+3.77,z,8.46,.766,tar,8);
        drum(x,h+4.24,z,7.29,.19,sodium,8,1.12f);
        drum(x,h+4.62,z,6.96,.68,cold,8);
        b(x,h+6.03,z,5.24,2.86,5.24,tar);
        b(x,h+8.23,z,.51,3.21,.51,steel);
        // Spinning long-range radar array above the control room.
        float angle=t*.84f+.43f*z;
        box(V(x,h+9.91f,z),V(8.69f,1.82f,.57f),cold,0,angle);
        box(V(x,h+10.91f,z),V(8.79f,.24f,.56f),copper,0,angle);
        for(float s:{-1.f,1.f}){
            float dx=x+4.73f*s;
            b(dx,h+7.17,z,.18,4.67,.18,zinc);
            beacon(dx,h+9.59f,z,1.22f);
        }
        b(x-4.1,h+10.33,z+2.19,.25,10.8,.25,iron);
        beacon(x-4.1f,h+15.91f,z+2.19f,1.35f);
    };
    auto crane=[&](float a,float z,float h){
        float x=a*56;
        for(float s:{-1.f,1.f}){
            for(float d:{-1.f,1.f}){
                b(x+6*s,1.6,z+5*d,2.63,3.2,2.7,cold);
                rod(x+6*s,3.2,z+5*d,x+s*2,h,z+d*2,1.08,iron);
            }
            for(int k=0;k<4;++k){
                float r=5.86f-k, y=h*k/4.f;
                rod(x+r*s,y,z+r-1,x+(r-1)*s,y+h*.25,z-r+2,.361,cold);
                rod(x+r*s,y,z-r+1,x+(r-1)*s,y+h*.25,z+r-2,.361,cold);
                rod(x-r,y,z+(r-1)*s,x+r-1,y+h*.25,z+(r-2)*s,.367,cold);
            }
        }
        b(x,h,z,6.41,1.6,6.41,ink);
        b(x-a*3.4,h+1.81,z+1.12,4.46,3.74,4.12,copper);
        b(x-a*3.4,h+2.39,z+1.12,4.67,1.21,4.29,ice,.653f);
        for(float s:{-1.f,1.f}){
            truss(V(x+a*16,h+1.09f,z+1.47f*s),V(-a*44,0,0),2.44,.369,copper,21);
            rod(x-4,h+1.1,z+s,x,h+12.4,z+s,.413,steel);
            rod(x+5,h+1.1,z+s,x,h+12.4,z+s,.413,steel);
            rod(x,h+12.4,z+s,x-a*26,h+3.51,z+s,.124,tar);
            rod(x,h+12.4,z+s,x+a*15,h+3.51,z+s,.137,tar);
            rod(x-a*21+s*.72,h+1,z,x-a*21+s*.54,h-8,z,.097,ink);
        }
        b(x-a*21,h-8.42,z,2.16,1.52,1.41,ochre);
        b(x+a*13,h+.57,z,6.21,4.36,4.37,cold);
        b(x+a*13,h+.46,z,6.42,.87,4.51,copper);
        beacon(x,h+12.63f,z,1.68f);
        b(x-a*24,h+.76,z,2.53,.36,1.23,sodium,3.42);
        lamp(V(x-a*24,h+.31f,z),.37,amber,1.51);
    };
    auto terminal=[&](float a,float z,float h){
        float x=a*60;
        b(x,h*.5f,z,37,h,42,iron);
        b(x,h,z,38,.716,43.72,tar);
        b(x,h+.68,z+4,20,1.6,18,cold);
        int color= h>17 ? ice : sodium;
        b(x,h*.819f,z,37.41,2.9,42.57,color,.6);
        b(x,h*.833f,z,37.68,.189,42.79,tar);
        for(int i=-10;i<=10;++i){
            b(a*41.09,h*.82,z+i*2,.539,3.1,.178,tar);
            if(i%5==0)b(a*40.8,h*.5,z+i*2,1.26,h,1.013,cold);
        }
        for(int j=-7;j<=7;++j)b(x+2.4*j,h*.813,z+21.36,.18,3.18,.492,ink);
        for(float u:{-10.f,10.f}){
            b(a*41.31,h*.339,z+u,.871,h*.67f,17.21,ink);
            b(a*40.78,h*.331,z+u,.269,h*.61f,16.12,cold);
            for(int i=0;i<6;++i)b(a*40.596,h*(.074+.092*i),z+u,.13,.105,16.55,tar);
            b(a*40.33,h*.663,z+u,1.9,.314,16.65,tar);
            b(a*39.4,h*.636,z+u,.231,.131,13.71,sodium,1.99);
            b(a*40.45,h*.34,z+u-8.29,.29,h*.68,.48,ochre);
            b(a*40.45,h*.34,z+u+8.29,.29,h*.68,.48,ochre);
        }
        stripe(x,h*.187f,z+21.84f,h*.43f,ochre,.51);
        b(x,h+2.23,z-13,1.3,4.55,1.31,cold);
        b(x,h+7,z-13,.18,7.22,.18,steel);
        beacon(x,h+10.77f,z-13,1.32f);
    };
    auto flood=[&](float a,float z,float h){
        float x=a*28.55;
        b(x,1.12,z,1.72,2.24,1.73,iron);
        b(x,h*.5f,z,.47,h,.47,iron);
        b(x,h-.94,z,.75,.386,4.89,tar);
        for(float s:{-1.f,1.f}){
            rod(x,h-3.41,z,x,h-.73,z+2.24*s,.185,ink);
            b(x,h,z+1.27*s,.73,1.74,2.32,ink);
            for(int i=0;i<2;++i){
                b(x-a*.401,h-.44+.8*i,z+1.27*s,.148,.64,2.16,ice,5.91);
                b(x,h-.44+.8*i,z+1.671*s,1.061,.61,.8,ice,3.18);
            }
        }
        lamp(V(x-a*.65f,h,z),.77,ice,2.13);
    };
    auto stack=[&](float x,float z,float h){
        drum(x,h*.45f,z,2.12,h*.9f,iron,8);
        drum(x,h*.945f,z,1.957,h*.11f,copper,8);
        for(float u:{.71f,.827f,.923f})drum(x,h*u,z,2.18,h*.044f,zinc,8);
        drum(x,h,z,2.196,.721,ink,8);
        b(x,h+.33,z+1.95,.36,.33,.32,red,4.7);
        beacon(x,h+.68f,z+1.95f,1.27f);
    };
    // Broken groups provide parallax on the tracking shots without building a wall of detail.
    farm(-1,46);  farm(1,151); farm(-1,232); farm(1,319);
    tower(45,-28,26); tower(-57,138,25); tower(64,268,22);
    crane(1,38,27); crane(-1,176,26); crane(-1,353,24);
    terminal(1,83,15); terminal(-1,18,19); terminal(1,223,13); terminal(-1,305,10.5);
    for(int i=0;i<9;++i){
        float a=i%2==0?-1.f:1.f;
        flood(a,26+41*i,i%3==0?16.f:13.f);
    }
    for(float a:{-1.f,1.f}){
        // A loose refinery silhouette, isolated furnace stacks and distant service decks.
        for(int i=0;i<19;++i){
            float x=a*(91+17*std::sin(i*4.37f)),z=-59.f+26*i+4*a;
            float h=6.7f+1.33f*((i*17+(a>0?7:2))%11);
            b(x,h*.5f,z,25,h,28,soot);
            b(x,h-.27,z,26,.76,28.59,ink);
            b(x-5*a,h+2.2,z+4,8.45,4.4,11.38,tar);
            if(i%4==0){
                stack(x+8*a,z,h+23);
                stack(x+15*a,z+4,h+15);
                truss(V(x-a*19,h*.88f,z),V(0,0,36),1.71,.264,tar,10);
                for(int k=0;k<3;++k)b(x-a*19,h*.44f,z+18*k,.52,h*.88f,.95,ink);
            } else if (i%2){
                for(int k=0;k<5;++k)b(x-a*12.64,h-2.01,z-7+3.52*k,.328,.87,2.49,amber,.79f);
            }
        }
        // Dark service hardstands and low crash barriers. The nearest extremity is at 23.5 m.
        for(int j=0;j<17;++j){
            if(j%5==1)continue;
            float z=28+21*j+3*a;
            b(a*24.37,.37,z,1.61,.74,12.79,cold);
            b(a*24.37,.93,z,.84,.48,12.31,steel);
            for(int k: {-1,1}){
                b(a*24.37,1.147,z+5.73*k,.832,.25,.624,ink);
                b(a*24.37,1.35,z+5.73*k,.267,.182,.523,amber,1.965);
            }
        }
    }
}
