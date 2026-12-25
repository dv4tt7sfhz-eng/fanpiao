from knowtest import *
D=getf();pool=[k for k in IDS if k not in STILL]
# 真人做的、只用 3D 教过（或没教过）的动作：看会不会直接记错。用另外两份「故意藏起来几个动作」的模型
NEW='dbrdl legpress dbcalf onecalf incline dips pike cablerow invrow pronepull facepull pronet'.split();OLD=[k for k in IDS if k not in NEW];H=[]
for f,h in {'bench':['bench','lateral','dbrow'],'dbcurl':['dbcurl','ohp','lunge']}.items():
    net=Net();net.o=nn.Linear(80,44);net.load_state_dict(torch.load(f'loeo_{f}.pt'));net.eval()
    for i,s,k,x,n in SETS:
        if k in h and i%2==0:
            lp,g=feats(net,x);full=np.full(len(IDS)+1,-9.);full[[CI[q] for q in OLD]]=lp[:43];H.append((k,(full,g),set(RL)-set(h)))
A=collections.Counter(OLD[int(np.argmax([lp[CI[q]] for q in OLD]))]==k for k,(lp,h),_ in H);print('核对次序：藏起来的动作全部里认对',A)
for fake in(.6,.8,1.):
    for th in(.4,.5,.6,.7,.85):
        P={**P0,'fake':fake,'abs':.2};C=collections.Counter();N=collections.Counter();Q=collections.Counter()
        for s,k,n,(lp,h),_ in D:
            r=rank(lp,h,{},pool,P);a=r[0];go=a[1]>=th and a[0] in RL and lp[CI[a[0]]]>=np.log(.2)
            if k=='other': N['记' if go else '问']+=1
            else: C['对' if go and a[0]==k else '错' if go else '问有' if k in [q[0] for q in r[:3]] else '问没']+=1
        for k,(lp,h),rl in H:
            s=np.array([max(-9,lp[CI[q]])*(1 if q in rl else fake) for q in pool]);p=np.exp(s-s.max());p/=p.sum();o=np.argsort(-p);a=pool[o[0]];go=p[o[0]]>=th and a in rl and lp[CI[a]]>=np.log(.2);Q['错' if go else '问有' if k in [pool[j] for j in o[:3]] else '问没']+=1
        t=lambda c:{q:round(v/sum(c.values())*100,1) for q,v in sorted(c.items())}
        0 or print(fake,th,'真人教过的',t(C),'库里没有的动作直接记',t(N).get('记',0),'只用3D教过的',t(Q))
