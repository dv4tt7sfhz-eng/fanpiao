import numpy as np
# 材料：颜色、粗糙、金属、细节（2 橡胶皮革，3 拉丝钢，4 滚花，0 光面）
MAT={'steel':((.62,.63,.65),.24,1,3),'chrome':((.72,.73,.75),.12,1,0),'knurl':((.55,.56,.58),.38,1,4),'rubber':((.018,.019,.021),.62,0,2),'rubber2':((.030,.031,.034),.55,0,2),
     'frame':((.032,.034,.038),.38,.55,0),'frame2':((.060,.063,.069),.42,.5,0),'vinyl':((.020,.021,.024),.44,0,2),'stitch':((.11,.112,.118),.6,0,0),'mat':((.036,.039,.043),.85,0,2),'cable':((.16,.165,.17),.35,.7,0),'white':((.55,.56,.57),.5,0,0),'stack':((.045,.047,.052),.45,.5,0)}
MID={k:i for i,k in enumerate(MAT)}
class Mesh:
    def __init__(s): s.P=[];s.N=[];s.F=[];s.M=[];s.A=[];s.n=0
    def add(s,P,N,F,m,ao=1.):
        P=np.asarray(P,float).reshape(-1,3);N=np.asarray(N,float).reshape(-1,3);s.P.append(P);s.N.append(N);s.F.append(np.asarray(F,int).reshape(-1,3)+s.n);s.M.append(np.full(len(P),MID[m]));s.A.append(np.broadcast_to(ao,len(P)).astype(float));s.n+=len(P);return s
    def join(s,o,R=np.eye(3),t=(0,0,0)):
        P,N,F,M,A=o.arr();s.P.append(P@np.asarray(R).T+t);s.N.append(N@np.asarray(R).T);s.F.append(F+s.n if np.linalg.det(R)>0 else F[:,::-1]+s.n);s.M.append(M);s.A.append(A);s.n+=len(P);return s
    def arr(s): return np.concatenate(s.P),np.concatenate(s.N),np.concatenate(s.F),np.concatenate(s.M),np.concatenate(s.A)
def lathe(m,prof,mat,axis='x',n=40,c=(0,0,0),hard=35):
    """prof: [(沿轴, 半径)...]，转一圈；折角大的地方分开算法线，边才利落"""
    pr=np.array(prof,float);k=len(pr);seg=np.diff(pr,axis=0);nr=np.stack([-seg[:,1],seg[:,0]],1);nr/=np.linalg.norm(nr,axis=1,keepdims=True)+1e-12
    rows=[]
    for i in range(k-1):
        a=nr[i];b=nr[i]
        if i>0 and nr[i-1]@nr[i]>np.cos(np.radians(hard)): a=nr[i-1]+nr[i]
        if i<k-2 and nr[i+1]@nr[i]>np.cos(np.radians(hard)): b=nr[i+1]+nr[i]
        rows.append((pr[i],a/np.linalg.norm(a),pr[i+1],b/np.linalg.norm(b)))
    t=np.linspace(0,2*np.pi,n+1);cs,sn=np.cos(t),np.sin(t);P=[];N=[];F=[];o=0
    ax={'x':(0,1,2),'y':(1,2,0),'z':(2,0,1)}[axis]
    def put(al,rx): v=np.zeros((n+1,3));v[:,ax[0]]=al;v[:,ax[1]]=rx*cs;v[:,ax[2]]=rx*sn;return v
    for p,a,q,b in rows:
        P+= [put(p[0],p[1]),put(q[0],q[1])];N+=[put(a[0],a[1]),put(b[0],b[1])];i=np.arange(n);F.append(np.concatenate([np.stack([o+i,o+n+1+i,o+i+1],1),np.stack([o+i+1,o+n+1+i,o+n+2+i],1)]));o+=2*(n+1)
    P=np.concatenate(P);N=np.concatenate(N);F=np.concatenate(F);fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]);fl=(fn*N[F[:,0]]).sum(1)<0
    F[fl]=F[fl][:,::-1];return m.add(P+np.array(c),N,F,mat)
