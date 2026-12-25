// 穿云：往前冲进雾里，从两面云墙中间飞过去，雾散开已经在另一个地方。镜头一直往前
vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.78,1.0,uP); float ka=smoothstep(0.14,0.34,uP), kb=smoothstep(0.64,0.86,uP);
  vec3 tint=mix(TINTA,TINTB,smoothstep(0.30,0.74,uP)); vec3 c=vec3(0.0); float fly=clamp((uP-0.12)/0.76,0.0,1.0); vec2 v=(p-vec2(0.5,0.45))*vec2(uSize.x/uSize.y,1.0);
  vec3 cl=vec3(0.0); float th=0.0; if(ka>0.001&&kb<0.999){ vec3 C=vec3(0.16*sin(fly*2.6)-0.05,0.10-0.20*fly,-1.10+2.55*fly*(0.45+0.55*fly)); vec2 s=frame(vec2(0.5),1.0); vec4 h=canyon(C,ray((p-0.5)*s+vec2(0.505,0.50))); float l=mix(h.x,h.z,0.92); l=smoothstep(0.02,0.98,l); float far=1.0-smoothstep(0.10,0.34,h.w); l=mix(l,0.60+0.40*(l-0.5),far*0.55); th=h.y; cl=tint*(0.13+1.22*l)+vec3(0.010,0.014,0.020); cl+=vec3(0.055,0.06,0.065)*l*l; }
  if(ka<0.999){ float a=smoothstep(0.0,0.42,uP); vec3 C=vec3(0.0,-0.10*a,PUSHA*a*a)+idle()*in0; vec2 o=see(vec3(C.xy*in0,0.0),at3(SA,1.0/QD(SDA)))-SA; c=lookA(C,ray((p-0.5)*sa+ca+o+vec2(0.0,-0.04*a)),p); float m=smoothstep(0.0,1.0,ka*2.0-(1.0-th)*0.75-0.25*(1.0-ka)); c=mix(c,cl,m); }
  else if(kb>0.001){ float b=1.0-ease((uP-0.56)/0.44); vec3 C=vec3(0.06*b,-0.10*b,-0.55*b)+idle()*in1; vec2 o=(see(vec3(C.xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*mix(0.45,1.0,in1); c=lookB(C,ray((p-0.5)*sb*(1.0-0.06*b)+cb+o-vec2(0.0,0.06*b)),p); float m=smoothstep(0.0,1.0,kb*2.2-th*0.75-length(v)*0.8); c=mix(cl,c,m); }
  else c=cl;
  return finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.80,1.0,uP))); }
