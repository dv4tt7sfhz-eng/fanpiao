from net import *
import itertools
def seg(d,e,on=.5,off=.35,rest=3.5,pad=1.0,least=3,wt=0,lon=1.5):
    # 找到一段一段在练的，返回 (头, 尾, 次数)
    s=lambda x:int(x/.08);out=[];n=len(d);c=np.r_[0,np.cumsum(d*(np.clip(e*wt,0,1) if wt else 1))]
    m=np.convolve(e,np.ones(s(lon))/s(lon))[:n];i=0;fl=0
    hi=np.flatnonzero(m>on)
    k=0
    while k<len(hi):
        t=hi[k];a=t
        miss=0
        while a>fl:
            miss=miss+1 if e[a]<off else 0
            if miss>s(1.2): break
            a-=1
        a+=miss;b=t;last=t
        while b<n and b-last<=s(rest):
            if e[b]>=off: last=b
            b+=1
        A=max(fl,a-s(pad));B=min(n,last+s(pad));r=c[B]-c[A]
        if round(r)>=least: out.append((A,B,r))
        fl=B;k=np.searchsorted(hi,B+1)
    return out
def score(P,kw,least=None):
    H=[];fa=0;idle=0
    for o,d,e in P:
        S=seg(d,e,**kw)
        for a,b,r,n,m in o['sets']:
            if m: q=[s for s in S if min(s[1],b)-max(s[0],a)>.4*min(s[1]-s[0],b-a)];H.append((round(sum(x[2] for x in q)) if len(q)==1 else sum(round(x[2]) for x in q),r,m,len(q)))
        for s in S:
            if round(s[2])>=5 and not any(min(s[1],b+40)-max(s[0],a-40)>0 for a,b,k,*_ in o['L'] if k!=0): fa+=1
        idle+=sum(b-a for a,b,k,*_ in o['L'] if k==0)*.08/3600
    E=np.array([h[0]-h[1] for h in H]);f=np.array([h[3]>0 for h in H]);return ((E==0)&f).mean(),((abs(E)<=1)&f).mean(),((abs(E)<=2)&f).mean(),f.mean(),np.mean([h[3]>1 for h in H]),fa/idle,E.mean(),H
if __name__=='__main__':
    half=int(sys.argv[1]);net=Net();net.load_state_dict(torch.load(f'h{half}.pt'));net.eval();P=[(o,*run(net,o)) for o in SES if o['i']%2==half];pickle.dump(P,open(f'P{half}.pkl','wb'))
    for kw in [dict(),dict(pad=.5),dict(pad=.2),dict(off=.5,pad=.5),dict(off=.5,pad=.3),dict(off=.6,pad=.3),dict(off=.5,pad=.5,on=.7),dict(off=.5,pad=.5,on=.7,rest=4.5),dict(wt=1),dict(wt=1.5),dict(wt=2),dict(wt=1.5,on=.7,rest=4.5),dict(wt=1.5,on=.7,off=.5,rest=4.5,pad=.8),dict(wt=1,on=.7,off=.5,rest=4.5,pad=.8)]:
        r=score(P,kw);print('全对%.3f 差1%.3f 差2%.3f 找到%.3f 断%.3f 误报(5次以上)%.2f 平均差%.2f'%r[:7],kw,flush=True)
