#version 300 es
precision highp float;precision highp int;precision highp sampler2D;
uniform vec2 uSize,uTilt;uniform float uTime,uP,uClose,uGlow,uExpo;
uniform sampler2D IMGA,AUXA,IMGB;
#define TEX(t,u) textureLod(t,u,0.0)
// 本我 · 会动的画面。只写这一份，gen.py 变成 Flutter（苹果/Windows/安卓的界面）、Metal（苹果换路页）、WebGL（电脑上看样子）、GLES（安卓换路页）。
// 约定：TEX(哪张, uv)；图：IMG 主图，IM2 第二张（换时段/模糊的底图），MAP 说明图（R 远近，G 会流动的地方，B 灯光和星星）
float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec2 hash22(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*vec3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+vec2(1.0,0.0)),f.x),mix(hash2(i+vec2(0.0,1.0)),hash2(i+vec2(1.0,1.0)),f.x),f.y); }
float fbm(vec2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+vec2(17.1,9.2); a*=0.5; } return s; }
float lum(vec3 c){ return dot(c,vec3(0.2126,0.7152,0.0722)); }
// 本我 · 一镜到底。每个地方是两层立体模型（前景 + 后面补出来的景），每个像素朝它打一条光线，镜头可以真的走进去。
const float ZN=0.045; const float K=0.93; const float IA=0.75;
vec2 mir(vec2 u){ u=abs(u); return 1.0-abs(1.0-u); }
vec2 tile(vec2 u,vec2 o){ return clamp(mir(u),vec2(0.0012,0.0009),vec2(0.9988,0.9991))*0.5+o; }
float QD(float d){ return ZN+(1.0-ZN)*d; }
vec3 at3(vec2 u,float z){ return vec3((u-0.5)*vec2(IA*K,K)*z,z); }          // 图上一点、远近 → 空间里的位置
vec2 see(vec3 C,vec3 X){ return (X.xy-C.xy)/((X.z-C.z)*vec2(IA*K,K))+0.5; }  // 从 C 看过去，它在取景框的哪
vec2 frame(vec2 f,float zoom){ float sa=uSize.x/uSize.y; return (sa>IA?vec2(1.0,IA/sa):vec2(sa/IA,1.0))/zoom; }
vec2 center(vec2 f,vec2 s){ vec2 h=s*0.5; return clamp(f,h,vec2(1.0)-h); }
vec3 ray(vec2 u){ return vec3((u-0.5)*vec2(IA*K,K),1.0); }
vec2 onPlane(vec3 C,vec3 D,float z){ return (C.xy+D.xy*(z-C.z))/(z*vec2(IA*K,K))+0.5; }
float ease(float x){ x=clamp(x,0.0,1.0); return x*x*x*(x*(x*6.0-15.0)+10.0); }
// 站着不动的时候，镜头也在很慢地绕着主体走
vec3 idle(){ return vec3(0.075*sin(uTime*0.19)+0.03*sin(uTime*0.11+2.0)+uTilt.x*0.11,0.026*sin(uTime*0.15+1.0)+uTilt.y*0.055,0.045*sin(uTime*0.12)); }
const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 

