#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;
// 由 tool/trip/build.py 生成
uniform vec2 uSize;
uniform vec2 uTilt;
uniform float uTime;
uniform float uP;
uniform float uClose;
uniform float uGlow;
uniform float uExpo;
uniform sampler2D tIMGA;
uniform sampler2D tAUXA;
uniform sampler2D tIMGB;
uniform sampler2D tAUXB;
out vec4 fragColor;
#ifdef SKIA_GRAPHICS_BACKEND
#define TX(t,u) texture(t,u)
#else
#define TX(t,u) textureLod(t,u,0.0)
#endif
const vec3 INK=vec3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec2 hash22(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*vec3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+vec2(1.0,0.0)),f.x),mix(hash2(i+vec2(0.0,1.0)),hash2(i+vec2(1.0,1.0)),f.x),f.y); }
float fbm(vec2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+vec2(17.1,9.2); a*=0.5; } return s; }
float lum(vec3 c){ return dot(c,vec3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.62; const float IA=1.777778;
vec2 mir(vec2 u){ u=abs(u); return 1.0-abs(1.0-u); }
vec2 tile(vec2 u,vec2 o){ return clamp(mir(u),vec2(0.0012,0.0009),vec2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
vec3 at3(vec2 u,float z){ return vec3((u-0.5)*vec2(IA*K,K)*z,z); }
vec2 see(vec3 C,vec3 X){ return (X.xy-C.xy)/((X.z-C.z)*vec2(IA*K,K))+0.5; }
vec2 frame(vec2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?vec2(1.0,IA/sa):vec2(sa/IA,1.0))/zoom; }
vec2 center(vec2 f,vec2 s){ vec2 h=s*0.5; return clamp(f,h,vec2(1.0)-h); }
vec3 ray(vec2 u){ return vec3((u-0.5)*vec2(IA*K,K),1.0); }
vec2 onPlane(vec3 C,vec3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*vec2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

vec3 idle(){ return vec3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
vec3 finish(vec3 c,vec2 p,vec2 fc,vec2 fd,float amt){
  c*=uExpo; vec2 q=p-vec2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*vec2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,vec3(0.0)); }

const float CX=0.2338; const float CD=0.566; const float CS=-0.671; const float CE=0.3099; const float LX=0.207; const float LD=0.54; const float LS=0.963; const float TL=0.5035; const float TC=0.5; const float TS=0.3072; const float CF=0.607; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
vec4 wall(vec3 C,vec3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return vec4(9.0); return vec4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
vec4 cabin(vec3 C,vec3 D,vec4 h){ vec4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
#define FLATB 0.0
#define FQB 0.0
const vec2 FA=vec2(0.45,0.5); const vec2 SA=vec2(0.25,0.7); const float SDA=0.50; const float FGA=0.30; const float FTA=0.615; const vec2 FDA=vec2(0.74,1.1); const vec3 CA=vec3(0.36,0.52,0.3); const bool CABA=false; const bool UPA=true;
vec3 imA(vec2 u){ if(UPA&&u.y<0.0) return TX(tAUXA,tile(vec2(u.x,min(u.y+1.0,0.9985)),vec2(0.5,0.5))).rgb; return TX(tIMGA,mir(u)).rgb; }
vec4 geoA(vec2 u){ if(UPA&&u.y<0.002) u.y=0.002; vec4 g=TX(tAUXA,tile(u,vec2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
vec3 plateA(vec2 u){ return TX(tAUXA,tile(u,vec2(0.5,0.0))).rgb; }
vec4 mapA(vec2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return vec4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return TX(tAUXA,tile(u,vec2(0.0,0.5))); }
vec3 softA(vec2 u){ return TX(tAUXA,tile(u,vec2(0.5,0.5))).rgb; }


vec4 tracA(vec3 C,vec3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; vec4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return vec4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return vec4(onPlane(C,D,1.0/q),0.0,q); }
vec4 traceA(vec3 C,vec3 D){ vec4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
vec3 baseA(vec4 h){ vec3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

vec3 lookA(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(0.026,0.001,0.0,0.075), PB=vec4(0.2905,0.2531,0.0,0.0), PC=vec4(0.0,0.0,0.0,0.0), R0=vec4(0.0,0.0,1.0,0.0), R1=vec4(0.0,0.0,1.0,0.0);
  vec4 h=traceA(C,D); vec2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ vec2 q=(u-R0.xy)*vec2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=vec2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ vec2 q=(u-R1.xy)*vec2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=vec2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; vec3 c=baseA(h); vec4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ vec2 ia=vec2(IA,1.0); vec2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); vec3 acc=vec3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; vec2 r=vec2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); vec2 n=vec2(vnoise(u*vec2(5.0,9.0)+uTime*0.05),vnoise(u*vec2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    vec2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*vec2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; vec2 s=vec2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); vec2 d=normalize(vec2(0.82,0.42+0.25*hash1(k))); vec2 v=(u-s)*vec2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,vec2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=vec3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ vec2 q=onPlane(C,D,5.0); q=vec2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+vec2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,vec3(lum(c)*0.5+0.36)*vec3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const vec2 FB=vec2(0.45,0.5); const vec2 SB=vec2(0.26,0.56); const float SDB=0.545; const float FGB=0.35; const float FTB=0.495; const vec2 FDB=vec2(0.66,1.06); const vec3 CB=vec3(0.262,0.55,0.62); const bool CABB=true; const bool UPB=true;
vec3 imB(vec2 u){ if(UPB&&u.y<0.0) return TX(tAUXB,tile(vec2(u.x,min(u.y+1.0,0.9985)),vec2(0.5,0.5))).rgb; return TX(tIMGB,mir(u)).rgb; }
vec4 geoB(vec2 u){ if(UPB&&u.y<0.002) u.y=0.002; vec4 g=TX(tAUXB,tile(u,vec2(0.0))); g.r=mix(g.r,FQB,FLATB); return g; }
vec3 plateB(vec2 u){ return TX(tAUXB,tile(u,vec2(0.5,0.0))).rgb; }
vec4 mapB(vec2 u){ if(UPB&&u.y<0.0){ float l=lum(imB(u)); return vec4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return TX(tAUXB,tile(u,vec2(0.0,0.5))); }
vec3 softB(vec2 u){ return TX(tAUXB,tile(u,vec2(0.5,0.5))).rgb; }


vec4 tracB(vec3 C,vec3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGB)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; vec4 g=geoB(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTB-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoB(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoB(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoB(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoB(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return vec4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoB(onPlane(C,D,1.0/q)).g),zc); return vec4(onPlane(C,D,1.0/q),0.0,q); }
vec4 traceB(vec3 C,vec3 D){ vec4 h=tracB(C,D); if(CABB) h=cabin(C,D,h); return h; }
vec3 baseB(vec4 h){ vec3 a=imB(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoB(h.xy).b); if(o>0.0) a=mix(a,plateB(h.xy),o); } return a; }

vec3 lookB(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(0.026,0.001,0.0,0.0), PB=vec4(0.0,0.0,0.0,0.0), PC=vec4(1.0,0.0,1.0,1.0), R0=vec4(0.0,0.0,1.0,0.0), R1=vec4(0.0,0.0,1.0,0.0);
  vec4 h=traceB(C,D); vec2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ vec2 q=(u-R0.xy)*vec2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=vec2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ vec2 q=(u-R1.xy)*vec2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=vec2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; vec3 c=baseB(h); vec4 m=mapB(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ vec2 ia=vec2(IA,1.0); vec2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); vec3 acc=vec3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; vec2 r=vec2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapB(r).r); w*=ok; acc+=imB(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoB(u).b)); vec2 n=vec2(vnoise(u*vec2(5.0,9.0)+uTime*0.05),vnoise(u*vec2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    vec2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imB(a),imB(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*vec2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; vec2 s=vec2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); vec2 d=normalize(vec2(0.82,0.42+0.25*hash1(k))); vec2 v=(u-s)*vec2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,vec2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=vec3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ vec2 q=onPlane(C,D,5.0); q=vec2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+vec2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,vec3(lum(c)*0.5+0.36)*vec3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const vec3 TINTA=vec3(0.34,0.39,0.46); const vec3 TINTB=vec3(0.34,0.40,0.47); const float PUSHA=0.6; const float BACKB=0.40; const float LIFTA=0.62; const float LIFTB=0.62;

vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.25,uP), in1=smoothstep(0.75,1.0,uP); float up=ease(uP/0.62), dn=ease((1.0-uP)/0.62); float k=smoothstep(0.36,0.62,uP); vec3 a=vec3(0.0),b=vec3(0.0);
  if(k<0.999){ vec3 C=vec3(0.0,-0.10*up,0.12*up)+idle()*in0; vec2 o=(see(vec3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0; a=lookA(C,ray((p-0.5)*sa+ca+o-vec2(0.0,LIFTA*up)),p); }
  if(k>0.001){ vec3 C=vec3(0.0,0.10*dn,-0.03*dn)+idle()*in1; vec2 o=(see(vec3(idle().xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1; b=lookB(C,ray((p-0.5)*sb*(1.0-0.10*dn)+cb+o-vec2(0.0,LIFTB*dn)),p); }
  vec3 c=mix(a,b,k*k*(3.0-2.0*k)); return finish(c,p,fc,mix(FDA,FDB,uP),1.0-0.95*smoothstep(0.0,0.25,uP)*(1.0-smoothstep(0.72,1.0,uP))); }

void main(){ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(uTilt.x+uTilt.y+uTime+uP+uClose+uGlow+uExpo)*1.0e-9,1.0); }
