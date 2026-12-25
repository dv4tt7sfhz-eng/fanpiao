// 台灯：光柱在灯那个远近，灰尘分三层飘在空中，镜头一动就前后错开
vec3 look@(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(@A), PB=vec4(@B); vec4 h=trace@(C,D); vec2 u=h.xy; vec4 m=map@(u); vec3 c=base@(h); float br=1.0+0.050*sin(uTime*0.55); float lit=mix(0.16,1.0,uGlow)*br; c*=mix(1.0,lit,m.b);
  float zl=%BULBZ%; vec2 lu=onPlane(C,D,zl); float front=step(1.0/zl,h.w); vec2 v=(lu-PB.xy)*vec2(IA,1.0); vec2 d=normalize(PB.zw); float al=dot(v,d); float pp=abs(dot(v,vec2(-d.y,d.x))); float wd=PA.x+max(al,0.0)*PA.y; float cone=smoothstep(wd,wd*0.35,pp)*step(0.0,al)*smoothstep(PA.z,PA.z*0.25,al)*(1.0-front*0.7)*step(C.z,zl);
  float smk=fbm(vec2(lu.x*IA*7.0+uTime*0.03,lu.y*9.0-uTime*0.045)); c+=vec3(1.0,0.97,0.92)*cone*(0.012+0.030*smk)*uGlow*br;
  float du=0.0; for(int i=0;i<4;i++){ float k=float(i); float zz=1.35+k*0.45; vec2 a=onPlane(C,D,zz); vec2 g=vec2(a.x*IA,a.y)*(13.0+k*7.0); g+=vec2(sin(uTime*0.11+k*2.0)*0.8+uTime*0.030*(k-1.5),uTime*0.045*(0.6+0.3*k)); vec2 id=floor(g); vec2 r=hash22(id+k*53.0); vec2 f=fract(g)-0.5-(r-0.5)*0.7; float sz=0.014+0.045*r.x*r.x; du+=smoothstep(sz,sz*0.2,length(f))*(0.3+0.7*r.y)*step(0.45,hash2(id+k))*(0.6+0.4*sin(uTime*(0.6+r.y)+r.x*6.3))*step(C.z+0.05,zz); }
  c+=vec3(1.0,0.97,0.93)*du*cone*0.80*uGlow; return c; }
