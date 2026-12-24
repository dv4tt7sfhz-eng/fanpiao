import numpy as np,time
from rig import *
import props as PR
from view import draw,body,row,tone
FLOOR=.0738   # 光脚站着时脚底在 -0.0738
def lerp(a,b,t): return a+(b-a)*t
def ss(t,a=0,b=1): x=np.clip((t-a)/(b-a),0,1);return x*x*(3-2*x)
def keys(t,*k):
    """((0,a),(.4,b),(1,c)) 中间平滑"""
    k=sorted(k)
    for (t0,a),(t1,b) in zip(k,k[1:]):
        if t<=t1: return a+(np.asarray(b)-a)*ss(t,t0,t1) if t>=t0 else a
    return k[-1][1]
SIDE={'_r':-1.,'_l':1.}
def Sx(j,x,y,z): i=J(j);return i,np.array([x,y,z])-POS[i]
def Ry(d): return PR.rot('y',d)
def Rx(d): return PR.rot('x',d)
def Rz(d): return PR.rot('z',d)
class Ctx:
    """一帧里能用的工具：都是一批姿势一起算"""
    def __init__(s,Q,T): s.Q=Q;s.T=T;s.r=[]
    def p(s,j,o): return pt(s.Q,s.T,j,o)
    def a(s,n): return an(s.Q,s.T,n)
    def jp(s,n): return s.T[:,J(n)]
    def d(s,n,v): return dr(s.Q,J(n),v)
    def at(s,x,tgt,w=1.,ax=None):
        """x 要到 tgt；tgt 里写 None 的方向不管"""
        for k in range(3):
            if tgt[k] is not None: s.r.append(((x[:,k]-tgt[k])*w)[:,None])
    def dirto(s,v,tgt,w=.3): t=np.asarray(tgt,float);t=t/np.linalg.norm(t);s.r.append((v-t)*w)
    def eq(s,x,v,w=1.): s.r.append(((np.asarray(x)-v)*w).reshape(len(s.Q),-1))
    def foot(s,sd,pos,yaw=0,w=1.,pitch=0):
        """整个脚掌踩平：pos 是脚中间在地上的位置；yaw 脚尖往外转"""
        S=SIDE[sd];R=Ry(yaw*S)@Rx(pitch);h,b,i=[POS[AN[n+sd][0]]+AN[n+sd][1] for n in('heel','ball','instep')];h,b,i=[v+[0,FLOOR,0] for v in(h,b,i)];c=np.array([(h[0]+b[0])/2,0,(h[2]+b[2])/2])
        for v,n in((h,'heel'),(b,'ball'),(i,'instep')): q=R@(v-c)+np.array([pos[0],pos[1],pos[2]]);s.at(s.a(n+sd),q,w)
    def grip(s,sd,pos,axis,w=2.,wd=.13):
        """手心握在 pos，杆的方向 axis（拇指→小指）"""
        s.at(s.a('palm'+sd),pos,w);s.dirto(s.d('hand'+sd,ALONG[sd]),axis,wd)
    def bar(s,g,y,z,under=False,w=2.,wd=.13):
        for sd in('_r','_l'): s.grip(sd,(None if g is None else SIDE[sd]*g,y,z),(SIDE[sd]*(-1 if under else 1),0,0),w,wd)
    def flat(s,sd,pos,fwd,up=(0,1,0),w=2.,wd=.3):
        """手掌平放：手背朝 up"""
        s.at(s.a('flat_palm'+sd),pos,w);s.dirto(s.d('hand'+sd,BACK[sd]),up,wd);f=np.array([0,-1.,0]);s.dirto(s.d('hand'+sd,f-BACK[sd]*(f@BACK[sd])),fwd,wd)
    def stack(s,w=.3):
        """手腕在手肘正上方"""
        for sd in('_r','_l'): e=s.jp('forearm'+sd);h=s.a('palm'+sd);s.r.append((e[:,[0,2]]-h[:,[0,2]])*w)
