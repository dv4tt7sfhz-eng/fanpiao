// 推进窗户：窗是墙上一个真的洞，里面就是下一个地方。镜头一直往前，没有切
vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); const vec4 WR=vec4(%WR%); const float WM=%WM%; const vec2 WC=vec2(%WC%); float zw=1.0/(WRA+WRB*WC.x); vec3 Wr=at3(WC,zw);
  float x=pow(uP,1.35); float r=exp(-6.2*x)*(1.0-smoothstep(0.80,1.0,uP)*0.999); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.80,1.0,uP);
  vec3 C=Wr*(1.0-r)+idle()*in0; vec2 aim=mix(ca+(see(vec3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0,WC,smoothstep(0.02,0.52,uP)); vec3 D=ray((p-0.5)*sa+aim); vec4 wl=wall(C,D,WRA,WRB); vec2 w=wl.xy; float e=0.0007;
  float hole=smoothstep(WR.x-e,WR.x+e,w.x)*smoothstep(WR.y+e,WR.y-e,w.x)*smoothstep(WR.z-e,WR.z+e,w.y)*smoothstep(WR.w+e,WR.w-e,w.y)*smoothstep(0.00055-e*0.4,0.00055+e*0.4,abs(w.x-WM)*IA/0.75); hole=max(hole,step(zw*0.955,C.z));
  float dark=smoothstep(0.10,0.40,uP); vec3 c=vec3(0.0); if(hole<0.999||dark<0.999){ c=lookA(C,D,p); 
    // 走近以后：墙暗下去，窗框朝里的边上留一点里面透出来的光
    float near=smoothstep(0.26,0.50,uP); vec2 q=(w-vec2(WR.x+WR.y,WR.z+WR.w)*0.5)/(vec2(WR.y-WR.x,WR.w-WR.z)*0.5); float out1=length(max(abs(q)-1.0,0.0)); c*=mix(1.0,0.16+0.62*exp(-out1*1.5),near); vec3 g=vec3(lum(c)); c=mix(c,g*vec3(0.86,0.95,1.08),near*0.65); }
  if(hole>0.001&&dark>0.001){ vec2 pc=(WC-aim)/sa+0.5; vec3 Cb=vec3(0.0,0.0,-BACKB*r)+idle()*in1; vec3 Db=ray((p-pc)*sb+cb+(see(vec3(Cb.xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1); c=mix(c,lookB(Cb,Db,p),hole*dark); }
  return finish(c,p,fc,mix(FDA,FDB,uP),1.0-0.85*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.75,1.0,uP))); }
