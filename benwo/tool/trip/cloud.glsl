// 云的峡谷：一张真的云照片做成立体，镜头从两面云墙中间飞过去。CLOUD：R 虚的明暗，G 远近，B 细的明暗
vec2 cuv(vec2 u){ return clamp(mir(u),0.001,0.999); }
float cq(vec2 u){ return 0.10+0.62*TEX(CLOUD,cuv(u)).g; }
vec4 canyon(vec3 C,vec3 D){ float q0=min(1.0/(C.z+0.10),0.74),q1=0.095,qa=q0,qb=q1,ev=0.0; if(C.z<-0.09) q0=0.74; qa=q0; for(int i=1;i<=16;i++){ if(ev<0.5){ float q=mix(q0,q1,float(i)/16.0); if(q<=cq(onPlane(C,D,1.0/q))){ ev=1.0; qb=q; } else qa=q; } } for(int i=0;i<5;i++){ float q=0.5*(qa+qb); if(q<=cq(onPlane(C,D,1.0/q))) qb=q; else qa=q; } vec4 t=TEX(CLOUD,cuv(onPlane(C,D,1.0/qb))); return vec4(t.b,t.g,t.r,qb); }
