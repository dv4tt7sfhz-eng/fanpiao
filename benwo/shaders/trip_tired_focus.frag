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
uniform sampler2D tCLOUD;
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

const float ZN=0.045; const float K=0.93; const float IA=0.75;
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

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
vec4 wall(vec3 C,vec3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return vec4(9.0); return vec4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
vec4 cabin(vec3 C,vec3 D,vec4 h){ vec4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }


vec4 beads(vec2 p,float t){ vec4 o=vec4(0.0); for(int i=0;i<2;i++){ float k=float(i); float sc=22.0+k*17.0; vec2 g=p*sc+k*vec2(3.7,8.1); vec2 id=floor(g); vec2 r=hash22(id+k*19.0); float life=fract(t*0.030*(0.4+r.x)+r.y); float R=(0.10+0.26*r.x*r.x)*smoothstep(0.0,0.10,life)*smoothstep(1.0,0.82,life)*step(0.36,hash2(id+7.7+k));
    vec2 v=fract(g)-0.5-(r-0.5)*0.5; v.x*=1.0+0.25*(r.y-0.5); float d=length(v)/max(R,0.001); float m=smoothstep(1.0,0.86,d)*step(0.01,R); if(m>o.z) o=vec4(v/max(R,0.001),m,0.0); } return o; }
vec4 slide(vec2 p,float t,float sc,float sd){ float A=5.0; vec2 g=vec2(p.x*sc,p.y*sc/A); float col=floor(g.x); float h=hash1(col*7.13+sd); g.y-=t*(0.10+0.13*h); g.y+=h*31.0; vec2 id=vec2(col,floor(g.y))+sd; vec2 r=hash22(id); vec2 f=vec2(fract(g.x)-0.5,fract(g.y)); float on=step(0.34,hash2(id+3.3));
  float st=fract(t*(0.075+0.085*r.x)+r.y); float y=0.10+0.78*(st+0.055*sin(st*25.0)*(1.0-st)); float path=(r.x-0.5)*0.52; float wx=path+sin(f.y*9.0+r.y*6.28)*0.050+sin(f.y*23.0+r.x*9.0)*0.020; float wy=path+sin(y*9.0+r.y*6.28)*0.050+sin(y*23.0+r.x*9.0)*0.020;
  float grow=smoothstep(0.0,0.10,st)*smoothstep(1.0,0.90,st); float R=(0.105+0.085*r.y)*grow+0.001; vec2 v=vec2(f.x-wy,(f.y-y)*A); v.y*=v.y<0.0?0.74:1.0; float d=length(v)/R; float m=smoothstep(1.0,0.88,d)*on;
  float above=step(f.y,y); float age=clamp((y-f.y)/max(y,0.05),0.0,1.0); float tw=R*0.80*(1.0-0.72*age); float tr=smoothstep(tw,tw*0.45,abs(f.x-wx))*above*smoothstep(0.02,0.12,f.y)*on*(1.0-age*0.55);
  vec4 o=vec4(v/R,m,max(tr,m));

  float n=17.0; float by=floor(f.y*n); float br=hash1(by*3.7+col*11.0+sd); vec2 b=vec2(f.x-wx-(br-0.5)*0.06,(f.y-(by+0.5)/n)*A); float bR=(0.018+0.040*br)*grow*(0.4+0.6*(1.0-age)); float bm=smoothstep(1.0,0.80,length(b)/bR)*step(0.42,br)*above*on*step(0.03,y-f.y); if(bm>o.z) o=vec4(b/bR,bm,o.w); return o; }
vec4 glassAt(vec2 p,float t){ vec4 a=slide(p,t,6.2,1.0); vec4 b=slide(p+vec2(3.3,1.7),t*1.18,10.5,5.0); vec4 o=a.z>=b.z?a:b; o.w=max(a.w,b.w); vec4 s=beads(p,t); s.z*=1.0-smoothstep(0.05,0.35,o.w); if(s.z>o.z) o.xyz=s.xyz; return o; }
#define FLATA 0.0
#define FQA 0.0
#define FLATB 0.0
#define FQB 0.0
const vec2 FA=vec2(0.5,0.5); const vec2 SA=vec2(0.5,0.42); const float SDA=0.10; const float FGA=0.30; const float FTA=0.0; const vec2 FDA=vec2(0.6,0.96); const vec3 CA=vec3(0.5,0.44,0.17); const bool CABA=false; const bool UPA=false;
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
  vec4 h=traceA(C,D); vec2 u=h.xy; vec3 c=baseA(h); vec4 m=mapA(u); float zg=2.45; float open=smoothstep(0.0,0.25,zg-C.z);
  if(h.z<0.5&&open>0.0){ vec2 gu=onPlane(C,D,zg); vec2 q=(gu-vec2(0.19,0.0))*vec2(IA,1.0)*1.75; float t=uTime*0.85+40.0; vec4 g=glassAt(q,t); float w=g.z*open;
    float brth=0.80+0.20*fbm(q*1.6+vec2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*0.72*brth*open; c=mix(c,softA(u)*0.93+vec3(0.013,0.017,0.021),fog);
    c*=1.0+m.b*(1.0-fog*0.7)*(0.60*vnoise(u*vec2(160.0,220.0)+uTime*0.8)-0.22);
    if(w>0.003){ float l=clamp(length(g.xy),0.0,1.0); vec2 bend=g.xy*(0.35+0.65*l*l); vec2 r=u-bend*vec2(0.140,0.140); vec3 a=imA(r)*1.22+softA(r)*0.20; a*=1.0+mapA(r).b*0.6; float rim=smoothstep(0.62,1.0,l); a*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); a+=vec3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
      vec2 hl=g.xy-vec2(-0.32,-0.42); a+=vec3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,a,w); } }
  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=vec3(0.50,0.60,0.78)*fl*0.085*(1.0-h.z)*smoothstep(0.55,0.05,u.y);
  return c; }