def toeflat(c,sd,w=.12):
    j=J('toes'+sd);c.s_=0;c.r.append((qr(c.Q[:,j],np.array([[0,1.,0]]))-np.array([0,1.,0]))*w)
LEGS=['thigh.flexion','thigh.abduction','thigh.rotation','shin.flexion','shin.rotation','foot.dorsiflexion','foot.inversion']
PRESS=['upper_arm.horizontal','upper_arm.abduction','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation']
CURL=['upper_arm.flexion','upper_arm.abduction','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation']
def one(l,sd): return [a.replace('.',sd+'.') for a in l]
MESH={}
def mesh(name,f):
    if name not in MESH: MESH[name]=f()
    return name
class Move:
    n=17;loop=False;low=0;free=[];fixed={};prior={};w={};cam=dict(target=(0,.9,0),dist=4.2,yaw=35,pitch=8);main={};props=[]
    def __init__(s,id,name,**k): s.id=id;s.name=name;s.__dict__.update(k)
    def val(s,v,t): return v(t) if callable(v) else lerp(v[0],v[1],t) if isinstance(v,tuple) else v
    def solve(s,ts=None,quiet=False):
        ts=np.linspace(0,1,s.n) if ts is None else ts;s.ts=ts;X=[];s.poses=[];x=None;bad=0
        for t in ts:
            fx={**{k:s.val(v,t) for k,v in s.fixed.items()}};sv=Solver(s.free,fx);pr=[s.val(s.prior.get(f,0),t) for f in s.free];wp=np.array([s.w.get(f,.006) for f in s.free])
            tg=(lambda Q,T: (lambda c:(s.tg(c,t),c.r)[1])(Ctx(Q,T)))
            r0=np.asarray(s.val(getattr(s,'root0',(0,FLOOR,0)) if callable(getattr(s,'root0',None)) else (lambda t:getattr(s,'root0',(0,FLOOR,0))),t),float) if True else None
            st=np.r_[r0,pr] if x is None else x+np.r_[0,0,0,np.array(pr)-np.array(pp)];pp=pr
            x=sv.solve(st,tg,pr,wp=wp,sm=None if x is None else st,ws=.0008)
            if len(X)==0: x=sv.solve(x,tg,pr,wp=wp)
            a,r=sv.unpack(x);Q,T,_=fk(a,r);c=Ctx(Q,T);s.tg(c,t);e=max([np.abs(q).max() for q in c.r] or [0]);bad=max(bad,e);X.append(x);s.poses.append(Pose(a[0],r[0]))
        s.X=np.array(X)
        if not quiet:
            lo,hi=[],[]
            for f,c in zip(s.free,range(3,99)):
                v=s.X[:,c];lo.append(f'{f} {v[0]:.0f}→{v[-1]:.0f}')
            print(s.id,'最差误差 %.1f 毫米'%(bad*1000),'|',' '.join(lo))
        return s
    def even(s,quiet=True):
        """先细细算一遍，再按“转得最多的那个关节”把时间排匀，伸直的那一下才不会突然变快"""
        n=s.n;s.solve(np.linspace(0,1,41),quiet=True);q=np.array([s.full(i)[0] for i in range(41)]);d=np.abs((q[1:]*q[:-1]).sum(-1)).clip(0,1);a=2*np.arccos(d);v=np.sort(a,axis=1)[:,-6:].mean(1)+np.linalg.norm(np.diff([p.root for p in s.poses],axis=0),axis=1)*1.0+1e-4;c=np.r_[0,np.cumsum(v)];c/=c[-1]
        return s.solve(np.interp(np.linspace(0,1,n),c,np.linspace(0,1,41)),quiet=quiet)
    def bake(s): return s.solve(quiet=True) if s.loop else s.even()
    def full(s,i): return s.poses[i].full()
    def parts(s,i,heatv=None):
        q,r=s.full(i);P=skin(q,r);W,T=world(q,r);A=[body(P,renormal(P),heatv)]
        for nm,R,o in s.place(s.ts[i],W,T): A.append(part(nm,R,o))
        return A,P
    def place(s,t,W,T):
        o=[]
        for p in s.props:
            r=p(t,W,T) if callable(p) else p
            o+= r if isinstance(r,list) else [r]
        return o
    def look(s,i=0,W=430,H=620,**k):
        from fig import heat
        h=getattr(s,'_h',None)
        if h is None: s._h=h=heat(s.main)
        c={**s.cam,**k};A,P=s.parts(i,h);return draw(A,W=W,H=H,**c)
