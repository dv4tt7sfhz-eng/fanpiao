// 和手机上一样的画法：影子贴图 + 主光、补光、两道轮廓光，肌肉有细细的纹路
#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef struct{float x,y,z;}v3;
static inline v3 V(float x,float y,float z){v3 r={x,y,z};return r;}
static inline v3 add(v3 a,v3 b){return V(a.x+b.x,a.y+b.y,a.z+b.z);} static inline v3 sub(v3 a,v3 b){return V(a.x-b.x,a.y-b.y,a.z-b.z);}
static inline v3 mul(v3 a,float s){return V(a.x*s,a.y*s,a.z*s);} static inline v3 had(v3 a,v3 b){return V(a.x*b.x,a.y*b.y,a.z*b.z);}
static inline float dot(v3 a,v3 b){return a.x*b.x+a.y*b.y+a.z*b.z;} static inline v3 crs(v3 a,v3 b){return V(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x);}
static inline v3 nrm(v3 a){float l=sqrtf(dot(a,a));return l>1e-9f?mul(a,1/l):a;}
static inline float sat(float x){return x<0?0:x>1?1:x;} static inline float mixf(float a,float b,float t){return a+(b-a)*t;} static inline v3 mix3(v3 a,v3 b,float t){return add(mul(a,1-t),mul(b,t));}
static inline float sst(float a,float b,float x){float t=sat((x-a)/(b-a));return t*t*(3-2*t);}
static inline float hsh(int x,int y,int z){unsigned h=(unsigned)x*374761393u+(unsigned)y*668265263u+(unsigned)z*2147483647u*3u;h=(h^(h>>13))*1274126177u;return ((h^(h>>16))&0xffffff)/16777215.f;}
static float vn(v3 p){int x=(int)floorf(p.x),y=(int)floorf(p.y),z=(int)floorf(p.z);float a=p.x-x,b=p.y-y,c=p.z-z;a=a*a*(3-2*a);b=b*b*(3-2*b);c=c*c*(3-2*c);
#define H(i,j,k) hsh(x+i,y+j,z+k)
 return mixf(mixf(mixf(H(0,0,0),H(1,0,0),a),mixf(H(0,1,0),H(1,1,0),a),b),mixf(mixf(H(0,0,1),H(1,0,1),a),mixf(H(0,1,1),H(1,1,1),a),b),c);}
// 环境：上面一块大柔光，左边一条，右后一条
static v3 env(v3 r,float rough){float s=.06f+.5f*rough;
 float top=sst(.55f-s,.75f+s,r.y),left=sst(.45f-s,.7f+s,-r.x)*sst(-.5f-s,.1f+s,r.y),right=sst(.5f-s,.8f+s,r.x)*sst(-.2f-s,.3f+s,-r.z+.3f);
 v3 c=V(.035f,.038f,.042f);c=add(c,mul(V(.82f,.88f,.95f),top*.75f));c=add(c,mul(V(.80f,.87f,.95f),left*.8f));c=add(c,mul(V(.95f,.95f,.95f),right*.45f));return c;}
static float D(float nh,float a){float a2=a*a,d=nh*nh*(a2-1)+1;return a2/(3.14159f*d*d+1e-7f);}
static float G(float nv,float nl,float a){float k=a*.5f;return .25f/((nv*(1-k)+k)*(nl*(1-k)+k)+1e-5f);}
static v3 lit(v3 N,v3 Vw,v3 L,v3 col,float met,float rough,float wrap){float nl=dot(N,L),d=sat((nl+wrap)/(1+wrap));v3 out=mul(col,d*(1-met));float nls=sat(nl);
 if(nls>0){v3 h=nrm(add(L,Vw));float nh=sat(dot(N,h)),vh=sat(dot(Vw,h)),nv=sat(dot(N,Vw))+1e-3f,a=rough*rough,f=powf(1-vh,5);v3 F0=mix3(V(.04f,.04f,.04f),col,met),F=add(F0,mul(sub(V(1,1,1),F0),f));out=add(out,mul(F,D(nh,a)*G(nv,nls,a)*nls*3.14159f));}return out;}
