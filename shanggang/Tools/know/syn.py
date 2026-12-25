# 用自己的 3D 动作做出「手表会看到什么」：加速度（连重力，单位 g）和转动（弧度/秒）
import pickle,numpy as np
T=pickle.load(open('/home/claude/sg/rec/track.pkl','rb'));DT=.08;SUB=4;H=DT/SUB
LOOP=dict(lunge=(6.,2),bwlunge=(6.4,2),climber=(1.9,1),burpee=(5.4,1),plank=(4,1),sideplank=(4,1))      # 一圈几秒、一圈几次
FROM1={'bench','closebench','dbbench','fly','incline'}
DOWN={'squat','frontsquat','airsquat','sumo','bulgarian','rdl','pushup','narrowpush','bench','closebench','dbbench','fly','overhead','incline','dbrdl','dips','pike','legpress'}
def ss(x): x=np.clip(x,0,1);return x*x*x*(x*(6*x-15)+10)
def rx(a): c,s=np.cos(a),np.sin(a);return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def rand_small(rng,deg):
    v=rng.normal(size=3);v/=np.linalg.norm(v);a=np.radians(abs(rng.normal(0,deg)));K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]);return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
def orth(F):
    x=F[...,0,:];x=x/np.linalg.norm(x,axis=-1,keepdims=True);z=F[...,2,:];z=z-(z*x).sum(-1,keepdims=True)*x;z/=np.linalg.norm(z,axis=-1,keepdims=True);return np.stack([x,np.cross(z,x),z],-2)
def tov(R):
    c=np.clip((np.trace(R,axis1=1,axis2=2)-1)/2,-1,1);a=np.arccos(c);v=np.stack([R[:,2,1]-R[:,1,2],R[:,0,2]-R[:,2,0],R[:,1,0]-R[:,0,1]],-1);n=np.linalg.norm(v,axis=1);return v*(a/np.maximum(n,1e-9))[:,None]
def toR(v):
    a=np.linalg.norm(v,axis=1);u=v/np.maximum(a,1e-9)[:,None];K=np.zeros((len(v),3,3));K[:,0,1]=-u[:,2];K[:,0,2]=u[:,1];K[:,1,0]=u[:,2];K[:,1,2]=-u[:,0];K[:,2,0]=-u[:,1];K[:,2,1]=u[:,0];return np.eye(3)+np.sin(a)[:,None,None]*K+(1-np.cos(a))[:,None,None]*(K@K)
def lerp(ts,A,u):
    i=np.clip(np.searchsorted(ts,u,side='right')-1,0,len(ts)-2);f=((u-ts[i])/(ts[i+1]-ts[i]));f=f.reshape((-1,)+(1,)*(A.ndim-1));return A[i]*(1-f)+A[i+1]*f
