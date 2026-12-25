// 雨窗：玻璃是空间里真的一块板，镜头能凑近、能穿过去
vec3 look@(vec3 C,vec3 D,vec2 p){
  vec4 h=trace@(C,D); vec2 u=h.xy; vec3 c=base@(h); vec4 m=map@(u); float zg=2.45; float open=smoothstep(0.0,0.25,zg-C.z);
  if(h.z<0.5&&open>0.0){ vec2 gu=onPlane(C,D,zg); vec2 q=(gu-vec2(0.19,0.0))*vec2(IA,1.0)*1.75; float t=uTime*0.85+40.0; vec4 g=glassAt(q,t); float w=g.z*open;
    float brth=0.80+0.20*fbm(q*1.6+vec2(uTime*0.01,0.0)); float fog=clamp(1.0-g.w*1.15,0.0,1.0)*0.72*brth*open; c=mix(c,soft@(u)*0.93+vec3(0.013,0.017,0.021),fog);
    c*=1.0+m.b*(1.0-fog*0.7)*(0.60*vnoise(u*vec2(160.0,220.0)+uTime*0.8)-0.22);
    if(w>0.003){ float l=clamp(length(g.xy),0.0,1.0); vec2 bend=g.xy*(0.35+0.65*l*l); vec2 r=u-bend*vec2(0.140,0.140); vec3 a=im@(r)*1.22+soft@(r)*0.20; a*=1.0+map@(r).b*0.6; float rim=smoothstep(0.62,1.0,l); a*=1.0-rim*(0.62-0.42*smoothstep(-0.2,0.9,g.y)); a+=vec3(0.60,0.70,0.80)*smoothstep(0.55,0.95,l)*smoothstep(0.25,1.0,g.y)*0.115;
      vec2 hl=g.xy-vec2(-0.32,-0.42); a+=vec3(0.80,0.89,0.98)*exp(-dot(hl,hl)*26.0)*0.34; c=mix(c,a,w); } }
  float k=floor(uTime/17.0); float lt=fract(uTime/17.0)*17.0; float fl=(exp(-lt*7.0)+0.6*exp(-abs(lt-0.22)*16.0))*step(0.55,hash1(k)); c+=vec3(0.50,0.60,0.78)*fl*0.085*(1.0-h.z)*smoothstep(0.55,0.05,u.y);
  return c; }