_pc={}
def part(name,R=np.eye(3),o=(0,0,0)):
    if name not in _pc:
        P,N,F,Mt,A=MESH[name].arr();v=np.zeros((len(P),20),'f4');T=[PR.MAT[k] for k in PR.MAT];v[:,6:9]=np.array([a[0] for a in T])[Mt];v[:,9]=np.array([a[1] for a in T])[Mt];v[:,10]=np.array([a[2] for a in T])[Mt];v[:,11]=np.array([a[3] for a in T])[Mt];v[:,12]=A;v[:,13:16]=P;_pc[name]=(v,F.astype('i4'),P,N)
    v,F,P,N=_pc[name];v=v.copy();R=np.asarray(R,float);v[:,:3]=P@R.T+o;n=N@np.linalg.inv(R).T if True else N;v[:,3:6]=n/np.linalg.norm(n,axis=1,keepdims=True);return v,F
I3=np.eye(3)
def seg(name,a,b):
    """一根单位长的线，从 a 拉到 b"""
    a=np.asarray(a,float);b=np.asarray(b,float);d=b-a;L=np.linalg.norm(d);y=d/L;x=np.cross(y,[0,0,1]);x=np.array([1,0,0.]) if np.linalg.norm(x)<1e-3 else x/np.linalg.norm(x);z=np.cross(x,y);return name,np.stack([x,y*L,z],1),a
def palm(W,T,sd): j,o=AN['palm'+sd];return T[j]+qr(W[j],o)
def alongv(W,T,sd): return qr(W[J('hand'+sd)],ALONG[sd])
def frame(x,up=(0,1,0)):
    x=np.asarray(x,float);x=x/np.linalg.norm(x);z=np.cross(x,up);z/=np.linalg.norm(z);y=np.cross(z,x);return np.stack([x,y,z],1)
# 跟着手走的杠铃、哑铃
def barAt(name): 
    def f(t,W,T): a,b=palm(W,T,'_r'),palm(W,T,'_l');return name,I3,np.array([0,(a[1]+b[1])/2,(a[2]+b[2])/2])
    return f
def dbs(name='db'):
    def f(t,W,T): return [(name,frame(alongv(W,T,sd),qr(W[J('hand'+sd)],BACK[sd])),palm(W,T,sd)) for sd in('_r','_l')]
    return f
def db1(sd,name='db'): return lambda t,W,T:(name,frame(alongv(W,T,sd),qr(W[J('hand'+sd)],BACK[sd])),palm(W,T,sd))
mesh('barbell',lambda:PR.barbell());mesh('barbellL',lambda:PR.barbell(((.225,.052),(.225,.052))));mesh('barbellS',lambda:PR.barbell(((.160,.034),),1.9));mesh('db',lambda:PR.dumbbell());mesh('dbS',lambda:PR.dumbbell(.052,.040,.064));mesh('dbL',lambda:PR.dumbbell(.082,.062,.068))
def cable():
    m=PR.Mesh();PR.lathe(m,[(0,.0032),(1,.0032)],'cable',axis='y',n=8);return m
mesh('cable',cable);mesh('mat',lambda:PR.matt())
