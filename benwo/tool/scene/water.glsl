// 静水：月亮在水里。呼气、手指点一下，就有一圈涟漪过去；涟漪过去以后，里面露出下一个画面
float ring(vec2 v,vec4 r,float asp,float tilt){ if(r.z<0.0) return 0.0; vec2 d=v-vec2(r.x*asp,r.y); d.y*=tilt; float l=length(d); float R=r.z*0.24; float w=0.040+r.z*0.030; float e=exp(-pow((l-R)/w,2.0)); float f=128.0/(1.0+r.z*0.10); return sin((l-R)*f)*e*r.w*0.30/(1.0+r.z*0.80)*smoothstep(0.0,0.03,l+0.01); }
float hgt(vec2 v,float asp){ float tilt=1.9; float h=ring(v,uR0,asp,tilt)+ring(v,uR1,asp,tilt)+ring(v,uR2,asp,tilt)+ring(v,uR3,asp,tilt); vec2 q=v*vec2(4.6,10.5); h+=(vnoise(q+uTime*vec2(0.17,0.24))+0.6*vnoise(q*1.7-uTime*vec2(0.21,0.15))-0.8)*0.044; return h; }
vec3 render(vec2 p,vec2 fc){
  float asp=uSize.x/uSize.y; vec2 uv=cover(p,1.05); uv+=camera()*vec2(0.5,0.35); vec2 v=vec2(p.x*asp,p.y); float shore=smoothstep(uA.x-0.02,uA.x+0.05,uv.y);
  vec2 e=vec2(0.004,0.0); float h=hgt(v,asp); vec2 n=vec2(hgt(v+e,asp)-h,hgt(v+e.yx,asp)-h)/e.x; n*=shore;
  vec2 k=vec2(0.0013,0.0026)*vec2(uSize.y/uSize.x>1.0?1.0:0.6,1.0); vec2 r=clamp(uv+n*k,0.002,0.998); vec3 c=TEX(IMG,r).rgb;
  // 涟漪的斜面接住月光
  vec2 mo=uB.xy; vec2 dm=(uv-mo)*vec2(uImg.x/uImg.y,1.0); float near=exp(-dot(dm,dm)*9.0); float s=clamp(-n.y*0.050+n.x*0.014,0.0,1.2); c+=vec3(0.62,0.71,0.80)*s*s*(0.040+0.20*near)*uB.z;
  c*=1.0+0.10*near*uGlow;
  // 涟漪推开下一个画面
  if(uMix>0.0){ vec2 d=v-vec2(uR0.x*asp,uR0.y); d.y*=mix(1.9,1.0,smoothstep(0.2,0.9,uMix)); float l=length(d)+ (vnoise(v*6.0+uTime*0.3)-0.5)*0.03; float R=uMix*(1.35+asp*0.6); float in1=smoothstep(R,R-0.10,l); vec2 r2=clamp(cover(p,1.055)+n*k*2.2*(1.0-uMix),0.002,0.998);
    vec3 b=TEX(IM2,r2).rgb; c=mix(c,b,in1); float edge=exp(-pow((l-R+0.03)/0.035,2.0))*(1.0-smoothstep(0.75,1.0,uMix)); c+=vec3(0.55,0.66,0.78)*edge*0.16; }
  return finish(c,p,fc); }
