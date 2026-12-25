// 带贴图的三角形，电脑上看样子用
#include <math.h>
#include <stdlib.h>
#include <string.h>
static inline void samp(const float*t,int w,int h,int c,float u,float v,float*o){u=u*w-.5f;v=v*h-.5f;if(u<0)u=0;if(v<0)v=0;if(u>w-1)u=w-1;if(v>h-1)v=h-1;int x=u,y=v,X=x+1<w?x+1:x,Y=y+1<h?y+1:y;float a=u-x,b=v-y;for(int k=0;k<c;k++)o[k]=(t[(y*w+x)*c+k]*(1-a)+t[(y*w+X)*c+k]*a)*(1-b)+(t[(Y*w+x)*c+k]*(1-a)+t[(Y*w+X)*c+k]*a)*b;}
// V: n*5 (屏幕x,y, z, u,v)
void tri(const float*V,const int*I,int m,const float*tex,int tw,int th,const float*al,int aw,int ah,int W,int H,float*out,float*zb,float cut,float nom){
 for(int t=0;t<m;t++){const float*a=V+I[t*3]*5,*b=V+I[t*3+1]*5,*c=V+I[t*3+2]*5;if(a[2]<.05f||b[2]<.05f||c[2]<.05f)continue;
  float A=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1]);if(fabsf(A)<1e-9f)continue;
  if(al&&nom>0){float mx=0;const float*q[3]={a,b,c};for(int k=0;k<3;k++){const float*p=q[k],*r=q[(k+1)%3];float s=hypotf(p[0]-r[0],p[1]-r[1])/(hypotf((p[3]-r[3])*tw,(p[4]-r[4])*th)*nom+1e-6f);if(s>mx)mx=s;}if(mx>2.0f)continue;}
  int x0=floorf(fminf(a[0],fminf(b[0],c[0]))),x1=ceilf(fmaxf(a[0],fmaxf(b[0],c[0]))),y0=floorf(fminf(a[1],fminf(b[1],c[1]))),y1=ceilf(fmaxf(a[1],fmaxf(b[1],c[1])));if(x0<0)x0=0;if(y0<0)y0=0;if(x1>W)x1=W;if(y1>H)y1=H;
  for(int y=y0;y<y1;y++)for(int x=x0;x<x1;x++){float px=x+.5f,py=y+.5f,w0=((b[0]-px)*(c[1]-py)-(c[0]-px)*(b[1]-py))/A,w1=((c[0]-px)*(a[1]-py)-(a[0]-px)*(c[1]-py))/A,w2=1-w0-w1;if(w0<0||w1<0||w2<0)continue;
   float iz=w0/a[2]+w1/b[2]+w2/c[2],z=1/iz;float*Z=zb+y*W+x;if(z>=*Z)continue;float u=(w0*a[3]/a[2]+w1*b[3]/b[2]+w2*c[3]/c[2])*z,v=(w0*a[4]/a[2]+w1*b[4]/b[2]+w2*c[4]/c[2])*z;
   float al1=1;if(al){samp(al,aw,ah,1,u,v,&al1);if(al1<cut)continue;}
   float col[3];samp(tex,tw,th,3,u,v,col);float*o=out+(y*W+x)*3;float k=al?fminf(1,(al1-cut)/(1-cut)*1.6f):1;for(int j=0;j<3;j++)o[j]=o[j]*(1-k)+col[j]*k;if(k>.6f)*Z=z;}}}