const vec2 FB=vec2(0.5,0.45); const vec2 SB=vec2(0.5,0.4); const float SDB=0.298; const float FGB=0.13; const float FTB=0.219; const vec2 FDB=vec2(0.62,0.96); const vec3 CB=vec3(0.5,0.4,0.5); const bool CABB=false; const bool UPB=true;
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
  const vec4 PA=vec4(0.745,0.0,0.0,0.0), PB=vec4(0.4994,0.2865,0.35,0.0); vec4 h=traceB(C,D); vec2 u=h.xy; vec4 m=mapB(u); float g=m.g; float t=uTime; float pe=clamp((u.y-PA.x)/(1.0-PA.x),0.0,1.0);
  vec2 f=vec2(u.x*IA*(15.0-9.0*pe),u.y*(64.0-40.0*pe)); vec3 c;
  if(g>0.02){ vec2 w=vec2(vnoise(f+vec2(t*0.35,-t*0.55))+vnoise(f*2.1+vec2(-t*0.42,-t*0.38))-1.0,vnoise(f*1.3+vec2(9.0,-t*0.62))-0.5); float sw=sin(u.x*IA*5.0+t*0.45+vnoise(vec2(u.x*3.0,t*0.1))*4.0); h.xy+=(w*vec2(0.0075,0.0060)+vec2(0.0,sw*0.0042))*(0.35+pe)*g; }
  c=baseB(h);
  float zl=1.0/QD(0.298); vec2 lu=onPlane(C,D,zl); float ahead=step(C.z+0.02,zl); vec2 v=(lu-PB.xy)*vec2(IA,1.0); float th=t*PB.z; float cx=cos(th),sz=sin(th); float fogn=0.55+0.75*fbm(vec2(v.x*3.2-t*0.05,v.y*5.0+t*0.02)); float beam=0.0;
  for(int i=0;i<2;i++){ float s=i==0?1.0:-1.0; vec2 d=normalize(vec2(cx*s,0.055*sz*s+0.012)); float al=dot(v,d); float pp=dot(v,vec2(-d.y,d.x)); float wd=0.007+max(al,0.0)*(0.060+0.13*max(sz*s,0.0)); beam+=exp(-pp*pp/(wd*wd))*step(0.0,al)*smoothstep(0.0,0.03,al)/(1.0+al*2.3)*abs(cx)*(0.60+0.55*max(sz*s,0.0)); }
  float tower=h.z*smoothstep(PB.y-0.02,PB.y+0.02,u.y); c+=vec3(0.80,0.90,1.0)*beam*fogn*0.74*uGlow*(1.0-tower*0.85)*ahead;
  float face=pow(max(sz,0.0),10.0); float r2=dot(v,v); c+=vec3(0.86,0.93,1.0)*(exp(-r2*900.0)*(0.35+1.2*face)+exp(-r2*22.0)*(0.05+0.26*face))*uGlow*fogn*ahead;
  float gl=exp(-pow(v.x-cx*0.35,2.0)*7.0)*g*pow(vnoise(f*vec2(1.5,2.6)+t*0.6),3.0)*pe; c+=vec3(0.66,0.76,0.86)*gl*(0.10+0.42*max(sz,0.0))*uGlow;
  vec2 mu=onPlane(C,D,4.0); float mist=fbm(vec2(mu.x*IA*2.4+t*0.030,mu.y*5.5))*smoothstep(PA.x-0.26,PA.x-0.02,u.y)*smoothstep(PA.x+0.13,PA.x-0.02,u.y); c+=vec3(0.32,0.37,0.42)*mist*0.20*(1.0-h.z*0.7);
  return c; }
