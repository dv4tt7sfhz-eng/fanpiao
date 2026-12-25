from knowtest import *
D=getf();R=[d for d in D if d[1]!='other']
P={**P0,'abs':.2}
def sim2(D,P,cap,delta,q2,rep=60,seed=1):
    rng=np.random.default_rng(seed);C=collections.Counter();pool=[k for k in IDS if k not in STILL]
    by=collections.defaultdict(lambda:collections.defaultdict(list))
    for s,k,n,f,_ in D: by[s][k].append(f)
    for s,d in by.items():
        for _ in range(rep):
            ys=list(d);y=ys[rng.integers(len(ys))];i=rng.integers(len(d[y]));lp,h=d[y][i];mine={}
            oth=list(rng.choice([k for k in pool if k!=y],5,replace=False))
            for k in ys:
                z=[f[1] for j,f in enumerate(d[k]) if not(k==y and j==i)]
                if z: mine[k]=z[:cap]
            if not mine.get(y): continue
            g=[k for k in ys if k!=y and mine.get(k)];am=[y]+(g+oth)[:5]
            r=rank(lp,h,mine,am,P);near={k:max(cos(a,h) for a in v) for k,v in mine.items()}
            def dec(now):
                a=r[0]
                if a[0]==now: return 'same',None
                m=dict(r)[now];ok=a[1]>=P['hi'] and m<=P['lo'] and (a[0] in RL or mine.get(a[0])) and solid(lp,h,a[0],mine,P)
                # 两边都有自己的记录：要明显更像才直接换；现在这个也挺像（或者小模型说就是现在这个）就问
                if ok and now in near and (near.get(a[0],1)-near[now]<delta or lp[CI[now]]>np.log(q2)): return 'ask',a[0]
                return ('to',a[0]) if ok else (('ask',a[0]) if m<=P['q'] else ('same',None))
            w=dec(y);C['对着做_'+{'same':'没动','ask':'问','to':'乱换'}[w[0]]]+=1
            now=am[1+rng.integers(len(am)-1)];w=dec(now);C['换了_'+('换对' if w==('to',y) else '换错' if w[0]=='to' else ('问对' if w[1]==y else '问错') if w[0]=='ask' else '没发现')]+=1
    n=sum(v for k,v in C.items() if k.startswith('对着'));return n,{k:round(v/n*100,1) for k,v in sorted(C.items())}
for cap in(1,5):
    for delta,q2 in((-9,9),(.05,9),(.1,9),(.05,.3),(.1,.3),(.15,.3)): print('记录',cap,'差',delta,'模型',q2,sim2(R,P,cap,delta,q2))