vec4 wall(vec3 C,vec3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return vec4(9.0); return vec4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
const vec2 FA=vec2(0.72,0.45); const vec2 SA=vec2(0.77,0.5); const float SDA=0.41; const vec3 LAMPAT=vec3(0.789,0.503,0.399024); const vec4 WINR=vec4(0.7422,0.8046,0.4832,0.5298); const vec4 WINL=vec4(0.6872,0.731,0.4836,0.5284);
// 光球飞进小屋：先是夜里的湖，光球从水里升起来，越飞越小，落进窗里，变成那盏灯。盖在「现在」这个画面上面，返回的第四个数是盖住多少。
// uP 走了多少（0 到 1）：前三成半吸气，光球慢慢胀大；后面呼气，它飞出去。先收掉湖，小屋再从黑里亮起来。
// 光球停在哪和小屋的窗在哪都按这一帧的镜头算
float lampLi(float x){ return pow(max(x,0.0),2.2); }
vec3 lampShow(float c){ c=c<0.55?c:0.55+0.45*(1.0-exp(-(c-0.55)/0.45)); float g=pow(max(c,0.0),0.4545); return g*mix(vec3(0.945,0.985,1.05),vec3(1.0),smoothstep(0.0,0.6,g)); }
vec2 lampNz(vec2 p){ return vec2(vnoise(p),vnoise(p+vec2(61.0,37.0)))-0.5; }
vec4 render4(vec2 p,vec2 fc){
  vec2 s=frame(FA,1.12), c0=center(FA,s); vec3 S=at3(SA,1.0/QD(SDA)), C=idle(); vec2 cc=c0+see(vec3(C.xy,0.0),S)-SA; vec2 win=(see(C,at3(LAMPAT.xy,1.0/QD(LAMPAT.z)))-cc)/s+0.5;
  float W=uSize.x, H=uSize.y, in0=smoothstep(0.0,0.35,uP), f=ease((uP-0.33)/0.57), r0=min(W*0.30,H*0.17)*(1.0+0.075*in0), r1=H*0.0048/s.y*0.86; vec2 a=vec2(W*0.5,H*0.40), b=win*uSize;
  vec2 P=mix(a,b,f)-vec2(0.0,H*0.075*sin(3.14159*f)); float r=r0*pow(r1/r0,f), br=0.86+0.12*in0;
  vec2 q=(fc-P)/r; float d=length(q), px=1.5/r, L=1.0-smoothstep(0.36,0.56,uP), cov=1.0-smoothstep(0.47,0.74,uP); vec3 c=vec3(0.0);
  if(L>0.001){ // 湖跟着往后退
    vec2 u=q; float y=u.y-0.775, wet=smoothstep(0.0,0.10,y);
    if(y>0.0){ vec2 v=vec2(u.x/(y+0.30)*2.6,log(y+0.10)*9.0); vec2 n=lampNz(v+vec2(uTime*0.10,-uTime*0.62))+0.6*lampNz(v*2.1+vec2(-uTime*0.16,-uTime*0.95)); u+=wet*vec2(0.085,0.055)*n*min(y,2.4)*1.2; u.y=max(u.y,0.79); }
    float k=r/min(W,H*0.55), fe=mix(0.24,0.05,smoothstep(0.7,1.0,r*3.22/W)), n1=smoothstep(0.13,0.23,k), n2=smoothstep(0.022,0.045,k);
    vec2 t1=(vec2(467.6,558.6)+u*290.8)/vec2(941.0,1672.0), t2=(vec2(469.9,350.6)+u*77.5)/vec2(941.0,1672.0), t3=(vec2(767.8,331.2)+u*24.5)/vec2(1536.0,1024.0);
    float m1=n1*smoothstep(0.0,fe,t1.x)*smoothstep(1.0,1.0-fe,t1.x)*smoothstep(0.0,0.06,t1.y)*smoothstep(1.0,0.88,t1.y), m2=n2*smoothstep(0.0,0.10,t2.x)*smoothstep(1.0,0.90,t2.x)*smoothstep(0.0,0.05,t2.y)*smoothstep(1.0,0.86,t2.y);
    float g=lampLi(TEX(IMGB,clamp(t3,vec2(0.002),vec2(0.998))).r)*(1.0-0.5*n1);
    g=mix(g,lampLi(TEX(AUXA,clamp(t2,vec2(0.002),vec2(0.998))).r)*(1.0-n1*0.55),m2); g=mix(g,lampLi(TEX(IMGA,clamp(t1,vec2(0.002),vec2(0.998))).r),m1);
    float ball=smoothstep(1.0,1.0-px*2.0,d)*step(y,0.0), z=sqrt(1.0-min(d*d,1.0)); g=mix(g,pow(g,1.5)*1.12*(0.84+0.22*z),ball); g+=(1.0-ball)*0.045*exp(-max(d-1.0,0.0)*4.0)*(1.0-wet*0.5);
    c=lampShow(g*br)*L; }
  // 离开水面以后是一整颗；飞到窗口时化进窗里的光
  float z=sqrt(1.0-min(d*d,1.0)), up=smoothstep(0.32,0.46,uP), gone=1.0-smoothstep(0.90,1.0,uP), m=smoothstep(1.0,1.0-px*2.0,d)*up*gone; vec3 o=lampShow((0.60+0.42*z)*br);
  c=mix(c,o,m); float al=mix(cov,1.0,m); float hal=(0.20*exp(-max(d-1.0,0.0)*1.5)+0.07*exp(-max(d-1.0,0.0)*0.33))*up*gone*(1.0-m)*(1.0-L);
  // 光球进屋以前，窗里是黑的；它一到，灯亮起来，往外晕一下
  float off=(1.0-smoothstep(0.87,0.97,uP))*(1.0-m); if(cov<0.999&&off>0.001){ vec3 D=ray((p-0.5)*s+cc); vec2 e=vec2(1.2/W,1.2/H)*s;
    vec2 u=wall(C,D,WRA,WRB).xy; float w1=smoothstep(WINR.x-e.x,WINR.x+e.x,u.x)*smoothstep(WINR.y+e.x,WINR.y-e.x,u.x)*smoothstep(WINR.z-e.y,WINR.z+e.y,u.y)*smoothstep(WINR.w+e.y,WINR.w-e.y,u.y);
    u=wall(C,D,WLA,WLB).xy; float w2=smoothstep(WINL.x-e.x,WINL.x+e.x,u.x)*smoothstep(WINL.y+e.x,WINL.y-e.x,u.x)*smoothstep(WINL.z-e.y,WINL.z+e.y,u.y)*smoothstep(WINL.w+e.y,WINL.w-e.y,u.y);
    float w=max(w1*0.88,w2*0.42)*off; c+=vec3(0.030,0.040,0.052)*(1.0-al)*w; al=1.0-(1.0-al)*(1.0-w); }
  float on=smoothstep(0.87,0.94,uP)*(1.0-smoothstep(0.93,1.0,uP)); hal+=on*0.34*exp(-length(fc-b)/(H*0.030/s.y));
  c+=vec3(0.95,0.985,1.04)*hal; float seen=smoothstep(0.0,1.0,uExpo); return vec4(c*seen,mix(1.0,al,seen)); }

uniform float uH;out vec4 o;void main(){vec2 fc=vec2(gl_FragCoord.x,uH-gl_FragCoord.y);o=render4(fc/uSize,fc);}
