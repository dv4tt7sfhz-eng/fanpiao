// 由 tool/trip/build.py 生成，改 tool/trip/*.glsl
#include <metal_stdlib>
using namespace metal;
constexpr sampler tripSm(filter::linear, address::clamp_to_edge);
// uSize2 uTilt2 uTime uP uClose uGlow uExpo
struct TripU { float v[9]; };
struct TripV { float4 pos [[position]]; };
vertex TripV trip_v(uint i [[vertex_id]]){ float2 p=float2((i<<1)&2,i&2); TripV o; o.pos=float4(p*2.0-1.0,0.0,1.0); return o; }
struct T_lamp_in {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA; texture2d<float> tIMGB;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 

float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
const float2 FA=float2(0.72,0.45); const float2 SA=float2(0.77,0.5); const float SDA=0.41; const float3 LAMPAT=float3(0.789,0.503,0.399024); const float4 WINR=float4(0.7422,0.8046,0.4832,0.5298); const float4 WINL=float4(0.6872,0.731,0.4836,0.5284);



float lampLi(float x){ return pow(max(x,0.0),2.2); }
float3 lampShow(float c){ c=c<0.55?c:0.55+0.45*(1.0-exp(-(c-0.55)/0.45)); float g=pow(max(c,0.0),0.4545); return g*mix(float3(0.945,0.985,1.05),float3(1.0),smoothstep(0.0,0.6,g)); }
float2 lampNz(float2 p){ return float2(vnoise(p),vnoise(p+float2(61.0,37.0)))-0.5; }
float4 render4(float2 p,float2 fc){
  float2 s=frame(FA,1.12), c0=center(FA,s); float3 S=at3(SA,1.0/QD(SDA)), C=idle(); float2 cc=c0+see(float3(C.xy,0.0),S)-SA; float2 win=(see(C,at3(LAMPAT.xy,1.0/QD(LAMPAT.z)))-cc)/s+0.5;
  float W=uSize.x, H=uSize.y, in0=smoothstep(0.0,0.35,uP), f=ease((uP-0.33)/0.57), r0=min(W*0.30,H*0.17)*(1.0+0.075*in0), r1=H*0.0048/s.y*0.86; float2 a=float2(W*0.5,H*0.40), b=win*uSize;
  float2 P=mix(a,b,f)-float2(0.0,H*0.075*sin(3.14159*f)); float r=r0*pow(r1/r0,f), br=0.86+0.12*in0;
  float2 q=(fc-P)/r; float d=length(q), px=1.5/r, L=1.0-smoothstep(0.36,0.56,uP), cov=1.0-smoothstep(0.47,0.74,uP); float3 c=float3(0.0);
  if(L>0.001){
    float2 u=q; float y=u.y-0.775, wet=smoothstep(0.0,0.10,y);
    if(y>0.0){ float2 v=float2(u.x/(y+0.30)*2.6,log(y+0.10)*9.0); float2 n=lampNz(v+float2(uTime*0.10,-uTime*0.62))+0.6*lampNz(v*2.1+float2(-uTime*0.16,-uTime*0.95)); u+=wet*float2(0.085,0.055)*n*min(y,2.4)*1.2; u.y=max(u.y,0.79); }
    float k=r/min(W,H*0.55), fe=mix(0.24,0.05,smoothstep(0.7,1.0,r*3.22/W)), n1=smoothstep(0.13,0.23,k), n2=smoothstep(0.022,0.045,k);
    float2 t1=(float2(467.6,558.6)+u*290.8)/float2(941.0,1672.0), t2=(float2(469.9,350.6)+u*77.5)/float2(941.0,1672.0), t3=(float2(767.8,331.2)+u*24.5)/float2(1536.0,1024.0);
    float m1=n1*smoothstep(0.0,fe,t1.x)*smoothstep(1.0,1.0-fe,t1.x)*smoothstep(0.0,0.06,t1.y)*smoothstep(1.0,0.88,t1.y), m2=n2*smoothstep(0.0,0.10,t2.x)*smoothstep(1.0,0.90,t2.x)*smoothstep(0.0,0.05,t2.y)*smoothstep(1.0,0.86,t2.y);
    float g=lampLi(tIMGB.sample(tripSm,clamp(t3,float2(0.002),float2(0.998))).r)*(1.0-0.5*n1);
    g=mix(g,lampLi(tAUXA.sample(tripSm,clamp(t2,float2(0.002),float2(0.998))).r)*(1.0-n1*0.55),m2); g=mix(g,lampLi(tIMGA.sample(tripSm,clamp(t1,float2(0.002),float2(0.998))).r),m1);
    float ball=smoothstep(1.0,1.0-px*2.0,d)*step(y,0.0), z=sqrt(1.0-min(d*d,1.0)); g=mix(g,pow(g,1.5)*1.12*(0.84+0.22*z),ball); g+=(1.0-ball)*0.045*exp(-max(d-1.0,0.0)*4.0)*(1.0-wet*0.5);
    c=lampShow(g*br)*L; }

  float z=sqrt(1.0-min(d*d,1.0)), up=smoothstep(0.32,0.46,uP), gone=1.0-smoothstep(0.90,1.0,uP), m=smoothstep(1.0,1.0-px*2.0,d)*up*gone; float3 o=lampShow((0.60+0.42*z)*br);
  c=mix(c,o,m); float al=mix(cov,1.0,m); float hal=(0.20*exp(-max(d-1.0,0.0)*1.5)+0.07*exp(-max(d-1.0,0.0)*0.33))*up*gone*(1.0-m)*(1.0-L);

  float off=(1.0-smoothstep(0.87,0.97,uP))*(1.0-m); if(cov<0.999&&off>0.001){ float3 D=ray((p-0.5)*s+cc); float2 e=float2(1.2/W,1.2/H)*s;
    float2 u=wall(C,D,WRA,WRB).xy; float w1=smoothstep(WINR.x-e.x,WINR.x+e.x,u.x)*smoothstep(WINR.y+e.x,WINR.y-e.x,u.x)*smoothstep(WINR.z-e.y,WINR.z+e.y,u.y)*smoothstep(WINR.w+e.y,WINR.w-e.y,u.y);
    u=wall(C,D,WLA,WLB).xy; float w2=smoothstep(WINL.x-e.x,WINL.x+e.x,u.x)*smoothstep(WINL.y+e.x,WINL.y-e.x,u.x)*smoothstep(WINL.z-e.y,WINL.z+e.y,u.y)*smoothstep(WINL.w+e.y,WINL.w-e.y,u.y);
    float w=max(w1*0.88,w2*0.42)*off; c+=float3(0.030,0.040,0.052)*(1.0-al)*w; al=1.0-(1.0-al)*(1.0-w); }
  float on=smoothstep(0.87,0.94,uP)*(1.0-smoothstep(0.93,1.0,uP)); hal+=on*0.34*exp(-length(fc-b)/(H*0.030/s.y));
  c+=float3(0.95,0.985,1.04)*hal; float seen=smoothstep(0.0,1.0,uExpo); return float4(c*seen,mix(1.0,al,seen)); }

};
fragment float4 f_lamp_in(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]],texture2d<float> a2 [[texture(2)]]){
  T_lamp_in s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; s.tIMGB=a2; float2 fc=in.pos.xy; return s.render4(fc/s.uSize,fc); }
