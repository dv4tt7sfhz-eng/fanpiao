# 鞋和袜子：照着脚的大小算出来的，跟着脚踝和脚趾一起动
import numpy as np
from fig import *
from scipy.interpolate import PchipInterpolator as PC
S0=np.array([.074,-.0745,.016]);T0=np.array([.134,-.0745,.243]);AX=T0-S0;LEN=np.linalg.norm(AX);AX/=LEN;SIDE=np.cross([0,1.,0],AX)   # SIDE 朝外
def nrm(a): return a/np.linalg.norm(a,axis=-1,keepdims=True).clip(1e-9)
def smooth01(a,b,x): t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def grid(n,m,close=False):
    i=np.arange(n*m).reshape(n,m);j=np.concatenate([i,i[:,:1]],1) if close else i;return np.stack([j[:-1,:-1],j[1:,:-1],j[1:,1:],j[:-1,:-1],j[1:,1:],j[:-1,1:]],-1).reshape(-1,3)
# 脚底外形：外侧、内侧各离中线多远（米），沿着脚长 0..1
# 从真的脚量：每一段最外最里
def feet():
    m=(P0[:,0]>0)&(P0[:,1]<.02);q=P0[m]-S0;u=q@AX/LEN;v=q@SIDE;s=np.linspace(.03,.97,18);o=[];n=[]
    for a in s: k=np.abs(u-a)<.04;o.append(v[k].max() if k.any() else 0);n.append(-v[k].min() if k.any() else 0)
    return s,np.array(o),np.array(n)
fs,fo,fi=feet()
kn=np.array([0,.025,.07,.16,.30,.45,.60,.72,.82,.90,.955,.985,1.0])
OUT=PC(kn,[.0,.0165,.0285,.0350,.0355,.0385,.0465,.0500,.0480,.0410,.0290,.0165,.0]);INN=PC(kn,[.0,.0165,.0285,.0345,.0320,.0310,.0385,.0450,.0455,.0400,.0290,.0165,.0])
TOP=PC([0,.03,.10,.22,.34,.44,.56,.68,.80,.90,.965,1.0],[.074,.079,.080,.082,.088,.094,.0835,.067,.0535,.0465,.0375,.024])
SH=.021 # 鞋底厚
def outline(n=72):
    """绕鞋底一圈：u, v"""
    a=np.linspace(0,1,n//2+1);u=.5-.5*np.cos(a*np.pi);o=np.stack([u,OUT(u)],1);i=np.stack([u[::-1],-INN(u[::-1])],1)[1:-1];return np.concatenate([o,i])
def world_(u,v,y): return S0+np.asarray(u)[...,None]*LEN*AX+np.asarray(v)[...,None]*SIDE+np.asarray(y)[...,None]*np.array([0,1.,0])
def fnormal(P,F):
    n=np.zeros_like(P);f=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]])
    for k in range(3): np.add.at(n,F[:,k],f)
    return nrm(n)