#define NA 20
// 每个点 20 个数：世界坐标3 法线3 颜色3 粗糙1 金属1 细节1 暗部1 原来的位置3 纤维方向3 自己发光1
static void tri(const float*a,const float*b,const float*c,const float*A,const float*B,const float*C,int W,int H,float*zb,int id,int*ib,float*bb){
 float minx=fminf(a[0],fminf(b[0],c[0])),maxx=fmaxf(a[0],fmaxf(b[0],c[0])),miny=fminf(a[1],fminf(b[1],c[1])),maxy=fmaxf(a[1],fmaxf(b[1],c[1]));
 int x0=(int)fmaxf(0,floorf(minx)),x1=(int)fminf(W-1,ceilf(maxx)),y0=(int)fmaxf(0,floorf(miny)),y1=(int)fminf(H-1,ceilf(maxy));
 float ar=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);if(fabsf(ar)<1e-9f)return;float ia=1/ar;
 for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f;float w0=((b[0]-px)*(c[1]-py)-(b[1]-py)*(c[0]-px))*ia,w1=((c[0]-px)*(a[1]-py)-(c[1]-py)*(a[0]-px))*ia,w2=1-w0-w1;
  if(w0<0||w1<0||w2<0)continue;float iz=w0*a[2]+w1*b[2]+w2*c[2];int k=y*W+x;if(iz>zb[k]){zb[k]=iz;if(ib){ib[k]=id;float p0=w0*a[2]/iz,p1=w1*b[2]/iz;bb[k*2]=p0;bb[k*2+1]=p1;}}}}
