#include "math.h"
#include "raster.h"
#include "scene.h"
#include "light.h"
#include "post.h"
int main(int argc,char**argv){
 load();
 W=atoi(argv[1]);H=atoi(argv[2]);
 double start=clock()/1e6;
 for(int k=3;k<argc;k++){
  int f=atoi(argv[k]);stage(f);geometry();shading();post();output();
  if(k%20==3)fprintf(stderr,"frame %d %.3fs/frame\n",f,(clock()/1e6-start)/(k-2));
 }
}
