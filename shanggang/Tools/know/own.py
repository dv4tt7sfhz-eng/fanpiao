# 练过一次就认得你的：每组前一半当「上次记下的」，后一半来认
from rnet import *
def feats(net,x):
    if len(x)<W: x=np.concatenate([x]*int(np.ceil(W/len(x))))
    st=list(range(0,len(x)-W+1,12)) or [0];X=torch.from_numpy(np.stack([x[a:a+W].T for a in st]))
    h=[]
    hk=net.o.register_forward_hook(lambda m,i,o:h.append(i[0].detach()))
    with torch.no_grad(): lp=F.log_softmax(net(X),1).mean(0).numpy()
    hk.remove();return lp,h[0].mean(0).numpy()
def load(p): n=Net();n.load_state_dict(torch.load(p));return n.eval()
if __name__=='__main__':
    rng=np.random.default_rng(3);folds={'bench':['bench','lateral','dbrow'],'dbcurl':['dbcurl','ohp','lunge'],'pushup':['pushup','overhead','rearfly'],'dbpress':['dbpress','airsquat','sumo'],'crunch':['crunch','burpee']}
    import os
    R=collections.defaultdict(list)
    for f,h in folds.items():
        if not os.path.exists(f'loeo_{f}.pt'): continue
        net=load(f'loeo_{f}.pt');P=collections.defaultdict(lambda:collections.defaultdict(list))
        for i,s,k,x,n in SETS:
            if k=='other' or len(x)<2*70: continue
            m=len(x)//2;P[s][k].append((feats(net,x[:m]),feats(net,x[m:])))
        for s,d in P.items():
            ks=list(d)
            if len(ks)<4: continue
            for k in ks:
                if k not in h: continue
                for (la,fa),(lb,fb) in d[k]:
                    c=[k]+[z for z in rng.permutation([z for z in ks if z!=k])][:5];lp=np.array([lb[CI[z]] for z in c]);pr=np.array([-np.linalg.norm(d[z][0][0][1]-fb) for z in c])
                    cs=np.array([np.dot(d[z][0][0][1],fb)/np.linalg.norm(d[z][0][0][1])/np.linalg.norm(fb) for z in c])
                    R['只靠模型'].append(lp.argmax()==0);R['只靠上次的'].append(pr.argmax()==0);R['角度'].append(cs.argmax()==0)
                    for w in(5,10,20,40): R[f'一起{w}'].append((lp+w*cs).argmax()==0)
                    R['个数'].append(len(c))
    for k,v in R.items(): print(k,round(float(np.mean(v)),3),len(v))
