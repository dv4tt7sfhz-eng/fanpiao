// 书页变成桌上的纸：镜头一直推到白页占满（先走近，再推镜头）；拉开，已经是台灯下。纸的颜色直接从两张照片上取，接得上
float grain(vec2 p,float z){ vec2 a=(p-0.5)*vec2(uSize.x/uSize.y,1.0)*z; vec2 b=mat2(vec2(0.82,0.57),vec2(-0.57,0.82))*a, d=mat2(vec2(-0.33,0.94),vec2(-0.94,-0.33))*a; return (vnoise(b*vec2(260.0,520.0)+3.0)+vnoise(d*vec2(610.0,330.0)+9.0)+vnoise(b.yx*930.0)+0.8*vnoise(d*140.0))/3.8-0.5; }
vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.78,1.0,uP);
  vec2 qa=vec2(%PAGE%), qb=vec2(%PAPER%); vec3 A=at3(qa,%PAGEZ%), B=at3(qb,%PAPERZ%); vec3 c; float x=uP<0.5?uP/0.5:(1.0-uP)/0.5; float g=ease(x*0.94); float zo=exp(-2.35*smoothstep(0.30,1.0,x)*x); float w=smoothstep(0.74,0.95,x);
  vec2 j=(p-0.5)*vec2(0.030,0.022); vec3 pa=(imA(qa+j)+imA(qa+j.yx*0.6)+imA(qa-j*0.7))/3.0, pb=(imB(qb+j)+imB(qb+j.yx*0.6)+imB(qb-j*0.7))/3.0; vec3 pp=mix(pa,pb,smoothstep(0.44,0.56,uP));
  if(w<0.999){ if(uP<0.5){ vec3 C=A*0.74*g+idle()*in0; vec2 o=(see(vec3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0; c=lookA(C,ray((p-0.5)*sa*zo+mix(ca+o,qa,ease(x*1.18))),p); }
    else { vec3 C=B*0.74*g+idle()*in1; vec2 o=(see(vec3(idle().xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1; c=lookB(C,ray((p-0.5)*sb*zo+mix(cb+o,qb,ease(x*1.18))),p); } c=mix(c,pp,w); } else c=pp;
  c*=1.0+grain(p,0.55+1.1*zo)*0.11*smoothstep(0.55,0.90,x); c*=mix(1.0,0.86-0.55*dot(p-vec2(0.42,0.36),p-vec2(0.42,0.36)),smoothstep(0.55,0.95,x)); vec3 done=finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.80,1.0,uP)));
  // 纸占满时是中性的冷灰白，只留一点纸纹；照片上取来的纸色偏棕
  vec3 sheet=vec3(0.894,0.902,0.898)*(1.0+grain(p,0.55+1.1*zo)*0.05)*(1.0-0.08*dot(p-0.5,p-0.5))*min(uExpo,1.0);
  return mix(done,sheet,w); }
