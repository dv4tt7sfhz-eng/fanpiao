# 整场训练 → 每 0.08 秒一格（和手表上一样取平均），带标签
import pickle,numpy as np,collections,re,ast
MAP=ast.literal_eval(re.search(r'^MAP=(.*)$',open('../ml/live.py').read(),re.M).group(1))
D=pickle.load(open('../ml/single.pkl','rb'));g=collections.defaultdict(list)
for x in D:
    if len(x['acc'])>5 and len(x['gyr'])>5: g[(x['s'],x['fileIndex'],x['recordingID'])].append(x)
SKIP=('Rowing','Elliptical','Jump Rope','Arm Band','Ab Rolls','Walk','Running','Treadmill','Cable','Device on Table','Invalid','Unlisted','Note','Initial')
DT=.08;out=[]
subs=sorted({k[0] for k in g});rng=np.random.RandomState(7);rng.shuffle(subs);fold={s:i for i,s in enumerate(subs)}
for k,v in g.items():
    v.sort(key=lambda x:x['acc'][0,0]);t0=v[0]['acc'][0,0];T=int((v[-1]['acc'][-1,0]-t0)/DT)+1
    S=np.zeros((T,6));N=np.zeros(T);L=[]
    for x in v:
        a,y=x['acc'],x['gyr'];m=min(len(a),len(y));i=np.clip(((a[:m,0]-t0)/DT).astype(int),0,T-1)
        np.add.at(S,i,np.c_[a[:m,1:],y[:m,1:]*np.pi/180]);np.add.at(N,i,1)
        r=int(x['reps'] or 0);kind=0 if x['a']=='Non-Exercise' else 2 if r>=3 else 1
        L.append((int((a[0,0]-t0)/DT),int((a[-1,0]-t0)/DT)+1,kind,r,x['a'],MAP.get(x['a'],'') if 5<=r<=40 else ''))
    S=S/np.maximum(N,1)[:,None]
    for i in np.flatnonzero(N==0): S[i]=S[i-1] if i else 0
    out.append(dict(s=k[0],i=fold[k[0]],x=S.astype('f4'),L=L))
pickle.dump(out,open('ses.pkl','wb'));print(len(out),sum(len(o['x']) for o in out)*DT/3600,len(subs))
