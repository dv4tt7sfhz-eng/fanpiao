// 本我 · 会动的画面。只写这一份，gen.py 变成 Flutter（苹果/Windows/安卓的界面）、Metal（苹果换路页）、WebGL（电脑上看样子）、GLES（安卓换路页）。
// 约定：TEX(哪张, uv)；图：IMG 主图，IM2 第二张（换时段/模糊的底图），MAP 说明图（R 远近，G 会流动的地方，B 灯光和星星）
float hash1(float n){ return fract(sin(n*12.9898)*43758.5453); }
float hash2(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec2 hash22(vec2 p){ vec3 q=fract(vec3(p.x,p.y,p.x)*vec3(0.1031,0.1030,0.0973)); q+=dot(q,q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float vnoise(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
  return mix(mix(hash2(i),hash2(i+vec2(1.0,0.0)),f.x),mix(hash2(i+vec2(0.0,1.0)),hash2(i+vec2(1.0,1.0)),f.x),f.y); }
float fbm(vec2 p){ float a=0.5,s=0.0; for(int i=0;i<4;i++){ s+=a*vnoise(p); p=p*2.03+vec2(17.1,9.2); a*=0.5; } return s; }
float lum(vec3 c){ return dot(c,vec3(0.2126,0.7152,0.0722)); }
// 铺满：按主体的位置裁，留一点边给视差
vec2 cover(vec2 p,float zoom){ float sa=uSize.x/uSize.y, ia=uImg.x/uImg.y;
  vec2 s=(sa>ia?vec2(1.0,ia/sa):vec2(sa/ia,1.0))/zoom; vec2 h=s*0.5; vec2 c=clamp(uFocus,h,vec2(1.0)-h); return (p-0.5)*s+c; }
// 镜头：很慢地飘，再加上手机倾斜 / 鼠标
vec2 camera(){ return uTilt*0.016+vec2(sin(uTime*0.071)*0.0060+sin(uTime*0.043+1.3)*0.0030, cos(uTime*0.057)*0.0035); }
// 视差：近处动得多，远处动得少
vec2 parallax(vec2 uv,vec2 cam){ float d=0.35; for(int i=0;i<4;i++){ d=mix(d,TEX(MAP,clamp(uv+cam*(d-0.3),0.002,0.998)).r,0.75); } return clamp(uv+cam*(d-0.3),0.001,0.999); }
vec3 shot(vec2 uv){ vec3 a=TEX(IMG,uv).rgb; if(uMix>0.002) a=mix(a,TEX(IM2,uv).rgb,uMix); return a; }
// 收尾：曝光、暗角、往下沉进页面底色、胶片颗粒
vec3 finish(vec3 c,vec2 p,vec2 fc){
  c*=uExpo; vec2 q=p-vec2(0.5,0.45); c*=1.0-dot(q,q)*0.55;
  float f=smoothstep(uFade.x,uFade.y,p.y); c=mix(c,uInk,f*uFade.z);
  float side=smoothstep(uFade.w,1.0,p.x)*step(uFade.w,0.999); c=mix(c,uInk,side*0.82);
  float g=hash2(fc+fract(uTime)*vec2(311.7,173.3))-0.5; c+=g*0.022*(0.35+0.65*(1.0-f)); return max(c,vec3(0.0)); }
// 雪：几层远近不同的雪花
float snowAt(vec2 p,float asp,float amt){ float s=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=7.0+k*5.5; vec2 g=vec2(p.x*asp,p.y)*sc;
    g.y-=uTime*(0.55+0.16*k); g.x+=sin(uTime*0.23+k*1.7)*0.5+uTime*0.06*k; vec2 id=floor(g); vec2 r=hash22(id+k*37.0); vec2 f=fract(g)-0.5;
    vec2 o=(r-0.5)*0.62+vec2(sin(uTime*(0.5+r.x)+r.y*6.28)*0.10,0.0); float sz=(0.030+0.075*r.x*r.x)*(1.0-0.12*k); float d=length(f-o);
    s+=smoothstep(sz,sz*0.25,d)*(0.25+0.75*r.y)*step(r.x*0.6+0.12*k,amt)*(1.0-0.17*k); } return s; }
