#version 300 es
precision highp float;precision highp int;precision highp sampler2D;
uniform vec2 uSize,uTilt;uniform float uTime,uP,uClose,uGlow,uExpo;
uniform sampler2D IMGA,AUXA,IMGB,AUXB;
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
#define FLATA smoothstep(0.1,0.3,uP)
#define FQA 0.60733
#define FLATB (1.0-smoothstep(0.66,0.9,uP))
#define FQB 0.47907
const vec2 FA=vec2(0.58,0.555); const vec2 SA=vec2(0.56,0.68); const float SDA=0.60; const float FGA=0.17; const float FTA=0.231; const vec2 FDA=vec2(0.6,0.92); const vec3 CA=vec3(0.56,0.665,0.42); const bool CABA=false; const bool UPA=false;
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
// 天空和云：云在流，星星在闪，窗里的灯在呼吸；星轨绕着北极星转
vec3 lookA(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(0.04,0.002,0.0,0.0), PB=vec4(0.0,0.0,0.6,0.0), PC=vec4(0.0,0.1,1.0,0.0), R0=vec4(0.789,0.243,0.085,0.0045), R1=vec4(0.667,0.64,0.105,0.0032);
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
const vec2 FB=vec2(0.55,0.555); const vec2 SB=vec2(0.58,0.45); const float SDB=0.44; const float FGB=0.26; const float FTB=0.222; const vec2 FDB=vec2(0.62,0.95); const vec3 CB=vec3(0.47,0.7,0.3); const bool CABB=false; const bool UPB=false;
vec3 imB(vec2 u){ if(UPB&&u.y<0.0) return TEX(AUXB,tile(vec2(u.x,min(u.y+1.0,0.9985)),vec2(0.5,0.5))).rgb; return TEX(IMGB,mir(u)).rgb; }   // 抬头看到的那截天
vec4 geoB(vec2 u){ if(UPB&&u.y<0.002) u.y=0.002; vec4 g=TEX(AUXB,tile(u,vec2(0.0))); g.r=mix(g.r,FQB,FLATB); return g; }   // 凑得很近时，主体压成一块平的，边才不会碎
vec3 plateB(vec2 u){ return TEX(AUXB,tile(u,vec2(0.5,0.0))).rgb; }
vec4 mapB(vec2 u){ if(UPB&&u.y<0.0){ float l=lum(imB(u)); return vec4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return TEX(AUXB,tile(u,vec2(0.0,0.5))); }
vec3 softB(vec2 u){ return TEX(AUXB,tile(u,vec2(0.5,0.5))).rgb; }
// xy 打中的位置，z 哪一层（1 前景 0 背景），w 视差（1/距离）
// 先一步步找前景：从前面穿进去才算打中；从侧面绕到东西背后的，算没打中，去看后面那层
vec4 tracB(vec3 C,vec3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FGB)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; vec4 g=geoB(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FTB-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));   // 只看天的那些像素不用找
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geoB(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geoB(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geoB(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geoB(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return vec4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geoB(onPlane(C,D,1.0/q)).g),zc); return vec4(onPlane(C,D,1.0/q),0.0,q); }
vec4 traceB(vec3 C,vec3 D){ vec4 h=tracB(C,D); if(CABB) h=cabin(C,D,h); return h; }
vec3 baseB(vec4 h){ vec3 a=imB(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geoB(h.xy).b); if(o>0.0) a=mix(a,plateB(h.xy),o); } return a; }
// 台灯：光柱在灯那个远近，灰尘分三层飘在空中，镜头一动就前后错开
vec3 lookB(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(0.06,0.42,0.42,0.0), PB=vec4(0.605,0.322,-0.1,1.0); vec4 h=traceB(C,D); vec2 u=h.xy; vec4 m=mapB(u); vec3 c=baseB(h); float br=1.0+0.050*sin(uTime*0.55); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float zl=2.14; vec2 lu=onPlane(C,D,zl); float front=step(1.0/zl,h.w); vec2 v=(lu-PB.xy)*vec2(IA,1.0); vec2 d=normalize(PB.zw); float al=dot(v,d); float pp=abs(dot(v,vec2(-d.y,d.x))); float wd=PA.x+max(al,0.0)*PA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(PA.z,PA.z*0.25,al)*(1.0-front*0.7)*step(C.z,zl);
  float smk=fbm(vec2(lu.x*IA*7.0+uTime*0.03,lu.y*9.0-uTime*0.045)); c+=vec3(1.0,0.97,0.92)*cone*(0.012+0.030*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float zz=1.35+k*0.45; vec2 a=onPlane(C,D,zz); vec2 g=vec2(a.x*IA,a.y)*(13.0+k*7.0); g+=vec2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); vec2 id=floor(g); vec2 r=hash22(id+k*53.0); vec2 f=fract(g)-0.5-(r-0.5)*0.7; float sz=0.014+0.045*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3))*step(C.z+0.05,zz); }
  c+=vec3(1.0,0.97,0.93)*du*cone*0.80*uGlow; return c; }
