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
vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; vec2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam); float d=TEX(MAP,u).r; float glass=(1.0-smoothstep(0.10,0.24,d))*uA.x;
  vec2 q=vec2(p.x*asp,p.y)*(asp>1.0?1.55:1.75); float t=uTime*0.85+40.0; vec4 g=glassAt(q,t); float m=g.z*glass; float ia=uImg.x/uImg.y;
  // 玻璃上有哈气：水痕里是清楚的
  float brth=0.80+0.20*fbm(q*1.6+vec2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*glass*uA.y*brth;
  vec3 sharp=TEX(IMG,u).rgb; vec3 soft=TEX(IM2,u).rgb; vec3 c=mix(sharp,soft*0.93+vec3(0.013,0.017,0.021),fog);
  float b=TEX(MAP,u).b*(1.0-fog*0.7); c*=1.0+b*(0.60*vnoise(u*vec2(160.0,220.0)+uTime*0.8)-0.22);
  // 水珠：越靠边折得越厉害，里面的天和地是倒的
  if(m>0.003){ float l=clamp(length(g.xy),0.0,1.0); vec2 bend=g.xy*(0.35+0.65*l*l); vec2 r=clamp(u-bend*vec2(0.105/max(ia,0.75),0.140),0.003,0.997); vec3 w=TEX(IMG,r).rgb*1.22+TEX(IM2,r).rgb*0.20; w*=1.0+TEX(MAP,r).b*0.6;
    float rim=smoothstep(0.62,1.0,l); w*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); w+=vec3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
    vec2 hl=g.xy-vec2(-0.32,-0.42); w+=vec3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,w,m); }
  // 远处偶尔一下闪电，很淡
  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=vec3(0.50,0.60,0.78)*fl*0.085*glass*smoothstep(0.55,0.05,u.y);
  return finish(c,p,fc); }
