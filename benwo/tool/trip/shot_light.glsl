// 灯泡变成灯塔的灯：推进光里，拉出来已经在海上。最亮的时候中间亮、四边暗，晚上看不刺眼
vec3 render(vec2 p,vec2 fc){
  vec2 sa=frame(FA,1.12), sb=frame(FB,1.12); vec2 ca=center(FA,sa), cb=center(FB,sb); float in0=1.0-smoothstep(0.0,0.22,uP), in1=smoothstep(0.76,1.0,uP); float asp=uSize.x/uSize.y;
  float ea=ease(uP/0.54), eb=ease((1.0-uP)/0.56); vec2 qa=vec2(%BULB%), qb=vec2(%LAMP%); vec3 A=at3(qa,%BULBZ%), B=at3(qb,%LAMPZ%); vec3 c; vec2 v=(p-0.5)*vec2(asp,1.0); float l=length(v);
  float bl=exp(-pow((uP-0.50)/(uP<0.5?0.110:0.135),2.0)); float ang=atan(v.y,v.x); float rays=0.6+0.4*vnoise(vec2(ang*7.0,uTime*0.5))*vnoise(vec2(ang*17.0+3.0,uTime*0.3)+7.0);
  if(uP<0.5){ float x=uP/0.5; float zo=exp(-1.0*smoothstep(0.45,1.0,x)); vec3 C=A*0.90*ea+idle()*in0; vec2 o=(see(vec3(idle().xy,0.0),at3(SA,1.0/QD(SDA)))-SA)*in0; c=lookA(C,ray((p-0.5)*sa*zo+mix(ca+o,qa,ease(uP/0.38))),p); }
  else { float x=(1.0-uP)/0.5; float zo=exp(-0.9*smoothstep(0.45,1.0,x)); vec3 C=B*0.86*eb+idle()*in1; vec2 o=(see(vec3(idle().xy,0.0),at3(SB,1.0/QD(SDB)))-SB)*in1; c=lookB(C,ray((p-0.5)*sb*zo+mix(cb+o,qb,ease((1.0-uP)/0.42))),p); }
  vec3 wh=mix(vec3(1.0,0.955,0.885),vec3(0.86,0.93,1.0),smoothstep(0.42,0.56,uP)); float R=0.02+bl*0.62; float g=exp(-l*l/(R*R)*1.7)*(0.25+0.65*bl)+exp(-l/(0.05+0.30*bl))*0.50*bl*rays; g*=smoothstep(0.16,0.40,uP)*(1.0-smoothstep(0.60,0.86,uP));
  c=c*(1.0-min(g,1.0)*0.9)+wh*g; vec3 glow=wh*(0.10+0.80*exp(-l*l*7.5)+0.16*exp(-l*2.4)*rays); c=mix(c,glow,smoothstep(0.55,0.97,bl)); c=min(c,vec3(1.0));
  return finish(c,p,fc,mix(FDA,FDB,step(0.5,uP)),1.0-0.95*smoothstep(0.0,0.2,uP)*(1.0-smoothstep(0.78,1.0,uP))); }
