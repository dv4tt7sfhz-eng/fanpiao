#include <math.h>
#include <string.h>
// 一批姿势一起算：每个关节的世界位置和朝向。规则和开源人体的说明一样
typedef double d;
static void qm(const d*a,const d*b,d*o){d x=a[3]*b[0]+a[0]*b[3]+a[1]*b[2]-a[2]*b[1],y=a[3]*b[1]-a[0]*b[2]+a[1]*b[3]+a[2]*b[0],z=a[3]*b[2]+a[0]*b[1]-a[1]*b[0]+a[2]*b[3],w=a[3]*b[3]-a[0]*b[0]-a[1]*b[1]-a[2]*b[2];o[0]=x;o[1]=y;o[2]=z;o[3]=w;}
static void rot(const d*q,const d*v,d*o){d t0=2*(q[1]*v[2]-q[2]*v[1]),t1=2*(q[2]*v[0]-q[0]*v[2]),t2=2*(q[0]*v[1]-q[1]*v[0]);d a=v[0]+q[3]*t0+q[1]*t2-q[2]*t1,b=v[1]+q[3]*t1+q[2]*t0-q[0]*t2,c=v[2]+q[3]*t2+q[0]*t1-q[1]*t0;o[0]=a;o[1]=b;o[2]=c;}
static d cl(d x,d a,d b){return x<a?a:x>b?b:x;}
static d rh(d x){return cl((x-30)*.36,0,55);}
// nd 个转动：dj 哪个关节、da 轴；ang [B][nd] 度；nj 关节 par 父 pos 位置；arm/scap 左右各一个：手臂关节、肩胛关节、肩胛 upward 是第几个转动、手臂骨头方向
void fk(int B,int nd,const int*dj,const d*da,const d*ang,const d*root,int nj,const int*par,const d*pos,const int*arm,const int*scap,const int*up,const d*bone,d*Q,d*T,d*Lq){
 for(int b=0;b<B;b++){d*q=Lq+b*nj*4;for(int j=0;j<nj;j++){q[j*4]=q[j*4+1]=q[j*4+2]=0;q[j*4+3]=1;}
  const d*A=ang+b*nd;d rad=M_PI/360;
  for(int i=0;i<nd;i++){d a=A[i];if(a==0)continue;d s=sin(a*rad),r[4]={da[i*3]*s,da[i*3+1]*s,da[i*3+2]*s,cos(a*rad)};qm(q+dj[i]*4,r,q+dj[i]*4);}
  for(int k=0;k<2;k++){int a=arm[k],s=scap[k];d v[3];rot(q+a*4,bone+k*3,v);d c=bone[k*3]*v[0]+bone[k*3+1]*v[1]+bone[k*3+2]*v[2];d li=acos(cl(c,-1,1))*180/M_PI,be=asin(cl(-v[2],0,1))*180/M_PI,t=rh(li)-2*rh(be);
   // 肩胛按 protraction、elevation、upward 的顺序，upward 在最里面，直接接着乘
   int i=up[k];d sn=sin(t*rad),r[4]={da[i*3]*sn,da[i*3+1]*sn,da[i*3+2]*sn,cos(t*rad)};qm(q+s*4,r,q+s*4);d iv[4]={-q[s*4],-q[s*4+1],-q[s*4+2],q[s*4+3]};qm(iv,q+a*4,q+a*4);}
  d*W=Q+b*nj*4,*P=T+b*nj*3;for(int j=0;j<nj;j++){int p=par[j];if(p<0){memcpy(W+j*4,q+j*4,32);for(int c=0;c<3;c++)P[j*3+c]=pos[j*3+c]+root[b*3+c];}
   else{qm(W+p*4,q+j*4,W+j*4);d o[3]={pos[j*3]-pos[p*3],pos[j*3+1]-pos[p*3+1],pos[j*3+2]-pos[p*3+2]},r[3];rot(W+p*4,o,r);for(int c=0;c<3;c++)P[j*3+c]=P[p*3+c]+r[c];}}}}
