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


vec4 beads(vec2 p,float t){ vec4 o=vec4(0.0); for(int i=0;i<2;i++){ float k=float(i); float sc=22.0+k*17.0; vec2 g=p*sc+k*vec2(3.7,8.1); vec2 id=floor(g); vec2 r=hash22(id+k*19.0); float life=fract(t*0.030*(0.4+r.x)+r.y); float R=(0.10+0.26*r.x*r.x)*smoothstep(0.0,0.10,life)*smoothstep(1.0,0.82,life)*step(0.36,hash2(id+7.7+k));
    vec2 v=fract(g)-0.5-(r-0.5)*0.5; v.x*=1.0+0.25*(r.y-0.5); float d=length(v)/max(R,0.001); float m=smoothstep(1.0,0.86,d)*step(0.01,R); if(m>o.z) o=vec4(v/max(R,0.001),m,0.0); } return o; }
vec4 slide(vec2 p,float t,float sc,float sd){ float A=5.0; vec2 g=vec2(p.x*sc,p.y*sc/A); float col=floor(g.x); float h=hash1(col*7.13+sd); g.y-=t*(0.10+0.13*h); g.y+=h*31.0; vec2 id=vec2(col,floor(g.y))+sd; vec2 r=hash22(id); vec2 f=vec2(fract(g.x)-0.5,fract(g.y)); float on=step(0.34,hash2(id+3.3));
  float st=fract(t*(0.075+0.085*r.x)+r.y); float y=0.10+0.78*(st+0.055*sin(st*25.0)*(1.0-st)); float path=(r.x-0.5)*0.52; float wx=path+sin(f.y*9.0+r.y*6.28)*0.050+sin(f.y*23.0+r.x*9.0)*0.020; float wy=path+sin(y*9.0+r.y*6.28)*0.050+sin(y*23.0+r.x*9.0)*0.020;
  float grow=smoothstep(0.0,0.10,st)*smoothstep(1.0,0.90,st); float R=(0.105+0.085*r.y)*grow+0.001; vec2 v=vec2(f.x-wy,(f.y-y)*A); v.y*=v.y<0.0?0.74:1.0; float d=length(v)/R; float m=smoothstep(1.0,0.88,d)*on;
  float above=step(f.y,y); float age=clamp((y-f.y)/max(y,0.05),0.0,1.0); float tw=R*0.80*(1.0-0.72*age); float tr=smoothstep(tw,tw*0.45,abs(f.x-wx))*above*smoothstep(0.02,0.12,f.y)*on*(1.0-age*0.55);
  vec4 o=vec4(v/R,m,max(tr,m));

  float n=17.0; float by=floor(f.y*n); float br=hash1(by*3.7+col*11.0+sd); vec2 b=vec2(f.x-wx-(br-0.5)*0.06,(f.y-(by+0.5)/n)*A); float bR=(0.018+0.040*br)*grow*(0.4+0.6*(1.0-age)); float bm=smoothstep(1.0,0.80,length(b)/bR)*step(0.42,br)*above*on*step(0.03,y-f.y); if(bm>o.z) o=vec4(b/bR,bm,o.w); return o; }
vec4 glassAt(vec2 p,float t){ vec4 a=slide(p,t,6.2,1.0); vec4 b=slide(p+vec2(3.3,1.7),t*1.18,10.5,5.0); vec4 o=a.z>=b.z?a:b; o.w=max(a.w,b.w); vec4 s=beads(p,t); s.z*=1.0-smoothstep(0.05,0.35,o.w); if(s.z>o.z) o.xyz=s.xyz; return o; }
vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; vec2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam); float d=texture(tMAP,u).r; float glass=(1.0-smoothstep(0.10,0.24,d))*uA.x;
  vec2 q=vec2(p.x*asp,p.y)*(asp>1.0?1.55:1.75); float t=uTime*0.85+40.0; vec4 g=glassAt(q,t); float m=g.z*glass; float ia=uImg.x/uImg.y;

  float brth=0.80+0.20*fbm(q*1.6+vec2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*glass*uA.y*brth;
  vec3 sharp=texture(tIMG,u).rgb; vec3 soft=texture(tIM2,u).rgb; vec3 c=mix(sharp,soft*0.93+vec3(0.013,0.017,0.021),fog);
  float b=texture(tMAP,u).b*(1.0-fog*0.7); c*=1.0+b*(0.60*vnoise(u*vec2(160.0,220.0)+uTime*0.8)-0.22);

  if(m>0.003){ float l=clamp(length(g.xy),0.0,1.0); vec2 bend=g.xy*(0.35+0.65*l*l); vec2 r=clamp(u-bend*vec2(0.105/max(ia,0.75),0.140),0.003,0.997); vec3 w=texture(tIMG,r).rgb*1.22+texture(tIM2,r).rgb*0.20; w*=1.0+texture(tMAP,r).b*0.6;
    float rim=smoothstep(0.62,1.0,l); w*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); w+=vec3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
    vec2 hl=g.xy-vec2(-0.32,-0.42); w+=vec3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,w,m); }

  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=vec3(0.50,0.60,0.78)*fl*0.085*glass*smoothstep(0.55,0.05,u.y);
  return finish(c,p,fc); }

void main(){ vec2 fc=FlutterFragCoord().xy; vec3 c=render(fc/uSize,fc); fragColor=vec4(c+(dot(uSize,vec2(1.0))+uTime+uMix+dot(uTilt,vec2(1.0))+dot(uFocus,vec2(1.0))+dot(uImg,vec2(1.0))+uExpo+uGlow+dot(uFade,vec4(1.0))+dot(uInk,vec3(1.0))+uPhase+dot(uA,vec4(1.0))+dot(uB,vec4(1.0))+dot(uC,vec4(1.0))+dot(uR0,vec4(1.0))+dot(uR1,vec4(1.0))+dot(uR2,vec4(1.0))+dot(uR3,vec4(1.0)))*1.0e-9,1.0); }
