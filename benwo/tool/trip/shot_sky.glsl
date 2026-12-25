// 抬头：镜头往上仰，地上的东西沉下去；星空亮起来，再慢慢低头看见下一个地方
vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.25,uP), in1=smoothstep(0.75,1.0,uP); float up=ease(uP/0.62), dn=ease((1.0-uP)/0.62); float k=smoothstep(0.36,0.62,uP); vec3 a=vec3(0.0),b=vec3(0.0);
  if(k<0.999){ vec3 C=vec3(0.0,-0.10*up,0.12*up)+idle()*in0; vec2 o=(see(vec3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0; a=lookA(C,ray((p-0.5)*sa+ca+o-vec2(0.0,LIFTA*up)),p); }
  if(k>0.001){ vec3 C=vec3(0.0,0.10*dn,-0.03*dn)+idle()*in1; vec2 o=(see(vec3(idle().xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1; b=lookB(C,ray((p-0.5)*sb*(1.0-0.10*dn)+cb+o-vec2(0.0,LIFTB*dn)),p); }
  vec3 c=mix(a,b,k*k*(3.0-2.0*k)); return finish(c,p,fc,mix(FDA,FDB,uP),1.0-0.95*smoothstep(0.0,0.25,uP)*(1.0-smoothstep(0.72,1.0,uP))); }
