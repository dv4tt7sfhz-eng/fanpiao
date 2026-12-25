#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;
// 灯球：四块钛板围着一颗乳白的玻璃灯，或者它浮在夜里的湖上。画面都是照片，灯按亮度加起来，板面真的会陷、会歪。
uniform vec2 uSize;
uniform float uTime;
uniform float uBlur;  // 镜头擦过去时板面虚掉多少
uniform vec4 uLight;  // 左灯 右灯 灯球 横着放
uniform vec4 uBall;   // 球心 半径 湖面出来多少
uniform vec4 uLook;   // 视角 亮度 字后面压暗
uniform vec4 uMid;    // 四块的中心 说话声 颗粒大小
uniform vec4 uFit;    // 半宽 半高 放大 板面还剩多少
uniform vec4 uA0; uniform vec4 uB0; uniform vec2 uC0; // 每块：屏幕上的点倒推回板面（B.z 是陷下去多少）；这块多亮
uniform vec4 uA1; uniform vec4 uB1; uniform vec2 uC1;
uniform vec4 uA2; uniform vec4 uB2; uniform vec2 uC2;
uniform vec4 uA3; uniform vec4 uB3; uniform vec2 uC3;
uniform vec4 uLive;   // 在想的时候里面流多少 涟漪走到哪 涟漪多大
uniform sampler2D tDial;  // 三种灯各一张，放在红绿蓝里
uniform sampler2D tSheet; // 板面上的光，没有边
uniform sampler2D tMask;  // 虚的外形 板面 外形
uniform sampler2D tLake;  // 近的湖、远的湖
uniform sampler2D tWide;
uniform sampler2D tNoise;
out vec4 fragColor;
#ifdef SKIA_GRAPHICS_BACKEND
#define TX(t,u) texture(t,u)
#else
#define TX(t,u) textureLod(t,u,0.0)
#endif

