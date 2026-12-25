// 一盏灯：光在呼吸，灰尘在光里慢慢飘
vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; float ia=uImg.x/uImg.y; vec2 uv=cover(p,1.055+0.010*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam); vec4 m=TEX(MAP,u); vec3 c=TEX(IMG,u).rgb;
  float br=1.0+0.050*sin(uTime*0.55)+0.018*(vnoise(vec2(uTime*1.9,2.0))-0.5); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  vec2 L=uB.xy; vec2 v=(u-L)*vec2(ia,1.0); vec2 d=normalize(uB.zw); float al=dot(v,d); float pp=abs(dot(v,vec2(-d.y,d.x))); float wd=uA.x+max(al,0.0)*uA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(uA.z,uA.z*0.25,al)*(1.0-m.r*0.4);
  float smk=fbm(vec2(u.x*ia*7.0+uTime*0.03,u.y*9.0-uTime*0.045)); c+=vec3(1.0,0.965,0.90)*cone*(0.020+0.045*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float sc=15.0+k*9.0; vec2 g=vec2(u.x*ia,u.y)*sc; g+=vec2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); vec2 id=floor(g); vec2 r=hash22(id+k*53.0); vec2 f=fract(g)-0.5-(r-0.5)*0.7-vec2(sin(uTime*0.4+r.x*6.3),cos(uTime*0.33+r.y*6.3))*0.09; float sz=0.016+0.050*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3)); }
  c+=vec3(1.0,0.97,0.92)*du*cone*0.85*uGlow; 
  // 纸上的光往外晕一点
  return finish(c,p,fc); }