def rbox(m,c,size,r,mat,R=np.eye(3),seg=3):
    """圆角的方块"""
    s=np.array(size,float)/2;r=min(r,s.min()*.98);k=seg*2+2;g=np.linspace(-1,1,k);h=np.concatenate([np.linspace(-np.pi/4,np.pi/4,1)])
    # 每个面一张网，角上用球面
    P=[];N=[];F=[];o=0;t=np.concatenate([-np.ones(1),np.linspace(-1,1,seg+1)])
    u=np.r_[np.linspace(0,1,seg+1)*np.pi/2]
    a=np.concatenate([-(s[0]-r)*np.ones(seg+1),(s[0]-r)*np.ones(seg+1)])
    nn=seg+1
    # 用经纬展开：角 8 块球面、边和面自然连上
    th=np.concatenate([np.linspace(-np.pi/2,0,nn),np.linspace(0,np.pi/2,nn)]);sy=np.r_[-np.ones(nn),np.ones(nn)]
    ph=np.concatenate([np.linspace(q*np.pi/2,(q+1)*np.pi/2,nn) for q in range(4)]);sx=np.repeat([1,-1,-1,1],nn);sz=np.repeat([1,1,-1,-1],nn);ph=np.r_[ph,ph[:1]];sx=np.r_[sx,sx[:1]];sz=np.r_[sz,sz[:1]]
    T,Pp=np.meshgrid(th,ph,indexing='ij');SY=np.repeat(sy[:,None],len(ph),1);SX=np.repeat(sx[None],len(th),0);SZ=np.repeat(sz[None],len(th),0)
    n=np.stack([np.cos(T)*np.cos(Pp),np.sin(T),np.cos(T)*np.sin(Pp)],-1);p=n*r+np.stack([SX*(s[0]-r),SY*(s[1]-r),SZ*(s[2]-r)],-1);H,W=T.shape;i=np.arange(H*W).reshape(H,W)
    f=np.concatenate([np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:]],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,3)]);p=p.reshape(-1,3);n=n.reshape(-1,3)
    ar=np.linalg.norm(np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]),axis=1);f=f[ar>1e-12]
    # 上下两个盖
    for sgn in(-1,1):
        q=np.array([[sx_*(s[0]-r),sgn*s[1],sz_*(s[2]-r)] for sx_,sz_ in((1,1),(-1,1),(-1,-1),(1,-1))]);b=len(p);p=np.r_[p,q];n=np.r_[n,np.tile([0,sgn,0],(4,1))];f=np.r_[f,[[b,b+1,b+2],[b,b+2,b+3]]]
    fn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);fl=(fn*n[f].sum(1)).sum(1)<0;f[fl]=f[fl][:,::-1]
    return m.add(p@np.asarray(R).T+np.array(c),n@np.asarray(R).T,f,mat)
def tube(m,pts,r,mat,n=16,fil=.0,caps=True):
    """沿着一串点的管子；fil：拐角的圆角半径"""
    pts=[np.array(p,float) for p in pts]
    if fil>0 and len(pts)>2:
        o=[pts[0]]
        for a,b,c in zip(pts,pts[1:],pts[2:]):
            u=(a-b)/np.linalg.norm(a-b);v=(c-b)/np.linalg.norm(c-b);q=min(fil,np.linalg.norm(a-b)*.49,np.linalg.norm(c-b)*.49);p0,p2=b+u*q,b+v*q
            for t in np.linspace(0,1,7): o.append((1-t)**2*p0+2*t*(1-t)*b+t*t*p2)
        pts=o+[pts[-1]]
    pts=np.array(pts);d=np.gradient(pts,axis=0);d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-12;u=np.cross(d[0],[0,1,0] if abs(d[0][1])<.9 else [1,0,0]);u/=np.linalg.norm(u);P=[];N=[];t=np.linspace(0,2*np.pi,n+1)
    for p,dd in zip(pts,d):
        u=u-dd*(u@dd);u/=np.linalg.norm(u);v=np.cross(dd,u);q=np.cos(t)[:,None]*u+np.sin(t)[:,None]*v;N.append(q);P.append(p+q*r)
    k=len(pts);i=np.arange(k*(n+1)).reshape(k,n+1);f=np.concatenate([np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:]],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,1:],i[1:,:-1]],-1).reshape(-1,3)]);m.add(np.concatenate(P),np.concatenate(N),f,mat)
    if caps:
        for e,sg in((0,-1),(-1,1)):
            ring=P[e];c=pts[e];q=np.r_[ring,[c]];ff=[[len(ring),j,j+1] if sg>0 else [len(ring),j+1,j] for j in range(n)];m.add(q,np.tile(d[e]*sg,(len(q),1)),ff,mat)
    return m