struct T_place_now {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
const float2 FA=float2(0.72,0.45); const float2 SA=float2(0.77,0.5); const float SDA=0.41; const float FGA=0.24; const float FTA=0.456; const float2 FDA=float2(0.56,0.9); const float3 CA=float3(0.79,0.506,0.72); const bool CABA=true; const bool UPA=true;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.03,0.002,0.0,0.0), PB=float4(0.0,0.0,0.0,0.0), PC=float4(1.0,0.0,1.0,1.0), R0=float4(0.0,0.0,1.0,0.0), R1=float4(0.0,0.0,1.0,0.0);
  float4 h=traceA(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseA(h); float4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }

float3 render(float2 p,float2 fc){
  float2 s=frame(FA,1.12); float2 c0=center(FA,s); float3 S=at3(SA,1.0/QD(SDA)); float3 C=idle(); float k=ease(uClose); float3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; float2 c=c0+(see(C,S)-SA)*-0.0; c+=see(float3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  float3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }

};
#undef STEPS
#undef FLATA
#undef FQA
fragment float4 f_place_now(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]]){
  T_place_now s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_place_tired {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }


float4 beads(float2 p,float t){ float4 o=float4(0.0); for(int i=0;i<2;i++){ float k=float(i); float sc=22.0+k*17.0; float2 g=p*sc+k*float2(3.7,8.1); float2 id=floor(g); float2 r=hash22(id+k*19.0); float life=fract(t*0.030*(0.4+r.x)+r.y); float R=(0.10+0.26*r.x*r.x)*smoothstep(0.0,0.10,life)*smoothstep(1.0,0.82,life)*step(0.36,hash2(id+7.7+k));
    float2 v=fract(g)-0.5-(r-0.5)*0.5; v.x*=1.0+0.25*(r.y-0.5); float d=length(v)/max(R,0.001); float m=smoothstep(1.0,0.86,d)*step(0.01,R); if(m>o.z) o=float4(v/max(R,0.001),m,0.0); } return o; }
float4 slide(float2 p,float t,float sc,float sd){ float A=5.0; float2 g=float2(p.x*sc,p.y*sc/A); float col=floor(g.x); float h=hash1(col*7.13+sd); g.y-=t*(0.10+0.13*h); g.y+=h*31.0; float2 id=float2(col,floor(g.y))+sd; float2 r=hash22(id); float2 f=float2(fract(g.x)-0.5,fract(g.y)); float on=step(0.34,hash2(id+3.3));
  float st=fract(t*(0.075+0.085*r.x)+r.y); float y=0.10+0.78*(st+0.055*sin(st*25.0)*(1.0-st)); float path=(r.x-0.5)*0.52; float wx=path+sin(f.y*9.0+r.y*6.28)*0.050+sin(f.y*23.0+r.x*9.0)*0.020; float wy=path+sin(y*9.0+r.y*6.28)*0.050+sin(y*23.0+r.x*9.0)*0.020;
  float grow=smoothstep(0.0,0.10,st)*smoothstep(1.0,0.90,st); float R=(0.105+0.085*r.y)*grow+0.001; float2 v=float2(f.x-wy,(f.y-y)*A); v.y*=v.y<0.0?0.74:1.0; float d=length(v)/R; float m=smoothstep(1.0,0.88,d)*on;
  float above=step(f.y,y); float age=clamp((y-f.y)/max(y,0.05),0.0,1.0); float tw=R*0.80*(1.0-0.72*age); float tr=smoothstep(tw,tw*0.45,abs(f.x-wx))*above*smoothstep(0.02,0.12,f.y)*on*(1.0-age*0.55);
  float4 o=float4(v/R,m,max(tr,m));

  float n=17.0; float by=floor(f.y*n); float br=hash1(by*3.7+col*11.0+sd); float2 b=float2(f.x-wx-(br-0.5)*0.06,(f.y-(by+0.5)/n)*A); float bR=(0.018+0.040*br)*grow*(0.4+0.6*(1.0-age)); float bm=smoothstep(1.0,0.80,length(b)/bR)*step(0.42,br)*above*on*step(0.03,y-f.y); if(bm>o.z) o=float4(b/bR,bm,o.w); return o; }
float4 glassAt(float2 p,float t){ float4 a=slide(p,t,6.2,1.0); float4 b=slide(p+float2(3.3,1.7),t*1.18,10.5,5.0); float4 o=a.z>=b.z?a:b; o.w=max(a.w,b.w); float4 s=beads(p,t); s.z*=1.0-smoothstep(0.05,0.35,o.w); if(s.z>o.z) o.xyz=s.xyz; return o; }
#define FLATA 0.0
#define FQA 0.0
const float2 FA=float2(0.5,0.5); const float2 SA=float2(0.5,0.42); const float SDA=0.10; const float FGA=0.30; const float FTA=0.0; const float2 FDA=float2(0.6,0.96); const float3 CA=float3(0.5,0.44,0.17); const bool CABA=false; const bool UPA=false;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  float4 h=traceA(C,D); float2 u=h.xy; float3 c=baseA(h); float4 m=mapA(u); float zg=2.45; float open=smoothstep(0.0,0.25,zg-C.z);
  if(h.z<0.5&&open>0.0){ float2 gu=onPlane(C,D,zg); float2 q=(gu-float2(0.19,0.0))*float2(IA,1.0)*1.75; float t=uTime*0.85+40.0; float4 g=glassAt(q,t); float w=g.z*open;
    float brth=0.80+0.20*fbm(q*1.6+float2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*0.72*brth*open; c=mix(c,softA(u)*0.93+float3(0.013,0.017,0.021),fog);
    c*=1.0+m.b*(1.0-fog*0.7)*(0.60*vnoise(u*float2(160.0,220.0)+uTime*0.8)-0.22);
    if(w>0.003){ float l=clamp(length(g.xy),0.0,1.0); float2 bend=g.xy*(0.35+0.65*l*l); float2 r=u-bend*float2(0.140,0.140); float3 a=imA(r)*1.22+softA(r)*0.20; a*=1.0+mapA(r).b*0.6; float rim=smoothstep(0.62,1.0,l); a*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); a+=float3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
      float2 hl=g.xy-float2(-0.32,-0.42); a+=float3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,a,w); } }
  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=float3(0.50,0.60,0.78)*fl*0.085*(1.0-h.z)*smoothstep(0.55,0.05,u.y);
  return c; }