// cam: 眼睛3 右3 上3 前3 焦距(像素) 中心x 中心y ; key: 主光方向3(世界) ; box: 影子范围 中心3 半径1
void render(const float*vt,int nv,const int*ix,int nt,const float*cam,const float*lt,const float*box,int W,int H,int SM,float*out,float*depth,const float*fm){
 v3 eye=V(cam[0],cam[1],cam[2]),R=V(cam[3],cam[4],cam[5]),U=V(cam[6],cam[7],cam[8]),F=V(cam[9],cam[10],cam[11]);float fo=cam[12],cx=cam[13],cy=cam[14];
 v3 L=nrm(V(lt[0],lt[1],lt[2])),R1=nrm(V(lt[3],lt[4],lt[5])),R2=nrm(V(lt[6],lt[7],lt[8]));float kk=lt[9],fl=lt[10],r1=lt[11],r2=lt[12],fog=lt[13],fibre=lt[14],glow=lt[15];
 float*s=malloc(sizeof(float)*3*nv),*ss=malloc(sizeof(float)*3*nv);v3 la=nrm(crs(fabsf(L.y)>.95f?V(1,0,0):V(0,1,0),L)),lb=crs(L,la),bc=V(box[0],box[1],box[2]);float br=box[3];
 #pragma omp parallel for
 for(int i=0;i<nv;i++){const float*p=vt+i*NA;v3 w=V(p[0],p[1],p[2]),d=sub(w,eye);float z=dot(d,F);if(z<.02f)z=.02f;s[i*3]=cx+fo*dot(d,R)/z;s[i*3+1]=cy-fo*dot(d,U)/z;s[i*3+2]=1/z;
  v3 q=sub(w,bc);ss[i*3]=(dot(q,la)/br*.5f+.5f)*SM;ss[i*3+1]=(dot(q,lb)/br*.5f+.5f)*SM;ss[i*3+2]=dot(q,L)+10;}
 float*zs=calloc(SM*SM,4);for(int t=0;t<nt;t++){const int*q=ix+t*3;tri(ss+q[0]*3,ss+q[1]*3,ss+q[2]*3,0,0,0,SM,SM,zs,t,0,0);}
 float*zb=calloc(W*H,4);int*ib=malloc(4*W*H);float*bb=malloc(8*W*H);memset(ib,-1,4*W*H);
 for(int t=0;t<nt;t++){const int*q=ix+t*3;const float*a=vt+q[0]*NA,*b=vt+q[1]*NA,*c=vt+q[2]*NA;
  float za=dot(sub(V(a[0],a[1],a[2]),eye),F),zz=dot(sub(V(b[0],b[1],b[2]),eye),F),zc=dot(sub(V(c[0],c[1],c[2]),eye),F);if(za<.03f||zz<.03f||zc<.03f)continue;tri(s+q[0]*3,s+q[1]*3,s+q[2]*3,0,0,0,W,H,zb,t,ib,bb);}
 #pragma omp parallel for schedule(dynamic,8)
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){int k=y*W+x;float*o=out+k*3;if(depth)depth[k]=zb[k]>0?1/zb[k]:0;if(ib[k]<0)continue;
  const int*q=ix+ib[k]*3;const float*a=vt+q[0]*NA,*b=vt+q[1]*NA,*c=vt+q[2]*NA;float u=bb[k*2],v=bb[k*2+1],w=1-u-v,p[NA];for(int j=0;j<NA;j++)p[j]=a[j]*u+b[j]*v+c[j]*w;
  v3 P=V(p[0],p[1],p[2]),N=nrm(V(p[3],p[4],p[5])),Vw=nrm(sub(eye,P)),col=V(p[6],p[7],p[8]);float rough=p[9],met=p[10],det=p[11],ao=p[12],em=p[19],fib=1;v3 rp=V(p[13],p[14],p[15]);
  if(dot(N,Vw)<0&&dot(N,Vw)>-.25f){N=nrm(add(N,mul(Vw,-dot(N,Vw)+.02f)));}else if(dot(N,Vw)<0)N=mul(N,-1);
  if(det>.5f&&det<1.5f){ // 肌肉：顺着纤维的细纹
   v3 f=V(p[16],p[17],p[18]);float fm=sqrtf(dot(f,f));if(fm>.05f&&fibre>0){f=mul(f,1/fm);v3 g1=nrm(crs(fabsf(f.y)>.9f?V(1,0,0):V(0,1,0),f)),g2=crs(f,g1);float e=.0006f;
     #define HT(P0) ({v3 _p=(P0);v3 _q=V(dot(_p,g1)*420,dot(_p,g2)*420,dot(_p,f)*22);float _w=vn(mul(_p,38.f));v3 _q2=V(_q.x*.37f+_w*2.2f,_q.y*.37f+_w*1.7f,_q.z*.5f);.45f*vn(_q)+.75f*vn(_q2);})
     float h0=HT(rp),h1=HT(add(rp,mul(g1,e))),h2=HT(add(rp,mul(g2,e)));float am=.00055f*fibre*sat(fm*1.4f);v3 gr=add(mul(g1,(h1-h0)/e*am),mul(g2,(h2-h0)/e*am));
     // 原来的方向近似当成现在的方向：细纹很小，看不出差别
     N=nrm(sub(N,sub(gr,mul(N,dot(gr,N)))));col=mul(col,.93f+.12f*h0);fib=.62f+.62f*h0;}}
  else if(det>=1.5f&&det<2.5f){float n1=vn(mul(rp,900.f))-.5f,n2=vn(mul(rp,260.f))-.5f;N=nrm(add(N,V(n1*.16f+n2*.08f,(vn(mul(rp,870.f))-.5f)*.16f,n2*.1f)));col=mul(col,1+.35f*n1+.2f*n2);} // 橡胶、皮
  else if(det>=2.5f&&det<3.5f){float n1=vn(V(rp.x*30,rp.y*900,rp.z*900))-.5f;rough=sat(rough+n1*.18f);N=nrm(add(N,V(0,n1*.05f,n1*.05f)));} // 拉丝钢
  else if(det>6.5f){float n1=sinf(rp.y*5200)*sinf((rp.x+rp.z)*3600);N=nrm(add(N,V(n1*.05f,n1*.05f,(vn(mul(rp,700.f))-.5f)*.10f)));col=mul(col,.94f+.12f*vn(mul(rp,520.f)));}
  else if(det>=3.5f&&det<4.5f){float a1=sinf((rp.x+rp.y*1.0f+rp.z)*2600),a2=sinf((rp.x-rp.y-rp.z)*2600);float hh=a1*a2;N=nrm(add(N,V(a1*.18f,a2*.18f,hh*.1f)));col=mul(col,.8f+.2f*hh);} // 滚花
  float sh=1;{v3 qq=sub(add(P,mul(N,.006f)),bc);float sx=(dot(qq,la)/br*.5f+.5f)*SM,sy=(dot(qq,lb)/br*.5f+.5f)*SM,sz=dot(qq,L)+10,hit=0;int cn=0;for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){int X=(int)(sx+i*1.6f),Y=(int)(sy+j*1.6f);cn++;if(X<0||Y<0||X>=SM||Y>=SM)continue;float dd=zs[Y*SM+X]-sz;if(zs[Y*SM+X]>0&&dd>.004f)hit+=1;}sh=1-hit/cn;}
  v3 res;
  if(fog<0){ // 白天
   float nv=sat(dot(N,Vw)),up=N.y*.5f+.5f;
   if(det>=5&&det<6.5f){float r=sqrtf((P.x-bc.x)*(P.x-bc.x)+(P.z-bc.z)*(P.z-bc.z)),fa=1-sst(.55f,1.7f,r);float k=1-.34f*(1-sh)*fa;o[0]=o[1]=o[2]=-k;continue;}
   int skin=(det>.5f&&det<1.5f)||det>6.5f;float hot=em>0?powf(em/.050f,1/1.4f):0;
   v3 c=col;if(skin)c=mul(col,2.5f);if(hot>0){float hk=powf(sat(hot),.55f);c=mix3(c,mul(V(.66f,.012f,.012f),.35f+.65f*ao),hk);}
   v3 r0=mul(lit(N,Vw,L,c,met,rough,skin?.12f:.05f),1.75f*(.12f+.88f*sh));
   v3 amb=mul(had(c,mix3(V(.34f,.35f,.37f),V(.92f,.94f,.97f),up)),.62f*(1-met)*(.25f+.75f*ao));
   v3 rf=sub(mul(N,2*dot(N,Vw)),Vw),F0=mix3(V(.04f,.04f,.04f),c,met);float fr=powf(1-nv,5)*(1-rough*.7f);v3 rl=V(dot(rf,R),rf.y,-dot(rf,F));v3 ev=had(add(mul(env(rl,rough),1.1f),V(.30f,.31f,.32f)),add(F0,mul(V(1,1,1),fr*.30f)));ev=mul(ev,ao);
   v3 rm=mul(lit(N,Vw,R1,c,met,rough,0),.55f);
   res=add(add(r0,amb),add(ev,rm));res=mul(res,.45f+.55f*ao);res=mul(res,.86f);
   o[0]=res.x;o[1]=res.y;o[2]=res.z;continue;}
  if(det>=5&&det<6.5f){ // 地面：只有一圈淡光和影子
   float r=sqrtf((P.x-bc.x)*(P.x-bc.x)+(P.z-bc.z)*(P.z-bc.z)),fa=1-sst(.25f,1.55f,r);float gl=powf(sat(dot(nrm(add(L,Vw)),N)),18)*.25f;res=mul(V(.052f,.056f,.062f),(.35f+.65f*sh)*(1+gl*3)*fa*(.9f+.2f*vn(mul(P,240.f))));res=mul(res,kk*.42f);
  } else {
   float nv=sat(dot(N,Vw));v3 la1=mul(lit(N,Vw,L,col,met,rough,det<1.5f&&det>.5f?.18f:.05f),kk*sh);
   float up=N.y*.5f+.5f;v3 amb=mul(had(col,mix3(V(.10f,.105f,.115f),V(.36f,.38f,.41f),up)),fl*(1-met)*ao);
   v3 rf=sub(mul(N,2*dot(N,Vw)),Vw),F0=mix3(V(.04f,.04f,.04f),col,met);float fr=powf(1-nv,5)*(1-rough*.7f);v3 rl=V(dot(rf,R),rf.y,-dot(rf,F));v3 ev=had(env(rl,rough),add(F0,mul(V(1,1,1),fr*.35f)));ev=mul(ev,ao);
   v3 rm=add(mul(lit(N,Vw,R1,col,met,rough,.0f),r1),mul(lit(N,Vw,R2,col,met,rough,.0f),r2));rm=mul(rm,.35f+.65f*ao);
   res=add(add(la1,amb),add(ev,rm));res=mul(res,.55f+.45f*ao);
   if(em>0){res=add(res,mul(V(1.f,.03f,.02f),em*glow*(.35f+.65f*nv)*(.5f+.5f*ao)));}
  }
  if(fm&&(det<5||det>6.5f)){ v3 A=V(fm[0],fm[1],fm[2]),B=V(fm[3],fm[4],fm[5]),ab=sub(B,A),ap=sub(P,A);float t=sat(dot(ap,ab)/(dot(ab,ab)+1e-6f)),ds=sqrtf(dot(sub(ap,mul(ab,t)),sub(ap,mul(ab,t)))),w=fm[7]*(1-sst(fm[6]*.45f,fm[6]*1.3f,ds)),nv=sat(dot(N,Vw)),hot=em>0?powf(em/.050f,1/1.4f):0;int skin=det>.5f&&det<1.5f||det>6.5f;
   v3 cool=V(.62f,.80f,.90f);float side=.5f+.5f*dot(N,R),top=N.y*.5f+.5f;
   if(skin){ float g=.299f*col.x+.587f*col.y+.114f*col.z;if(hot>0)g=mixf(g,.2f,sat(hot));float wrap=sat((dot(N,L)+.35f)/1.35f)*(.35f+.65f*sh),body=(.020f+.115f*wrap+.035f*top)*(.45f+.55f*ao)*(g/.2f)*mixf(1.f,fib,.35f);
     float edge=powf(1-nv,2.6f),thin=powf(1-nv,1.3f);
     res=mul(V(.80f,.88f,.90f),body*mixf(fm[8],1.f,w));
     res=add(res,mul(cool,(edge*.95f*(.30f+.70f*top)+thin*.135f+.012f)*w*fm[9]));res=add(res,mul(cool,edge*.050f*(1-w)));
     if(hot>.02f){float k=sat(hot);v3 red=mix3(V(.66f,.010f,.010f),V(1.f,.16f,.12f),edge);res=mix3(res,mul(red,(.165f+.43f*wrap+.40f*thin)*mixf(.34f,1.f,w)*fm[10]*mixf(1.f,fib,.75f)*(.6f+.4f*ao)),k*.95f);}
   } else {res=mul(res,mixf(fm[8]*.8f,.85f,w));res=add(res,mul(cool,powf(1-nv,3)*.05f*w));}
  } else if(fm){res=mul(res,fm[11]);}
  float zd=dot(sub(P,eye),F);if(fog>0){float t=1-expf(-fog*fmaxf(0,zd-lt[16]));res=mul(res,1-t);}
  o[0]=res.x;o[1]=res.y;o[2]=res.z;}
 free(s);free(ss);free(zs);free(zb);free(ib);free(bb);}

