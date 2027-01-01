import struct,json,pickle,sys
from m8 import *
from fig import heat,smooth,cells
from view import FV
GN=['chest','triceps','deltoid_anterior','deltoid_lateral','deltoid_posterior','biceps','brachialis','brachioradialis','forearm_flexors','forearm_extensors','lats','upper_back','traps','rotator_cuff','lower_back','abs','obliques','deep_core','serratus','glutes','hamstrings','quads','adductors','hip_abductors','hip_flexors','calves','peroneals']
ZH=dict(chest='胸',triceps='手臂后面',deltoid_anterior='肩膀前面',deltoid_lateral='肩膀侧面',deltoid_posterior='肩膀后面',biceps='手臂前面',brachialis='手臂外侧',brachioradialis='小臂上面',forearm_flexors='小臂里面',forearm_extensors='小臂外面',lats='背的两边',upper_back='肩胛骨中间',traps='脖子到肩膀',rotator_cuff='肩胛骨上面',lower_back='腰后面',abs='肚子',obliques='腰侧面',deep_core='肚子深处',serratus='肋骨两边',glutes='屁股',hamstrings='大腿后面',quads='大腿前面',adductors='大腿里面',hip_abductors='屁股侧面',hip_flexors='大腿根',calves='小腿后面',peroneals='小腿外面')
START1={'bench','closebench','dbbench','fly','incline','smithbench','smithincline'}
# 哪里最有感觉：0..1 是动作的位置；写了 low 的就是在最低处
PEAK={k:'low' for k in('squat','frontsquat','rdl','bulgarian','airsquat','dbrdl','hacksquat','smithsquat')}
def side_gain(m,n):
    """每一帧：右边、左边有多用力"""
    ts=m.ts;R=np.ones(n);L=np.ones(n)
    if m.loop:
        if m.id in('lunge','bwlunge'):
            h=ts*2;u=h-np.floor(h);k=np.floor(h).astype(int)%2;e=np.array([ss(x,.05,.30)*(1-ss(x,.80,1.0)) for x in u]);a=.45+.55*e;b=.45-.25*e;R=np.where(k==0,a,b);L=np.where(k==0,b,a)
        elif m.id=='climber': s=np.sin(2*np.pi*ts);R=.6+.4*np.maximum(0,s);L=.6+.4*np.maximum(0,-s)
        elif m.id=='burpee': R=L=np.full(n,.9)
        elif m.id=='stand': R=L=np.full(n,1.)
        else: R=L=.86+.14*(.5-.5*np.cos(2*np.pi*ts))
    else:
        low=m.low;c=np.abs(ts-low);c=np.array([ss(x) for x in c]);p=PEAK.get(m.id);g=(.52+.48*c) if p is None else (.62+.38*(1-c));R=L=g
    if m.id=='dbrow': L=L*.12
    if m.id=='bulgarian': L=L*.35
    if m.id=='onecalf': L=L*.10
    if m.id in ONEL: L=L*ONEL[m.id]
    if m.id=='sideplank': L=L*.45
    return R,L
def bake(ids=ORDER+['stand'],out='fig.bin'):
    b=bytearray();W=lambda f,*a:b.extend(struct.pack('<'+f,*a));A=lambda x:b.extend(np.ascontiguousarray(x).tobytes())
    def pad():
        while len(b)%4: b.append(0)
    nm=lambda s:b.extend(s.encode().ljust(20,b'\0'))
    pr=[k for k in MESH if k!='bench0']
    b.extend(b'SGF2');W('6I',len(P0),IX.size,NJ,len(GN),len(pr),len(ids))
    # 身体
    v=np.zeros(len(P0),np.dtype([('p','<i2',4),('n','i1',4),('j','u1',4),('w','u1',4),('f','i1',4)]));v['p'][:,:3]=np.round(P0*16384);v['p'][:,3]=np.round(SHADE*32767)
    v['n'][:,:3]=np.round(N0*127);c=CELL;kind=np.zeros(len(P0),int);kind[(c>=384)&(c<480)]=1;kind[c<128]=1;kind[c>=480]=2;v['n'][:,3]=kind;v['j']=JI;w=JW/JW.sum(1,keepdims=True);wi=np.floor(w*255+.5).astype(int);wi[np.arange(len(wi)),wi.argmax(1)]+=255-wi.sum(1);v['w']=wi
    f=FV.copy();v['f'][:,:3]=np.round(np.clip(f,-1,1)*127);A(v);A(IX.astype('<u2'));pad()
    for j in range(NJ): W('i3f',int(PAR[j]),*POS[j])
    G={}
    for g in GN:
        h=heat({g:1.});i=np.nonzero(h>.012)[0];G[g]=h;nm(g);W('I',len(i));A(i.astype('<u2'));pad();A(np.round(h[i]*255).astype('u1'));pad()
    for k in pr:
        P,N,F,Mt,Ao=MESH[k].arr();nm(k);W('2I',len(P),F.size);u=np.zeros(len(P),np.dtype([('p','<i2',4),('n','i1',4)]));assert np.abs(P).max()<2.4;u['p'][:,:3]=np.round(P*12288);u['n'][:,:3]=np.round(N/np.linalg.norm(N,axis=1,keepdims=True).clip(1e-9)*127);u['n'][:,3]=Mt;A(u);A(F.astype('<u2'));pad()
    pk={}
    for k in ids:
        m=MV[k];m.bake();n=len(m.ts);Qs=np.array([m.full(i)[0] for i in range(n)]);Rt=np.array([m.poses[i].root for i in range(n)])
        for i in range(1,n): s=(Qs[i]*Qs[i-1]).sum(-1)<0;Qs[i][s]*=-1
        if m.loop and not getattr(m,'stride',0): Rt[-1]=Rt[0]
        Pl=[m.place(m.ts[i],*world(Qs[i],Rt[i])) for i in range(n)];np_=len(Pl[0]);R,L=side_gain(m,n)
        nm(k);W('4B',n,int(m.loop),int(k in START1),np_);W('3f',getattr(m,'secs',0.),getattr(m,'stride',0.),float(getattr(m,'low',0)))
        c=m.cam;W('6f',*c['target'],c['dist'],c['yaw'],c['pitch'])
        W('I',len(m.main));
        for g,x in m.main.items(): W('2B',GN.index(g),int(round(x*255)))
        pad();A(np.round(np.stack([R,L],1).clip(0,1)*255).astype('u1'));pad();A(Rt.astype('<f4'))
        cst=np.abs(Qs-Qs[:1]).max((0,2))<1e-4;A(cst.astype('u1'));pad()
        q=np.round(Qs*32767).astype('<i2')
        for j in range(NJ): A(q[:1,j] if cst[j] else q[:,j])
        for p in range(np_):
            M=np.array([np.concatenate([np.asarray(Pl[i][p][1]).T.ravel(),np.asarray(Pl[i][p][2])]) for i in range(n)],'<f4');st=np.abs(M-M[:1]).max()<1e-6;nm(Pl[0][p][0]);W('I',int(st));A(M[:1] if st else M)
        pk[k]=dict(ts=m.ts,Q=Qs,R=Rt,place=Pl,gR=R,gL=L,mats=None)
    open(out,'wb').write(b);pickle.dump(pk,open('moves.pkl','wb'));json.dump(dict(groups=GN,zh=ZH),open('groups.json','w'),ensure_ascii=False)
    print('大小',len(b)/1e6,'MB');return pk
if __name__=='__main__': bake()
