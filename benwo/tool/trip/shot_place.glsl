// 停在一个地方：慢慢绕着主体走；uClose 是走近（开始做事的时候）
vec3 render(vec2 p,vec2 fc){
  vec2 s=frame(FA,1.12); vec2 c0=center(FA,s); vec3 S=at3(SA,1.0/QD(SDA)); vec3 C=idle(); float k=ease(uClose); vec3 X=at3(CA.xy,1.0/QD(SDA));
  C*=1.0-0.45*k; C+=X*CA.z*k; vec2 c=c0+(see(C,S)-SA)*-0.0; c+=see(vec3(C.x*(1.0),C.y,0.0),S)-SA; c=mix(c,CA.xy,k*0.85);
  vec3 D=ray((p-0.5)*s+c); return finish(lookA(C,D,p),p,fc,FDA,1.0-0.35*k); }
