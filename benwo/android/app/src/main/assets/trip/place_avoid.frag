#version 300 es
precision highp float;precision highp int;precision highp sampler2D;
uniform vec2 uSize,uTilt;uniform float uTime,uP,uClose,uGlow,uExpo;
uniform sampler2D IMGA,AUXA;
#define TEX(t,u) textureLod(t,u,0.0)
const vec3 INK=vec3(0.043,0.047,0.055);
#define STEPS 24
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
vec3 finish(vec3 c,vec2 p,vec2 fc,vec2 fd,float amt){
  c*=uExpo; vec2 q=p-vec2(0.5,0.45); c*=1.0-dot(q,q)*0.55; float f=smoothstep(fd.x,fd.y,p.y)*amt; c=mix(c,INK,f);
  float g=hash2(fc+fract(uTime)*vec2(311.7,173.3))-0.5; c+=g*0.020*(1.0-0.7*f); return max(c,vec3(0.0)); }
// 小屋的两面墙：真的平面（竖着的墙，视差只跟左右有关），放多大都是直的。CX 墙角 CD 角的远近 CS 右墙斜率 CE 右边 / LX 左边 LD 远近 LS 斜率
const float CX=0.734; const float CD=0.424; const float CS=-0.4541; const float CE=0.919; const float LX=0.6774; const float LD=0.378; const float LS=0.8099; const float TL=0.4545; const float TC=0.4542; const float TS=0.1492; const float CF=0.5575; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
vec4 wall(vec3 C,vec3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return vec4(9.0); return vec4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
vec4 cabin(vec3 C,vec3 D,vec4 h){ vec4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
#define FLATA 0.0
#define FQA 0.0
const vec2 FA=vec2(0.55,0.555); const vec2 SA=vec2(0.58,0.45); const float SDA=0.44; const float FGA=0.26; const float FTA=0.222; const vec2 FDA=vec2(0.62,0.95); const vec3 CA=vec3(0.47,0.7,0.3); const bool CABA=false; const bool UPA=false;
vec3 imA(vec2 u){ if(UPA&&u.y<0.0) return TEX(AUXA,tile(vec2(u.x,min(u.y+1.0,0.9985)),vec2(0.5,0.5))).rgb; return TEX(IMGA,mir(u)).rgb; }   // 抬头看到的那截天
vec4 geoA(vec2 u){ if(UPA&&u.y<0.002) u.y=0.002; vec4 g=TEX(AUXA,tile(u,vec2(0.0))); g.r=mix(g.r,FQA,FLATA); return g; }   // 凑得很近时，主体压成一块平的，边才不会碎
vec3 plateA(vec2 u){ return TEX(AUXA,tile(u,vec2(0.5,0.0))).rgb; }
vec4 mapA(vec2 u){ if(UPA&&u.y<0.0){ float l=lum(imA(u)); return vec4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return TEX(AUXA,tile(u,vec2(0.0,0.5))); }
vec3 softA(vec2 u){ return TEX(AUXA,tile(u,vec2(0.5,0.5))).rgb; }
// xy 打中的位置，z 哪一层（1 前景 0 背景），w 视差（1/距离）
// 先一步步找前景：从前面穿进去才算打中；从侧面绕到东西背后的，算没打中，去看后面那层
vec4 tracA(vec3 C,vec3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGA)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; vec4 g=geoA(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTA-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));   // 只看天的那些像素不用找
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoA(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoA(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoA(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoA(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return vec4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoA(onPlane(C,D,1.0/q)).g),zc); return vec4(onPlane(C,D,1.0/q),0.0,q); }
vec4 traceA(vec3 C,vec3 D){ vec4 h=tracA(C,D); if(CABA) h=cabin(C,D,h); return h; }
vec3 baseA(vec4 h){ vec3 a=imA(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoA(h.xy).b); if(o>0.0) a=mix(a,plateA(h.xy),o); } return a; }
// 台灯：光柱在灯那个远近，灰尘分三层飘在空中，镜头一动就前后错开
vec3 lookA(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(0.06,0.42,0.42,0.0), PB=vec4(0.605,0.322,-0.1,1.0); vec4 h=traceA(C,D); vec2 u=h.xy; vec4 m=mapA(u); vec3 c=baseA(h); float br=1.0+0.050*sin(uTime*0.55); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float zl=2.14; vec2 lu=onPlane(C,D,zl); float front=step(1.0/zl,h.w); vec2 v=(lu-PB.xy)*vec2(IA,1.0); vec2 d=normalize(PB.zw); float al=dot(v,d); float pp=abs(dot(v,vec2(-d.y,d.x))); float wd=PA.x+max(al,0.0)*PA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(PA.z,PA.z*0.25,al)*(1.0-front*0.7)*step(C.z,zl);
  float smk=fbm(vec2(lu.x*IA*7.0+uTime*0.03,lu.y*9.0-uTime*0.045)); c+=vec3(1.0,0.97,0.92)*cone*(0.012+0.030*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float zz=1.35+k*0.45; vec2 a=onPlane(C,D,zz); vec2 g=vec2(a.x*IA,a.y)*(13.0+k*7.0); g+=vec2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); vec2 id=floor(g); vec2 r=hash22(id+k*53.0); vec2 f=fract(g)-0.5-(r-0.5)*0.7; float sz=0.014+0.045*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3))*step(C.z+0.05,zz); }
  c+=vec3(1.0,0.97,0.93)*du*cone*0.80*uGlow; return c; }
// 停在一个地方：慢慢绕着主体走；uClose 是走近（开始做事的时候）
vec3 render(vec2 p,vec2 fc){
  vec2 s=frame(FA,1.12); vec2 c0=center(FA,s); vec3 S=at3(SA,1.0/QD(SDA)); vec3 C=idle(); float k=ease(uClose); vec3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; vec2 c=c0+(see(C,S)-SA)*-0.0; c+=see(vec3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  vec3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }

uniform float uH;out vec4 o;void main(){vec2 fc=vec2(gl_FragCoord.x,uH-gl_FragCoord.y);o=vec4(render(fc/uSize,fc),1.0);}
