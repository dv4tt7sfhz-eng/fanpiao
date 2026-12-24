import numpy as np,ctypes
from fig import *
from scipy.optimize import least_squares
F=ctypes.CDLL(D+'libfk.so');dp=np.ctypeslib.ndpointer('f8',flags='C');ip=np.ctypeslib.ndpointer('i4',flags='C')
F.fk.argtypes=[ctypes.c_int,ctypes.c_int,ip,dp,dp,dp,ctypes.c_int,ip,dp,ip,ip,ip,dp,dp,dp,dp]
DL=[(j,k,a) for j in range(NJ) for k,a in DOF[j]];ND=len(DL);DI={JT[j]+'.'+k:i for i,(j,k,a) in enumerate(DL)}
DJ=np.array([j for j,k,a in DL],'i4');DA=np.array([a for j,k,a in DL],'f8');LO=np.array([LIM[j].get(k,(-180,180))[0] for j,k,a in DL],float);HI=np.array([LIM[j].get(k,(-180,180))[1] for j,k,a in DL],float)
ARM=np.array([IDX['upper_arm_r'],IDX['upper_arm_l']],'i4');SCP=np.array([IDX['scapula_r'],IDX['scapula_l']],'i4');UPD=np.array([DI['scapula_r.upward'],DI['scapula_l.upward']],'i4')
BONE=np.array([(lambda v:v/np.linalg.norm(v))(POS[IDX['forearm'+s]]-POS[IDX['upper_arm'+s]]) for s in('_r','_l')])
par32=PAR.astype('i4')
def fk(ang,root):
    ang=np.ascontiguousarray(np.atleast_2d(ang),'f8');root=np.ascontiguousarray(np.atleast_2d(root),'f8');B=len(ang);Q=np.empty((B,NJ,4));T=np.empty((B,NJ,3));q=np.empty((B,NJ,4))
    F.fk(B,ND,DJ,DA,ang,root,NJ,par32,POS,ARM,SCP,UPD,BONE,Q,T,q);return Q,T,q
def qr(q,v):
    q=np.asarray(q);v=np.asarray(v,float);u=q[...,:3];t=2*np.cross(u,v);return v+q[...,3:]*t+np.cross(u,t)
def qmul(a,b):
    ax,ay,az,aw=np.moveaxis(np.asarray(a),-1,0);bx,by,bz,bw=np.moveaxis(np.asarray(b),-1,0)
    return np.stack([aw*bx+ax*bw+ay*bz-az*by,aw*by-ax*bz+ay*bw+az*bx,aw*bz+ax*by-ay*bx+az*bw,aw*bw-ax*bx-ay*by-az*bz],-1)
CON=np.array([-1,-1,-1,1.])
def arcq(a,b):
    a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);c=np.cross(a,b);w=1+a@b;q=np.r_[c,w];return q/np.linalg.norm(q)
AN={k:(IDX[v['joint']],np.array(v['offset'])) for k,v in M['anchors'].items() if v.get('joint')}
ALONG={s:np.array(M['anchors']['palm'+s]['along']) for s in('_r','_l')};BACK={s:np.array(M['anchors']['palm'+s]['back']) for s in('_r','_l')}
FIST={'index_01':65,'index_02':75,'index_03':20,'middle_01':75,'middle_02':95,'middle_03':15,'ring_01':80,'ring_02':80,'ring_03':20,'little_01':72,'little_02':65,'little_03':40}
THUMB={'thumb_01.flexion':-13,'thumb_01.abduction':15,'thumb_01.rotation':11,'thumb_02.flexion':9,'thumb_03.flexion':53}
def grip(k=1.0): # 握住：k 小一点就是握粗一点的杆
    o={a+'.flexion':v*k for a,v in FIST.items()};o.update(THUMB);return o
FLAT={**{f+'_01.flexion':-10 for f in('index','middle','ring','little')},'thumb_01.abduction':10}
SOFT={**{f+'_01.flexion':18 for f in('index','middle','ring','little')},**{f+'_02.flexion':28 for f in('index','middle','ring','little')},**{f+'_03.flexion':14 for f in('index','middle','ring','little')},'thumb_01.flexion':8,'thumb_02.flexion':12}
CH={'spine':['spine_0%d'%i for i in range(1,6)],'neck':['neck_01','neck_02','head']}
def spread(name):
    """'thigh.flexion' → 左右都有；'spine.flexion' → 一节一节分；'thigh_r.flexion' → 只有右边"""
    j,k=name.split('.')
    if j in CH: return [DI[x+'.'+k] for x in CH[j]],1/len(CH[j])
    if j in IDX: return [DI[name]],1.
    return [DI[j+'_r.'+k],DI[j+'_l.'+k]],1.
def angles(d):
    a=np.zeros(ND)
    for k,v in d.items():
        i,f=spread(k)
        for x in i: a[x]+=v*f
    return a
