#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;
// 由 tool/scene/gen.py 生成，改 tool/scene/*.glsl
uniform vec2 uSize;
uniform float uTime;
uniform float uMix;
uniform vec2 uTilt;
uniform vec2 uFocus;
uniform vec2 uImg;
uniform float uExpo;
uniform float uGlow;
uniform vec4 uFade;
uniform vec3 uInk;
uniform float uPhase;
uniform vec4 uA;
uniform vec4 uB;
uniform vec4 uC;
uniform vec4 uR0;
uniform vec4 uR1;
uniform vec4 uR2;
uniform vec4 uR3;
uniform sampler2D tIMG;
uniform sampler2D tIM2;
uniform sampler2D tMAP;
out vec4 fragColor;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec2 hash22(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*vec3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+vec2(1.0,0.0)),f.x),mix(hash2(i+vec2(0.0,1.0)),hash2(i+vec2(1.0,1.0)),f.x),f.y); }
float fbm(vec2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+vec2(17.1,9.2); a*=0.5; } return s; }
float lum(vec3 c){ return dot(c,vec3(0.2126,0.7152,0.0722)); }

vec2 cover(vec2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  vec2 s=(sa>ia?vec2(1.0,ia/sa):vec2(sa/ia,1.0))/zoom; vec2 h=s*0.5; vec2 c=clamp(uFocus,h,vec2(1.0)-h); return (p-0.5)*s+c; }

vec2 camera(){ return uTilt*0.016+vec2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }

vec2 parallax(vec2 uv,vec2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,texture(tMAP,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
vec3 shot(vec2 uv){ vec3 a=texture(tIMG,uv).rgb; if(uMix>0.002) a=mix(a,texture(tIM2,uv).rgb,uMix); return a; }

vec3 finish(vec3 c,vec2 p,vec2 fc){
  c*=uExpo; vec2 q=p-vec2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.82);
  float g=hash2(fc+fract(uTime)*vec2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,vec3(0.0)); }

float snowAt(vec2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; vec2 g=vec2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; vec2 id=floor(g); vec2 r=hash22(id+k*37.0); vec2 f=fract(g)-0.5;
    vec2 o=(r-0.5)*0.62+vec2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }

vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; float ia=uImg.x/uImg.y; vec2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam); vec4 m=texture(tMAP,u); float g=m.g;
  float pe=clamp((u.y-uA.x)/max(1.0-uA.x,0.05),0.0,1.0); vec2 f=vec2(u.x*ia*(15.0-9.0*pe),u.y*(64.0-40.0*pe)); float t=uTime;
  vec2 w=vec2(vnoise(f+vec2(t*0.35,-t*0.55))+vnoise(f*2.1+vec2(-t*0.42,-t*0.38))-1.0,vnoise(f*1.3+vec2(9.0,-t*0.62))-0.5); float sw=sin(u.x*ia*5.0+t*0.45+vnoise(vec2(u.x*3.0,t*0.1))*4.0);
  vec2 o=(w*vec2(0.0075,0.0060)+vec2(0.0,sw*0.0042))*(0.35+pe)*g; 

  if(uA.z>0.0){ float face=g*smoothstep(0.72,0.40,u.y); float ph=fract(t*0.11); vec2 fl=vec2(-0.020,0.026)*uA.z; vec2 a=u+o+fl*(ph-0.5)*face, b=u+o+fl*(fract(ph+0.5)-0.5)*face; float lift=(uPhase-0.4)*0.050*smoothstep(0.75,0.36,u.y)*smoothstep(0.05,0.34,u.y); a.y+=lift; b.y+=lift;
    vec3 c=mix(texture(tIMG,clamp(a,0.001,0.999)).rgb,texture(tIMG,clamp(b,0.001,0.999)).rgb,abs(2.0*ph-1.0)); float sp=smoothstep(0.55,0.9,fbm(vec2(u.x*ia*9.0-t*0.5,u.y*14.0+t*0.25)))*m.b; c+=vec3(0.75,0.80,0.84)*sp*0.20; return finish(c,p,fc); }
  vec3 c=texture(tIMG,clamp(u+o,0.001,0.999)).rgb;

  vec2 L=uB.xy; vec2 v=(u-L)*vec2(ia,1.0); float th=t*uB.z; float cx=cos(th),sz=sin(th); float fogn=0.55+0.75*fbm(vec2(v.x*3.2-t*0.05,v.y*5.0+t*0.02)); float beam=0.0;
  for(int i=0;i<2;i++){ float s=i==0?1.0:-1.0; vec2 d=normalize(vec2(cx*s,0.055*sz*s+0.012)); float al=dot(v,d); float pp=dot(v,vec2(-d.y,d.x)); float wd=0.006+max(al,0.0)*(0.050+0.10*max(sz*s,0.0)); beam+=exp(-pp*pp/(wd*wd))*step(0.0,al)*smoothstep(0.0,0.03,al)/(1.0+al*3.4)*abs(cx)*(0.60+0.55*max(sz*s,0.0)); }
  float tower=smoothstep(0.10,0.18,m.r)*smoothstep(L.y-0.02,L.y+0.02,u.y); c+=vec3(0.80,0.90,1.0)*beam*fogn*0.42*uGlow*(1.0-tower*0.85);
  float face=pow(max(sz,0.0),10.0); float r2=dot(v,v); c+=vec3(0.86,0.93,1.0)*(exp(-r2*900.0)*(0.35+1.2*face)+exp(-r2*22.0)*(0.05+0.26*face))*uGlow*fogn;

  float gl=exp(-pow(v.x-cx*0.35,2.0)*7.0)*g*pow(vnoise(f*vec2(1.5,2.6)+t*0.6),3.0)*pe; c+=vec3(0.66,0.76,0.86)*gl*(0.10+0.42*max(sz,0.0))*uGlow;
  float mist=fbm(vec2(u.x*ia*2.4+t*0.030,u.y*5.5))*smoothstep(uA.x-0.26,uA.x-0.02,u.y)*smoothstep(uA.x+0.13,uA.x-0.02,u.y); c+=vec3(0.32,0.37,0.42)*mist*0.20*(1.0-smoothstep(0.10,0.3,m.r)*0.7);
  return finish(c,p,fc); }

void main(){ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(dot(uSize,vec2(1.0))+uTime+uMix+dot(uTilt,vec2(1.0))+dot(uFocus,vec2(1.0))+dot(uImg,vec2(1.0))+uExpo+uGlow+dot(uFade,vec4(1.0))+dot(uInk,vec3(1.0))+uPhase+dot(uA,vec4(1.0))+dot(uB,vec4(1.0))+dot(uC,vec4(1.0))+dot(uR0,vec4(1.0))+dot(uR1,vec4(1.0))+dot(uR2,vec4(1.0))+dot(uR3,vec4(1.0)))*1.0e-9,1.0); }
