// 由 tool/scene/gen.py 生成，改 tool/scene/*.glsl
#include <metal_stdlib>
using namespace metal;
struct SceneU { float v[48]; };
struct SceneV { float4 pos [[position]]; };
vertex SceneV scene_v(uint i [[vertex_id]]){ float2 p=float2((i<<1)&2,i&2); SceneV o; o.pos=float4(p*2.0-1.0,0.0,1.0); return o; }
struct S_air {
  float2 uSize;
  float uTime;
  float uMix;
  float2 uTilt;
  float2 uFocus;
  float2 uImg;
  float uExpo;
  float uGlow;
  float4 uFade;
  float3 uInk;
  float uPhase;
  float4 uA;
  float4 uB;
  float4 uC;
  float4 uR0;
  float4 uR1;
  float4 uR2;
  float4 uR3;
  texture2d<float> tIMG; texture2d<float> tIM2; texture2d<float> tMAP; sampler sm;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

float2 cover(float2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  float2 s=(sa>ia?float2(1.0,ia/sa):float2(sa/ia,1.0))/zoom; float2 h=s*0.5; float2 c=clamp(uFocus,h,float2(1.0)-h); return (p-0.5)*s+c; }

float2 camera(){ return uTilt*0.016+float2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }

float2 parallax(float2 uv,float2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,tMAP.sample(sm,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
float3 shot(float2 uv){ float3 a=tIMG.sample(sm,uv).rgb; if(uMix>0.002) a=mix(a,tIM2.sample(sm,uv).rgb,uMix); return a; }

float3 finish(float3 c,float2 p,float2 fc){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.97);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,float3(0.0)); }

float snowAt(float2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; float2 g=float2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; float2 id=floor(g); float2 r=hash22(id+k*37.0); float2 f=fract(g)-0.5;
    float2 o=(r-0.5)*0.62+float2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }

float3 render(float2 p,float2 fc){
  float asp=uSize.x/uSize.y; float2 uv=cover(p,1.055+0.012*sin(uTime*0.05)); float2 cam=camera(); float2 u=parallax(uv,cam);

  if(uR0.w>0.0){ float2 q=(u-uR0.xy)*float2(uImg.x/uImg.y,1.0); float w=smoothstep(uR0.z,uR0.z*0.35,length(q)); u+=float2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*uR0.w*w; }
  if(uR1.w>0.0){ float2 q=(u-uR1.xy)*float2(uImg.x/uImg.y,1.0); float w=smoothstep(uR1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=float2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*uR1.w*w*w*(0.25+0.75*gu); }
  float4 m=tMAP.sample(sm,u);
  float3 c; float trail=step(0.0001,uA.w)*step(m.r,0.10);

  if(trail>0.5){ float2 ia=float2(uImg.x/uImg.y,1.0); float2 v=(u-uB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); float3 acc=float3(0.0); float wt=0.0;
    for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*uA.w; float2 r=float2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+uB.xy;
      float ok=1.0-smoothstep(0.03,0.10,tMAP.sample(sm,clamp(r,0.002,0.998)).r); ok*=step(0.0,r.x)*step(r.x,1.0)*step(0.0,r.y); w*=ok; acc+=tIMG.sample(sm,clamp(r,0.002,0.998)).rgb*w; wt+=w; }
    float3 base=shot(u); float k=1.0-smoothstep(0.02,0.10,m.r); c=wt>0.02?mix(base,acc/max(wt,0.02),k*min(wt*1.6,1.0)):base; }
  else {

  float g=m.g; if(g>0.01){ float2 n=float2(vnoise(u*float2(5.0,9.0)+uTime*0.05),vnoise(u*float2(5.0,9.0)+40.0-uTime*0.04))-0.5; float2 dir=uA.xy; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    float2 a=u-(dir*(t0-0.5)+n*0.010)*g, b=u-(dir*(t1-0.5)+n*0.010)*g; c=mix(shot(clamp(a,0.001,0.999)),shot(clamp(b,0.001,0.999)),abs(2.0*t0-1.0)); }
  else c=shot(u);

  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*float2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)+0.035*(vnoise(float2(uTime*2.3,u.x*20.0))-0.5));
    if(uB.w>0.0){ float on=smoothstep(uB.w-0.015,uB.w+0.015,u.y); lamp*=mix(0.10,1.0,on); }
    c*=mix(1.0,mix(lamp,mix(1.0,tw,uC.w),sky),clamp(m.b*1.6,0.0,1.0)); }

  if(uC.x>0.0&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; float2 s=float2(0.15+0.6*hash1(k+3.0),0.05+0.16*hash1(k+8.0)); float2 d=normalize(float2(0.82,0.42+0.25*hash1(k))); float2 v=(p-s); v.x*=asp; float al=dot(v,d); float pe=abs(dot(v,float2(-d.y,d.x)));
    float head=t*0.95; float tail=smoothstep(head-0.20,head,al)*step(al,head); c+=float3(0.86,0.93,1.0)*tail*smoothstep(0.0016,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.62,0.30,t)*uC.x; }

  if(uC.y>0.0){ float2 q=float2(u.x*2.2*uImg.x/uImg.y,u.y*4.6); float f=fbm(q+float2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(uB.z-0.24,uB.z,u.y)*smoothstep(uB.z+0.26,uB.z,u.y); c=mix(c,float3(lum(c)*0.5+0.36)*float3(0.93,0.97,1.0)*uC.z,smoothstep(0.42,0.95,f)*band*uC.y*(1.0-m.r*0.8)); }
  if(uA.z>0.0){ float s=snowAt(p,asp,uA.z); c+=float3(0.80,0.88,1.0)*s*0.55*(0.35+lum(c)*1.2); }
  }
  return finish(c,p,fc); }

};
fragment float4 scene_air(SceneV in [[stage_in]],constant SceneU& u [[buffer(0)]],texture2d<float> a [[texture(0)]],texture2d<float> b [[texture(1)]],texture2d<float> m [[texture(2)]]){
  constexpr sampler sm(filter::linear,address::clamp_to_edge); S_air s;
  s.uSize=float2(u.v[0],u.v[1]);
  s.uTime=u.v[2];
  s.uMix=u.v[3];
  s.uTilt=float2(u.v[4],u.v[5]);
  s.uFocus=float2(u.v[6],u.v[7]);
  s.uImg=float2(u.v[8],u.v[9]);
  s.uExpo=u.v[10];
  s.uGlow=u.v[11];
  s.uFade=float4(u.v[12],u.v[13],u.v[14],u.v[15]);
  s.uInk=float3(u.v[16],u.v[17],u.v[18]);
  s.uPhase=u.v[19];
  s.uA=float4(u.v[20],u.v[21],u.v[22],u.v[23]);
  s.uB=float4(u.v[24],u.v[25],u.v[26],u.v[27]);
  s.uC=float4(u.v[28],u.v[29],u.v[30],u.v[31]);
  s.uR0=float4(u.v[32],u.v[33],u.v[34],u.v[35]);
  s.uR1=float4(u.v[36],u.v[37],u.v[38],u.v[39]);
  s.uR2=float4(u.v[40],u.v[41],u.v[42],u.v[43]);
  s.uR3=float4(u.v[44],u.v[45],u.v[46],u.v[47]);
  s.tIMG=a; s.tIM2=b; s.tMAP=m; s.sm=sm; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct S_rain {
  float2 uSize;
  float uTime;
  float uMix;
  float2 uTilt;
  float2 uFocus;
  float2 uImg;
  float uExpo;
  float uGlow;
  float4 uFade;
  float3 uInk;
  float uPhase;
  float4 uA;
  float4 uB;
  float4 uC;
  float4 uR0;
  float4 uR1;
  float4 uR2;
  float4 uR3;
  texture2d<float> tIMG; texture2d<float> tIM2; texture2d<float> tMAP; sampler sm;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

float2 cover(float2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  float2 s=(sa>ia?float2(1.0,ia/sa):float2(sa/ia,1.0))/zoom; float2 h=s*0.5; float2 c=clamp(uFocus,h,float2(1.0)-h); return (p-0.5)*s+c; }

float2 camera(){ return uTilt*0.016+float2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }

float2 parallax(float2 uv,float2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,tMAP.sample(sm,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
float3 shot(float2 uv){ float3 a=tIMG.sample(sm,uv).rgb; if(uMix>0.002) a=mix(a,tIM2.sample(sm,uv).rgb,uMix); return a; }

float3 finish(float3 c,float2 p,float2 fc){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.97);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,float3(0.0)); }

float snowAt(float2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; float2 g=float2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; float2 id=floor(g); float2 r=hash22(id+k*37.0); float2 f=fract(g)-0.5;
    float2 o=(r-0.5)*0.62+float2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }


float4 beads(float2 p,float t){ float4 o=float4(0.0); for(int i=0;i<2;i++){ float k=float(i); float sc=22.0+k*17.0; float2 g=p*sc+k*float2(3.7,8.1); float2 id=floor(g); float2 r=hash22(id+k*19.0); float life=fract(t*0.030*(0.4+r.x)+r.y); float R=(0.10+0.26*r.x*r.x)*smoothstep(0.0,0.10,life)*smoothstep(1.0,0.82,life)*step(0.36,hash2(id+7.7+k));
    float2 v=fract(g)-0.5-(r-0.5)*0.5; v.x*=1.0+0.25*(r.y-0.5); float d=length(v)/max(R,0.001); float m=smoothstep(1.0,0.86,d)*step(0.01,R); if(m>o.z) o=float4(v/max(R,0.001),m,0.0); } return o; }
float4 slide(float2 p,float t,float sc,float sd){ float A=5.0; float2 g=float2(p.x*sc,p.y*sc/A); float col=floor(g.x); float h=hash1(col*7.13+sd); g.y-=t*(0.10+0.13*h); g.y+=h*31.0; float2 id=float2(col,floor(g.y))+sd; float2 r=hash22(id); float2 f=float2(fract(g.x)-0.5,fract(g.y)); float on=step(0.34,hash2(id+3.3));
  float st=fract(t*(0.075+0.085*r.x)+r.y); float y=0.10+0.78*(st+0.055*sin(st*25.0)*(1.0-st)); float path=(r.x-0.5)*0.52; float wx=path+sin(f.y*9.0+r.y*6.28)*0.050+sin(f.y*23.0+r.x*9.0)*0.020; float wy=path+sin(y*9.0+r.y*6.28)*0.050+sin(y*23.0+r.x*9.0)*0.020;
  float grow=smoothstep(0.0,0.10,st)*smoothstep(1.0,0.90,st); float R=(0.105+0.085*r.y)*grow+0.001; float2 v=float2(f.x-wy,(f.y-y)*A); v.y*=v.y<0.0?0.74:1.0; float d=length(v)/R; float m=smoothstep(1.0,0.88,d)*on;
  float above=step(f.y,y); float age=clamp((y-f.y)/max(y,0.05),0.0,1.0); float tw=R*0.80*(1.0-0.72*age); float tr=smoothstep(tw,tw*0.45,abs(f.x-wx))*above*smoothstep(0.02,0.12,f.y)*on*(1.0-age*0.55);
  float4 o=float4(v/R,m,max(tr,m));

  float n=17.0; float by=floor(f.y*n); float br=hash1(by*3.7+col*11.0+sd); float2 b=float2(f.x-wx-(br-0.5)*0.06,(f.y-(by+0.5)/n)*A); float bR=(0.018+0.040*br)*grow*(0.4+0.6*(1.0-age)); float bm=smoothstep(1.0,0.80,length(b)/bR)*step(0.42,br)*above*on*step(0.03,y-f.y); if(bm>o.z) o=float4(b/bR,bm,o.w); return o; }
float4 glassAt(float2 p,float t){ float4 a=slide(p,t,6.2,1.0); float4 b=slide(p+float2(3.3,1.7),t*1.18,10.5,5.0); float4 o=a.z>=b.z?a:b; o.w=max(a.w,b.w); float4 s=beads(p,t); s.z*=1.0-smoothstep(0.05,0.35,o.w); if(s.z>o.z) o.xyz=s.xyz; return o; }
float3 render(float2 p,float2 fc){
  float asp=uSize.x/uSize.y; float2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); float2 cam=camera(); float2 u=parallax(uv,cam); float d=tMAP.sample(sm,u).r; float glass=(1.0-smoothstep(0.10,0.24,d))*uA.x;
  float2 q=float2(p.x*asp,p.y)*(asp>1.0?1.55:1.75); float t=uTime*0.85+40.0; float4 g=glassAt(q,t); float m=g.z*glass; float ia=uImg.x/uImg.y;

  float brth=0.80+0.20*fbm(q*1.6+float2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*glass*uA.y*brth;
  float3 sharp=tIMG.sample(sm,u).rgb; float3 soft=tIM2.sample(sm,u).rgb; float3 c=mix(sharp,soft*0.93+float3(0.013,0.017,0.021),fog);
  float b=tMAP.sample(sm,u).b*(1.0-fog*0.7); c*=1.0+b*(0.60*vnoise(u*float2(160.0,220.0)+uTime*0.8)-0.22);

  if(m>0.003){ float l=clamp(length(g.xy),0.0,1.0); float2 bend=g.xy*(0.35+0.65*l*l); float2 r=clamp(u-bend*float2(0.105/max(ia,0.75),0.140),0.003,0.997); float3 w=tIMG.sample(sm,r).rgb*1.22+tIM2.sample(sm,r).rgb*0.20; w*=1.0+tMAP.sample(sm,r).b*0.6;
    float rim=smoothstep(0.62,1.0,l); w*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); w+=float3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
    float2 hl=g.xy-float2(-0.32,-0.42); w+=float3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,w,m); }

  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=float3(0.50,0.60,0.78)*fl*0.085*glass*smoothstep(0.55,0.05,u.y);
  return finish(c,p,fc); }

};
fragment float4 scene_rain(SceneV in [[stage_in]],constant SceneU& u [[buffer(0)]],texture2d<float> a [[texture(0)]],texture2d<float> b [[texture(1)]],texture2d<float> m [[texture(2)]]){
  constexpr sampler sm(filter::linear,address::clamp_to_edge); S_rain s;
  s.uSize=float2(u.v[0],u.v[1]);
  s.uTime=u.v[2];
  s.uMix=u.v[3];
  s.uTilt=float2(u.v[4],u.v[5]);
  s.uFocus=float2(u.v[6],u.v[7]);
  s.uImg=float2(u.v[8],u.v[9]);
  s.uExpo=u.v[10];
  s.uGlow=u.v[11];
  s.uFade=float4(u.v[12],u.v[13],u.v[14],u.v[15]);
  s.uInk=float3(u.v[16],u.v[17],u.v[18]);
  s.uPhase=u.v[19];
  s.uA=float4(u.v[20],u.v[21],u.v[22],u.v[23]);
  s.uB=float4(u.v[24],u.v[25],u.v[26],u.v[27]);
  s.uC=float4(u.v[28],u.v[29],u.v[30],u.v[31]);
  s.uR0=float4(u.v[32],u.v[33],u.v[34],u.v[35]);
  s.uR1=float4(u.v[36],u.v[37],u.v[38],u.v[39]);
  s.uR2=float4(u.v[40],u.v[41],u.v[42],u.v[43]);
  s.uR3=float4(u.v[44],u.v[45],u.v[46],u.v[47]);
  s.tIMG=a; s.tIM2=b; s.tMAP=m; s.sm=sm; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct S_water {
  float2 uSize;
  float uTime;
  float uMix;
  float2 uTilt;
  float2 uFocus;
  float2 uImg;
  float uExpo;
  float uGlow;
  float4 uFade;
  float3 uInk;
  float uPhase;
  float4 uA;
  float4 uB;
  float4 uC;
  float4 uR0;
  float4 uR1;
  float4 uR2;
  float4 uR3;
  texture2d<float> tIMG; texture2d<float> tIM2; texture2d<float> tMAP; sampler sm;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

float2 cover(float2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  float2 s=(sa>ia?float2(1.0,ia/sa):float2(sa/ia,1.0))/zoom; float2 h=s*0.5; float2 c=clamp(uFocus,h,float2(1.0)-h); return (p-0.5)*s+c; }

float2 camera(){ return uTilt*0.016+float2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }

float2 parallax(float2 uv,float2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,tMAP.sample(sm,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
float3 shot(float2 uv){ float3 a=tIMG.sample(sm,uv).rgb; if(uMix>0.002) a=mix(a,tIM2.sample(sm,uv).rgb,uMix); return a; }

float3 finish(float3 c,float2 p,float2 fc){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.97);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,float3(0.0)); }

float snowAt(float2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; float2 g=float2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; float2 id=floor(g); float2 r=hash22(id+k*37.0); float2 f=fract(g)-0.5;
    float2 o=(r-0.5)*0.62+float2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }

float ring(float2 v,float4 r,float asp,float tilt){ if(r.z<0.0) return 0.0; float2 d=v-float2(r.x*asp,r.y); d.y*=tilt; float l=length(d); float R=r.z*0.24; float w=0.040+r.z*0.030; float e=exp(-pow((l-R)/w,2.0)); float f=128.0/(1.0+r.z*0.10); return sin((l-R)*f)*e*r.w*0.30/(1.0+r.z*0.80)*smoothstep(0.0,0.03,l+0.01); }
float hgt(float2 v,float asp){ float tilt=1.9; float h=ring(v,uR0,asp,tilt)+ring(v,uR1,asp,tilt)+ring(v,uR2,asp,tilt)+ring(v,uR3,asp,tilt); float2 q=v*float2(7.0,19.0); h+=(vnoise(q+uTime*float2(0.22,0.35))+vnoise(q*1.9-uTime*float2(0.27,0.19))-1.0)*0.055; return h; }
float3 render(float2 p,float2 fc){
  float asp=uSize.x/uSize.y; float2 uv=cover(p,1.05); uv+=camera()*float2(0.5,0.35); float2 v=float2(p.x*asp,p.y); float shore=smoothstep(uA.x-0.02,uA.x+0.05,uv.y);
  float2 e=float2(0.004,0.0); float h=hgt(v,asp); float2 n=float2(hgt(v+e,asp)-h,hgt(v+e.yx,asp)-h)/e.x; n*=shore;
  float2 k=float2(0.0013,0.0026)*float2(uSize.y/uSize.x>1.0?1.0:0.6,1.0); float2 r=clamp(uv+n*k,0.002,0.998); float3 c=tIMG.sample(sm,r).rgb;

  float2 mo=uB.xy; float2 dm=(uv-mo)*float2(uImg.x/uImg.y,1.0); float near=exp(-dot(dm,dm)*9.0); float s=clamp(-n.y*0.050+n.x*0.014,0.0,1.2); c+=float3(0.62,0.71,0.80)*s*s*(0.040+0.20*near)*uB.z;
  c*=1.0+0.10*near*uGlow;

  if(uMix>0.0){ float2 d=v-float2(uR0.x*asp,uR0.y); d.y*=mix(1.9,1.0,smoothstep(0.2,0.9,uMix)); float l=length(d)+ (vnoise(v*6.0+uTime*0.3)-0.5)*0.03; float R=uMix*(1.35+asp*0.6); float in1=smoothstep(R,R-0.10,l); float2 r2=clamp(cover(p,1.055)+n*k*2.2*(1.0-uMix),0.002,0.998);
    float3 b=tIM2.sample(sm,r2).rgb; c=mix(c,b,in1); float edge=exp(-pow((l-R+0.03)/0.035,2.0))*(1.0-smoothstep(0.75,1.0,uMix)); c+=float3(0.55,0.66,0.78)*edge*0.16; }
  return finish(c,p,fc); }

};
fragment float4 scene_water(SceneV in [[stage_in]],constant SceneU& u [[buffer(0)]],texture2d<float> a [[texture(0)]],texture2d<float> b [[texture(1)]],texture2d<float> m [[texture(2)]]){
  constexpr sampler sm(filter::linear,address::clamp_to_edge); S_water s;
  s.uSize=float2(u.v[0],u.v[1]);
  s.uTime=u.v[2];
  s.uMix=u.v[3];
  s.uTilt=float2(u.v[4],u.v[5]);
  s.uFocus=float2(u.v[6],u.v[7]);
  s.uImg=float2(u.v[8],u.v[9]);
  s.uExpo=u.v[10];
  s.uGlow=u.v[11];
  s.uFade=float4(u.v[12],u.v[13],u.v[14],u.v[15]);
  s.uInk=float3(u.v[16],u.v[17],u.v[18]);
  s.uPhase=u.v[19];
  s.uA=float4(u.v[20],u.v[21],u.v[22],u.v[23]);
  s.uB=float4(u.v[24],u.v[25],u.v[26],u.v[27]);
  s.uC=float4(u.v[28],u.v[29],u.v[30],u.v[31]);
  s.uR0=float4(u.v[32],u.v[33],u.v[34],u.v[35]);
  s.uR1=float4(u.v[36],u.v[37],u.v[38],u.v[39]);
  s.uR2=float4(u.v[40],u.v[41],u.v[42],u.v[43]);
  s.uR3=float4(u.v[44],u.v[45],u.v[46],u.v[47]);
  s.tIMG=a; s.tIM2=b; s.tMAP=m; s.sm=sm; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct S_sea {
  float2 uSize;
  float uTime;
  float uMix;
  float2 uTilt;
  float2 uFocus;
  float2 uImg;
  float uExpo;
  float uGlow;
  float4 uFade;
  float3 uInk;
  float uPhase;
  float4 uA;
  float4 uB;
  float4 uC;
  float4 uR0;
  float4 uR1;
  float4 uR2;
  float4 uR3;
  texture2d<float> tIMG; texture2d<float> tIM2; texture2d<float> tMAP; sampler sm;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

float2 cover(float2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  float2 s=(sa>ia?float2(1.0,ia/sa):float2(sa/ia,1.0))/zoom; float2 h=s*0.5; float2 c=clamp(uFocus,h,float2(1.0)-h); return (p-0.5)*s+c; }

float2 camera(){ return uTilt*0.016+float2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }

float2 parallax(float2 uv,float2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,tMAP.sample(sm,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
float3 shot(float2 uv){ float3 a=tIMG.sample(sm,uv).rgb; if(uMix>0.002) a=mix(a,tIM2.sample(sm,uv).rgb,uMix); return a; }

float3 finish(float3 c,float2 p,float2 fc){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.97);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,float3(0.0)); }

float snowAt(float2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; float2 g=float2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; float2 id=floor(g); float2 r=hash22(id+k*37.0); float2 f=fract(g)-0.5;
    float2 o=(r-0.5)*0.62+float2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }

float3 render(float2 p,float2 fc){
  float asp=uSize.x/uSize.y; float ia=uImg.x/uImg.y; float2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); float2 cam=camera(); float2 u=parallax(uv,cam); float4 m=tMAP.sample(sm,u); float g=m.g;
  float pe=clamp((u.y-uA.x)/max(1.0-uA.x,0.05),0.0,1.0); float2 f=float2(u.x*ia*(15.0-9.0*pe),u.y*(64.0-40.0*pe)); float t=uTime;
  float2 w=float2(vnoise(f+float2(t*0.35,-t*0.55))+vnoise(f*2.1+float2(-t*0.42,-t*0.38))-1.0,vnoise(f*1.3+float2(9.0,-t*0.62))-0.5); float sw=sin(u.x*ia*5.0+t*0.45+vnoise(float2(u.x*3.0,t*0.1))*4.0);
  float3 c; float2 o=(w*float2(0.0075,0.0060)+float2(0.0,sw*0.0042))*(0.35+pe)*g; 

  if(uA.z>0.0){ float face=g*smoothstep(0.72,0.40,u.y); float ph=fract(t*0.11); float2 fl=float2(-0.020,0.026)*uA.z; float2 a=u+o+fl*(ph-0.5)*face, b=u+o+fl*(fract(ph+0.5)-0.5)*face; float lift=(uPhase-0.4)*0.050*smoothstep(0.80,0.40,u.y)*smoothstep(0.05,0.34,u.y); a.y+=lift; b.y+=lift;
    c=mix(tIMG.sample(sm,clamp(a,0.001,0.999)).rgb,tIMG.sample(sm,clamp(b,0.001,0.999)).rgb,abs(2.0*ph-1.0)); float sp=smoothstep(0.55,0.9,fbm(float2(u.x*ia*9.0-t*0.5,u.y*14.0+t*0.25)))*m.b; c+=float3(0.75,0.80,0.84)*sp*0.20; }
  else {
  c=tIMG.sample(sm,clamp(u+o,0.001,0.999)).rgb;

  float2 L=uB.xy; float2 v=(u-L)*float2(ia,1.0); float th=t*uB.z; float cx=cos(th),sz=sin(th); float fogn=0.55+0.75*fbm(float2(v.x*3.2-t*0.05,v.y*5.0+t*0.02)); float beam=0.0;
  for(int i=0;i<2;i++){ float s=i==0?1.0:-1.0; float2 d=normalize(float2(cx*s,0.055*sz*s+0.012)); float al=dot(v,d); float pp=dot(v,float2(-d.y,d.x)); float wd=0.006+max(al,0.0)*(0.050+0.10*max(sz*s,0.0)); beam+=exp(-pp*pp/(wd*wd))*step(0.0,al)*smoothstep(0.0,0.03,al)/(1.0+al*3.4)*abs(cx)*(0.60+0.55*max(sz*s,0.0)); }
  float tower=smoothstep(0.10,0.18,m.r)*smoothstep(L.y-0.02,L.y+0.02,u.y); c+=float3(0.80,0.90,1.0)*beam*fogn*0.42*uGlow*(1.0-tower*0.85);
  float face=pow(max(sz,0.0),10.0); float r2=dot(v,v); c+=float3(0.86,0.93,1.0)*(exp(-r2*900.0)*(0.35+1.2*face)+exp(-r2*22.0)*(0.05+0.26*face))*uGlow*fogn;

  float gl=exp(-pow(v.x-cx*0.35,2.0)*7.0)*g*pow(vnoise(f*float2(1.5,2.6)+t*0.6),3.0)*pe; c+=float3(0.66,0.76,0.86)*gl*(0.10+0.42*max(sz,0.0))*uGlow;
  float mist=fbm(float2(u.x*ia*2.4+t*0.030,u.y*5.5))*smoothstep(uA.x-0.26,uA.x-0.02,u.y)*smoothstep(uA.x+0.13,uA.x-0.02,u.y); c+=float3(0.32,0.37,0.42)*mist*0.20*(1.0-smoothstep(0.10,0.3,m.r)*0.7);
  }
  return finish(c,p,fc); }

};
fragment float4 scene_sea(SceneV in [[stage_in]],constant SceneU& u [[buffer(0)]],texture2d<float> a [[texture(0)]],texture2d<float> b [[texture(1)]],texture2d<float> m [[texture(2)]]){
  constexpr sampler sm(filter::linear,address::clamp_to_edge); S_sea s;
  s.uSize=float2(u.v[0],u.v[1]);
  s.uTime=u.v[2];
  s.uMix=u.v[3];
  s.uTilt=float2(u.v[4],u.v[5]);
  s.uFocus=float2(u.v[6],u.v[7]);
  s.uImg=float2(u.v[8],u.v[9]);
  s.uExpo=u.v[10];
  s.uGlow=u.v[11];
  s.uFade=float4(u.v[12],u.v[13],u.v[14],u.v[15]);
  s.uInk=float3(u.v[16],u.v[17],u.v[18]);
  s.uPhase=u.v[19];
  s.uA=float4(u.v[20],u.v[21],u.v[22],u.v[23]);
  s.uB=float4(u.v[24],u.v[25],u.v[26],u.v[27]);
  s.uC=float4(u.v[28],u.v[29],u.v[30],u.v[31]);
  s.uR0=float4(u.v[32],u.v[33],u.v[34],u.v[35]);
  s.uR1=float4(u.v[36],u.v[37],u.v[38],u.v[39]);
  s.uR2=float4(u.v[40],u.v[41],u.v[42],u.v[43]);
  s.uR3=float4(u.v[44],u.v[45],u.v[46],u.v[47]);
  s.tIMG=a; s.tIM2=b; s.tMAP=m; s.sm=sm; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
struct S_lamp {
  float2 uSize;
  float uTime;
  float uMix;
  float2 uTilt;
  float2 uFocus;
  float2 uImg;
  float uExpo;
  float uGlow;
  float4 uFade;
  float3 uInk;
  float uPhase;
  float4 uA;
  float4 uB;
  float4 uC;
  float4 uR0;
  float4 uR1;
  float4 uR2;
  float4 uR3;
  texture2d<float> tIMG; texture2d<float> tIM2; texture2d<float> tMAP; sampler sm;


float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float2 hash22(float2 p){ float3 q=fract(float3(p.x,p.y,p.x)*float3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(float2 p){ float2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+float2(1.0,0.0)),f.x),mix(hash2(i+float2(0.0,1.0)),hash2(i+float2(1.0,1.0)),f.x),f.y); }
float fbm(float2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+float2(17.1,9.2); a*=0.5; } return s; }
float lum(float3 c){ return dot(c,float3(0.2126,0.7152,0.0722)); }

float2 cover(float2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  float2 s=(sa>ia?float2(1.0,ia/sa):float2(sa/ia,1.0))/zoom; float2 h=s*0.5; float2 c=clamp(uFocus,h,float2(1.0)-h); return (p-0.5)*s+c; }

float2 camera(){ return uTilt*0.016+float2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }

float2 parallax(float2 uv,float2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,tMAP.sample(sm,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
float3 shot(float2 uv){ float3 a=tIMG.sample(sm,uv).rgb; if(uMix>0.002) a=mix(a,tIM2.sample(sm,uv).rgb,uMix); return a; }

float3 finish(float3 c,float2 p,float2 fc){
  c*=uExpo; float2 q=p-float2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.97);
  float g=hash2(fc+fract(uTime)*float2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,float3(0.0)); }

float snowAt(float2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; float2 g=float2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; float2 id=floor(g); float2 r=hash22(id+k*37.0); float2 f=fract(g)-0.5;
    float2 o=(r-0.5)*0.62+float2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }

float3 render(float2 p,float2 fc){
  float asp=uSize.x/uSize.y; float ia=uImg.x/uImg.y; float2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); float2 cam=camera(); float2 u=parallax(uv,cam); float4 m=tMAP.sample(sm,u); float3 c=tIMG.sample(sm,u).rgb;
  float br=1.0+0.050*sin(uTime*0.55)+0.018*(vnoise(float2(uTime*1.9,2.0))-0.5); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float2 L=uB.xy; float2 v=(u-L)*float2(ia,1.0); float2 d=normalize(uB.zw); float al=dot(v,d); float pp=abs(dot(v,float2(-d.y,d.x))); float wd=uA.x+max(al,0.0)*uA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(uA.z,uA.z*0.25,al)*(1.0-m.r*0.4);
  float sm=fbm(float2(u.x*ia*7.0+uTime*0.03,u.y*9.0-uTime*0.045)); c+=float3(1.0,0.965,0.90)*cone*(0.020+0.045*sm)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=15.0+k*9.0; float2 g=float2(u.x*ia,u.y)*sc; g+=float2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); float2 id=floor(g); float2 r=hash22(id+k*53.0); float2 f=fract(g)-0.5-(r-0.5)*0.7-float2(sin(uTime*0.4+r.x*6.3),cos(uTime*0.33+r.y*6.3))*0.09; float sz=0.016+0.050*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3)); }
  c+=float3(1.0,0.97,0.92)*du*cone*0.85*uGlow; 

  return finish(c,p,fc); }

};
fragment float4 scene_lamp(SceneV in [[stage_in]],constant SceneU& u [[buffer(0)]],texture2d<float> a [[texture(0)]],texture2d<float> b [[texture(1)]],texture2d<float> m [[texture(2)]]){
  constexpr sampler sm(filter::linear,address::clamp_to_edge); S_lamp s;
  s.uSize=float2(u.v[0],u.v[1]);
  s.uTime=u.v[2];
  s.uMix=u.v[3];
  s.uTilt=float2(u.v[4],u.v[5]);
  s.uFocus=float2(u.v[6],u.v[7]);
  s.uImg=float2(u.v[8],u.v[9]);
  s.uExpo=u.v[10];
  s.uGlow=u.v[11];
  s.uFade=float4(u.v[12],u.v[13],u.v[14],u.v[15]);
  s.uInk=float3(u.v[16],u.v[17],u.v[18]);
  s.uPhase=u.v[19];
  s.uA=float4(u.v[20],u.v[21],u.v[22],u.v[23]);
  s.uB=float4(u.v[24],u.v[25],u.v[26],u.v[27]);
  s.uC=float4(u.v[28],u.v[29],u.v[30],u.v[31]);
  s.uR0=float4(u.v[32],u.v[33],u.v[34],u.v[35]);
  s.uR1=float4(u.v[36],u.v[37],u.v[38],u.v[39]);
  s.uR2=float4(u.v[40],u.v[41],u.v[42],u.v[43]);
  s.uR3=float4(u.v[44],u.v[45],u.v[46],u.v[47]);
  s.tIMG=a; s.tIM2=b; s.tMAP=m; s.sm=sm; float2 fc=in.pos.xy; return float4(s.render(fc/s.uSize,fc),1.0); }
