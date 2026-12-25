// 空气：云海、星空、雪、雾、潮水、窗里的灯、每盏路灯
vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; vec2 uv=cover(p,1.055+0.012*sin(uTime*0.05)); vec2 cam=camera(); vec2 u=parallax(uv,cam);
  // 悬停的无人机、被风掀动的书页：只有那一小块在动
  if(uR0.w>0.0){ vec2 q=(u-uR0.xy)*vec2(uImg.x/uImg.y,1.0); float w=smoothstep(uR0.z,uR0.z*0.35,length(q)); u+=vec2(sin(uTime*0.63)*0.9+sin(uTime*1.31)*0.35,cos(uTime*0.87)*0.8+sin(uTime*2.1)*0.18)*uR0.w*w; }
  if(uR1.w>0.0){ vec2 q=(u-uR1.xy)*vec2(uImg.x/uImg.y,1.0); float w=smoothstep(uR1.z,0.0,length(q)); float gu=0.5+0.5*sin(uTime*0.37+1.0); u+=vec2(sin(uTime*2.3+q.y*18.0)*0.5,sin(uTime*3.1+q.x*22.0)+0.5*sin(uTime*5.3+q.x*31.0))*uR1.w*w*w*(0.25+0.75*gu); }
  vec4 m=TEX(MAP,u);
  vec3 c; float trail=step(0.0001,uA.w)*step(m.r,0.10);
  // 星轨绕着头顶的那颗星转
  if(trail>0.5){ vec2 ia=vec2(uImg.x/uImg.y,1.0); vec2 v=(u-uB.xy)*ia; float per=26.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5); vec3 acc=vec3(0.0); float wt=0.0;
    for(int i=0;i<2;i++){ float ph=i==0?t0:t1; float w=1.0-abs(2.0*ph-1.0); float a=-(ph-0.5)*uA.w; vec2 r=vec2(v.x*cos(a)-v.y*sin(a),v.x*sin(a)+v.y*cos(a))/ia+uB.xy;
      float ok=1.0-smoothstep(0.03,0.10,TEX(MAP,clamp(r,0.002,0.998)).r); ok*=step(0.0,r.x)*step(r.x,1.0)*step(0.0,r.y); w*=ok; acc+=TEX(IMG,clamp(r,0.002,0.998)).rgb*w; wt+=w; }
    vec3 base=shot(u); float k=1.0-smoothstep(0.02,0.10,m.r); c=wt>0.02?mix(base,acc/max(wt,0.02),k*min(wt*1.6,1.0)):base; }
  else {
  // 流动的地方：两份错开半拍的采样互相接替，看不出循环
  float g=m.g; if(g>0.01){ vec2 n=vec2(vnoise(u*vec2(5.0,9.0)+uTime*0.05),vnoise(u*vec2(5.0,9.0)+40.0-uTime*0.04))-0.5; vec2 dir=uA.xy; float per=15.0; float t0=fract(uTime/per),t1=fract(uTime/per+0.5);
    vec2 a=u-(dir*(t0-0.5)+n*0.010)*g, b=u-(dir*(t1-0.5)+n*0.010)*g; c=mix(shot(clamp(a,0.001,0.999)),shot(clamp(b,0.001,0.999)),abs(2.0*t0-1.0)); }
  else c=shot(u);
  // 星星闪、窗里的灯轻轻呼吸
  if(m.b>0.02){ float sky=1.0-smoothstep(0.04,0.09,m.r); float tw=0.72+0.56*vnoise(u*vec2(210.0,290.0)+uTime*0.9); float lamp=uGlow*(0.97+0.03*sin(uTime*1.7+u.x*30.0)+0.035*(vnoise(vec2(uTime*2.3,u.x*20.0))-0.5));
    if(uB.w>0.0){ float on=smoothstep(uB.w-0.015,uB.w+0.015,u.y); lamp*=mix(0.10,1.0,on); }   // 路灯：走到哪亮到哪
    c*=mix(1.0,mix(lamp,mix(1.0,tw,uC.w),sky),clamp(m.b*1.6,0.0,1.0)); }
  // 偶尔一颗流星
  if(uC.x>0.0&&m.r<0.05){ float k=floor(uTime/23.0); float t=fract(uTime/23.0)*23.0; vec2 s=vec2(0.15+0.6*hash1(k+3.0),0.05+0.16*hash1(k+8.0)); vec2 d=normalize(vec2(0.82,0.42+0.25*hash1(k))); vec2 v=(p-s); v.x*=asp; float al=dot(v,d); float pe=abs(dot(v,vec2(-d.y,d.x)));
    float head=t*0.95; float tail=smoothstep(head-0.20,head,al)*step(al,head); c+=vec3(0.86,0.93,1.0)*tail*smoothstep(0.0016,0.0,pe)*smoothstep(0.0,0.08,t)*smoothstep(0.62,0.30,t)*uC.x; }
  // 一层会飘的薄雾
  if(uC.y>0.0){ vec2 q=vec2(u.x*2.2*uImg.x/uImg.y,u.y*4.6); float f=fbm(q+vec2(uTime*0.035,-uTime*0.008)+fbm(q*1.7-uTime*0.02)*0.8); float band=smoothstep(uB.z-0.24,uB.z,u.y)*smoothstep(uB.z+0.26,uB.z,u.y); c=mix(c,vec3(lum(c)*0.5+0.36)*vec3(0.93,0.97,1.0)*uC.z,smoothstep(0.42,0.95,f)*band*uC.y*(1.0-m.r*0.8)); }
  if(uA.z>0.0){ float s=snowAt(p,asp,uA.z); c+=vec3(0.80,0.88,1.0)*s*0.55*(0.35+lum(c)*1.2); }
  }
  return finish(c,p,fc); }
