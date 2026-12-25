import torch,torch.nn as nn,torch.nn.functional as F,numpy as np,pickle,collections,sys,time
from syn import make,rand_small,rx,T as TRK,LOOP
torch.set_num_threads(2)
IDS=[k for k in TRK];CI={k:i for i,k in enumerate(IDS)};OTHER=len(IDS);NC=OTHER+1
STILL={'legext','legcurl','calf','bridge','liftleg','legraise','plank','sideplank','dbcalf','onecalf','legpress'}
REAL={'Two-arm Dumbbell Curl (both arms, not alternating)':'dbcurl','Bicep Curl':'dbcurl','Biceps Curl (band)':'dbcurl','Shoulder Press (dumbbell)':'dbpress','Pushup (knee or foot variation)':'pushup','Pushups':'pushup','Overhead Triceps Extension':'overhead','Seated Back Fly':'rearfly','Lateral Raise':'lateral','Squat Rack Shoulder Press':'ohp','Dumbbell Squat (hands at side)':'sumo','Chest Press (rack)':'bench','Dumbbell Row (knee on bench) (right arm)':'dbrow','Lawnmower (right arm)':'dbrow','Walking lunge':'lunge','Lunge (alternating both legs, weight optional)':'lunge','Crunch':'crunch','Burpee':'burpee','Squat (arms in front of body, parallel to ground)':'airsquat'}
OTH=('Kettlebell Swing','Russian Twist','Medicine Ball Slam','Butterfly Sit-up','Triceps Kickback','Wall Ball','Jumping Jacks','Sit-up','V-up','Jump Rope','Dip','Band Pull-Down Row','Box Jump','Fast Alternating','Dynamic Stretch','Squat Jump','Rowing','Walk','Running')
W=96
S=pickle.load(open('../rep/ses.pkl','rb'));SETS=[];IDLE=[]
for o in S:
    for a,b,k,r,n,m in o['L']:
        if n=='Walking lunge': pass
        if k and n in REAL and b-a>80: SETS.append((o['i'],o['s'],REAL[n],o['x'][a:b],n))
        elif k and n.startswith(OTH) and not n.startswith('Walk ') and b-a>80: SETS.append((o['i'],o['s'],'other',o['x'][a:b],n))
        elif k==0 and b-a>150: IDLE.append((o['i'],o['x'][a:b]))
class Net(nn.Module):
    # 绕着小臂转 K 个角度看，再合起来：表带松紧、手心朝哪都不怕
    def __init__(s,K=8,e=20,c=40,roll=True):
        super().__init__();s.K=K;an=torch.arange(K)*2*np.pi/K;s.register_buffer('cs',torch.cos(an).float());s.register_buffer('sn',torch.sin(an).float())
        s.a=nn.Conv1d(6,e,5,padding=2,bias=False);s.ab=nn.BatchNorm1d(e);s.b=nn.Conv1d(e,e,5,padding=4,dilation=2,bias=False);s.bb=nn.BatchNorm1d(e)
        s.m=nn.Conv1d(2*e,c,1,bias=False);s.mb=nn.BatchNorm1d(c)
        s.B=nn.ModuleList([nn.Conv1d(c,c,5,stride=2,padding=2,bias=False) for _ in range(3)]);s.BN=nn.ModuleList([nn.BatchNorm1d(c) for _ in range(3)]);s.o=nn.Linear(2*c,NC);s.dr=nn.Dropout(.25)
    def forward(s,x):
        n,_,t=x.shape;K=s.K;c=s.cs[None,:,None];q=s.sn[None,:,None]
        ax,ay,az,gx,gy,gz=[x[:,i:i+1] for i in range(6)];e=lambda v:v.expand(n,K,t)
        h=torch.stack([e(ax),c*ay+q*az,c*az-q*ay,e(gx)*.4,(c*gy+q*gz)*.4,(c*gz-q*gy)*.4],2).reshape(n*K,6,t)
        h=F.relu(s.ab(s.a(h)));h=h+F.relu(s.bb(s.b(h)));h=h.reshape(n,K,-1,t);h=torch.cat([h.mean(1),h.amax(1)],1);h=F.relu(s.mb(s.m(h)))
        for a,b in zip(s.B,s.BN): h=F.relu(b(a(h)))
        return s.o(s.dr(torch.cat([h.mean(2),h.amax(2)],1)))
def stretch(x,sp,n):
    idx=np.arange(n)*sp;j=np.minimum(idx.astype(int),len(x)-2);f=(idx-j)[:,None];y=x[j]*(1-f)+x[j+1]*f;y=y.astype('f4').copy();y[:,3:]*=sp;return y
def aug(x,rng,roll):
    R=(rand_small(rng,8)@rx(rng.uniform(-np.pi,np.pi) if roll else rng.normal(0,.3)));x=np.c_[x[:,:3]@R.T,x[:,3:]@R.T]
    if rng.random()<.5: x=x*np.array([1,-1,1,-1,1,-1])      # 换到左手
    x[:,:3]*=rng.normal(1,.02);x[:,3:]*=rng.normal(1,.07);return (x+rng.normal(size=x.shape)*np.array([.012]*3+[.04]*3)).astype('f4')
