// 灯塔：光束在灯塔那个远近一圈圈扫；海面近处浪大远处浪小
vec3 look@(vec3 C,vec3 D,vec2 p){
  const vec4 PA=vec4(@A), PB=vec4(@B); vec4 h=trace@(C,D); vec2 u=h.xy; vec4 m=map@(u); float g=m.g; float t=uTime; float pe=clamp((u.y-PA.x)/(1.0-PA.x),0.0,1.0);
  vec2 f=vec2(u.x*IA*(15.0-9.0*pe),u.y*(64.0-40.0*pe)); vec3 c;
  if(g>0.02){ vec2 w=vec2(vnoise(f+vec2(t*0.35,-t*0.55))+vnoise(f*2.1+vec2(-t*0.42,-t*0.38))-1.0,vnoise(f*1.3+vec2(9.0,-t*0.62))-0.5); float sw=sin(u.x*IA*5.0+t*0.45+vnoise(vec2(u.x*3.0,t*0.1))*4.0); h.xy+=(w*vec2(0.0075,0.0060)+vec2(0.0,sw*0.0042))*(0.35+pe)*g; }
  c=base@(h);
  float zl=1.0/QD(@LD); vec2 lu=onPlane(C,D,zl); float ahead=step(C.z+0.02,zl); vec2 v=(lu-PB.xy)*vec2(IA,1.0); float th=t*PB.z; float cx=cos(th),sz=sin(th); float fogn=0.55+0.75*fbm(vec2(v.x*3.2-t*0.05,v.y*5.0+t*0.02)); float beam=0.0;
  for(int i=0;i<2;i++){ float s=i==0?1.0:-1.0; vec2 d=normalize(vec2(cx*s,0.055*sz*s+0.012)); float al=dot(v,d); float pp=dot(v,vec2(-d.y,d.x)); float wd=0.007+max(al,0.0)*(0.060+0.13*max(sz*s,0.0)); beam+=exp(-pp*pp/(wd*wd))*step(0.0,al)*smoothstep(0.0,0.03,al)/(1.0+al*2.3)*abs(cx)*(0.60+0.55*max(sz*s,0.0)); }
  float tower=h.z*smoothstep(PB.y-0.02,PB.y+0.02,u.y); c+=vec3(0.80,0.90,1.0)*beam*fogn*0.74*uGlow*(1.0-tower*0.85)*ahead;
  float face=pow(max(sz,0.0),10.0); float r2=dot(v,v); c+=vec3(0.86,0.93,1.0)*(exp(-r2*900.0)*(0.35+1.2*face)+exp(-r2*22.0)*(0.05+0.26*face))*uGlow*fogn*ahead;
  float gl=exp(-pow(v.x-cx*0.35,2.0)*7.0)*g*pow(vnoise(f*vec2(1.5,2.6)+t*0.6),3.0)*pe; c+=vec3(0.66,0.76,0.86)*gl*(0.10+0.42*max(sz,0.0))*uGlow;
  vec2 mu=onPlane(C,D,4.0); float mist=fbm(vec2(mu.x*IA*2.4+t*0.030,mu.y*5.5))*smoothstep(PA.x-0.26,PA.x-0.02,u.y)*smoothstep(PA.x+0.13,PA.x-0.02,u.y); c+=vec3(0.32,0.37,0.42)*mist*0.20*(1.0-h.z*0.7);
  return c; }
