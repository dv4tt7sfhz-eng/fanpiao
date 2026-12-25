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
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.97);
  float g=hash2(fc+fract(uTime)*vec2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,vec3(0.0)); }

float snowAt(vec2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; vec2 g=vec2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; vec2 id=floor(g); vec2 r=hash22(id+k*37.0); vec2 f=fract(g)-0.5;
    vec2 o=(r-0.5)*0.62+vec2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }

vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; float ia=uImg.x/uImg.y; vec2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam); vec4 m=texture(tMAP,u); vec3 c=texture(tIMG,u).rgb;
  float br=1.0+0.050*sin(uTime*0.55)+0.018*(vnoise(vec2(uTime*1.9,2.0))-0.5); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  vec2 L=uB.xy; vec2 v=(u-L)*vec2(ia,1.0); vec2 d=normalize(uB.zw); float al=dot(v,d); float pp=abs(dot(v,vec2(-d.y,d.x))); float wd=uA.x+max(al,0.0)*uA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(uA.z,uA.z*0.25,al)*(1.0-m.r*0.4);
  float smk=fbm(vec2(u.x*ia*7.0+uTime*0.03,u.y*9.0-uTime*0.045)); c+=vec3(1.0,0.965,0.90)*cone*(0.020+0.045*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=15.0+k*9.0; vec2 g=vec2(u.x*ia,u.y)*sc; g+=vec2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); vec2 id=floor(g); vec2 r=hash22(id+k*53.0); vec2 f=fract(g)-0.5-(r-0.5)*0.7-vec2(sin(uTime*0.4+r.x*6.3),cos(uTime*0.33+r.y*6.3))*0.09; float sz=0.016+0.050*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3)); }
  c+=vec3(1.0,0.97,0.92)*du*cone*0.85*uGlow; 

  return finish(c,p,fc); }

void main(){ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(dot(uSize,vec2(1.0))+uTime+uMix+dot(uTilt,vec2(1.0))+dot(uFocus,vec2(1.0))+dot(uImg,vec2(1.0))+uExpo+uGlow+dot(uFade,vec4(1.0))+dot(uInk,vec3(1.0))+uPhase+dot(uA,vec4(1.0))+dot(uB,vec4(1.0))+dot(uC,vec4(1.0))+dot(uR0,vec4(1.0))+dot(uR1,vec4(1.0))+dot(uR2,vec4(1.0))+dot(uR3,vec4(1.0)))*1.0e-9,1.0); }