const vec3 TINTA=vec3(0.55,0.62,0.72); const vec3 TINTB=vec3(0.33,0.35,0.38); const float PUSHA=0.7; const float BACKB=0.40; const float LIFTA=0.62; const float LIFTB=0.48;
// 书页变成桌上的纸：镜头一直推到白页占满（先走近，再推镜头）；拉开，已经是台灯下。纸的颜色直接从两张照片上取，接得上
float grain(vec2 p,float z){ vec2 a=(p-0.5)*vec2(uSize.x/uSize.y,1.0)*z; vec2 b=mat2(vec2(0.82,0.57),vec2(-0.57,0.82))*a, d=mat2(vec2(-0.33,0.94),vec2(-0.94,-0.33))*a; return (vnoise(b*vec2(260.0,520.0)+3.0)+vnoise(d*vec2(610.0,330.0)+9.0)+vnoise(b.yx*930.0)+0.8*vnoise(d*140.0))/3.8-0.5; }
vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.78,1.0,uP);
  vec2 qa=vec2(0.612,0.668), qb=vec2(0.418,0.727); vec3 A=at3(qa,1.6), B=at3(qb,1.99); vec3 c; float x=uP<0.5?uP/0.5:(1.0-uP)/0.5; float g=ease(x*0.94); float zo=exp(-2.35*smoothstep(0.30,1.0,x)*x); float w=smoothstep(0.74,0.95,x);
  vec2 j=(p-0.5)*vec2(0.030,0.022); vec3 pa=(imA(qa+j)+imA(qa+j.yx*0.6)+imA(qa-j*0.7))/3.0, pb=(imB(qb+j)+imB(qb+j.yx*0.6)+imB(qb-j*0.7))/3.0; vec3 pp=mix(pa,pb,smoothstep(0.44,0.56,uP));
  if(w<0.999){ if(uP<0.5){ vec3 C=A*0.74*g+idle()*in0; vec2 o=(see(vec3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0; c=lookA(C,ray((p-0.5)*sa*zo+mix(ca+o,qa,ease(x*1.18))),p); }
    else { vec3 C=B*0.74*g+idle()*in1; vec2 o=(see(vec3(idle().xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1; c=lookB(C,ray((p-0.5)*sb*zo+mix(cb+o,qb,ease(x*1.18))),p); } c=mix(c,pp,w); } else c=pp;
  c*=1.0+grain(p,0.55+1.1*zo)*0.11*smoothstep(0.55,0.90,x); c*=mix(1.0,0.86-0.55*dot(p-vec2(0.42,0.36),p-vec2(0.42,0.36)),smoothstep(0.55,0.95,x)); vec3 done=finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.80,1.0,uP)));
  // 纸占满时是中性的冷灰白，只留一点纸纹；照片上取来的纸色偏棕
  vec3 sheet=vec3(0.894,0.902,0.898)*(1.0+grain(p,0.55+1.1*zo)*0.05)*(1.0-0.08*dot(p-0.5,p-0.5))*min(uExpo,1.0);
  return mix(done,sheet,w); }

uniform float uH;out vec4 o;void main(){vec2 fc=vec2(gl_FragCoord.x,uH-gl_FragCoord.y);o=vec4(render(fc/uSize,fc),1.0);}