float3 render(float2 p,float2 fc){
  float2 s=frame(FA,1.12); float2 c0=center(FA,s); float3 S=at3(SA,1.0/QD(SDA)); float3 C=idle(); float k=ease(uClose); float3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; float2 c=c0+(see(C,S)-SA)*-0.0; c+=see(float3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  float3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }

};
#undef STEPS
#undef FLATA
#undef FQA
fragment float4 f_place_tired(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]]){
  T_place_tired s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_place_bored {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
const float2 FA=float2(0.58,0.555); const float2 SA=float2(0.56,0.68); const float SDA=0.60; const float FGA=0.17; const float FTA=0.231; const float2 FDA=float2(0.6,0.92); const float3 CA=float3(0.56,0.665,0.42); const bool CABA=false; const bool UPA=false;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.04,0.002,0.0,0.0), PB=float4(0.0,0.0,0.6,0.0), PC=float4(0.0,0.1,1.0,0.0), R0=float4(0.789,0.243,0.085,0.0045), R1=float4(0.667,0.64,0.105,0.0032);
  float4 h=traceA(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseA(h); float4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }

float3 render(float2 p,float2 fc){
  float2 s=frame(FA,1.12); float2 c0=center(FA,s); float3 S=at3(SA,1.0/QD(SDA)); float3 C=idle(); float k=ease(uClose); float3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; float2 c=c0+(see(C,S)-SA)*-0.0; c+=see(float3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  float3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }

};
#undef STEPS
#undef FLATA
#undef FQA
fragment float4 f_place_bored(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]]){
  T_place_bored s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_place_avoid {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
const float2 FA=float2(0.55,0.555); const float2 SA=float2(0.58,0.45); const float SDA=0.44; const float FGA=0.26; const float FTA=0.222; const float2 FDA=float2(0.62,0.95); const float3 CA=float3(0.47,0.7,0.3); const bool CABA=false; const bool UPA=false;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.06,0.42,0.42,0.0), PB=float4(0.605,0.322,-0.1,1.0); float4 h=traceA(C,D); float2 u=h.xy; float4 m=mapA(u); float3 c=baseA(h); float br=1.0+0.050*sin(uTime*0.55); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float zl=2.14; float2 lu=onPlane(C,D,zl); float front=step(1.0/zl,h.w); float2 v=(lu-PB.xy)*float2(IA,1.0); float2 d=normalize(PB.zw); float al=dot(v,d); float pp=abs(dot(v,float2(-d.y,d.x))); float wd=PA.x+max(al,0.0)*PA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(PA.z,PA.z*0.25,al)*(1.0-front*0.7)*step(C.z,zl);
  float smk=fbm(float2(lu.x*IA*7.0+uTime*0.03,lu.y*9.0-uTime*0.045)); c+=float3(1.0,0.97,0.92)*cone*(0.012+0.030*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float zz=1.35+k*0.45; float2 a=onPlane(C,D,zz); float2 g=float2(a.x*IA,a.y)*(13.0+k*7.0); g+=float2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); float2 id=floor(g); float2 r=hash22(id+k*53.0); float2 f=fract(g)-0.5-(r-0.5)*0.7; float sz=0.014+0.045*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3))*step(C.z+0.05,zz); }
  c+=float3(1.0,0.97,0.93)*du*cone*0.80*uGlow; return c; }