def rot(ax,deg):
    a=np.radians(deg);c,s=np.cos(a),np.sin(a);return np.array({'x':[[1,0,0],[0,c,-s],[0,s,c]],'y':[[c,0,s],[0,1,0],[-s,0,c]],'z':[[c,-s,0],[s,c,0],[0,0,1]]}[ax])
# ---- 器械
def plate(r,th,mat='rubber',side=1):
    m=Mesh();h=th/2;b=.006
    lathe(m,[(-h,.026),(-h,.045),(-h+.003,.047),(-h+.003,r*.50),(-h+.009,r*.54),(-h+.009,r*.80),(-h+.001,r*.845),(-h,r*.86),(-h,r-b),(-h+b*.3,r-b*.3),(-h+b,r),(h-b,r),(h-b*.3,r-b*.3),(h,r-b),(h,r*.86),(h-.001,r*.845),(h-.009,r*.80),(h-.009,r*.54),(h-.003,r*.50),(h-.003,.047),(h,.045),(h,.026)],mat,n=64)
    lathe(m,[(-h-.0008,.0255),(-h-.0008,.044),(-h+.001,.0445)],'steel',n=40);lathe(m,[(h-.001,.0445),(h+.0008,.044),(h+.0008,.0255)],'steel',n=40);return m
def barbell(plates=((.225,.052),),L=2.2):
    m=Mesh();sh=.655;e=L/2
    lathe(m,[(-sh,.0142),(-.43,.0142)],'knurl',n=24);lathe(m,[(-.43,.0141),(-.42,.0141)],'steel',n=24);lathe(m,[(-.42,.0142),(-.11,.0142)],'knurl',n=24);lathe(m,[(-.11,.0141),(.11,.0141)],'steel',n=24);lathe(m,[(.11,.0142),(.42,.0142)],'knurl',n=24);lathe(m,[(.42,.0141),(.43,.0141)],'steel',n=24);lathe(m,[(.43,.0142),(sh,.0142)],'knurl',n=24)
    for s in(-1,1):
        p=[(sh,.0142),(sh,.036),(sh+.003,.039),(sh+.017,.039),(sh+.020,.036),(sh+.020,.0252),(e-.004,.0252),(e,.021),(e,0)];p=[(s*x,r) for x,r in p];lathe(m,p if s>0 else p[::-1],'chrome',n=32)
        x=sh+.0215
        for r,th in plates: m.join(plate(r,th),t=(s*(x+th/2),0,0));x+=th+.0012
        c=[(x,.0255),(x,.037),(x+.003,.040),(x+.022,.040),(x+.025,.037),(x+.025,.0255)];c=[(s*a,r) for a,r in c];lathe(m,c if s>0 else c[::-1],'frame2',n=32)
    return m
def dumbbell(r=.068,th=.050,g=.066):
    m=Mesh();lathe(m,[(-g,.0145),(-g*.72,.0158),(0,.0172),(g*.72,.0158),(g,.0145)],'knurl',n=28)
    for s in(-1,1):
        p=[(g,.014),(g,.030),(g+.004,.032),(g+.004,r-.008),(g+.007,r-.002),(g+.012,r),(g+th-.012,r),(g+th-.005,r-.003),(g+th-.001,r-.010),(g+th-.001,r*.66),(g+th-.004,r*.62),(g+th-.004,r*.60)];p=[(s*a,b) for a,b in p];lathe(m,p if s>0 else p[::-1],'rubber2',n=48)
        q=[(g+th-.004,r*.60),(g+th-.0015,r*.585),(g+th-.0015,.010),(g+th-.003,.008),(g+th-.003,0)];q=[(s*a,b) for a,b in q];lathe(m,q if s>0 else q[::-1],'steel',n=48)
    return m
def pad(m,c,size,R=np.eye(3)):
    rbox(m,c,size,.022,'vinyl',R);s=np.array(size);rbox(m,np.array(c)+np.asarray(R)@np.array([0,-s[1]/2-.006,0]),(s[0]*.93,.014,s[2]*.97),.004,'frame',R)
