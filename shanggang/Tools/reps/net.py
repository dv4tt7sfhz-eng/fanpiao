import pickle,numpy as np,torch,torch.nn as nn,torch.nn.functional as F,sys,time,math
torch.set_num_threads(2)
MASK=('Rowing machine','Elliptical machine','Repetitive Stretching','Unlisted Exercise','Note','Fast Alternating Punches')
SES=pickle.load(open('ses.pkl','rb'))
for o in SES:
    T=len(o['x']);o['w']=np.ones(T,'f4');o['e']=np.zeros(T,'f4');o['d']=np.zeros(T,'f4');o['sets']=[]
    for a,b,k,r,n,m in o['L']:
        if n in MASK: o['w'][a:b]=0
        if k==2 and n not in MASK: o['e'][a:b]=1;o['d'][a:b]=r/(b-a);o['sets'].append((a,b,r,n,m))
class Block(nn.Module):
    def __init__(s,c,d,k=5): super().__init__();s.a=nn.Conv1d(c,c,k,padding=d*(k//2),dilation=d,bias=False);s.b=nn.BatchNorm1d(c)
    def forward(s,x): return x+F.relu(s.b(s.a(x)))
class Net(nn.Module):
    def __init__(s,c=32,dil=(1,2,4,8,12,8,4,1)):
        super().__init__();s.i=nn.Conv1d(6,c,5,padding=2,bias=False);s.ib=nn.BatchNorm1d(c);s.B=nn.ModuleList([Block(c,d) for d in dil]);s.o=nn.Conv1d(c,2,1)
        with torch.no_grad(): s.o.bias[0]=-3.
    def forward(s,x):
        h=F.relu(s.ib(s.i(x)))
        for b in s.B: h=b(h)
        o=s.o(h);return F.softplus(o[:,0]),o[:,1]      # 每格做了多少次；是不是在练
def rot(rng):
    q=rng.normal(size=4);q/=np.linalg.norm(q);w,x,y,z=q
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]],'f4')
CH=1024
def batch(tr,rng,n=32):
    X=np.zeros((n,6,CH),'f4');W=np.zeros((n,CH),'f4');E=np.zeros((n,CH),'f4');Q=np.zeros((n,CH),'f4');S=[]
    for i in range(n):
        o=tr[rng.integers(len(tr))]
        sp=np.exp(rng.uniform(-.25,.25));need=int(CH*sp)+2;T=len(o['x'])
        if rng.random()<.75 and o['sets']: a,b,*_=o['sets'][rng.integers(len(o['sets']))];s=int(rng.integers(b-need,a+1)) if b-a<need else a;s=min(max(0,s),max(0,T-need))
        else: s=int(rng.integers(0,max(1,T-need)))
        idx=s+np.arange(CH)*sp;j=np.minimum(idx.astype(int),T-2);f=(idx-j)[:,None].astype('f4');x=o['x'][j]*(1-f)+o['x'][j+1]*f
        R=rot(rng);x=np.c_[x[:,:3]@R.T,x[:,3:]@R.T*sp]        # 时间变快，转动也变快
        if rng.random()<.5: x[:,:3]*=-1                        # 左右手镜像：加速度翻，转动不翻
        x*=np.r_[np.full(3,rng.normal(1,.03)),np.full(3,rng.normal(1,.1))];x+=rng.normal(size=x.shape)*np.r_[np.full(3,.01),np.full(3,.03)]
        X[i]=x.T;W[i]=o['w'][j]*(idx<T-1);E[i]=o['e'][j];Q[i]=o['d'][j]*sp
        if rng.random()<.35: # 正做到一半：后面还没发生，用最后一格补
            c=int(rng.integers(200,CH));X[i,:,c:]=0;W[i,c:]=0
        for a,b,r,nm,m in o['sets']:
            u=(a-s)/sp;v=(b-s)/sp
            if u>=0 and v<=CH and W[i,int(u):int(v)].min()>0: S.append((i,int(u),int(math.ceil(v)),r))
    return X,W,E,Q,S
def train(tr,steps,seed=0,c=32,log=True):
    torch.manual_seed(seed);rng=np.random.default_rng(seed);net=Net(c);opt=torch.optim.AdamW(net.parameters(),3e-3,weight_decay=1e-3);sch=torch.optim.lr_scheduler.OneCycleLR(opt,5e-3,total_steps=steps,pct_start=.15);t=time.time();m=[0,0,0]
    for k in range(steps):
        X,W,E,Q,S=batch(tr,rng);X,W,E,Q=map(torch.from_numpy,(X,W,E,Q));d,e=net(X)
        be=(F.binary_cross_entropy_with_logits(e,E,reduction='none')*W).sum()/W.sum()
        # 不在练的地方一次都不能有；在练的地方加起来等于总数，每一段先大致平均
        off=(d*(1-E)*W).sum()/W.sum()*12
        k5=torch.ones(1,1,75)/75;ds=F.conv1d((d*W)[:,None],k5,padding=37)[:,0];qs=F.conv1d((Q*W)[:,None],k5,padding=37)[:,0];loc=((ds-qs).abs()*E*W).sum()/W.sum()*12
        cnt=sum(torch.sqrt((d[i,a:b].sum()-r)**2+.05)/math.sqrt(r) for i,a,b,r in S)/max(1,len(S))
        L=be+off+.5*loc+.6*cnt;opt.zero_grad();L.backward();nn.utils.clip_grad_norm_(net.parameters(),1.);opt.step();sch.step()
        m=[.98*u+.02*float(v.detach()) for u,v in zip(m,(be,off,cnt))]
        if log and (k+1)%500==0: print(k+1,'练没练%.3f 乱数%.3f 次数%.3f'%tuple(m),round(time.time()-t),'秒',flush=True)
    return net.eval()
def run(net,o):
    with torch.no_grad(): d,e=net(torch.from_numpy(o['x'].T[None]));return d[0].numpy(),torch.sigmoid(e[0]).numpy()