def make(k,rng,n,side='_r',gyro=True,where=(.55,1.0)):
    """n 格。返回 n×6"""
    o=T[k];ts=o['ts'];m=n*SUB+8;t=np.arange(m)*H
    if k in LOOP:
        sec,_=LOOP[k];per=sec*np.exp(rng.normal(-.35 if k!='climber' else -.1,.28));w=np.cumsum(np.exp(np.interp(t,np.arange(0,m*H+4,2.),rng.normal(0,.12,int((m*H+4)/2)+1))))*H/per;u=(w+rng.random())%1
        stride=k=='lunge'
        F=lerp(ts,o[side]['F'],u);P=lerp(ts,o[side]['P'],u);E=lerp(ts,o[side]['E'],u)
        if stride: # 往前走的那部分接起来
            d=o[side]['P'][-1]-o[side]['P'][0];c=np.floor(w+0);c=np.cumsum(np.r_[0,(np.diff(u)<-.5)]);P=P+c[:,None]*d;E=E+c[:,None]*d
    else:
        # 一次一次排：先放还是先用力、多快、停多久、做多深都随人
        base=np.exp(rng.normal(np.log(2.15),.36));fr=rng.uniform(.35,.65);p1=rng.exponential(.10);p2=rng.exponential(.18);lo=rng.uniform(0,.12);hi=rng.uniform(.80,1.0);rom=rng.random()<.2
        if rom: hi=rng.uniform(.6,.85)
        a0=1. if k in FROM1 else 0.;x=np.empty(m);i=0;q=-rng.random()*base
        cur=np.full(m,np.nan);tt=q;first=k in DOWN
        z=np.zeros(m)
        while tt<t[-1]:
            T1=base*(fr if first else 1-fr)*np.exp(rng.normal(0,.10));T2=base*(1-fr if first else fr)*np.exp(rng.normal(0,.10));w1=p1*rng.uniform(.3,1.7);w2=p2*rng.uniform(.3,1.7);top=np.clip(hi+rng.normal(0,.025),.4,1.);bot=np.clip(lo+rng.normal(0,.02),0,.4)
            sel=(t>=tt)&(t<tt+T1+w1+T2+w2);r=t[sel]-tt
            z[sel]=np.where(r<T1,bot+(top-bot)*ss(r/T1),np.where(r<T1+w1,top,np.where(r<T1+w1+T2,top-(top-bot)*ss((r-T1-w1)/T2),bot)));tt+=T1+w1+T2+w2
        z=np.convolve(np.r_[np.full(6,z[0]),z,np.full(6,z[-1])],np.hanning(15)[1:-1]/np.hanning(15).sum(),'valid')[:m] if True else z
        u=a0+(1-2*a0)*z;u=np.clip(u,0,1);F=lerp(ts,o[side]['F'],u);P=lerp(ts,o[side]['P'],u);E=lerp(ts,o[side]['E'],u)
    F=orth(F)
    # 真人做得有大有小，手还会跟着多转一点：绕着中间的姿势放大，再加跟着节奏的晃
    mid=F[rng.integers(len(F))];amp=np.clip(np.exp(rng.normal(.10,.22)),.65,1.7);V=tov(np.einsum('tij,kj->tik',F,mid))      # 小臂自己坐标里的转动
    drive=(z-z.mean()) if k not in LOOP else np.sin(2*np.pi*u*LOOP[k][1]);drive=drive/max(1e-6,np.ptp(drive));sh=int(rng.integers(0,12));d2=np.roll(drive,sh)
    wob=drive[:,None]*rng.normal(0,.20,3)+d2[:,None]*rng.normal(0,.13,3)
    for f in rng.uniform(.3,2.2,2): wob+=rng.normal(0,.03,3)*np.sin(2*np.pi*f*t+rng.uniform(0,7))[:,None]
    F=np.einsum('tij,jk->tik',toR(V*amp+wob),mid)
    p=rng.uniform(*where);X=E+(P-E)*p;xm=X.mean(0);g=np.array([rng.uniform(.8,1.35),rng.uniform(.8,1.35),rng.uniform(.8,1.35)]);X=xm+(X-xm)*g*(.45 if k=='burpee' else 1)+drive[:,None]*rng.normal(0,.03,3)
    # 每个人站的、躺的角度不一样；手会晃
    B=rand_small(rng,10);sway=np.zeros((m,3))
    for f in rng.uniform(.2,1.5,3): sway+=rng.normal(0,.004,3)*np.sin(2*np.pi*f*t+rng.uniform(0,7))[:,None]
    X=X+sway
    
    if k=='burpee': kk=np.hanning(19)[1:-1];kk/=kk.sum();X=np.stack([np.convolve(np.pad(X[:,i],8,'edge'),kk,'valid') for i in range(3)],1)
    A=np.zeros_like(X);A[1:-1]=(X[2:]-2*X[1:-1]+X[:-2])/H**2;A[0]=A[1];A[-1]=A[-2]
    up=np.array([0,9.81,0.])+0;A=(A+B@up)/9.81;a=np.einsum('tij,tj->ti',F,A)
    D=np.einsum('tij,tkj->tik',F[1:],F[:-1]);W=np.stack([D[:,1,2]-D[:,2,1],D[:,2,0]-D[:,0,2],D[:,0,1]-D[:,1,0]],-1)/2/H;W=np.r_[W,W[-1:]]  # 小臂自己坐标里的转动
    # 前臂的手表会歪一点；重的时候抖
    R=rand_small(rng,6)@rx(rng.normal(0,.25));y=np.c_[a@R.T,W@R.T]
    # 换方向的时候顿一下、放下去碰一下
    for _ in range(rng.poisson(1.2*m*H/4) if rng.random()<.5 else 0):
        c=rng.integers(0,m);q=np.exp(-np.abs(np.arange(m)-c)/rng.uniform(1.5,4))*np.cos((np.arange(m)-c)*rng.uniform(.5,1.4));y+=q[:,None]*np.r_[rng.normal(0,.16,3),rng.normal(0,.5,3)]
    y+=np.c_[rng.normal(0,rng.uniform(.01,.05),(m,3)),rng.normal(0,rng.uniform(.03,.15),(m,3))]
    return y[4:4+n*SUB].reshape(n,SUB,6).mean(1).astype('f4')
if __name__=='__main__':
    import collections
    rng=np.random.default_rng(1);S=pickle.load(open('../rep/ses.pkl','rb'))
    from align import C
    R=collections.defaultdict(list)
    for o in S:
        for a,b,k,r,n,m in o['L']:
            if k and n in C and b-a>100: R[C[n]].append(o['x'][a+12:b-12])
    print('动作 | 真：沿小臂均值、波动、横向波动、转动沿、转动横 | 我做的')
    f=lambda x:np.array([x[:,0].mean(),x[:,0].std(),np.sqrt(x[:,1:3].var(0).sum()),x[:,3].std(),np.sqrt((x[:,4:]**2).mean(0).sum())])
    for k,v in R.items():
        if k in T: a=np.median([f(x) for x in v],0);b=np.median([f(make(k,rng,250)) for _ in range(40)],0);print(f"{k:10s}",np.round(a,2),np.round(b,2))
