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
  float asp=uSize.x/uSize.y; vec2 uv=cover(p,1.055+0.012*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam);

  if(uR0.w>0.0){ vec2 q=(u-uR0.xy)*vec2(uImg.x/uImg.y,1.0); float w=smoothstep(uR0.z,uR0.z*0.35,length(q)); u+=vec2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*uR0.w*w; }
  if(uR1.w>0.0){ vec2 q=(u-uR1.xy)*vec2(uImg.x/uImg.y,1.0); float w=smoothstep(uR1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=vec2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*uR1.w*w*w*(0.25+0.75*gu); }
  vec4 m=texture(tMAP,u);
  vec3 c; float trail=step(0.0001,uA.w)*step(m.r,0.10);

  if(trail>0.5){ vec2 ia=vec2(uImg.x/uImg.y,1.0); vec2 v=(u-uB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); vec3 acc=vec3(0.0); float wt=0.0;
    for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*uA.w; vec2 r=vec2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+uB.xy;
      float ok=1.0-smoothstep(0.03,0.10,texture(tMAP,clamp(r,0.002,0.998)).r); ok*=step(0.0,r.x)*step(r.x,1.0)*step(0.0,r.y); w*=ok; acc+=texture(tIMG,clamp(r,0.002,0.998)).rgb*w; wt+=w; }
    vec3 base=shot(u); float k=1.0-smoothstep(0.02,0.10,m.r); c=wt>0.02?mix(base,acc/max(wt,0.02),k*min(wt*1.6,1.0)):base; }
  else {

  float g=m.g; if(g>0.01){ vec2 n=vec2(vnoise(u*vec2(5.0,9.0)+uTime*0.05),vnoise(u*vec2(5.0,9.0)+40.0-uTime*0.04))-0.5; vec2 dir=uA.xy; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    vec2 a=u-(dir*(t0-0.5)+n*0.010)*g, b=u-(dir*(t1-0.5)+n*0.010)*g; c=mix(shot(clamp(a,0.001,0.999)),shot(clamp(b,0.001,0.999)),abs(2.0*t0-1.0)); }
  else c=shot(u);

  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*vec2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)+0.035*(vnoise(vec2(uTime*2.3,u.x*20.0))-0.5));
    if(uB.w>0.0){ float on=smoothstep(uB.w-0.015,uB.w+0.015,u.y); lamp*=mix(0.10,1.0,on); }
    c*=mix(1.0,mix(lamp,mix(1.0,tw,uC.w),sky),clamp(m.b*1.6,0.0,1.0)); }

  if(uC.x>0.0&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; vec2 s=vec2(0.15+0.6*hash1(k+3.0),0.05+0.16*hash1(k+8.0)); vec2 d=normalize(vec2(0.82,0.42+0.25*hash1(k))); vec2 v=(p-s); v.x*=asp; float al=dot(v,d); float pe=abs(dot(v,vec2(-d.y,d.x)));
    float head=t*0.95; float tail=smoothstep(head-0.20,head,al)*step(al,head); c+=vec3(0.86,0.93,1.0)*tail*smoothstep(0.0016,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.62,0.30,t)*uC.x; }

  if(uC.y>0.0){ vec2 q=vec2(u.x*2.2*uImg.x/uImg.y,u.y*4.6); float f=fbm(q+vec2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(uB.z-0.24,uB.z,u.y)*smoothstep(uB.z+0.26,uB.z,u.y); c=mix(c,vec3(lum(c)*0.5+0.36)*vec3(0.93,0.97,1.0)*uC.z,smoothstep(0.42,0.95,f)*band*uC.y*(1.0-m.r*0.8)); }
  if(uA.z>0.0){ float s=snowAt(p,asp,uA.z); c+=vec3(0.80,0.88,1.0)*s*0.55*(0.35+lum(c)*1.2); }
  }
  return finish(c,p,fc); }

void main(){ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(dot(uSize,vec2(1.0))+uTime+uMix+dot(uTilt,vec2(1.0))+dot(uFocus,vec2(1.0))+dot(uImg,vec2(1.0))+uExpo+uGlow+dot(uFade,vec4(1.0))+dot(uInk,vec3(1.0))+uPhase+dot(uA,vec4(1.0))+dot(uB,vec4(1.0))+dot(uC,vec4(1.0))+dot(uR0,vec4(1.0))+dot(uR1,vec4(1.0))+dot(uR2,vec4(1.0))+dot(uR3,vec4(1.0)))*1.0e-9,1.0); }
