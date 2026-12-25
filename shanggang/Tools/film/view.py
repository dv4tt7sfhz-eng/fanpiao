import numpy as np,ctypes
from fig import *
from PIL import Image
import os;L=ctypes.CDLL('/home/claude/sg/film/libras.so');fp=np.ctypeslib.ndpointer('f4',flags='C');ip=np.ctypeslib.ndpointer('i4',flags='C')
L.render.argtypes=[fp,ctypes.c_int,ip,ctypes.c_int,fp,fp,fp,ctypes.c_int,ctypes.c_int,ctypes.c_int,fp,fp,ctypes.c_void_p]
L.shade0.argtypes=[fp,ctypes.c_int,ip,ctypes.c_int,fp,ctypes.c_int,ctypes.c_int,fp]
ST={s['cell']:s for s in M['structures']}
# 每块肉的纤维方向：先用形状最长的方向
FIB=np.zeros((512,3))
for c in np.unique(CELL):
    if 128<=c<336 and c in ST:
        p=P0[CELL==c];
        if len(p)<12: continue
        q=p-p.mean(0);w,v=np.linalg.eigh(q.T@q);FIB[c]=v[:,2]
FV=FIB[CELL]
STONE=np.array([.200,.209,.218]);TEND=np.array([.285,.292,.297]);SHELL=np.array([.200,.209,.218])
def base():
    col=np.tile(STONE,(len(P0),1));c=CELL
    col[(c>=384)&(c<480)]=TEND;col[c<128]=TEND;col[c>=480]=SHELL;return col
BASE=base()
def body(P,N,heat=None,deep=(.40,.0025,.0045),soft=1.0):
    """heat：每个格子 0..1，越大越红"""
    sh=.32+.68*SHADE;col=BASE*sh[:,None]**1.15;em=np.zeros(len(P))
    if heat is not None:
        h=heat;h=np.clip(h,0,1);red=np.array(deep);col=col*(1-h[:,None])+ (red*sh[:,None])*h[:,None];em=h**1.4*.050
    v=np.zeros((len(P),20),'f4');v[:,0:3]=P;v[:,3:6]=N;v[:,6:9]=col;v[:,9]=.52+(.10*np.clip(heat,0,1) if heat is not None else 0);v[:,10]=0;v[:,11]=1;v[:,12]=.45+.55*SHADE;v[:,13:16]=P0;v[:,16:19]=FV;v[:,19]=em;return v,IX.astype('i4')
def cam(target,dist,yaw,pitch,W,H,fov=30,shift=(0,0)):
    y,p=np.radians(yaw),np.radians(pitch);d=np.array([np.sin(y)*np.cos(p),np.sin(p),np.cos(y)*np.cos(p)]);e=np.array(target)+d*dist;F=-d;R=np.cross(F,[0,1,0]);R/=np.linalg.norm(R);U=np.cross(R,F)
    f=H/2/np.tan(np.radians(fov)/2);return np.r_[e,R,U,F,f,W/2+shift[0]*W,H/2+shift[1]*H].astype('f4'),(R,U,F)
def draw(parts,target=(0,.9,0),dist=4,yaw=30,pitch=8,W=540,H=960,fov=30,shift=(0,0),ss=2,key=1.95,fill=.42,r1=1.25,r2=.6,fog=0,fogat=0,fibre=1.0,glow=1.0,box=None,floor=True,bg=True,sm=1536,keydir=(-.55,.95,.75),film=None):
    w,h=W*ss,H*ss;c,(R,U,F)=cam(target,dist,yaw,pitch,w,h,fov,shift)
    if floor: parts=parts+[ground(target)]
    V=np.concatenate([p[0] for p in parts]).astype('f4');o=0;I=[]
    for p in parts: I.append(p[1]+o);o+=len(p[0])
    I=np.concatenate(I).astype('i4')
    B=-F;up=np.array([0,1.,0]);flat=lambda a:a
    kd=R*keydir[0]+up*keydir[1]+B*keydir[2];d1=R*.75+up*.35-B*.75;d2=-R*.95+up*.15-B*.55
    lt=np.r_[kd,d1,d2,key,fill,r1,r2,fog,fibre,glow,fogat].astype('f4')
    if box is None: q=np.concatenate([p[0][:,:3] for p in (parts[:-1] if floor else parts)]);a,b=q.min(0),q.max(0);box=np.r_[(a+b)/2,np.linalg.norm(b-a)/2*1.02]
    fa=None if film is None else np.ascontiguousarray(np.asarray(film,'f4'));out=np.zeros((h,w,3),'f4');dp=np.zeros((h,w),'f4');L.render(np.ascontiguousarray(V),len(V),np.ascontiguousarray(I),len(I),c,lt,np.asarray(box,'f4'),w,h,sm,out,dp,None if fa is None else fa.ctypes.data)
    im=out.reshape(H,ss,W,ss,3).mean((1,3)) if ss>1 else out
    if bg: # 后面一团很淡的光
        yy,xx=np.mgrid[0:H,0:W];r=np.hypot((xx-W*.5)/(W*.75),(yy-H*.42)/(H*.5));g=np.clip(1-r,0,1)**2*(.0105 if film is None else .019);im=im+(g[...,None]*np.array([.85,.95,1.08])+np.array([.0016,.0018,.0022]))*np.exp(-im.sum(2,keepdims=True)*30)
    return tone(im)
def tone(x):
    x=x*1.0;a=(x*(2.51*x+.03))/(x*(2.43*x+.59)+.14);a=np.clip(a,0,1);s=np.where(a<=.0031308,a*12.92,1.055*a**(1/2.4)-.055);return Image.fromarray((s*255+.5).astype('u1'))
def ground(t,r=1.8,n=28):
    g=np.linspace(-r,r,n);X,Z=np.meshgrid(g+t[0],g+t[2]);v=np.zeros((n*n,20),'f4');v[:,0]=X.ravel();v[:,2]=Z.ravel();v[:,4]=1;v[:,6:9]=.05;v[:,9]=.6;v[:,11]=6;v[:,12]=1;v[:,13:16]=v[:,:3]
    i=np.arange(n*n).reshape(n,n);q=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,3);return v,q
def group(*names,v=1.):
    h=np.zeros(512);g={x['id']:x for x in M['groups']};by={s['id']:s for s in M['structures']}
    for n in names:
        for s in (g[n]['structures'] if n in g else [n]):
            if s in by: h[by[s]['cell']]=v
    return h
def row(ims,gap=8):
    S=Image.new('RGB',(sum(i.width+gap for i in ims),max(i.height for i in ims)),(70,70,70));x=0
    for i in ims: S.paste(i,(x,0));x+=i.width+gap
    return S
if __name__=='__main__':
    h=heat({'chest':1,'triceps':.45,'deltoid_clavicular':.45})
    lift=np.array([0,-P0[:,1].min(),0]);A=body(P0+lift,N0,h)
    a=draw([A],yaw=25);b=draw([A],yaw=205);c=draw([A],target=(0,1.3,.1),dist=1.5,yaw=20);row([a,b,c]).save('/tmp/b.png')
    print(GRP['chest'],GRP['shoulders'],GRP['traps'],GRP['lats'])