def bench(h=.43,back=0,seat=0,L=1.20,racks=False,w=.27):
    """凳子沿 z，头朝 -z。back：靠背立起来多少度"""
    m=Mesh();t=.075;y=h-t/2
    if back==0: pad(m,(0,y,-.12),(w,t,L)) ;z0,z1=-.12-L/2,-.12+L/2
    else:
        ls=.40;pad(m,(0,y,.24),(w,t,ls),rot('x',-seat));R=rot('x',back);lb=.80;pad(m,np.array([0,h-t/2,.03])+R@np.array([0,0,-lb/2]),(w,t,lb),R);z0,z1=-.55,.42
    b=h-t-.03;rbox(m,(0,b,(z0+z1)/2+.02),(.062,.062,(z1-z0)*.80),.006,'frame2')
    fz,bz=z1-.10,z0+.16
    rbox(m,(0,b/2,fz),(.060,b,.060),.006,'frame2');rbox(m,(0,b/2,bz),(.060,b,.060),.006,'frame2')
    rbox(m,(0,.030,fz),(.46,.055,.060),.006,'frame2');rbox(m,(0,.030,bz),(.58,.055,.060),.006,'frame2')
    for z,x in((fz,.23),(bz,.29)):
        for s in(-1,1): rbox(m,(s*x,.018,z),(.022,.036,.068),.008,'rubber')
    if back!=0:
        R=rot('x',back);a=np.array([0,h-t,.03])+R@np.array([0,-.02,-.42]);tube(m,[a,(0,b,bz+.10)],.021,'chrome')
    if racks:
        for s in(-1,1):
            x=.47;rbox(m,(s*x,.56,-.70),(.060,1.12,.075),.006,'frame2');rbox(m,(s*x,.030,-.58),(.060,.056,.62),.006,'frame2');rbox(m,(s*x,1.0,-.655),(.050,.10,.018),.004,'steel');tube(m,[(s*x,.955,-.655),(s*x,.945,-.60),(s*x,.985,-.585)],.011,'steel',fil=.02)
        rbox(m,(0,.030,-.80),(.94,.056,.060),.006,'frame2');rbox(m,(0,.42,-.715),(.94,.05,.05),.006,'frame2')
    return m
def pullbar(h=2.42,w=1.5,z=0.):
    m=Mesh();lathe(m,[(-w/2,.0165),(w/2,.0165)],'knurl',n=28,c=(0,h,z))
    for s in(-1,1): rbox(m,(s*w/2,h/2+.06,z-.0),(.075,h+.12,.075),.007,'frame2');rbox(m,(s*w/2,.032,z),(.075,.06,1.1),.007,'frame2');tube(m,[(s*w/2,h*.55,z-.0),(s*w/2,.06,z-.48)],.024,'frame2');rbox(m,(s*w/2,h,z),(.09,.09,.09),.01,'frame')
    rbox(m,(0,h+.085,z),(w,.07,.07),.007,'frame2');return m
def latbar(w=1.05):
    m=Mesh();a=w/2;tube(m,[(-a,-.085,0),(-a+.14,0,0),(a-.14,0,0),(a,-.085,0)],.0145,'knurl',fil=.05,n=20);lathe(m,[(-.035,.024),(.035,.024)],'chrome',n=24);tube(m,[(0,.0,0),(0,.075,0)],.008,'chrome');tube(m,[(0,.07,-.018),(0,.105,-.018),(0,.105,.018),(0,.07,.018),(0,.07,-.018)],.005,'chrome',fil=.012)
    for s in(-1,1): tube(m,[(s*(a-.115),-.012,0),(s*(a+.006),-.0888,0)],.0185,'rubber',n=20)
    return m
def straightbar(w=.5):
    m=Mesh();lathe(m,[(-w/2,.0145),(w/2,.0145)],'knurl',n=24)
    for s in(-1,1): lathe(m,[(s*(w/2),.0145),(s*(w/2),.021),(s*(w/2+.012),.021),(s*(w/2+.012),0)][::s],'chrome',n=24)
    tube(m,[(0,0,0),(0,.06,0)],.008,'chrome');tube(m,[(0,.055,-.016),(0,.088,-.016),(0,.088,.016),(0,.055,.016),(0,.055,-.016)],.005,'chrome',fil=.012);return m
def vbar():
    m=Mesh()
    for s in(-1,1): tube(m,[(0,.09,0),(s*.075,.02,0),(s*.085,-.02,-.065),(s*.085,-.02,.065)],.010,'chrome',fil=.015);lathe(m,[(-.062,.0175),(.062,.0175)],'rubber',axis='z',n=20,c=(s*.085,-.02,0))
    tube(m,[(0,.085,0),(0,.12,0)],.008,'chrome');return m
