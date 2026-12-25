vec3 im@(vec2 u){ if(UP@&&u.y<0.0) return TEX(AUX@,tile(vec2(u.x,min(u.y+1.0,0.9985)),vec2(0.5,0.5))).rgb; return TEX(IMG@,mir(u)).rgb; }   // 抬头看到的那截天
vec4 geo@(vec2 u){ if(UP@&&u.y<0.002) u.y=0.002; vec4 g=TEX(AUX@,tile(u,vec2(0.0))); g.r=mix(g.r,FQ@,FLAT@); return g; }   // 凑得很近时，主体压成一块平的，边才不会碎
vec3 plate@(vec2 u){ return TEX(AUX@,tile(u,vec2(0.5,0.0))).rgb; }
vec4 map@(vec2 u){ if(UP@&&u.y<0.0){ float l=lum(im@(u)); return vec4(0.0,0.0,smoothstep(0.28,0.6,l),1.0); } return TEX(AUX@,tile(u,vec2(0.0,0.5))); }
vec3 soft@(vec2 u){ return TEX(AUX@,tile(u,vec2(0.5,0.5))).rgb; }
// xy 打中的位置，z 哪一层（1 前景 0 背景），w 视差（1/距离）
// 先一步步找前景：从前面穿进去才算打中；从侧面绕到东西背后的，算没打中，去看后面那层
vec4 trac@(vec3 C,vec3 D){
  float q0=1.0/max(C.z+0.05,0.99), q1=min(QD(FG@)-0.015,q0*0.9), qa=q0, qb=q1, ev=0.0; vec4 g=geo@(onPlane(C,D,1.0/q0)); float inn=step(0.5,g.b);
  float go=step(FT@-0.012,max(onPlane(C,D,1.0/q0).y,onPlane(C,D,1.0/q1).y));   // 只看天的那些像素不用找
  for(int i=1;i<=STEPS;i++){ if(ev<0.5&&go>0.5){ float q=mix(q0,q1,float(i)/float(STEPS)); g=geo@(onPlane(C,D,1.0/q)); float now=step(0.5,g.b); if(now>0.5&&q<=QD(g.r)){ ev=inn>0.5?1.0:2.0; qb=q; } else qa=q; inn=now; } }
  if(ev>1.5){ float lo=qa,hi=qb; for(int i=0;i<6;i++){ float q=0.5*(lo+hi); if(geo@(onPlane(C,D,1.0/q)).b>0.5) hi=q; else lo=q; } g=geo@(onPlane(C,D,1.0/hi)); if(hi>QD(g.r)-0.004){ ev=1.0; qa=hi; } else ev=0.0; }
  if(ev>0.5){ for(int i=0;i<6;i++){ float q=0.5*(qa+qb); if(q<=QD(geo@(onPlane(C,D,1.0/q)).r)) qb=q; else qa=q; } return vec4(onPlane(C,D,1.0/qb),1.0,qb); }
  float q=ZN; float zc=1.0/(C.z+0.4); for(int i=0;i<5;i++) q=min(QD(geo@(onPlane(C,D,1.0/q)).g),zc); return vec4(onPlane(C,D,1.0/q),0.0,q); }
vec4 trace@(vec3 C,vec3 D){ vec4 h=trac@(C,D); if(CAB@) h=cabin(C,D,h); return h; }
vec3 base@(vec4 h){ vec3 a=im@(h.xy); if(h.z<0.5){ float o=smoothstep(0.02,0.12,geo@(h.xy).b); if(o>0.0) a=mix(a,plate@(h.xy),o); } return a; }
