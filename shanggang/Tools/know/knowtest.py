# 真的用起来会不会乱换：没见过的人（mix 只用一半的人教），按「今天 6 个动作」一组一组做下去
import os
from own import *
def cos(a,b): return float(a@b/np.linalg.norm(a)/np.linalg.norm(b))
F_='feat2.pkl'
def getf():
    if os.path.exists(F_): return pickle.load(open(F_,'rb'))
    net=load('mix.pt');D=[]
    for i,s,k,x,n in SETS:
        if i%2==0: D.append((s,k,n,feats(net,x),[feats(net,x[:int(len(x)*q)]) for q in(.35,.5)]))
    pickle.dump(D,open(F_,'wb'));return D
def rank(lp,h,mine,among,P):
    s=[]
    for k in among:
        m=max(-9,lp[CI[k]])
        if mine.get(k): s.append(P['w']*m+(max(cos(a,h) for a in mine[k])-P['par'])*P['pull'])
        else: s.append(m*(1 if k in RL else P['fake']))
    s=np.array(s);p=np.exp(s-s.max());p/=p.sum();o=np.argsort(-p);return [(among[i],p[i]) for i in o]
RL=set(REAL.values())
def solid(lp,h,k,mine,P): return lp[CI[k]]>=np.log(P['abs']) or bool(mine.get(k)) and max(cos(a,h) for a in mine[k])>=P['near']
def decide(r,now,mine,P,lp=None,h=None):
    a=r[0]
    if a[0]==now: return 'same',None
    m=dict(r)[now]
    if a[1]>=P['hi'] and m<=P['lo'] and (a[0] in RL or mine.get(a[0])) and solid(lp,h,a[0],mine,P): return 'to',a[0]
    return ('ask',a[0]) if m<=P['q'] else ('same',None)
P0=dict(w=.35,par=.93,pull=60,fake=.6,hi=.9,lo=.05,q=.25,abs=.3,near=.88)
def sim(D,P,rep=30,seed=1,known=0):
    """每个人：手表排的是某个动作，人真的做的是 y。对的时候别动，错的时候要换"""
    rng=np.random.default_rng(seed);C=collections.Counter();pool=[k for k in IDS if k not in STILL]
    by=collections.defaultdict(lambda:collections.defaultdict(list))
    for s,k,n,f,_ in D: by[s][k].append(f)
    for s,d in by.items():
        for _ in range(rep):
            ys=list(d);y=ys[rng.integers(len(ys))];i=rng.integers(len(d[y]));lp,h=d[y][i]
            oth=list(rng.choice([k for k in pool if k!=y],5,replace=False));am=[y]+oth;mine={}
            if known:
                for k in ys:
                    z=[f[1] for j,f in enumerate(d[k]) if not(k==y and j==i)]
                    if z: mine[k]=z[:5]
                if not mine.get(y): continue
                g=[k for k in ys if k!=y and mine.get(k)];am=[y]+(g+oth)[:5]
            r=rank(lp,h,mine,am,P);w=decide(r,y,mine,P,lp,h)
            C['对着做_'+('没动' if w[0]=='same' else '问' if w[0]=='ask' else '乱换')]+=1
            now=am[1+rng.integers(len(am)-1)];w=decide(r,now,mine,P,lp,h)
            C['换了动作_'+('换对' if w==('to',y) else '换错' if w[0]=='to' else ('问对' if w[1]==y else '问错') if w[0]=='ask' else '没发现')]+=1
    n=sum(v for k,v in C.items() if k.startswith('对着'));return {k:round(v/n*100,1) for k,v in sorted(C.items())},n
def noise(D,P,rep=20,seed=2):
    """做的是动作库里没有的动作（或者根本不是在练），会不会被认成今天的动作"""
    rng=np.random.default_rng(seed);C=collections.Counter();pool=[k for k in IDS if k not in STILL]
    for s,k,n,f,_ in D:
        if k!='other': continue
        lp,h=f
        for _ in range(rep):
            for m,z in((5,'剩5个'),(1,'只剩1个')):
                am=list(rng.choice(pool,m,replace=False));r=rank(lp,h,{},am,P);a=r[0];C[z+('_乱记' if a[1]>=.95 and a[0] in RL and solid(lp,h,a[0],{},P) else '_不理')]+=1
    n=sum(v for q,v in C.items() if q.startswith('剩5'));return {q:round(v/n*100,1) for q,v in sorted(C.items())}
def loose(D,P,seed=4,rep=10):
    """随便练：在 44 个里认。第一次：直接记对、记错、问（三个里有没有）"""
    pool=[k for k in IDS if k not in STILL];C=collections.Counter()
    for s,k,n,f,_ in D:
        if k=='other': continue
        lp,h=f;r=rank(lp,h,{},pool,P);a=r[0]
        if a[1]>=.85 and a[0] in RL and solid(lp,h,a[0],{},P): C['直接记对' if a[0]==k else '直接记错']+=1
        else: C['问，三个里有' if k in [q[0] for q in r[:3]] else '问，三个里没有']+=1
    n=sum(C.values());return {q:round(v/n*100,1) for q,v in sorted(C.items())}
if __name__=='__main__':
    D=getf();R=[d for d in D if d[1]!='other'];print(len(D),len(R))
    for ab in(0,.15,.3,.5):
        P={**P0,'abs':ab or 1e-9};print('最少',ab,'第一次',sim(R,P)[0],'\n   练过',sim(R,P,known=1)[0],'\n   ',noise(D,P),'\n    随便练',loose(D,P))
