// 光球飞进小屋：先是夜里的湖，光球从水里升起来，越飞越小，落进窗里，变成那盏灯。盖在「现在」这个画面上面，返回的第四个数是盖住多少。
// uP 走了多少（0 到 1）：前三成半吸气，光球慢慢胀大；后面呼气，它飞出去。先收掉湖，小屋再从黑里亮起来。
// 光球停在哪和小屋的窗在哪都按这一帧的镜头算
float lampLi(float x){ return pow(max(x,0.0),2.2); }
vec3 lampShow(float c){ c=c<0.55?c:0.55+0.45*(1.0-exp(-(c-0.55)/0.45)); float g=pow(max(c,0.0),0.4545); return g*mix(vec3(0.945,0.985,1.05),vec3(1.0),smoothstep(0.0,0.6,g)); }
vec2 lampNz(vec2 p){ return vec2(vnoise(p),vnoise(p+vec2(61.0,37.0)))-0.5; }
vec4 render4(vec2 p,vec2 fc){
  vec2 s=frame(FA,1.12), c0=center(FA,s); vec3 S=at3(SA,1.0/QD(SDA)), C=idle(); vec2 cc=c0+see(vec3(C.xy,0.0),S)-SA; vec2 win=(see(C,at3(LAMPAT.xy,1.0/QD(LAMPAT.z)))-cc)/s+0.5;
  float W=uSize.x, H=uSize.y, in0=smoothstep(0.0,0.35,uP), f=ease((uP-0.33)/0.57), r0=min(W*0.30,H*0.17)*(1.0+0.075*in0), r1=H*0.0048/s.y*0.86; vec2 a=vec2(W*0.5,H*0.40), b=win*uSize;
  vec2 P=mix(a,b,f)-vec2(0.0,H*0.075*sin(3.14159*f)); float r=r0*pow(r1/r0,f), br=0.86+0.12*in0;
  vec2 q=(fc-P)/r; float d=length(q), px=1.5/r, L=1.0-smoothstep(0.36,0.56,uP), cov=1.0-smoothstep(0.47,0.74,uP); vec3 c=vec3(0.0);
  if(L>0.001){ // 湖跟着往后退
    vec2 u=q; float y=u.y-0.775, wet=smoothstep(0.0,0.10,y);
    if(y>0.0){ vec2 v=vec2(u.x/(y+0.30)*2.6,log(y+0.10)*9.0); vec2 n=lampNz(v+vec2(uTime*0.10,-uTime*0.62))+0.6*lampNz(v*2.1+vec2(-uTime*0.16,-uTime*0.95)); u+=wet*vec2(0.085,0.055)*n*min(y,2.4)*1.2; u.y=max(u.y,0.79); }
    float k=r/min(W,H*0.55), fe=mix(0.24,0.05,smoothstep(0.7,1.0,r*3.22/W)), n1=smoothstep(0.13,0.23,k), n2=smoothstep(0.022,0.045,k);
    vec2 t1=(vec2(467.6,558.6)+u*290.8)/vec2(941.0,1672.0), t2=(vec2(469.9,350.6)+u*77.5)/vec2(941.0,1672.0), t3=(vec2(767.8,331.2)+u*24.5)/vec2(1536.0,1024.0);
    float m1=n1*smoothstep(0.0,fe,t1.x)*smoothstep(1.0,1.0-fe,t1.x)*smoothstep(0.0,0.06,t1.y)*smoothstep(1.0,0.88,t1.y), m2=n2*smoothstep(0.0,0.10,t2.x)*smoothstep(1.0,0.90,t2.x)*smoothstep(0.0,0.05,t2.y)*smoothstep(1.0,0.86,t2.y);
    float g=lampLi(TEX(IMGB,clamp(t3,vec2(0.002),vec2(0.998))).r)*(1.0-0.5*n1);
    g=mix(g,lampLi(TEX(AUXA,clamp(t2,vec2(0.002),vec2(0.998))).r)*(1.0-n1*0.55),m2); g=mix(g,lampLi(TEX(IMGA,clamp(t1,vec2(0.002),vec2(0.998))).r),m1);
    float ball=smoothstep(1.0,1.0-px*2.0,d)*step(y,0.0), z=sqrt(1.0-min(d*d,1.0)); g=mix(g,pow(g,1.5)*1.12*(0.84+0.22*z),ball); g+=(1.0-ball)*0.045*exp(-max(d-1.0,0.0)*4.0)*(1.0-wet*0.5);
    c=lampShow(g*br)*L; }
  // 离开水面以后是一整颗；飞到窗口时化进窗里的光
  float z=sqrt(1.0-min(d*d,1.0)), up=smoothstep(0.32,0.46,uP), gone=1.0-smoothstep(0.90,1.0,uP), m=smoothstep(1.0,1.0-px*2.0,d)*up*gone; vec3 o=lampShow((0.60+0.42*z)*br);
  c=mix(c,o,m); float al=mix(cov,1.0,m); float hal=(0.20*exp(-max(d-1.0,0.0)*1.5)+0.07*exp(-max(d-1.0,0.0)*0.33))*up*gone*(1.0-m)*(1.0-L);
  // 光球进屋以前，窗里是黑的；它一到，灯亮起来，往外晕一下
  float off=(1.0-smoothstep(0.87,0.97,uP))*(1.0-m); if(cov<0.999&&off>0.001){ vec3 D=ray((p-0.5)*s+cc); vec2 e=vec2(1.2/W,1.2/H)*s;
    vec2 u=wall(C,D,WRA,WRB).xy; float w1=smoothstep(WINR.x-e.x,WINR.x+e.x,u.x)*smoothstep(WINR.y+e.x,WINR.y-e.x,u.x)*smoothstep(WINR.z-e.y,WINR.z+e.y,u.y)*smoothstep(WINR.w+e.y,WINR.w-e.y,u.y);
    u=wall(C,D,WLA,WLB).xy; float w2=smoothstep(WINL.x-e.x,WINL.x+e.x,u.x)*smoothstep(WINL.y+e.x,WINL.y-e.x,u.x)*smoothstep(WINL.z-e.y,WINL.z+e.y,u.y)*smoothstep(WINL.w+e.y,WINL.w-e.y,u.y);
    float w=max(w1*0.88,w2*0.42)*off; c+=vec3(0.030,0.040,0.052)*(1.0-al)*w; al=1.0-(1.0-al)*(1.0-w); }
  float on=smoothstep(0.87,0.94,uP)*(1.0-smoothstep(0.93,1.0,uP)); hal+=on*0.34*exp(-length(fc-b)/(H*0.030/s.y));
  c+=vec3(0.95,0.985,1.04)*hal; float seen=smoothstep(0.0,1.0,uExpo); return vec4(c*seen,mix(1.0,al,seen)); }
