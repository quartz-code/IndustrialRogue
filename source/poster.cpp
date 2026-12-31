#include "math.h"
#include "raster.h"
#include "scene.h"
#include "light.h"
#include "post.h"
int main(){
 load(); W=2048; H=864;
 for(int f:{200,845}){
  stage(f);
  if(f==200)C.setup(boss+V(8,5.1,13.4),boss+V(-2.55,1.44,1.52),20.50,-.057,15,.71,.18,1.18);
  else C.setup(localB(V(-.06,2.52,1.93)),helm+Y*.018,31,-.025,1.78,.53,0,1.12);
  geometry();shading();post();output();
 }
}