class Bank:
    """一批一批出：真的按人分好，假的随时做"""
    def __init__(s,real,syn,idle,seed=0,p=.5,pool=60):
        s.rng=np.random.default_rng(seed);s.r=collections.defaultdict(list)
        for q in real: s.r[q[2]].append(q[3])
        s.rk=list(s.r);s.syn=list(syn);s.idle=idle;s.p=p if s.rk else 0
        s.P={k:[make(k,s.rng,W+40) for _ in range(pool)] for k in s.syn}
    def fresh(s,n=40):
        for _ in range(n): k=s.syn[s.rng.integers(len(s.syn))];s.P[k][s.rng.integers(len(s.P[k]))]=make(k,s.rng,W+40)
    def batch(s,n=128):
        X=np.zeros((n,6,W),'f4');Y=np.zeros(n,int);g=s.rng
        for i in range(n):
            u=g.random();sp=np.exp(g.uniform(-.2,.2))
            if u<.06 and s.idle: x=s.idle[g.integers(len(s.idle))];y=OTHER
            elif u<.06+s.p*.94: k=s.rk[g.integers(len(s.rk))];x=s.r[k][g.integers(len(s.r[k]))];y=CI.get(k,OTHER)
            else: k=s.syn[g.integers(len(s.syn))];x=s.P[k][g.integers(len(s.P[k]))];y=CI[k];sp=np.exp(g.uniform(-.12,.12))
            need=int(W*sp)+2
            if len(x)<need: x=np.concatenate([x]*int(np.ceil(need/len(x))))
            a=g.integers(0,len(x)-need+1);X[i]=aug(stretch(x[a:a+need],sp,W),g,True).T;Y[i]=y
        return torch.from_numpy(X),torch.from_numpy(Y)
def train(bank,steps,seed=0,log=True,**k):
    torch.manual_seed(seed);net=Net(**k);opt=torch.optim.AdamW(net.parameters(),2e-3,weight_decay=5e-3);sch=torch.optim.lr_scheduler.OneCycleLR(opt,4e-3,total_steps=steps,pct_start=.15);t=time.time();m=[0,0]
    for i in range(steps):
        if i%4==0 and bank.syn: bank.fresh()
        X,Y=bank.batch();o=net(X);L=F.cross_entropy(o,Y,label_smoothing=.05);opt.zero_grad();L.backward();opt.step();sch.step();m=[.98*m[0]+.02*float(L),.98*m[1]+.02*float((o.argmax(1)==Y).float().mean())]
        if log and (i+1)%500==0: print(i+1,'损失%.3f 对%.3f'%tuple(m),round(time.time()-t),'秒',flush=True)
    return net.eval()
def setlp(net,x):
    if len(x)<W: x=np.concatenate([x]*int(np.ceil(W/len(x))))
    st=list(range(0,len(x)-W+1,24)) or [0]
    with torch.no_grad(): return F.log_softmax(net(torch.from_numpy(np.stack([x[a:a+W].T for a in st]))),1).mean(0).numpy()
def report(LP,cand=None,say=True):
    """LP: [(真名, 每类把握)]。返回在候选里挑对的比例"""
    c=collections.defaultdict(list)
    for y,lp in LP:
        ks=cand if cand is not None else IDS
        if y not in ks: continue
        q=np.array([lp[CI[k]] for k in ks]);c[y].append(ks[int(q.argmax())])
    a=np.mean([np.mean([z==y for z in v]) for y,v in c.items()])
    if say:
        for y,v in c.items(): print(f"  {y:9s} {len(v):3d}组 对{np.mean([z==y for z in v]):.2f}",collections.Counter(z for z in v if z!=y).most_common(3))
    return a
def plans(LP,rng,size=6,rep=400,ids=None):
    """真的用起来：今天有几个动作，在里面挑"""
    ids=ids or sorted({y for y,_ in LP if y!='other'});pool=[k for k in IDS if k not in STILL];ok=[]
    by=collections.defaultdict(list)
    for y,l in LP: by[y].append(l)
    for _ in range(rep):
        y=ids[rng.integers(len(ids))];l=by[y][rng.integers(len(by[y]))];o=[k for k in pool if k!=y];c=[y]+list(rng.choice(o,size-1,replace=False));ok.append(c[int(np.argmax([l[CI[k]] for k in c]))]==y)
    return np.mean(ok)
if __name__=='__main__':
    mode=sys.argv[1];steps=int(sys.argv[2]);rng=np.random.default_rng(0);AL=[k for k in IDS if k not in STILL]
    te=[q for q in SETS if q[0]%2==0];tr=[q for q in SETS if q[0]%2==1];id_=[q[1] for q in IDLE if q[0]%2==1]
    print(len(tr),len(te),collections.Counter(q[2] for q in te))
    if mode=='real': b=Bank(tr,[],id_,p=1.)
    if mode=='syn': b=Bank([q for q in tr if q[2]=='other'],AL,id_,p=.1)
    if mode=='mix': b=Bank(tr,AL,id_,p=.55)
    if mode=='all': b=Bank(SETS,AL,[q[1] for q in IDLE],p=.55)
    net=train(b,steps);torch.save(net.state_dict(),mode+'.pt');LP=[(q[2],setlp(net,q[3])) for q in te if q[2]!='other'];pickle.dump(LP,open(mode+'.lp','wb'))
    rl=sorted({y for y,_ in LP});print(mode,'在有真数据的这些里挑');print('平均',report(LP,rl));print('在全部动作里挑',report(LP,AL,say=False),' 一天6个里挑',plans(LP,rng));print(sum(p.numel() for p in net.parameters()))