class Pose:
    def __init__(s,ang,root): s.ang=np.asarray(ang,float);s.root=np.asarray(root,float)
    def full(s):
        """给画图和手机用：每个关节自己转多少，连锁骨、过渡关节都补上"""
        Q,T,q=fk(s.ang,s.root);q=q[0]
        for sd in('_r','_l'):
            c,l=IDX['clavicle'+sd],IDX['scapula'+sd];pt=np.array(M['drivers']['follow'][0]['point'])*([1,1,1] if sd=='_r' else [-1,1,1]);mv=qr(q[l],pt-POS[l])+POS[l];q[c]=arcq(pt-POS[c],mv-POS[c])
        for h,o,sh in EASE:
            w=q[o] if q[o][3]>=0 else -q[o];th=np.arccos(np.clip(w[3],-1,1));q[h]=[0,0,0,1] if th<1e-6 else np.r_[w[:3]/np.sin(th)*np.sin(th*sh),np.cos(th*sh)]
        return q,s.root
def world(q,root):
    W=np.empty((NJ,4));P=np.empty((NJ,3))
    for j in range(NJ):
        p=PAR[j]
        if p<0: W[j]=q[j];P[j]=POS[j]+root
        else: W[j]=qmul(W[p],q[j]);P[j]=P[p]+qr(W[p],POS[j]-POS[p])
    return W,P
def skin(q,root):
    W,P=world(q,root);x,y,z,w=W.T;R=np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],-1).reshape(-1,3,3);t=P-np.einsum('jab,jb->ja',R,POS)
    RR=(JW[...,None,None]*R[JI]).sum(1);TT=(JW[...,None]*t[JI]).sum(1);return np.einsum('nab,nb->na',RR,P0)+TT
class Solver:
    def __init__(s,free,fixed,sym=True,move=True):
        s.free=free;s.fixed=angles(fixed);s.map=[spread(f) for f in free];s.move=move;s.n=len(free)+3
        s.lo=np.r_[[-9]*3,[max(LO[i] for i in m[0])/m[1] for m in s.map]];s.hi=np.r_[[9]*3,[min(HI[i] for i in m[0])/m[1] for m in s.map]]
        s.C=np.zeros((len(free),ND))
        for a,(i,f) in enumerate(s.map): s.C[a,i]=f
    def unpack(s,X): X=np.atleast_2d(X);return s.fixed+X[:,3:]@s.C,X[:,:3]
    def solve(s,x0,targets,prior,wp=.02,extra=None,sm=None,ws=0.):
        """targets: 函数 (Q,T)->[残差...]；prior: 每个自由转动想要的角度"""
        pr=np.asarray(prior,float);scale=np.r_[[1.]*3,[40.]*len(s.free)]
        def res(X):
            a,r=s.unpack(X*scale);Q,T,_=fk(a,r);o=[t.reshape(len(a),-1) for t in targets(Q,T)];o.append((X[:,3:]*40-pr[None,:])*wp/40)
            if sm is not None: o.append((X-sm/scale)*ws)
            return np.concatenate(o,1)
        def f(x): return res(x[None])[0]
        def J(x):
            e=1e-5;X=np.concatenate([x[None],x+e*np.eye(len(x))]);r=res(X);return ((r[1:]-r[0])/e).T
        lo=s.lo/scale;hi=s.hi/scale;x=np.clip(np.asarray(x0)/scale,lo+1e-6,hi-1e-6)
        r=least_squares(f,x,J,bounds=(lo,hi),method='trf',max_nfev=120,xtol=1e-9,ftol=1e-10,gtol=1e-10);s.cost=r.cost;return r.x*scale
    def pose(s,x): a,r=s.unpack(x);return Pose(a[0],r[0])
# 常用的目标
def pt(Q,T,j,o): return T[:,j]+qr(Q[:,j],np.asarray(o)[None])
def an(Q,T,n): return pt(Q,T,*AN[n])
def dr(Q,j,v): return qr(Q[:,j],np.asarray(v)[None])
def J(n): return IDX[n]
if __name__=='__main__':
    import time;t=time.time()
    for _ in range(1000): fk(np.zeros((50,ND)),np.zeros((50,3)))
    print('50 个一批',(time.time()-t),'毫秒');q,r=Pose(angles({}),[0,0,0]).full();print(np.abs(skin(q,r)-P0).max(),ND)
    mo=json.load(open(NAME+'.motion.json'));p=mo['poses']['push_up_bottom']['angles'];a={f'{j}.{k}':v for j,d in p.items() for k,v in d.items()};q,r=Pose(angles(a),[0,0,0]).full()
    mm=[c for c in M['clips'] if c['name']=='push_up'][0];print({k:(np.round(v,3)) for k,v in list(zip(['upper_arm_r','scapula_r','clavicle_r'],[q[IDX[n]] for n in ('upper_arm_r','scapula_r','clavicle_r')]))})