// 只算远近，不上色：看有没有被挡住
void shade0(const float*vt,int nv,const int*ix,int nt,const float*cam,int W,int H,float*depth){
 v3 eye=V(cam[0],cam[1],cam[2]),R=V(cam[3],cam[4],cam[5]),U=V(cam[6],cam[7],cam[8]),F=V(cam[9],cam[10],cam[11]);float fo=cam[12],cx=cam[13],cy=cam[14];float*s=malloc(12*nv),*zb=calloc(W*H,4);
 for(int i=0;i<nv;i++){const float*p=vt+i*NA;v3 d=sub(V(p[0],p[1],p[2]),eye);float z=dot(d,F);if(z<.02f)z=.02f;s[i*3]=cx+fo*dot(d,R)/z;s[i*3+1]=cy-fo*dot(d,U)/z;s[i*3+2]=1/z;}
 for(int t=0;t<nt;t++){const int*q=ix+t*3;if(s[q[0]*3+2]>30||s[q[1]*3+2]>30||s[q[2]*3+2]>30)continue;tri(s+q[0]*3,s+q[1]*3,s+q[2]*3,0,0,0,W,H,zb,t,0,0);}
 for(int k=0;k<W*H;k++)depth[k]=zb[k]>0?1/zb[k]:0;free(s);free(zb);}