def build():
    PS=[];FS=[];CS=[];o=0
    def add(P,F,c,out=None):
        nonlocal o
        P=P.reshape(-1,3);F=np.asarray(F);N=fnormal(P,F)
        if out is not None and (N*(P-out)).sum()<0: F=F[:,::-1]
        PS.append(P);FS.append(F+o);CS.append(np.broadcast_to(np.asarray(c,float).reshape(-1,3),P.shape).copy());o+=len(P)
    mid=world_(.45,0,.03)
    # 鞋面：一段一段的拱
    nu,nt=61,41;a=np.linspace(0,1,nu);u=.5-.5*np.cos(a*np.pi);u=np.clip(u,.0015,.9985);th=np.linspace(0,np.pi,nt);U,TH=np.meshgrid(u,th,indexing='ij')
    C=np.cos(TH);Sn=np.sin(TH);w=np.where(C>0,OUT(U),INN(U));inset=.0022;pw=.62+.18*smooth01(.45,.75,U)
    # 侧面先直着往上，再往里收成鞋面
    v=np.sign(C)*np.abs(C)**(pw*.72)*np.maximum(w-inset,.0004)*(1-.16*Sn*smooth01(.75,.2,U));y=SH*.72+(TOP(U)-SH*.72)*Sn**(.92-.12*smooth01(.5,.8,U))
    P=world_(U,v,y);base=np.array([.070,.073,.078]);dark=np.array([.046,.048,.053]);lite=np.array([.092,.096,.102])
    col=np.tile(base,(nu,nt,1));s=np.sin(TH)
    tong=(U>.40)&(U<.755)&(np.abs(C)<.30-.10*smooth01(.4,.75,U));cap=U>.845;heel=(U<.13);side=(s<.55)&(U>.16)&(U<.60)&(np.abs(U-.36-.18*(s-.2))<.11)
    col[cap]=lite;col[heel]=dark;col[tong]=dark*.9;col[side]=lite*.93
    add(P,grid(nu,nt),col.reshape(-1,3),mid)
    # 缝线：沿着分块边上一条细细的凸起
    def tube(L,r,c,n=7,taper=False):
        L=np.asarray(L,float);t=nrm(np.gradient(L,axis=0));b=nrm(np.cross(t,[.13,1,.21]));d=np.cross(t,b);an=np.linspace(0,2*np.pi,n,endpoint=False);R=r*np.ones(len(L))
        if taper: R=R*np.sin(np.linspace(.12,np.pi-.12,len(L)))**.5
        Q=L[:,None]+R[:,None,None]*(np.cos(an)[None,:,None]*b[:,None]+np.sin(an)[None,:,None]*d[:,None]);F=grid(len(L),n,True);N=fnormal(Q.reshape(-1,3),F)
        if (N*(Q-L[:,None]).reshape(-1,3)).sum()<0: F=F[:,::-1]
        add(Q,F,c)
    def surf(u_,t_,lift=0): # 鞋面上的点
        u_=np.asarray(u_,float);t_=np.asarray(t_,float);c_,s_=np.cos(t_),np.sin(t_);w_=np.where(c_>0,OUT(u_),INN(u_));p_=.62+.18*smooth01(.45,.75,u_);vv=np.sign(c_)*np.abs(c_)**(p_*.72)*np.maximum(w_-inset,.0004)*(1-.16*s_*smooth01(.75,.2,u_));yy=SH*.72+(TOP(u_)-SH*.72)*s_**(.92-.12*smooth01(.5,.8,u_));q=world_(u_,vv,yy);out=nrm(q-world_(u_,np.zeros_like(u_),np.full_like(u_,.012)));return q+out*np.asarray(lift)[...,None] if np.ndim(lift) else q+out*lift
    t=np.linspace(.18,np.pi-.18,34);tube(surf(np.full(34,.848),t,.0006),.0011,base*1.1)
    for sg in(1,-1): # 鞋眼片的边
        q=np.linspace(.41,.76,26);ang=np.arccos(np.clip(sg*(.33-.11*smooth01(.4,.75,q)),-1,1));tube(surf(q,ang,.0008),.0014,lite*1.05)
    # 鞋带：五道横的，中间交叉
    lace=np.array([.30,.31,.32])
    R=np.linspace(.455,.725,6)
    for k,r in enumerate(R):
        e=.36-.10*smooth01(.4,.75,np.array(r));a0,a1=np.arccos(e),np.arccos(-e);t=np.linspace(a0,a1,15);d=(R[1]-R[0])*.5
        if k<len(R)-1:
            tube(surf(np.linspace(r,r+d*1.9,15),t,.0034+.0022*np.sin(np.linspace(0,np.pi,15))),.0021,lace,6);tube(surf(np.linspace(r+d*1.9,r,15),t,.0050+.0026*np.sin(np.linspace(0,np.pi,15))),.0021,lace,6)
    # 蝴蝶结：两个圈和两根头
    top=surf(np.array([.448]),np.array([np.pi/2]),.0055)[0]
    for sg in(1,-1):
        z=np.linspace(0,1,20);loop=top+np.outer(np.sin(z*np.pi)*.030*sg,SIDE)+np.outer(np.sin(z*2*np.pi)*.008-np.sin(z*np.pi)*.004,AX)+np.outer(-.012*np.sin(z*np.pi)**1.5+.002,[0,1,0]);tube(loop,.0020,lace,6)
        z=np.linspace(0,1,12);tail=top+np.outer(z*.026*sg,SIDE)+np.outer(z*.026,AX)+np.outer(-.020*z**1.4+.003*np.sin(z*np.pi),[0,1,0]);tube(tail,.0019,lace,6)
    # 鞋底：一圈，侧面微微鼓出来，下面收一点
    ol=outline(84);n=len(ol);ring=[]
    prof=[(-.006,.0000),(-.0008,.0008),(.0016,.0035),(.0026,.0085),(.0026,.0145),(.0018,.0185),(-.0006,.0212),(-.0060,.0218)]
    ctr=np.stack([ol[:,0]*LEN,ol[:,1]],1);tg=np.roll(ctr,-1,0)-np.roll(ctr,1,0);nn=nrm(np.stack([tg[:,1],-tg[:,0]],1));
    if ((ctr-ctr.mean(0))*nn).sum()<0: nn=-nn
    spring=lambda uu:.010*smooth01(.80,1.0,uu)**1.3
    for off,yy in prof:
        c=ctr+nn*off;uu=c[:,0]/LEN;ring.append(world_(uu,c[:,1],yy+spring(uu)*(1-.35*yy/.022)))
    ring=np.array(ring);sole=np.array([.33,.34,.35]);cs=np.tile(sole,(len(prof),n,1));cs[0:2]*=.45;cs[4]*=.80
    add(ring,grid(len(prof),n,True),cs.reshape(-1,3),world_(.5,0,.01))
    bt=np.concatenate([ring[0],[ring[0].mean(0)]]);add(bt,[[i,(i+1)%n,n] for i in range(n)],[.10,.10,.105],world_(.5,0,.05))
    ns=o                                   # 上面都是鞋
    # 袜子：照小腿一圈量出来，往外放一点
    leg=(P0[:,0]>0);ys=np.linspace(-.012,.158,32);ang=np.linspace(0,2*np.pi,40,endpoint=False);rows=[]
    for y0 in ys:
        q=P0[leg&(np.abs(P0[:,1]-y0)<.014)];q=q[(q[:,2]<.115+.2*max(0,.03-y0))];c=np.array([(q[:,0].max()+q[:,0].min())/2,(q[:,2].max()+q[:,2].min())/2]);d=q[:,[0,2]]-c;r=np.array([max((d@np.array([np.cos(x),np.sin(x)])).max(),.02) for x in ang]);rows.append((c,r))
    Cc=np.array([r[0] for r in rows]);Rr=np.array([r[1] for r in rows])
    from scipy.ndimage import gaussian_filter
    Cc=gaussian_filter(Cc,(3,0),mode='nearest');Rr=gaussian_filter(Rr,(2.4,2.2),mode=['nearest','wrap'])+.0042
    rib=1+.0*ang;cuff=ys>.118;Rr=Rr+np.where(cuff[:,None],.0014,0)+.0006*np.cos(ang*20)[None]*np.where(cuff,1.,.35)[:,None];Rr[-1]-=.0055
    SP=np.stack([Cc[:,0,None]+Rr*np.cos(ang),np.repeat(ys[:,None],len(ang),1),Cc[:,1,None]+Rr*np.sin(ang)],-1);sk=np.array([.026,.027,.030]);sc_=np.tile(sk,(len(ys),len(ang),1));st=(np.abs(ys-.134)<.0035)|(np.abs(ys-.1445)<.0030);sc_[st]=[.085,.088,.094]
    add(SP,grid(len(ys),len(ang),True),sc_.reshape(-1,3),np.array([Cc[:,0].mean(),.08,Cc[:,1].mean()]))
    # 鞋口：软软的一圈
    y1=.0065;k=np.abs(ys-y1).argmin();L=np.stack([Cc[k,0]+(Rr[k]-.0005)*np.cos(ang),y1+.009*np.cos(ang-np.arctan2(AX[2],AX[0]))*.9,Cc[k,1]+(Rr[k]-.0005)*np.sin(ang)],-1);L=np.concatenate([L,L[:2]]);tube(L,.0066,dark*1.15,10)
    P=np.concatenate(PS);F=np.concatenate(FS);C=np.concatenate(CS);N=fnormal(P,F)
    wj=np.zeros((len(P),4));ji=np.zeros((len(P),4),int);uu=(P-S0)@AX/LEN;shoe=np.zeros(len(P),bool);shoe[:ns]=True;kk=len(L)*10;shoe[-kk:]=True
    tw=smooth01(.60,.80,uu)*shoe;sw=np.where(shoe,smooth01(.028,.060,P[:,1])*smooth01(.5,.3,uu)*.25,smooth01(.010,.075,P[:,1]))
    ji[:]=[IDX['foot_l'],IDX['toes_l'],IDX['shin_l'],IDX['foot_l']];wj[:,1]=tw;wj[:,2]=sw*(1-tw);wj[:,0]=1-wj[:,1]-wj[:,2]
    ao=np.ones(len(P));ao*=.55+.45*smooth01(-.074,-.045,P[:,1])
    # 右脚：左右反过来
    P2=P*[-1,1,1];N2=N*[-1,1,1];F2=F[:,::-1]+len(P);jr=np.array([IDX['foot_r'],IDX['toes_r'],IDX['shin_r'],IDX['foot_r']]);ji2=np.tile(jr,(len(P),1))
    return dict(P=np.r_[P,P2],N=np.r_[N,N2],F=np.r_[F,F2].astype('i4'),C=np.r_[C,C],J=np.r_[ji,ji2],W=np.r_[wj,wj],A=np.r_[ao,ao])
SHOE=build()
# 光脚藏起来：袜子以下的都不画
_h=P0[:,1]<.120
BARE=IX[~_h[IX].all(1)]
def skinS(q,root):
    from rig import world,qr
    W,T=world(q,root);s=SHOE;p=np.zeros_like(s['P']);n=np.zeros_like(p)
    for k in range(4):
        j=s['J'][:,k];w=s['W'][:,k:k+1];p+=w*(T[j]+qr(W[j],s['P']-POS[j]));n+=w*qr(W[j],s['N'])
    return p,nrm(n)
def shoes(q,root):
    p,n=skinS(q,root);s=SHOE;v=np.zeros((len(p),20),'f4');v[:,:3]=p;v[:,3:6]=n;v[:,6:9]=s['C'];v[:,9]=.62;v[:,11]=7;v[:,12]=s['A'];v[:,13:16]=s['P'];return v,s['F']
if __name__=='__main__': print(len(SHOE['P']),len(SHOE['F']),len(IX),len(BARE))