def stack(m,x,z,h=1.35,w=.30,n=15,up=.0):
    for s in(-1,1): lathe(m,[(.10,.011),(h+.55,.011)],'chrome',axis='y',n=16,c=(x+s*w*.36,0,z))
    for i in range(n): rbox(m,(x,.14+i*.052+.024,z),(w,.047,.15),.006,'stack')
    rbox(m,(x,.14+n*.052+.012,z),(w,.030,.15),.005,'steel')
def tower(h=2.25,z=-.62,seat=True,arm=.62,sh=.47,pads=.60):
    """高位拉力机：后面是配重，上面伸出滑轮"""
    m=Mesh();stack(m,0,z,1.30)
    for s in(-1,1): rbox(m,(s*.215,h/2,z),(.060,h,.085),.007,'frame2');rbox(m,(s*.215,.030,z+.35),(.060,.056,1.15),.007,'frame2')
    rbox(m,(0,h-.03,z),(.49,.07,.085),.007,'frame2');rbox(m,(0,h+.03,z+arm/2),(.060,.075,arm+.12),.007,'frame2')
    for zz in(z+.02,z+arm): lathe(m,[(-.013,.0),(-.013,.05),(-.009,.053),(-.004,.046),(.004,.046),(.009,.053),(.013,.05),(.013,0)],'rubber2',n=36,c=(0,h-.045,zz))
    rbox(m,(0,.9,z+.092),(.40,1.55,.006),.002,'frame')
    if seat:
        zz=z+arm;pad(m,(0,sh-.035,zz-.06),(.36,.07,.36));rbox(m,(0,sh/2-.04,zz-.06),(.060,sh-.08,.060),.006,'frame2');rbox(m,(0,.030,zz-.2),(.060,.056,.9),.006,'frame2')
        rbox(m,(0,pads/2+.05,zz+.165),(.055,pads-.02,.055),.006,'frame2') if False else None
    return m
def kneepads(y=.60,z=.0):
    m=Mesh()
    for s in(-1,1): lathe(m,[(s*.055,0),(s*.055,.048),(s*.062,.055),(s*.265,.055),(s*.272,.048),(s*.272,0)][::s],'vinyl',n=32,c=(0,y,z))
    tube(m,[(-.05,y,z),(.05,y,z)],.014,'chrome');rbox(m,(0,y-.13,z-.0),(.045,.26,.045),.006,'frame2');return m
def matt(w=.66,l=1.86,c=(0,0,0)):
    m=Mesh();rbox(m,(c[0],.006,c[2]),(w,.012,l),.005,'mat');return m
def roller(w=.30,r=.052):
    m=Mesh();e=w/2;lathe(m,[(-e,0),(-e,r-.008),(-e+.008,r),(e-.008,r),(e,r-.008),(e,0)],'vinyl',n=36);return m
if __name__=='__main__':
    from view import *
    def part(m,R=np.eye(3),t=(0,0,0)):
        P,N,F,Mt,A=m.arr();v=np.zeros((len(P),20),'f4');v[:,:3]=P@np.asarray(R).T+t;v[:,3:6]=N@np.asarray(R).T
        T=[MAT[k] for k in MAT];v[:,6:9]=np.array([a[0] for a in T])[Mt];v[:,9]=np.array([a[1] for a in T])[Mt];v[:,10]=np.array([a[2] for a in T])[Mt];v[:,11]=np.array([a[3] for a in T])[Mt];v[:,12]=A;v[:,13:16]=P;return v,F
    a=draw([part(barbell(),t=(0,1.0,-.05)),part(bench(racks=True))],target=(0,.6,-.2),dist=4.6,yaw=35,pitch=14,H=700,W=800)
    b=draw([part(dumbbell(),t=(0,.12,0))],target=(0,.12,0),dist=.75,yaw=40,pitch=18,H=700,W=500)
    c=draw([part(tower()),part(kneepads(z=.17)),part(latbar(),t=(0,1.95,0))],target=(0,1.15,-.2),dist=5.6,yaw=35,pitch=8,H=700,W=460);d=draw([part(pullbar())],target=(0,1.25,0),dist=6,yaw=30,pitch=6,H=700,W=460)
    e=draw([part(bench(back=70,seat=10))],target=(0,.5,-.1),dist=3.2,yaw=60,pitch=12,H=700,W=460);row([a,b,c,d,e]).save('/tmp/p.png')
