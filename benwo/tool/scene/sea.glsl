// 海：近处的浪大、远处的浪小；灯塔的光一圈一圈扫过雾；大浪慢慢涨起来又退下去
vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; float ia=uImg.x/uImg.y; vec2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam); vec4 m=TEX(MAP,u); float g=m.g;
  float pe=clamp((u.y-uA.x)/max(1.0-uA.x,0.05),0.0,1.0); vec2 f=vec2(u.x*ia*(15.0-9.0*pe),u.y*(64.0-40.0*pe)); float t=uTime;
  vec2 w=vec2(vnoise(f+vec2(t*0.35,-t*0.55))+vnoise(f*2.1+vec2(-t*0.42,-t*0.38))-1.0,vnoise(f*1.3+vec2(9.0,-t*0.62))-0.5); float sw=sin(u.x*ia*5.0+t*0.45+vnoise(vec2(u.x*3.0,t*0.1))*4.0);
  vec2 o=(w*vec2(0.0075,0.0060)+vec2(0.0,sw*0.0042))*(0.35+pe)*g; 
  // 大浪：浪面往上走，浪头鼓起来（uPhase 0 平 → 1 最高）
  if(uA.z>0.0){ float face=g*smoothstep(0.72,0.40,u.y); float ph=fract(t*0.11); vec2 fl=vec2(-0.020,0.026)*uA.z; vec2 a=u+o+fl*(ph-0.5)*face, b=u+o+fl*(fract(ph+0.5)-0.5)*face; float lift=(uPhase-0.4)*0.050*smoothstep(0.75,0.36,u.y)*smoothstep(0.05,0.34,u.y); a.y+=lift; b.y+=lift;
    vec3 c=mix(TEX(IMG,clamp(a,0.001,0.999)).rgb,TEX(IMG,clamp(b,0.001,0.999)).rgb,abs(2.0*ph-1.0)); float sp=smoothstep(0.55,0.9,fbm(vec2(u.x*ia*9.0-t*0.5,u.y*14.0+t*0.25)))*m.b; c+=vec3(0.75,0.80,0.84)*sp*0.20; return finish(c,p,fc); }
  vec3 c=TEX(IMG,clamp(u+o,0.001,0.999)).rgb;
  // 灯塔
  vec2 L=uB.xy; vec2 v=(u-L)*vec2(ia,1.0); float th=t*uB.z; float cx=cos(th),sz=sin(th); float fogn=0.55+0.75*fbm(vec2(v.x*3.2-t*0.05,v.y*5.0+t*0.02)); float beam=0.0;
  for(int i=0;i<2;i++){ float s=i==0?1.0:-1.0; vec2 d=normalize(vec2(cx*s,0.055*sz*s+0.012)); float al=dot(v,d); float pp=dot(v,vec2(-d.y,d.x)); float wd=0.006+max(al,0.0)*(0.050+0.10*max(sz*s,0.0)); beam+=exp(-pp*pp/(wd*wd))*step(0.0,al)*smoothstep(0.0,0.03,al)/(1.0+al*3.4)*abs(cx)*(0.60+0.55*max(sz*s,0.0)); }
  float tower=smoothstep(0.10,0.18,m.r)*smoothstep(L.y-0.02,L.y+0.02,u.y); c+=vec3(0.80,0.90,1.0)*beam*fogn*0.42*uGlow*(1.0-tower*0.85);
  float face=pow(max(sz,0.0),10.0); float r2=dot(v,v); c+=vec3(0.86,0.93,1.0)*(exp(-r2*900.0)*(0.35+1.2*face)+exp(-r2*22.0)*(0.05+0.26*face))*uGlow*fogn;
  // 光扫过海面
  float gl=exp(-pow(v.x-cx*0.35,2.0)*7.0)*g*pow(vnoise(f*vec2(1.5,2.6)+t*0.6),3.0)*pe; c+=vec3(0.66,0.76,0.86)*gl*(0.10+0.42*max(sz,0.0))*uGlow;
  float mist=fbm(vec2(u.x*ia*2.4+t*0.030,u.y*5.5))*smoothstep(uA.x-0.26,uA.x-0.02,u.y)*smoothstep(uA.x+0.13,uA.x-0.02,u.y); c+=vec3(0.32,0.37,0.42)*mist*0.20*(1.0-smoothstep(0.10,0.3,m.r)*0.7);
  return finish(c,p,fc); }
