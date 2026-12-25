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
const float ZN=0.045; const float K=0.62; const float IA=1.777778;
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
const float CX=0.2338; const float CD=0.566; const float CS=-0.671; const float CE=0.3099; const float LX=0.207; const float LD=0.54; const float LS=0.963; const float TL=0.5035; const float TC=0.5; const float TS=0.3072; const float CF=0.607; 
float cabTop(float x){ return x<CX?mix(TL,TC,(x-LX)/(CX-LX)):TC+(x-CX)*TS; }
vec4 wall(vec3 C,vec3 D,float a,float b){ float al=0.5+D.x/(IA*K), be=(C.x-D.x*C.z)/(IA*K); float q=(a+b*al)/(1.0-b*be); if(q<=0.0||q*C.z>0.996) return vec4(9.0); return vec4(onPlane(C,D,1.0/q),1.0,q); }
const float WRA=0.045+0.955*(CD-CX*CS); const float WRB=0.955*CS; const float WLA=0.045+0.955*(LD-LX*LS); const float WLB=0.955*LS;
vec4 cabin(vec3 C,vec3 D,vec4 h){ vec4 r=wall(C,D,WRA,WRB); if(r.x>CX&&r.x<CE&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; r=wall(C,D,WLA,WLB); if(r.x>LX&&r.x<=CX+0.0005&&r.y>cabTop(r.x)&&r.y<CF&&r.w>h.w) h=r; return h; }
// 雨打在玻璃上：小水珠停着，大水珠一顿一顿往下滑，后面拖一道擦干净的痕；每颗水珠都是一片小透镜，里面是倒过来的外面
// 返回 xy 透镜方向（水珠里的位置，-1..1），z 在不在水珠里，w 擦干净的痕
vec4 beads(vec2 p,float t){ vec4 o=vec4(0.0); for(int i=0;i<2;i++){ float k=float(i); float sc=22.0+k*17.0; vec2 g=p*sc+k*vec2(3.7,8.1); vec2 id=floor(g); vec2 r=hash22(id+k*19.0); float life=fract(t*0.030*(0.4+r.x)+r.y); float R=(0.10+0.26*r.x*r.x)*smoothstep(0.0,0.10,life)*smoothstep(1.0,0.82,life)*step(0.36,hash2(id+7.7+k));
    vec2 v=fract(g)-0.5-(r-0.5)*0.5; v.x*=1.0+0.25*(r.y-0.5); float d=length(v)/max(R,0.001); float m=smoothstep(1.0,0.86,d)*step(0.01,R); if(m>o.z) o=vec4(v/max(R,0.001),m,0.0); } return o; }
vec4 slide(vec2 p,float t,float sc,float sd){ float A=5.0; vec2 g=vec2(p.x*sc,p.y*sc/A); float col=floor(g.x); float h=hash1(col*7.13+sd); g.y-=t*(0.10+0.13*h); g.y+=h*31.0; vec2 id=vec2(col,floor(g.y))+sd; vec2 r=hash22(id); vec2 f=vec2(fract(g.x)-0.5,fract(g.y)); float on=step(0.34,hash2(id+3.3));
  float st=fract(t*(0.075+0.085*r.x)+r.y); float y=0.10+0.78*(st+0.055*sin(st*25.0)*(1.0-st)); float path=(r.x-0.5)*0.52; float wx=path+sin(f.y*9.0+r.y*6.28)*0.050+sin(f.y*23.0+r.x*9.0)*0.020; float wy=path+sin(y*9.0+r.y*6.28)*0.050+sin(y*23.0+r.x*9.0)*0.020;
  float grow=smoothstep(0.0,0.10,st)*smoothstep(1.0,0.90,st); float R=(0.105+0.085*r.y)*grow+0.001; vec2 v=vec2(f.x-wy,(f.y-y)*A); v.y*=v.y<0.0?0.74:1.0; float d=length(v)/R; float m=smoothstep(1.0,0.88,d)*on;
  float above=step(f.y,y); float age=clamp((y-f.y)/max(y,0.05),0.0,1.0); float tw=R*0.80*(1.0-0.72*age); float tr=smoothstep(tw,tw*0.45,abs(f.x-wx))*above*smoothstep(0.02,0.12,f.y)*on*(1.0-age*0.55);
  vec4 o=vec4(v/R,m,max(tr,m));
  // 痕里留下的小珠子
  float n=17.0; float by=floor(f.y*n); float br=hash1(by*3.7+col*11.0+sd); vec2 b=vec2(f.x-wx-(br-0.5)*0.06,(f.y-(by+0.5)/n)*A); float bR=(0.018+0.040*br)*grow*(0.4+0.6*(1.0-age)); float bm=smoothstep(1.0,0.80,length(b)/bR)*step(0.42,br)*above*on*step(0.03,y-f.y); if(bm>o.z) o=vec4(b/bR,bm,o.w); return o; }
vec4 glassAt(vec2 p,float t){ vec4 a=slide(p,t,6.2,1.0); vec4 b=slide(p+vec2(3.3,1.7),t*1.18,10.5,5.0); vec4 o=a.z>=b.z?a:b; o.w=max(a.w,b.w); vec4 s=beads(p,t); s.z*=1.0-smoothstep(0.05,0.35,o.w); if(s.z>o.z) o.xyz=s.xyz; return o; }
#define FLATA 0.0
#define FQA 0.0
const vec2 FA=vec2(0.5,0.5); const vec2 SA=vec2(0.5,0.42); const float SDA=0.10; const float FGA=0.30; const float FTA=0.82; const vec2 FDA=vec2(0.72,1.1); const vec3 CA=vec3(0.42,0.46,0.17); const bool CABA=false; const bool UPA=false;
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
// 雨窗：玻璃是空间里真的一块板，镜头能凑近、能穿过去
vec3 lookA(vec3 C,vec3 D,vec2 p){
  vec4 h=traceA(C,D); vec2 u=h.xy; vec3 c=baseA(h); vec4 m=mapA(u); float zg=2.45; float open=smoothstep(0.0,0.25,zg-C.z);
  if(h.z<0.5&&open>0.0){ vec2 gu=onPlane(C,D,zg); vec2 q=(gu-vec2(0.19,0.0))*vec2(IA,1.0)*1.75; float t=uTime*0.85+40.0; vec4 g=glassAt(q,t); float w=g.z*open;
    float brth=0.80+0.20*fbm(q*1.6+vec2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*0.72*brth*open; c=mix(c,softA(u)*0.93+vec3(0.013,0.017,0.021),fog);
    c*=1.0+m.b*(1.0-fog*0.7)*(0.60*vnoise(u*vec2(160.0,220.0)+uTime*0.8)-0.22);
    if(w>0.003){ float l=clamp(length(g.xy),0.0,1.0); vec2 bend=g.xy*(0.35+0.65*l*l); vec2 r=u-bend*vec2(0.140,0.140); vec3 a=imA(r)*1.22+softA(r)*0.20; a*=1.0+mapA(r).b*0.6; float rim=smoothstep(0.62,1.0,l); a*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); a+=vec3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
      vec2 hl=g.xy-vec2(-0.32,-0.42); a+=vec3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,a,w); } }
  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=vec3(0.50,0.60,0.78)*fl*0.085*(1.0-h.z)*smoothstep(0.55,0.05,u.y);
  return c; }
// 停在一个地方：慢慢绕着主体走；uClose 是走近（开始做事的时候）
vec3 render(vec2 p,vec2 fc){
  vec2 s=frame(FA,1.12); vec2 c0=center(FA,s); vec3 S=at3(SA,1.0/QD(SDA)); vec3 C=idle(); float k=ease(uClose); vec3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; vec2 c=c0+(see(C,S)-SA)*-0.0; c+=see(vec3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  vec3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }

uniform float uH;out vec4 o;void main(){vec2 fc=vec2(gl_FragCoord.x,uH-gl_FragCoord.y);o=vec4(render(fc/uSize,fc),1.0);}