float li(float x){ return pow(max(x,0.0),2.2); }
vec3 li3(vec3 x){ return pow(max(x,vec3(0.0)),vec3(2.2)); }
float h1(vec2 p){ vec3 q=fract(vec3(p.xyx)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec4 noise(vec2 p){ return TX(tNoise,(mod(p,128.0)+1.0)/130.0); }
vec2 nz(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); vec2 q=i+f+0.5; return vec2(noise(q).b,noise(q+vec2(61.0,37.0)).b)-0.5; }
vec3 show(float c,vec2 fc){ c=c<0.55?c:0.55+0.45*(1.0-exp(-(c-0.55)/0.45)); float g=pow(max(c,0.0),0.4545); vec3 t=g*mix(vec3(0.945,0.985,1.05),vec3(1.0),smoothstep(0.0,0.6,g)); return t+(h1(fc+fract(uTime)*61.0)-0.5)*0.010; }

// 夜里的湖：三张照片按灯球对齐，近的盖在远的上面；水面以下慢慢晃。看不见的那几张、那几层就不取
float lake(vec2 p,float d,float px){
  float y=p.y-0.775,wet=smoothstep(0.0,0.10,y),crest=0.0; vec2 q=p;
  if(y>0.0){ vec2 u=vec2(p.x/(y+0.30)*2.6,log(y+0.10)*9.0); vec2 n=nz(u+vec2(uTime*0.10,-uTime*0.62))+0.6*nz(u*2.1+vec2(-uTime*0.16,-uTime*0.95)); float e=length(vec2(p.x,y*2.6)); float ring=sin(e*13.0-uTime*7.0)*exp(-e*0.7)*uMid.z;
    // 回答出来那一下：一圈涟漪从球边走出去
    if(uLive.z>0.004){ float k=(e+0.5*n.x-uLive.y)/0.42; crest=exp(-k*k)*uLive.z; ring+=crest*sin((e-uLive.y)*8.0)*2.2; }
    q+=wet*(vec2(0.085,0.055)*n*min(y,2.4)*1.2+vec2(0.02,0.035)*ring); q.y=max(q.y,0.79); }
  float s=uBall.z/min(uSize.x,uSize.y*0.55),fe=mix(0.24,0.05,smoothstep(0.7,1.0,uBall.z*3.22/uSize.x)); // 近的那张盖不满屏幕时，边上化得宽一点
  vec2 t1=(vec2(467.6,558.6)+q*290.8)/vec2(941.0,1672.0),t2=(vec2(469.9,350.6)+q*77.5)/vec2(941.0,1672.0),t3=(vec2(767.8,331.2)+q*24.5)/vec2(1536.0,1024.0);
  t3=1.0-abs(1.0-abs(t3)); // 宽的那张也有到头的时候：照镜子接着往下，不然最后一行会拖成竖条
  float n1=smoothstep(0.13,0.23,s),n2=smoothstep(0.022,0.045,s);
  float m1=n1*smoothstep(0.0,fe,t1.x)*smoothstep(1.0,1.0-fe,t1.x)*smoothstep(0.0,0.06,t1.y)*smoothstep(1.0,0.88,t1.y);
  float m2=n2*smoothstep(0.0,0.10,t2.x)*smoothstep(1.0,0.90,t2.x)*smoothstep(0.0,0.05,t2.y)*smoothstep(1.0,0.86,t2.y);
  float g=0.0;
  if(m1<0.999){
    if(m2<0.999) g=li(TX(tWide,clamp(t3,0.002,0.998)).r)*(1.0-0.5*n1);
    if(m2>0.001) g=mix(g,li(TX(tLake,clamp(t2,0.002,0.998)).g)*(1.0-n1*0.55)*(1.0-n1*0.75*smoothstep(0.55,0.92,t1.y)),m2);
  }
  if(m1>0.001) g=mix(g,li(TX(tLake,clamp(t1,0.002,0.998)).r),m1);
  float fy=(p.y-0.62)/0.22,fog=exp(-fy*fy)*smoothstep(1.0,1.12,d); if(fog>0.004) g*=1.0+fog*1.1*(nz(vec2(p.x*1.3+uTime*0.05,p.y*2.0+uTime*0.02)).x+0.1);
  float ball=smoothstep(1.0,1.0-px*2.0,d)*step(y,0.0);
  if(ball>0.0){ float z=sqrt(1.0-min(d*d,1.0)),in1=1.0+0.10*nz(p*2.0+uTime*0.13).x;
    // 在想：里面有一团光很慢地流
    if(uLive.x>0.004){ vec2 a=nz(p*1.1+vec2(uTime*0.05,-uTime*0.07)); in1+=uLive.x*0.95*nz(p*1.35+a*1.7+vec2(-uTime*0.06,uTime*0.09)).x*(0.35+0.65*z); }
    g=mix(g,pow(g,1.5)*1.12*(0.84+0.22*z)*in1,ball); }
  g+=(1.0-ball)*0.045*exp(-max(d-1.0,0.0)*4.0)*(1.0-wet*0.5);
  float far=smoothstep(1.0,1.95,p.y)*smoothstep(2.6,1.4,abs(p.x)-0.6);
  if(wet>0.0) g=g*(1.0+0.10*wet*nz(vec2(p.x*2.0,y*6.0-uTime*0.8)).y+crest*0.9);
  return g*uLight.z*mix(uLook.z,mix(uLook.z,1.0,0.75),ball)*(1.0-uLook.w*0.80*far)+crest*wet*0.026*exp(-abs(p.x)*0.25);
}

vec2 dial(vec2 p){ return p/vec2(1024.0,1536.0); }
// 横着放的时候，同一张照片转个方向用
vec3 lights(vec2 u){ if(uLight.w<0.5) return TX(tDial,dial(vec2(511.0,766.0)+u*2.6458)).rgb; vec3 a=TX(tDial,dial(vec2(511.0,766.0)+u.yx*2.6458)).rgb; float b=TX(tDial,dial(vec2(511.0,767.0+2.0*smoothstep(150.0,240.0,abs(u.x)))+vec2(u.y,-u.x)*2.6458)).r; return vec3(a.r,b,a.b); }
vec3 sheet(vec2 u){ if(uLight.w<0.5) return TX(tSheet,dial(vec2(511.0,766.0)+u*2.6458)).rgb; vec3 a=TX(tSheet,dial(vec2(511.0,766.0)+u.yx*2.6458)).rgb; float b=TX(tSheet,dial(vec2(511.0,766.0)+vec2(u.y,-u.x)*2.6458)).r; return vec3(a.r,b,a.b); }

// 槽底和灯球
float lamp(vec2 p,float d,float px,vec2 fc){
  float c=uLight.z*0.05*exp(-max(d-1.0,0.0)*6.0)*(0.92+0.16*h1(floor(fc*0.8)));
  if(d<1.02){ float r=1.0-min(d*d,1.0); vec2 k=r*uLook.xy,a=p+k*0.16,b=p-k*0.22,w=nz(p*1.6+vec2(uTime*0.11,-uTime*0.07))*0.10*r;
    vec3 e=TX(tDial,dial(vec2(511.0,765.0)+a*329.0)).rgb; float g=(uLight.x*li(e.r)+uLight.y*li(e.g))*1.5;
    g+=uLight.z*1.04*pow(li(TX(tDial,dial(vec2(510.7,765.0)+(b+w)*330.5)).b),1.75)*(0.80+0.24*sqrt(r))*(1.0+0.16*nz(p*2.3+uTime*0.13).x);
    c=mix(c,g,smoothstep(1.002,1.002-px*1.6,d)); }
  return c;
}

// 两头不变，中间那段平滑地拉长或缩短
float span(float x){ x=clamp(x,0.0,1.0); return x<0.2?3.125*x*x:(x<0.8?1.25*(x-0.1):1.0-3.125*(1.0-x)*(1.0-x)); }
float far(float v,float p,float q,float m,float E){ return v+(m-E)*span((v-p)/max(E-(m-q)-p,0.5)); }

void main(){
  vec2 fc=FlutterFragCoord().xy,p=(fc-uBall.xy)/uBall.z; float d=length(p),px=1.5/uBall.z,W=uBall.w,al=0.0,s=0.0,leak=0.0;
  // 先算板：板盖严的地方，后面的灯和湖就不用算
  if(uFit.w>0.004){
    vec2 e=fc-uMid.xy,sg=vec2(e.x<0.0?-1.0:1.0,e.y<0.0?-1.0:1.0); vec4 A,B; vec2 C;
    if(sg.y<0.0){ if(sg.x<0.0){ A=uA0; B=uB0; C=uC0; } else { A=uA1; B=uB1; C=uC1; } } else { if(sg.x<0.0){ A=uA2; B=uB2; C=uC2; } else { A=uA3; B=uB3; C=uC3; } }
    float w=C.x*e.x+B.w*e.y+1.0; vec2 q=vec2(A.x*e.x+A.y*e.y+A.z,A.w*e.x+B.x*e.y+B.y)/w,a=abs(q)/uFit.z,E=uFit.xy/uFit.z,h=uLight.w<0.5?vec2(0.0,1.0):vec2(1.0,0.0);
    if(w>0.05&&q.x*sg.x>0.0&&q.y*sg.y>0.0&&a.x<E.x+14.0&&a.y<E.y+14.0){
      // 倒推到照片上：长的那边在 150 到 240 之间拉，短的那边在 143 到 147 之间拉
      vec2 u=vec2(h.x>0.5?far(a.x,150.0,240.0,275.0,E.x):far(a.x,143.0,147.0,179.0,E.x),h.y>0.5?far(a.y,150.0,240.0,275.0,E.y):far(a.y,143.0,147.0,179.0,E.y))*sg;
      vec2 mu=dial(vec2(511.0,766.0)+(uLight.w<0.5?u:u.yx)*2.6458); vec3 m=TX(tMask,clamp(mu,0.001,0.999)).rgb; al=mix(m.r,m.b,uBlur)*uFit.w;
      if(mu.x<0.0||mu.x>1.0||mu.y<0.0||mu.y>1.0){ al=0.0; m=vec3(0.0); }
      // 板陷下去：灯从它四周的缝里漏出来，离灯越远越淡，到旁边那块之前就没了
      vec2 mid=clamp(abs(e)/(uFit.z*6.0),0.0,1.0); leak=clamp(B.z,0.0,1.2)*uLight.z*0.42*m.b*(1.0-m.r)*exp(-max(d-1.0,0.0)*1.9)*mid.x*mid.y*uFit.w;
      if(al>0.004){ float in1=mix(m.g,1.0,uBlur*0.9); vec2 L=mix(vec2(179.0),vec2(275.0),h),f=mix(a,100.0+(a-100.0)*(L-100.0)/max(E-100.0,vec2(1.0)),step(100.0,a))*sg;
        // 板面中间只用一张、边上那一线才两张都取
        vec3 t=li3(in1>0.996?sheet(f):(in1<0.004?lights(u):mix(lights(u),sheet(f),in1))); vec4 g=noise(q*uMid.w); vec2 n=g.rg*2.0-1.0; float sp=smoothstep(0.90,1.0,g.b),gr=m.g*(1.0-uBlur); vec2 to=normalize(-q);
        s=uLight.x*t.r*(1.0+gr*(0.17*(-n.x-n.y)+sp*0.55))+uLight.y*t.g*(1.0+gr*(0.17*(n.x-n.y)+sp*0.55))+uLight.z*C.y*t.b*(1.0+gr*(0.22*dot(n,to)+sp*0.7)); }
    }
  }
  vec3 o=vec3(0.0);
  if(al<0.996){ float c=0.0; if(W<0.999) c=lamp(p,d,px,fc); if(W>0.001) c=mix(c,lake(p,d,px),W); o=show(c+leak*smoothstep(0.98,1.02,d),fc); }
  if(al>0.004) o=mix(o,show(s,fc),al);
  fragColor=vec4(o,1.0);
}