const vec3 TINTA=vec3(0.30,0.36,0.42); const vec3 TINTB=vec3(0.24,0.28,0.32); const float PUSHA=2.9; const float BACKB=0.40; const float LIFTA=0.62; const float LIFTB=0.48;

vec2 cuv(vec2 u){ return clamp(mir(u),0.001,0.999); }
float cq(vec2 u){ return 0.10+0.62*TX(tCLOUD,cuv(u)).g; }
vec4 canyon(vec3 C,vec3 D){ float q0=min(1.0/(C.z+0.10),0.74),q1=0.095,qa=q0,qb=q1,ev=0.0; if(C.z<-0.09) q0=0.74; qa=q0; for(int i=1;i<=16;i++){ if(ev<0.5){ float q=mix(q0,q1,float(i)/16.0); if(q<=cq(onPlane(C,D,1.0/q))){ ev=1.0; qb=q; } else qa=q; } } for(int i=0;i<5;i++){ float q=0.5*(qa+qb); if(q<=cq(onPlane(C,D,1.0/q))) qb=q; else qa=q; } vec4 t=TX(tCLOUD,cuv(onPlane(C,D,1.0/qb))); return vec4(t.b,t.g,t.r,qb); }

vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.78,1.0,uP); float ka=smoothstep(0.14,0.34,uP), kb=smoothstep(0.64,0.86,uP);
  vec3 tint=mix(TINTA,TINTB,smoothstep(0.30,0.74,uP)); vec3 c=vec3(0.0); float fly=clamp((uP-0.12)/0.76,0.0,1.0); vec2 v=(p-vec2(0.5,0.45))*vec2(uSize.x/uSize.y,1.0);
  vec3 cl=vec3(0.0); float th=0.0; if(ka>0.001&&kb<0.999){ vec3 C=vec3(0.16*sin(fly*2.6)-0.05,0.10-0.20*fly,-1.10+2.55*fly*(0.45+0.55*fly)); vec2 s=frame(vec2(0.5),1.0); vec4 h=canyon(C,ray((p-0.5)*s+vec2(0.505,0.50))); float l=mix(h.x,h.z,0.92); l=smoothstep(0.02,0.98,l); float far=1.0-smoothstep(0.10,0.34,h.w); l=mix(l,0.60+0.40*(l-0.5),far*0.55); th=h.y; cl=tint*(0.13+1.22*l)+vec3(0.010,0.014,0.020); cl+=vec3(0.055,0.06,0.065)*l*l; }
  if(ka<0.999){ float a=smoothstep(0.0,0.42,uP); vec3 C=vec3(0.0,-0.10*a,PUSHA*a*a)+idle()*in0; vec2 o=see(vec3(C.xy*in0,0.0),at3(SA,1.0/QD(SDA)))-SA; c=lookA(C,ray((p-0.5)*sa+ca+o+vec2(0.0,-0.04*a)),p); float m=smoothstep(0.0,1.0,ka*2.0-(1.0-th)*0.75-0.25*(1.0-ka)); c=mix(c,cl,m); }
  else if(kb>0.001){ float b=1.0-ease((uP-0.56)/0.44); vec3 C=vec3(0.06*b,-0.10*b,-0.55*b)+idle()*in1; vec2 o=(see(vec3(C.xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*mix(0.45,1.0,in1); c=lookB(C,ray((p-0.5)*sb*(1.0-0.06*b)+cb+o-vec2(0.0,0.06*b)),p); float m=smoothstep(0.0,1.0,kb*2.2-th*0.75-length(v)*0.8); c=mix(cl,c,m); }
  else c=cl;
  return finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.80,1.0,uP))); }

void main(){ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(uTilt.x+uTilt.y+uTime+uP+uClose+uGlow+uExpo)*1.0e-9,1.0); }
