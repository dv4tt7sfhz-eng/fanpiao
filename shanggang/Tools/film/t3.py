from t1 import *
from shoe import *
from soft import NS,SS
from rig import world,qr,skin
from view import row,cam,BASE
def nskin(q,root,N):
    W,T=world(q,root);n=np.zeros_like(N)
    for k in range(4): n+=JW[:,k:k+1]*qr(W[JI[:,k]],N)
    return n/np.linalg.norm(n,axis=1,keepdims=True).clip(1e-9)
def scf(k,x):
    """动作做到 x（可以是两格中间）：身体、器械"""
    pk=PK[k];ts=pk['ts'];x=float(np.clip(x,ts[0],ts[-1]));j=int(np.clip(np.searchsorted(ts,x),1,len(ts)-1));f=(x-ts[j-1])/(ts[j]-ts[j-1]);a,b=pk['Q'][j-1],pk['Q'][j];q=a+(b*np.sign((a*b).sum(-1,keepdims=True)+1e-9)-a)*f;q/=np.linalg.norm(q,axis=-1,keepdims=True);r=pk['R'][j-1]*(1-f)+pk['R'][j]*f
    W,T=world(q,r);return q,r,W,T,[(n,np.asarray(R0)*(1-f)+np.asarray(R1)*f,np.asarray(o0)*(1-f)+np.asarray(o1)*f) for (n,R0,o0),(_,R1,o1) in zip(pk['place'][j-1],pk['place'][j])]
def heatx(k,x,s=1.):
    pk=PK[k];h=np.zeros(len(P0));sg=np.where(P0[:,0]<0,np.interp(x,pk['ts'],pk['gR']),np.interp(x,pk['ts'],pk['gL']))
    for g,v in MV[k].main.items(): h=np.maximum(h,GH[g]*v)
    return h*sg*s
def basex(k,x,h):
    q,r,W,T,pl=scf(k,x);P=skin(q,r);n=nskin(q,r,NS);N=renormal(P);m=n*.62+N*.38;m/=np.linalg.norm(m,axis=1,keepdims=True);b=body(P,m,h);s=SS*.75+SHADE*.25;b[0][:,12]=.45+.55*s;g=BASE*((.45+.55*s)[:,None]);hh=np.clip(h,0,1)[:,None];b[0][:,6:9]=g*(1-hh)+np.array([.2,.2,.2])*hh;return [(b[0],BARE.astype('i4')),shoes(q,r)]+[part(n_,R_,o_) for n_,R_,o_ in pl],W,T
_c={}
def base(k,i,h):
    pk=PK[k];key=(k,i)
    if key not in _c:
        if len(_c)>3:_c.clear()
        P,N,Wq,T,pr=sc(k,i);n=nskin(pk['Q'][i],pk['R'][i],NS);m=n*.62+N*.38;m/=np.linalg.norm(m,axis=1,keepdims=True);_c[key]=(P,m,pr,shoes(pk['Q'][i],pk['R'][i]))
    P,m,pr,sh=_c[key];b=body(P,m,h);s=SS*.75+SHADE*.25;b[0][:,12]=.45+.55*s;g=BASE*((.45+.55*s)[:,None]);hh=np.clip(h,0,1)[:,None];b[0][:,6:9]=g*(1-hh)+np.array([.2,.2,.2])*hh;return [(b[0],BARE.astype('i4')),sh]+pr
def fshot(k,t,tg,dist,yaw,pitch,fa,fb,r,W=540,H=960,heat=1.,ss=2,**kw):
    i=int(np.abs(PK[k]['ts']-t).argmin());return draw(base(k,i,heatv(k,i,heat)),target=tg,dist=dist,yaw=yaw,pitch=pitch,W=W,H=H,ss=ss,film=film(fa,fb,r,**kw))
if __name__=='__main__':
    k='dbbench';P,N,W,T,pr=sc(k,0);A=lambda n:apos(W,T,AI[n]);f=A('foot_l');s=A('spine');e=A('elbow_l');w=A('wrist_l');c=A('chest_l')
    L=[fshot(k,0,f+[0,.16,-.05],1.9,82,3,f,f+[0,.30,0],.26),fshot(k,0,s+[0,-.02,.1],3.0,88,4,s,c,.30),fshot(k,0,(e+w)/2+[0,0,-.02],1.7,60,8,e,w,.24),fshot(k,.5,c+[0,.05,0],2.0,150,28,c,A('chest_r'),.28)]
    row(L).save('/tmp/t.jpg',quality=92)