float3 render(float2 p,float2 fc){
  float2 s=frame(FA,1.12); float2 c0=center(FA,s); float3 S=at3(SA,1.0/QD(SDA)); float3 C=idle(); float k=ease(uClose); float3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; float2 c=c0+(see(C,S)-SA)*-0.0; c+=see(float3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  float3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }

};
#undef STEPS
#undef FLATA
#undef FQA
fragment float4 f_place_avoid(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]]){
  T_place_avoid s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_trip_now_tired {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA; texture2d<float> tIMGB; texture2d<float> tAUXB;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }


float4 beads(float2 p,float t){ float4 o=float4(0.0); for(int i=0;i<2;i++){ float k=float(i); float sc=22.0+k*17.0; float2 g=p*sc+k*float2(3.7,8.1); float2 id=floor(g); float2 r=hash22(id+k*19.0); float life=fract(t*0.030*(0.4+r.x)+r.y); float R=(0.10+0.26*r.x*r.x)*smoothstep(0.0,0.10,life)*smoothstep(1.0,0.82,life)*step(0.36,hash2(id+7.7+k));
    float2 v=fract(g)-0.5-(r-0.5)*0.5; v.x*=1.0+0.25*(r.y-0.5); float d=length(v)/max(R,0.001); float m=smoothstep(1.0,0.86,d)*step(0.01,R); if(m>o.z) o=float4(v/max(R,0.001),m,0.0); } return o; }
float4 slide(float2 p,float t,float sc,float sd){ float A=5.0; float2 g=float2(p.x*sc,p.y*sc/A); float col=floor(g.x); float h=hash1(col*7.13+sd); g.y-=t*(0.10+0.13*h); g.y+=h*31.0; float2 id=float2(col,floor(g.y))+sd; float2 r=hash22(id); float2 f=float2(fract(g.x)-0.5,fract(g.y)); float on=step(0.34,hash2(id+3.3));
  float st=fract(t*(0.075+0.085*r.x)+r.y); float y=0.10+0.78*(st+0.055*sin(st*25.0)*(1.0-st)); float path=(r.x-0.5)*0.52; float wx=path+sin(f.y*9.0+r.y*6.28)*0.050+sin(f.y*23.0+r.x*9.0)*0.020; float wy=path+sin(y*9.0+r.y*6.28)*0.050+sin(y*23.0+r.x*9.0)*0.020;
  float grow=smoothstep(0.0,0.10,st)*smoothstep(1.0,0.90,st); float R=(0.105+0.085*r.y)*grow+0.001; float2 v=float2(f.x-wy,(f.y-y)*A); v.y*=v.y<0.0?0.74:1.0; float d=length(v)/R; float m=smoothstep(1.0,0.88,d)*on;
  float above=step(f.y,y); float age=clamp((y-f.y)/max(y,0.05),0.0,1.0); float tw=R*0.80*(1.0-0.72*age); float tr=smoothstep(tw,tw*0.45,abs(f.x-wx))*above*smoothstep(0.02,0.12,f.y)*on*(1.0-age*0.55);
  float4 o=float4(v/R,m,max(tr,m));

  float n=17.0; float by=floor(f.y*n); float br=hash1(by*3.7+col*11.0+sd); float2 b=float2(f.x-wx-(br-0.5)*0.06,(f.y-(by+0.5)/n)*A); float bR=(0.018+0.040*br)*grow*(0.4+0.6*(1.0-age)); float bm=smoothstep(1.0,0.80,length(b)/bR)*step(0.42,br)*above*on*step(0.03,y-f.y); if(bm>o.z) o=float4(b/bR,bm,o.w); return o; }
float4 glassAt(float2 p,float t){ float4 a=slide(p,t,6.2,1.0); float4 b=slide(p+float2(3.3,1.7),t*1.18,10.5,5.0); float4 o=a.z>=b.z?a:b; o.w=max(a.w,b.w); float4 s=beads(p,t); s.z*=1.0-smoothstep(0.05,0.35,o.w); if(s.z>o.z) o.xyz=s.xyz; return o; }
#define FLATA 0.0
#define FQA 0.0
#define FLATB 0.0
#define FQB 0.0
const float2 FA=float2(0.72,0.45); const float2 SA=float2(0.77,0.5); const float SDA=0.41; const float FGA=0.24; const float FTA=0.456; const float2 FDA=float2(0.56,0.9); const float3 CA=float3(0.79,0.506,0.72); const bool CABA=true; const bool UPA=true;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.03,0.002,0.0,0.0), PB=float4(0.0,0.0,0.0,0.0), PC=float4(1.0,0.0,1.0,1.0), R0=float4(0.0,0.0,1.0,0.0), R1=float4(0.0,0.0,1.0,0.0);
  float4 h=traceA(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseA(h); float4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const float2 FB=float2(0.5,0.5); const float2 SB=float2(0.5,0.42); const float SDB=0.10; const float FGB=0.30; const float FTB=0.0; const float2 FDB=float2(0.6,0.96); const float3 CB=float3(0.5,0.44,0.17); const bool CABB=false; const bool UPB=false;
float3 imB(float2 u){ if(UPB&&u.y<0.0) return tAUXB.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGB.sample(tripSm,mir(u)).rgb; }
float4 geoB(float2 u){ if(UPB&&u.y<0.002) u.y=0.002; float4 g=tAUXB.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQB,FLATB); return g; }
float3 plateB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapB(float2 u){ if(UPB&&u.y<0.0){ float l=lum(imB(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXB.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracB(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGB)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoB(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTB-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoB(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoB(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoB(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoB(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoB(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceB(float3 C,float3 D){ float4 h=tracB(C,D); if(CABB) h=cabin(C,D,h); return h; }
float3 baseB(float4 h){ float3 a=imB(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoB(h.xy).b); if(o>0.0) a=mix(a,plateB(h.xy),o); } return a; }

float3 lookB(float3 C,float3 D,float2 p){
  float4 h=traceB(C,D); float2 u=h.xy; float3 c=baseB(h); float4 m=mapB(u); float zg=2.45; float open=smoothstep(0.0,0.25,zg-C.z);
  if(h.z<0.5&&open>0.0){ float2 gu=onPlane(C,D,zg); float2 q=(gu-float2(0.19,0.0))*float2(IA,1.0)*1.75; float t=uTime*0.85+40.0; float4 g=glassAt(q,t); float w=g.z*open;
    float brth=0.80+0.20*fbm(q*1.6+float2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*0.72*brth*open; c=mix(c,softB(u)*0.93+float3(0.013,0.017,0.021),fog);
    c*=1.0+m.b*(1.0-fog*0.7)*(0.60*vnoise(u*float2(160.0,220.0)+uTime*0.8)-0.22);
    if(w>0.003){ float l=clamp(length(g.xy),0.0,1.0); float2 bend=g.xy*(0.35+0.65*l*l); float2 r=u-bend*float2(0.140,0.140); float3 a=imB(r)*1.22+softB(r)*0.20; a*=1.0+mapB(r).b*0.6; float rim=smoothstep(0.62,1.0,l); a*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); a+=float3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
      float2 hl=g.xy-float2(-0.32,-0.42); a+=float3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,a,w); } }
  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=float3(0.50,0.60,0.78)*fl*0.085*(1.0-h.z)*smoothstep(0.55,0.05,u.y);
  return c; }
const float3 TINTA=float3(0.34,0.40,0.47); const float3 TINTB=float3(0.30,0.36,0.42); const float PUSHA=1.1; const float BACKB=1.55; const float LIFTA=0.62; const float LIFTB=0.48;

float3 render(float2 p,float2 fc){
  float2 sa=frame(FA,1.12), sb=frame(FB,1.12); float2 ca=center(FA,sa), cb=center(FB,sb); const float4 WR=float4(0.7422,0.8044,0.4836,0.5292); const float WM=0.7755; const float2 WC=float2(0.7895,0.5062); float zw=1.0/(WRA+WRB*WC.x); float3 Wr=at3(WC,zw);
  float x=pow(uP,1.35); float r=exp(-6.2*x)*(1.0-smoothstep(0.80,1.0,uP)*0.999); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.80,1.0,uP);
  float3 C=Wr*(1.0-r)+idle()*in0; float2 aim=mix(ca+(see(float3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0,WC,smoothstep(0.02,0.52,uP)); float3 D=ray((p-0.5)*sa+aim); float4 wl=wall(C,D,WRA,WRB); float2 w=wl.xy; float e=0.0007;
  float hole=smoothstep(WR.x-e,WR.x+e,w.x)*smoothstep(WR.y+e,WR.y-e,w.x)*smoothstep(WR.z-e,WR.z+e,w.y)*smoothstep(WR.w+e,WR.w-e,w.y)*smoothstep(0.00055-e*0.4,0.00055+e*0.4,abs(w.x-WM)*IA/0.75); hole=max(hole,step(zw*0.955,C.z));
  float dark=smoothstep(0.10,0.40,uP); float3 c=float3(0.0); if(hole<0.999||dark<0.999){ c=lookA(C,D,p); 

    float near=smoothstep(0.26,0.50,uP); float2 q=(w-float2(WR.x+WR.y,WR.z+WR.w)*0.5)/(float2(WR.y-WR.x,WR.w-WR.z)*0.5); float out1=length(max(abs(q)-1.0,float2(0.0))); c*=mix(1.0,0.16+0.62*exp(-out1*1.5),near); float3 g=float3(lum(c)); c=mix(c,g*float3(0.86,0.95,1.08),near*0.65); }
  if(hole>0.001&&dark>0.001){ float2 pc=(WC-aim)/sa+0.5; float3 Cb=float3(0.0,0.0,-BACKB*r)+idle()*in1; float3 Db=ray((p-pc)*sb+cb+(see(float3(Cb.xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1); c=mix(c,lookB(Cb,Db,p),hole*dark); }
  return finish(c,p,fc,mix(FDA,FDB,uP),1.0-0.85*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.75,1.0,uP))); }

};
#undef STEPS
#undef FLATA
#undef FQA
#undef FLATB
#undef FQB
fragment float4 f_trip_now_tired(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]],texture2d<float> a2 [[texture(2)]],texture2d<float> a3 [[texture(3)]]){
  T_trip_now_tired s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; s.tIMGB=a2; s.tAUXB=a3; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_trip_now_bored {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA; texture2d<float> tIMGB; texture2d<float> tAUXB; texture2d<float> tCLOUD;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
#define FLATB 0.0
#define FQB 0.0
const float2 FA=float2(0.72,0.45); const float2 SA=float2(0.77,0.5); const float SDA=0.41; const float FGA=0.24; const float FTA=0.456; const float2 FDA=float2(0.56,0.9); const float3 CA=float3(0.79,0.506,0.72); const bool CABA=true; const bool UPA=true;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.03,0.002,0.0,0.0), PB=float4(0.0,0.0,0.0,0.0), PC=float4(1.0,0.0,1.0,1.0), R0=float4(0.0,0.0,1.0,0.0), R1=float4(0.0,0.0,1.0,0.0);
  float4 h=traceA(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseA(h); float4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const float2 FB=float2(0.58,0.555); const float2 SB=float2(0.56,0.68); const float SDB=0.60; const float FGB=0.17; const float FTB=0.231; const float2 FDB=float2(0.6,0.92); const float3 CB=float3(0.56,0.665,0.42); const bool CABB=false; const bool UPB=false;
float3 imB(float2 u){ if(UPB&&u.y<0.0) return tAUXB.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGB.sample(tripSm,mir(u)).rgb; }
float4 geoB(float2 u){ if(UPB&&u.y<0.002) u.y=0.002; float4 g=tAUXB.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQB,FLATB); return g; }
float3 plateB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapB(float2 u){ if(UPB&&u.y<0.0){ float l=lum(imB(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXB.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracB(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGB)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoB(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTB-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoB(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoB(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoB(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoB(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoB(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceB(float3 C,float3 D){ float4 h=tracB(C,D); if(CABB) h=cabin(C,D,h); return h; }
float3 baseB(float4 h){ float3 a=imB(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoB(h.xy).b); if(o>0.0) a=mix(a,plateB(h.xy),o); } return a; }

float3 lookB(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.04,0.002,0.0,0.0), PB=float4(0.0,0.0,0.6,0.0), PC=float4(0.0,0.1,1.0,0.0), R0=float4(0.789,0.243,0.085,0.0045), R1=float4(0.667,0.64,0.105,0.0032);
  float4 h=traceB(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseB(h); float4 m=mapB(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapB(r).r); w*=ok; acc+=imB(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoB(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imB(a),imB(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const float3 TINTA=float3(0.34,0.40,0.47); const float3 TINTB=float3(0.55,0.62,0.72); const float PUSHA=1.1; const float BACKB=0.40; const float LIFTA=0.62; const float LIFTB=0.48;

float2 cuv(float2 u){ return clamp(mir(u),0.001,0.999); }
float cq(float2 u){ return 0.10+0.62*tCLOUD.sample(tripSm,cuv(u)).g; }
float4 canyon(float3 C,float3 D){ float q0=min(1.0/(C.z+0.10),0.74),q1=0.095,qa=q0,qb=q1,ev=0.0; if(C.z<-0.09) q0=0.74; qa=q0; for(int i=1;i<=16;i++){ if(ev<0.5){ float q=mix(q0,q1,float(i)/16.0); if(q<=cq(onPlane(C,D,1.0/q))){ ev=1.0; qb=q; } else qa=q; } } for(int i=0;i<5;i++){ float q=0.5*(qa+qb); if(q<=cq(onPlane(C,D,1.0/q))) qb=q; else qa=q; } float4 t=tCLOUD.sample(tripSm,cuv(onPlane(C,D,1.0/qb))); return float4(t.b,t.g,t.r,qb); }

float3 render(float2 p,float2 fc){
  float2 sa=frame(FA,1.12), sb=frame(FB,1.12); float2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.78,1.0,uP); float ka=smoothstep(0.14,0.34,uP), kb=smoothstep(0.64,0.86,uP);
  float3 tint=mix(TINTA,TINTB,smoothstep(0.30,0.74,uP)); float3 c=float3(0.0); float fly=clamp((uP-0.12)/0.76,0.0,1.0); float2 v=(p-float2(0.5,0.45))*float2(uSize.x/uSize.y,1.0);
  float3 cl=float3(0.0); float th=0.0; if(ka>0.001&&kb<0.999){ float3 C=float3(0.16*sin(fly*2.6)-0.05,0.10-0.20*fly,-1.10+2.55*fly*(0.45+0.55*fly)); float2 s=frame(float2(0.5),1.0); float4 h=canyon(C,ray((p-0.5)*s+float2(0.505,0.50))); float l=mix(h.x,h.z,0.92); l=smoothstep(0.02,0.98,l); float far=1.0-smoothstep(0.10,0.34,h.w); l=mix(l,0.60+0.40*(l-0.5),far*0.55); th=h.y; cl=tint*(0.13+1.22*l)+float3(0.010,0.014,0.020); cl+=float3(0.055,0.06,0.065)*l*l; }
  if(ka<0.999){ float a=smoothstep(0.0,0.42,uP); float3 C=float3(0.0,-0.10*a,PUSHA*a*a)+idle()*in0; float2 o=see(float3(C.xy*in0,0.0),at3(SA,1.0/QD(SDA)))-SA; c=lookA(C,ray((p-0.5)*sa+ca+o+float2(0.0,-0.04*a)),p); float m=smoothstep(0.0,1.0,ka*2.0-(1.0-th)*0.75-0.25*(1.0-ka)); c=mix(c,cl,m); }
  else if(kb>0.001){ float b=1.0-ease((uP-0.56)/0.44); float3 C=float3(0.06*b,-0.10*b,-0.55*b)+idle()*in1; float2 o=(see(float3(C.xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*mix(0.45,1.0,in1); c=lookB(C,ray((p-0.5)*sb*(1.0-0.06*b)+cb+o-float2(0.0,0.06*b)),p); float m=smoothstep(0.0,1.0,kb*2.2-th*0.75-length(v)*0.8); c=mix(cl,c,m); }
  else c=cl;
  return finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.80,1.0,uP))); }

};
#undef STEPS
#undef FLATA
#undef FQA
#undef FLATB
#undef FQB
fragment float4 f_trip_now_bored(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]],texture2d<float> a2 [[texture(2)]],texture2d<float> a3 [[texture(3)]],texture2d<float> a4 [[texture(4)]]){
  T_trip_now_bored s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; s.tIMGB=a2; s.tAUXB=a3; s.tCLOUD=a4; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_trip_now_avoid {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA; texture2d<float> tIMGB; texture2d<float> tAUXB;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
#define FLATB 0.0
#define FQB 0.0
const float2 FA=float2(0.72,0.45); const float2 SA=float2(0.77,0.5); const float SDA=0.41; const float FGA=0.24; const float FTA=0.456; const float2 FDA=float2(0.56,0.9); const float3 CA=float3(0.79,0.506,0.72); const bool CABA=true; const bool UPA=true;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.03,0.002,0.0,0.0), PB=float4(0.0,0.0,0.0,0.0), PC=float4(1.0,0.0,1.0,1.0), R0=float4(0.0,0.0,1.0,0.0), R1=float4(0.0,0.0,1.0,0.0);
  float4 h=traceA(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseA(h); float4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const float2 FB=float2(0.55,0.555); const float2 SB=float2(0.58,0.45); const float SDB=0.44; const float FGB=0.26; const float FTB=0.222; const float2 FDB=float2(0.62,0.95); const float3 CB=float3(0.47,0.7,0.3); const bool CABB=false; const bool UPB=false;
float3 imB(float2 u){ if(UPB&&u.y<0.0) return tAUXB.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGB.sample(tripSm,mir(u)).rgb; }
float4 geoB(float2 u){ if(UPB&&u.y<0.002) u.y=0.002; float4 g=tAUXB.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQB,FLATB); return g; }
float3 plateB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapB(float2 u){ if(UPB&&u.y<0.0){ float l=lum(imB(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXB.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracB(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGB)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoB(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTB-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoB(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoB(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoB(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoB(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoB(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceB(float3 C,float3 D){ float4 h=tracB(C,D); if(CABB) h=cabin(C,D,h); return h; }
float3 baseB(float4 h){ float3 a=imB(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoB(h.xy).b); if(o>0.0) a=mix(a,plateB(h.xy),o); } return a; }

float3 lookB(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.06,0.42,0.42,0.0), PB=float4(0.605,0.322,-0.1,1.0); float4 h=traceB(C,D); float2 u=h.xy; float4 m=mapB(u); float3 c=baseB(h); float br=1.0+0.050*sin(uTime*0.55); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float zl=2.14; float2 lu=onPlane(C,D,zl); float front=step(1.0/zl,h.w); float2 v=(lu-PB.xy)*float2(IA,1.0); float2 d=normalize(PB.zw); float al=dot(v,d); float pp=abs(dot(v,float2(-d.y,d.x))); float wd=PA.x+max(al,0.0)*PA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(PA.z,PA.z*0.25,al)*(1.0-front*0.7)*step(C.z,zl);
  float smk=fbm(float2(lu.x*IA*7.0+uTime*0.03,lu.y*9.0-uTime*0.045)); c+=float3(1.0,0.97,0.92)*cone*(0.012+0.030*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float zz=1.35+k*0.45; float2 a=onPlane(C,D,zz); float2 g=float2(a.x*IA,a.y)*(13.0+k*7.0); g+=float2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); float2 id=floor(g); float2 r=hash22(id+k*53.0); float2 f=fract(g)-0.5-(r-0.5)*0.7; float sz=0.014+0.045*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3))*step(C.z+0.05,zz); }
  c+=float3(1.0,0.97,0.93)*du*cone*0.80*uGlow; return c; }
const float3 TINTA=float3(0.34,0.40,0.47); const float3 TINTB=float3(0.33,0.35,0.38); const float PUSHA=1.1; const float BACKB=0.40; const float LIFTA=0.62; const float LIFTB=0.48;

float3 render(float2 p,float2 fc){
  float2 sa=frame(FA,1.12), sb=frame(FB,1.12); float2 ca=center(FA,sa), cb=center(FB,sb); const float4 WR=float4(0.7422,0.8044,0.4836,0.5292); const float WM=0.7755; const float2 WC=float2(0.7895,0.5062); float zw=1.0/(WRA+WRB*WC.x); float3 Wr=at3(WC,zw);
  float x=pow(uP,1.35); float r=exp(-6.2*x)*(1.0-smoothstep(0.80,1.0,uP)*0.999); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.80,1.0,uP);
  float3 C=Wr*(1.0-r)+idle()*in0; float2 aim=mix(ca+(see(float3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0,WC,smoothstep(0.02,0.52,uP)); float3 D=ray((p-0.5)*sa+aim); float4 wl=wall(C,D,WRA,WRB); float2 w=wl.xy; float e=0.0007;
  float hole=smoothstep(WR.x-e,WR.x+e,w.x)*smoothstep(WR.y+e,WR.y-e,w.x)*smoothstep(WR.z-e,WR.z+e,w.y)*smoothstep(WR.w+e,WR.w-e,w.y)*smoothstep(0.00055-e*0.4,0.00055+e*0.4,abs(w.x-WM)*IA/0.75); hole=max(hole,step(zw*0.955,C.z));
  float dark=smoothstep(0.10,0.40,uP); float3 c=float3(0.0); if(hole<0.999||dark<0.999){ c=lookA(C,D,p); 

    float near=smoothstep(0.26,0.50,uP); float2 q=(w-float2(WR.x+WR.y,WR.z+WR.w)*0.5)/(float2(WR.y-WR.x,WR.w-WR.z)*0.5); float out1=length(max(abs(q)-1.0,float2(0.0))); c*=mix(1.0,0.16+0.62*exp(-out1*1.5),near); float3 g=float3(lum(c)); c=mix(c,g*float3(0.86,0.95,1.08),near*0.65); }
  if(hole>0.001&&dark>0.001){ float2 pc=(WC-aim)/sa+0.5; float3 Cb=float3(0.0,0.0,-BACKB*r)+idle()*in1; float3 Db=ray((p-pc)*sb+cb+(see(float3(Cb.xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1); c=mix(c,lookB(Cb,Db,p),hole*dark); }
  return finish(c,p,fc,mix(FDA,FDB,uP),1.0-0.85*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.75,1.0,uP))); }

};
#undef STEPS
#undef FLATA
#undef FQA
#undef FLATB
#undef FQB
fragment float4 f_trip_now_avoid(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]],texture2d<float> a2 [[texture(2)]],texture2d<float> a3 [[texture(3)]]){
  T_trip_now_avoid s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; s.tIMGB=a2; s.tAUXB=a3; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct T_trip_bored_avoid {
  float2 uSize; float2 uTilt; float uTime; float uP; float uClose; float uGlow; float uExpo;
  texture2d<float> tIMGA; texture2d<float> tAUXA; texture2d<float> tIMGB; texture2d<float> tAUXB;
const float3 INK=float3(0.043,0.047,0.055);
#define STEPS 28


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

const float ZN=0.045; const float K=0.93; const float IA=0.75;
float2 mir(float2 u){ u=abs(u); return 1.0-abs(1.0-u); }
float2 tile(float2 u,float2 o){ return clamp(mir(u),float2(0.0012,0.0009),float2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
float3 at3(float2 u,float z){ return float3((u-0.5)*float2(IA*K,K)*z,z); }
float2 see(float3 C,float3 X){ return (X.xy-C.xy)/((X.z-C.z)*float2(IA*K,K))+0.5; }
float2 frame(float2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?float2(1.0,IA/sa):float2(sa/IA,1.0))/zoom; }
float2 center(float2 f,float2 s){ float2 h=s*0.5; return clamp(f,h,float2(1.0)-h); }
float3 ray(float2 u){ return float3((u-0.5)*float2(IA*K,K),1.0); }
float2 onPlane(float3 C,float3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*float2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }

float3 idle(){ return float3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
float3 finish(float3 c,float2 p,float2 fc,float2 fd,float amt){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,float3(0.0)); }

const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
float4 wall(float3 C,float3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return float4(9.0); return float4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
float4 cabin(float3 C,float3 D,float4 h){ float4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA smoothstep(0.1,0.3,uP)
#define FQA 0.60733
#define FLATB (1.0-smoothstep(0.66,0.9,uP))
#define FQB 0.47907
const float2 FA=float2(0.58,0.555); const float2 SA=float2(0.56,0.68); const float SDA=0.60; const float FGA=0.17; const float FTA=0.231; const float2 FDA=float2(0.6,0.92); const float3 CA=float3(0.56,0.665,0.42); const bool CABA=false; const bool UPA=false;
float3 imA(float2 u){ if(UPA&&u.y<0.0) return tAUXA.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGA.sample(tripSm,mir(u)).rgb; }
float4 geoA(float2 u){ if(UPA&&u.y<0.002) u.y=0.002; float4 g=tAUXA.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }
float3 plateA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapA(float2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXA.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softA(float2 u){ return tAUXA.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracA(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceA(float3 C,float3 D){ float4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
float3 baseA(float4 h){ float3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }

float3 lookA(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.04,0.002,0.0,0.0), PB=float4(0.0,0.0,0.6,0.0), PC=float4(0.0,0.1,1.0,0.0), R0=float4(0.789,0.243,0.085,0.0045), R1=float4(0.667,0.64,0.105,0.0032);
  float4 h=traceA(C,D); float2 u=h.xy; float asp=uSize.x/uSize.y;
  if(R0.w>0.0){ float2 q=(u-R0.xy)*float2(IA,1.0); float w=smoothstep(R0.z,R0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*R0.w*w; }
  if(R1.w>0.0){ float2 q=(u-R1.xy)*float2(IA,1.0); float w=smoothstep(R1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*R1.w*w*w*(0.25+0.75*gu); }
  h.xy=u; float3 c=baseA(h); float4 m=mapA(u); float back=1.0-h.z;
  if(PA.w>0.0){ if(back>0.5&&m.r<0.10){ float2 ia=float2(IA,1.0); float2 v=(u-PB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
      for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*PA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+PB.xy; float ok=1.0-smoothstep(0.03,0.10,mapA(r).r); w*=ok; acc+=imA(r)*w; wt+=w; }
      float k=1.0-smoothstep(0.02,0.10,m.r); if(wt>0.02) c=mix(c,acc/wt,k*min(wt*1.6,1.0)); } }
  else if(back>0.5&&m.g>0.01){ float g=m.g*(1.0-smoothstep(0.03,0.22,geoA(u).b)); float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(PA.xy*(t0-0.5)+n*0.010)*g, b=u-(PA.xy*(t1-0.5)+n*0.010)*g; c=mix(c,mix(imA(a),imA(b),abs(2.0*t0-1.0)),step(0.01,g)); }
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)); c*=mix(1.0,mix(lamp,mix(1.0,tw,PC.w),sky*back),clamp(m.b*1.6,0.0,1.0)); }
  if(PC.x>0.0&&back>0.5&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.35+0.4*hash1(k+3.0),0.05+0.14*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(u-s)*float2(IA,1.0); float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.8; float tail=smoothstep(head-0.17,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0013,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.55,0.25,t)*PC.x; }
  if(PC.y>0.0){ float2 q=onPlane(C,D,5.0); q=float2(q.x*2.2*IA,q.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(PB.z-0.24,PB.z,u.y)*smoothstep(PB.z+0.26,PB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*PC.z,smoothstep(0.42,0.95,f)*band*PC.y*back); }
  return c; }
const float2 FB=float2(0.55,0.555); const float2 SB=float2(0.58,0.45); const float SDB=0.44; const float FGB=0.26; const float FTB=0.222; const float2 FDB=float2(0.62,0.95); const float3 CB=float3(0.47,0.7,0.3); const bool CABB=false; const bool UPB=false;
float3 imB(float2 u){ if(UPB&&u.y<0.0) return tAUXB.sample(tripSm,tile(float2(u.x,min(u.y+1.0,0.9985)),float2(0.5,0.5))).rgb; return tIMGB.sample(tripSm,mir(u)).rgb; }
float4 geoB(float2 u){ if(UPB&&u.y<0.002) u.y=0.002; float4 g=tAUXB.sample(tripSm,tile(u,float2(0.0))); g.r=mix(g.r,FQB,FLATB); return g; }
float3 plateB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.0))).rgb; }
float4 mapB(float2 u){ if(UPB&&u.y<0.0){ float l=lum(imB(u)); return float4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return tAUXB.sample(tripSm,tile(u,float2(0.0,0.5))); }
float3 softB(float2 u){ return tAUXB.sample(tripSm,tile(u,float2(0.5,0.5))).rgb; }


float4 tracB(float3 C,float3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGB)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; float4 g=geoB(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTB-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoB(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoB(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoB(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoB(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return float4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoB(onPlane(C,D,1.0/q)).g),zc); return float4(onPlane(C,D,1.0/q),0.0,q); }
float4 traceB(float3 C,float3 D){ float4 h=tracB(C,D); if(CABB) h=cabin(C,D,h); return h; }
float3 baseB(float4 h){ float3 a=imB(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoB(h.xy).b); if(o>0.0) a=mix(a,plateB(h.xy),o); } return a; }

float3 lookB(float3 C,float3 D,float2 p){
  const float4 PA=float4(0.06,0.42,0.42,0.0), PB=float4(0.605,0.322,-0.1,1.0); float4 h=traceB(C,D); float2 u=h.xy; float4 m=mapB(u); float3 c=baseB(h); float br=1.0+0.050*sin(uTime*0.55); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float zl=2.14; float2 lu=onPlane(C,D,zl); float front=step(1.0/zl,h.w); float2 v=(lu-PB.xy)*float2(IA,1.0); float2 d=normalize(PB.zw); float al=dot(v,d); float pp=abs(dot(v,float2(-d.y,d.x))); float wd=PA.x+max(al,0.0)*PA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(PA.z,PA.z*0.25,al)*(1.0-front*0.7)*step(C.z,zl);
  float smk=fbm(float2(lu.x*IA*7.0+uTime*0.03,lu.y*9.0-uTime*0.045)); c+=float3(1.0,0.97,0.92)*cone*(0.012+0.030*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float zz=1.35+k*0.45; float2 a=onPlane(C,D,zz); float2 g=float2(a.x*IA,a.y)*(13.0+k*7.0); g+=float2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); float2 id=floor(g); float2 r=hash22(id+k*53.0); float2 f=fract(g)-0.5-(r-0.5)*0.7; float sz=0.014+0.045*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3))*step(C.z+0.05,zz); }
  c+=float3(1.0,0.97,0.93)*du*cone*0.80*uGlow; return c; }
const float3 TINTA=float3(0.55,0.62,0.72); const float3 TINTB=float3(0.33,0.35,0.38); const float PUSHA=0.7; const float BACKB=0.40; const float LIFTA=0.62; const float LIFTB=0.48;

float grain(float2 p,float z){ float2 a=(p-0.5)*float2(uSize.x/uSize.y,1.0)*z; float2 b=float2x2(float2(0.82,0.57),float2(-0.57,0.82))*a, d=float2x2(float2(-0.33,0.94),float2(-0.94,-0.33))*a; return (vnoise(b*float2(260.0,520.0)+3.0)+vnoise(d*float2(610.0,330.0)+9.0)+vnoise(b.yx*930.0)+0.8*vnoise(d*140.0))/3.8-0.5; }
float3 render(float2 p,float2 fc){
  float2 sa=frame(FA,1.12), sb=frame(FB,1.12); float2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.78,1.0,uP);
  float2 qa=float2(0.612,0.668), qb=float2(0.418,0.727); float3 A=at3(qa,1.6), B=at3(qb,1.99); float3 c; float x=uP<0.5?uP/0.5:(1.0-uP)/0.5; float g=ease(x*0.94); float zo=exp(-2.35*smoothstep(0.30,1.0,x)*x); float w=smoothstep(0.74,0.95,x);
  float2 j=(p-0.5)*float2(0.030,0.022); float3 pa=(imA(qa+j)+imA(qa+j.yx*0.6)+imA(qa-j*0.7))/3.0, pb=(imB(qb+j)+imB(qb+j.yx*0.6)+imB(qb-j*0.7))/3.0; float3 pp=mix(pa,pb,smoothstep(0.44,0.56,uP));
  if(w<0.999){ if(uP<0.5){ float3 C=A*0.74*g+idle()*in0; float2 o=(see(float3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0; c=lookA(C,ray((p-0.5)*sa*zo+mix(ca+o,qa,ease(x*1.18))),p); }
    else { float3 C=B*0.74*g+idle()*in1; float2 o=(see(float3(idle().xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1; c=lookB(C,ray((p-0.5)*sb*zo+mix(cb+o,qb,ease(x*1.18))),p); } c=mix(c,pp,w); } else c=pp;
  c*=1.0+grain(p,0.55+1.1*zo)*0.11*smoothstep(0.55,0.90,x); c*=mix(1.0,0.86-0.55*dot(p-float2(0.42,0.36),p-float2(0.42,0.36)),smoothstep(0.55,0.95,x)); float3 done=finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.80,1.0,uP)));
  // 纸占满时是中性的冷灰白 #E4E6E5（和安卓一样），只留一点纸纹；照片上取来的纸色偏棕。改 tool/trip 重新生成时要一起带上
  float3 sheet=float3(0.894,0.902,0.898)*(1.0+grain(p,0.55+1.1*zo)*0.05)*(1.0-0.08*dot(p-0.5,p-0.5))*min(uExpo,1.0);
  return mix(done,sheet,w); }

};
#undef STEPS
#undef FLATA
#undef FQA
#undef FLATB
#undef FQB
fragment float4 f_trip_bored_avoid(TripV in [[stage_in]],constant TripU& u [[buffer(0)]],texture2d<float> a0 [[texture(0)]],texture2d<float> a1 [[texture(1)]],texture2d<float> a2 [[texture(2)]],texture2d<float> a3 [[texture(3)]]){
  T_trip_bored_avoid s; s.uSize=float2(u.v[0],u.v[1]); s.uTilt=float2(u.v[2],u.v[3]); s.uTime=u.v[4]; s.uP=u.v[5]; s.uClose=u.v[6]; s.uGlow=u.v[7]; s.uExpo=u.v[8];
  s.tIMGA=a0; s.tAUXA=a1; s.tIMGB=a2; s.tAUXB=a3; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
