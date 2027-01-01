import json,pickle,sys
from bake import *
from words import LS
import view
PK=pickle.load(open('moves.pkl','rb'))
AN2=[];AI={};ANN={}
def an2(name,j,p):
    AI[name]=len(AN2);AN2.append((J(j) if isinstance(j,str) else j,np.array(p,float)))
def both(name,j,p):
    an2(name+'_r',j+'_r',[-p[0],p[1],p[2]]);an2(name+'_l',j+'_l',p)
fl=lambda n:POS[AN[n+'_l'][0]]+AN[n+'_l'][1]
both('elbow','forearm',[.207,1.052,.032]);both('wrist','hand',[.248,.815,.115]);both('forearm_mid','radius',[.236,.93,.10]);both('palm','hand',fl('palm'));both('shoulder','scapula',[.178,1.335,.085]);both('shoulder_top','scapula',[.115,1.372,.055])
an2('c7','spine_05',[0,1.385,-.005]);an2('spine','spine_04',[0,1.15,-.026]);an2('sacrum','pelvis',[0,.86,-.032]);an2('low_back','spine_01',[0,.965,.0]);an2('scap','spine_04',[0,1.16,-.03]);an2('chest_mid','spine_05',[0,1.24,.222]);an2('ribs','spine_04',[0,1.10,.222]);an2('navel','spine_01',[0,.955,.208]);an2('hip_front','pelvis',[0,.845,.20]);an2('hip_side','pelvis',[-.165,.90,.08]);an2('chin','head',[0,1.505,.165]);an2('bar_back',*[(j,POS[j]+o) for j,o in[BARB]][0]);AI['bar_mid']=-1
both('knee','shin',fl('knee'));both('heel','foot',fl('heel'));both('ball','toes',fl('ball'));both('foot','foot',[.095,-.01,.115]);both('instep','foot',fl('instep'));both('ankle','foot',[.105,-.008,.06]);both('shin_low','shin',[.078,.075,.105]);both('calf_low','shin',[.075,.085,.018]);both('thigh_top','thigh',[.085,.56,.163])
GH={g:heat({g:1.}) for g in GN}
for g in GN:
    for sd,s in(('_r',-1),('_l',1)):
        m=(GH[g]>.6)&(P0[:,0]*s>.012);c=P0[m].mean(0);n=N0[m].mean(0);n/=np.linalg.norm(n)+1e-9;i=np.nonzero(m)[0];q=P0[i]@n;d=np.linalg.norm(P0[i]-c-n*(q.max()-c@n)*.7,axis=1);v=i[d.argmin()];an2(g+sd,int(JI[v,JW[v].argmax()]),P0[v]);ANN[AI[g+sd]]=N0[v]
PAIR=[AI['palm_r'],AI['palm_l']]
def apos(W,T,i):
    if i==-1: return (apos(W,T,PAIR[0])+apos(W,T,PAIR[1]))/2
    j,p=AN2[i];return T[j]+qr(W[j],p-POS[j])
def frame_at(k,t):
    pk=PK[k];ts=pk['ts'];i=int(np.abs(ts-t).argmin());return i
def resolve(name,near):
    if name in AI: return AI[name]
    return AI[name+('_l' if near>0 else '_r')]
FW_=430/620
def scene(k,i):
    pk=PK[k];q,r=pk['Q'][i],pk['R'][i];P=skin(q,r);W,T=world(q,r);return P,renormal(P),W,T,[part(n,R,o) for n,R,o in pk['place'][i]]
_sc={}
FORCE={('cablelat','另一只手扶住架子'):(205,8),('cableabd','身体站直'):(-82,6),('cablecrunch','屁股不往后坐'):(-88,8),('smithpress','腰贴住靠背'):(58,8),('invrow','从头到脚一条线'):(82,7),('burpee','先蹲，再撑'):(112,8)}      # 自动挑的角度不好看的，自己定
def sc(k,i):
    if (k,i) not in _sc:
        if len(_sc)>12: _sc.clear()
        _sc[(k,i)]=scene(k,i)
    return _sc[(k,i)]
def camdir(yaw,pitch): y,p=np.radians(yaw),np.radians(pitch);return np.array([np.sin(y)*np.cos(p),np.sin(p),np.cos(y)*np.cos(p)])
def vis(k,i,tg,dist,yaw,pitch,pts,nr,W=130,H=187):
    """这个角度能看到多少：点有没有被挡住"""
    P,N,Wq,T,pr=sc(k,i);A=[body(P,N)]+pr;V=np.concatenate([p[0] for p in A]).astype('f4');o=0;I=[]
    for p in A: I.append(p[1]+o);o+=len(p[0])
    I=np.concatenate(I).astype('i4');c,(R,U,F)=view.cam(tg,dist,yaw,pitch,W,H);out=np.zeros((H,W,3),'f4');dp=np.zeros((H,W),'f4');view.L.shade0(np.ascontiguousarray(V),len(V),np.ascontiguousarray(I),len(I),c,W,H,dp)
    e=np.array(tg)+camdir(yaw,pitch)*dist;d=pts-e;z=d@F;x=W/2+c[12]*(d@R)/z;y=H/2-c[12]*(d@U)/z;xi=x.astype(int);yi=y.astype(int);ok=(xi>=0)&(xi<W)&(yi>=0)&(yi<H);s=np.zeros(len(pts))
    zz=dp[yi[ok],xi[ok]];s[ok]=(zz==0)|(z[ok]<zz+.022)
    if nr is not None: f=-(d/np.linalg.norm(d,axis=1,keepdims=True)*nr).sum(1);s*=np.clip(f*1.6,0,1)
    return s.mean()
def best(k,i,look,dist,pts,nr,yaw0,pitch0,py=.0022,pmax=36,pmin=2,wide=180):
    P,N,W,T,pr=sc(k,i);b=None
    for dy in range(-wide,wide+1,20):
        for p in (4,14,26,38):
            if p<pmin or p>pmax: continue
            y=yaw0+dy;s=vis(k,i,look,dist,y,p,pts,nr)-py*abs(dy)*.55-.004*abs(p-pitch0)
            if b is None or s>b[0]: b=(s,y,p)
    return b
def build(k):
    m=MV[k];Lk=LS[k];c0=m.cam;near=np.sin(np.radians(c0['yaw']));near=1 if near>=0 else -1
    if k in('dbrow','bulgarian'): pass
    st=[];g1,g2,ft=Lk['find'];ts=PK[k]['ts'];loop=m.loop
    main=[[GN.index(g),x] for g,x in m.main.items()]
    def grp(g): return g[:-2] if g[-2:] in('_r','_l') else g
    def mus(g,i):
        P,N,W,T,pr=sc(k,i);h=GH[grp(g)]>.55
        if g.endswith('_r'): h&=P0[:,0]<0
        if g.endswith('_l'): h&=P0[:,0]>0
        if k=='dbrow' and grp(g)!=g: pass
        if k in('bulgarian','dbrow','onecalf',*ONEL): h&=P0[:,0]<0
        j=np.nonzero(h)[0][::7];return P[j],N[j]
    peak=PEAK.get(k);low=m.low
    tf={'lunge':.27,'bwlunge':.25,'climber':.25,'burpee':.15}.get(k,0. if loop else (float(low) if peak else 1.-low))
    # 1 哪块肉：趴着看不到的，换成站着的人来指
    kk=k;t1={'dbpress':0.,'ohp':.1,'sumo':1.,'bbcurl':.5,'dbcurl':.5,'hammer':.5}.get(k,tf);STAND={'plank','climber','burpee','narrowpush','hipthrust','legcurl','liftleg','crunch','legraise','row','dbrow','invrow','dips'}
    if k in STAND: k='stand';t1=0.
    if kk in('sumo','narrowpush'): g2=None
    i=frame_at(k,t1);pts,nr=mus(g1,i)
    if g2: p2,n2=mus(g2,i);pts=np.r_[pts,p2];nr=np.r_[nr,n2]
    if k=='stand': c0=dict(MV['stand'].cam)
    ctr=(pts.max(0)+pts.min(0))/2;rad=np.linalg.norm(pts-ctr,axis=1).max();dist=max(1.25,min(3.6,rad*5.6+.25));_,y,p=best(k,i,ctr,dist,pts,nr,c0['yaw'],c0['pitch'])
    gs=[g for g in(g1,g2) if g];W_,T_=sc(k,i)[2:4]
    def seen(g): # 标签指在看得到的那一边
        r=[]
        for sd in('_r','_l'):
            a=AI[grp(g)+sd];q=apos(W_,T_,a);r.append((vis(k,i,ctr,dist,y,p,q[None],None)+ (camdir(y,p)@(q-ctr))*.8,a))
        if k in('dbrow','bulgarian','lunge','bwlunge','sideplank','onecalf',*ONEL): return r[0][1] if r[0][0]>.2 else None
        return max(r)[1] if max(r)[0]>.2 else None
    look=[AI[grp(g)+sd] for g in gs for sd in('_r','_l')]
    if k in('dbrow','bulgarian','lunge','bwlunge','sideplank','onecalf',*ONEL): look=[AI[grp(g)+'_r'] for g in gs]
    off=lambda lk,i,c:[round(float(x),3) for x in c-np.mean([apos(*sc(k,i)[2:4],a) for a in lk],0)]
    sn=[(q_,ZH[grp(g)]) for g in gs for q_ in [seen(g)] if q_ is not None];ti='先找到'+('这两块肉' if len(sn)>1 else '这块肉')
    if kk=='burpee': ti='全身都要用上'
    st.append(dict(k='find',title=ti,line=ft,t=float(ts[i]),look=look,off=off(look,i,ctr),cam=[round(dist,2),y,p],hot=[[GN.index(grp(g)),1. if n==0 else .8] for n,g in enumerate(gs)],tags=[[q_,ZH[grp(g)]] for g in gs for q_ in [seen(g)] if q_ is not None],dur=5.2,**({'pose':'stand'} if k=='stand' else {})))
    yaw,pit=y,p;k=kk;c0=m.cam;g2=Lk['find'][1]
    # 2 摆好；3 用力
    for s in Lk['sets']+[Lk['cue']]:
        play=s['t']=='play';tt=(tf if s['k']=='cue' else .5) if play else s['t'];i=frame_at(k,tt);P,N,W,T,pr=sc(k,i);nn=near
        a=resolve(s['at'],nn) if s['at']+'_r' in AI or s['at'] in AI else None
        ids=[a];ln=[];vl=[];rg=[];ar=[]
        def ra(n): return resolve(n,nn)
        for mk in s['marks']:
            if mk[0]=='line': ln.append([ra(mk[1]),ra(mk[2])]);ids+=ln[-1]
            if mk[0]=='vline': vl.append(ra(mk[1]))
            if mk[0]=='ring': rg.append(ra(mk[1]));ids.append(rg[-1])
            if mk[0]=='arrow': ar.append([ra(mk[1]),*mk[2]])
        for an_,v in s.get('arrows',[]):
            for sd in(('_r','_l') if an_.endswith('*') else ('',)):
                q=ra(an_[:-1]+sd) if sd else ra(an_);S=-1 if sd=='_r' else 1;v2=list(v)
                if v2[0]=='in': v2[0]=-S*.15
                elif v2[0]=='out': v2[0]=S*.17
                ar.append([q,*v2])
        q=np.array([apos(W,T,x) for x in dict.fromkeys(ids)]+[apos(W,T,x[0])+np.array(x[1:]) for x in ar]+[apos(W,T,x[0]) for x in ar]);ctr=(q.max(0)+q.min(0))/2;rad=np.linalg.norm(q-ctr,axis=1).max() if len(q)>1 else 0
        cue=s['k']=='cue'
        if cue:
            g=grp(s['at']) if grp(s['at']) in GN else None;mp,mn=mus(s['at'] if g else g1,i);both_=np.r_[q,mp];ctr=(both_.max(0)+both_.min(0))/2;rad=np.linalg.norm(both_-ctr,axis=1).max();dist=min(max(3.3 if k=='climber' else 2.2,rad*4.9+.4),c0['dist']);pts=np.r_[q,mp];nr=None
            _,y,p=best(k,i,ctr,dist,pts,None,c0['yaw'],c0['pitch'],py=.0012)
        else:
            dist=max(1.5,rad*5.4+.5);pp=np.array([apos(W,T,x) for x in dict.fromkeys(ids)]);
            # 往外推一点点再看有没有被挡住
            _,y,p=best(k,i,ctr,dist,np.repeat(pp,1,0),None,c0['yaw'],c0['pitch'],py=.0016)
        if (k,s['title']) in FORCE: y,p=FORCE[(k,s['title'])]
        lk=[x for x in dict.fromkeys(ids)]
        if cue: lk=list(dict.fromkeys([x[0] for x in ar]+[AI[grp(s['at'] if grp(s['at']) in GN else g1)+sd] for sd in(('_r',) if k in('dbrow','bulgarian','lunge','bwlunge','onecalf',*ONEL) else ('_r','_l'))]))
        hot=main if cue else [[g,x*.55] for g,x in main]
        d=dict(k=s['k'],title=s['title'],line=s['line'],t=-1. if (play and cue) else float(ts[i]),look=lk,off=off(lk,i,ctr),cam=[round(dist,2),y,p],hot=hot,dur=6.5 if cue else 4.6)
        if s['tag']: d['tags']=[[a,s['tag']]]
        if ln: d['lines']=ln
        if vl: d['falls']=vl
        if rg: d['rings']=rg
        if ar: d['arrows']=[[x[0]]+[round(float(z),3) for z in x[1:]] for x in ar]
        st.append(d)
    st.append(dict(k='rep',title='跟着做一次',line=Lk['rep'],t=-1.,look=[],off=[0,0,0],cam=[c0['dist'],c0['yaw'],c0['pitch']],hot=main,dur=8.4))
    st.append(dict(k='wrong',title='感觉不对？',line='',fix=[list(x) for x in Lk['wrong']],t=-1.,look=[],off=[0,0,0],cam=[c0['dist']*1.02,c0['yaw']-22,c0['pitch']+3],hot=main,dur=8.0))
    return dict(id=k,steps=st)
def preview(k,ls,W=300,H=433):
    from PIL import ImageDraw,ImageFont
    o=[];F1=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',17);F2=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',12)
    for s in ls['steps']:
        if s['k'] in('rep','wrong'): continue
        t=s['t'] if s['t']>=0 else {'lunge':.27,'bwlunge':.25}.get(k,.5);kq=s.get('pose',k);i=frame_at(kq,t);P,N,Wq,T,pr=sc(kq,i);h=np.zeros(len(P0));pk=PK[kq];sg=np.where(P0[:,0]<0,pk['gR'][i],pk['gL'][i])
        for g,x in s['hot']: h=np.maximum(h,GH[GN[g]]*x)
        if s['k']!='find': h=h*sg
        tg=(np.mean([apos(Wq,T,a) for a in s['look']],0) if s['look'] else np.array(MV[k].cam['target']))+s['off'];d,y,p=s['cam'];im=draw([body(P,N,h)]+pr,target=tg,dist=d,yaw=y,pitch=p,W=W,H=H);D=ImageDraw.Draw(im);c,(R,U,F)=view.cam(tg,d,y,p,W,H);e=tg+camdir(y,p)*d
        def pj(x): q=x-e;z=q@F;return (W/2+c[12]*(q@R)/z,H/2-c[12]*(q@U)/z)
        for a,b in s.get('lines',[]): D.line([pj(apos(Wq,T,a)),pj(apos(Wq,T,b))],fill='white',width=2)
        for a in s.get('falls',[]): q=apos(Wq,T,a);D.line([pj(q),pj(np.array([q[0],0,q[2]]))],fill='white',width=2)
        for a in s.get('rings',[]): x,z=pj(apos(Wq,T,a));D.ellipse([x-9,z-9,x+9,z+9],outline='white',width=2)
        for a,*v in s.get('arrows',[]): q=apos(Wq,T,a);D.line([pj(q),pj(q+np.array(v))],fill=(255,210,90),width=4);x,z=pj(q+np.array(v));D.ellipse([x-5,z-5,x+5,z+5],fill=(255,210,90))
        for a,t_ in s.get('tags',[]): x,z=pj(apos(Wq,T,a));D.ellipse([x-4,z-4,x+4,z+4],fill='white');D.line([(x,z),(x+30,z-24)],fill='white');D.text((x+32,z-34),t_,font=F2,fill='white')
        D.text((8,H-44),s['title'],font=F1,fill='white');D.text((8,H-20),s['line'][:24],font=F2,fill=(190,190,190));D.text((8,4),k,font=F2,fill=(120,200,255));o.append(im)
    return row(o)
if __name__=='__main__':
    from PIL import Image
    a=sys.argv[1:]
    if a and a[0]=='all': a=ORDER;save=True
    else: a=a or ORDER;save=False
    out=[];rs=[]
    for k in a: l=build(k);out.append(l);rs.append(preview(k,l))
    if save:
        json.dump(dict(anchors=[dict(j=int(j),p=[round(float(x),4) for x in p],**({'n':[round(float(x),3) for x in ANN[q]]} if q in ANN else {})) for q,(j,p) in enumerate(AN2)],sides=[[AI[g+'_r'],AI[g+'_l']] for g in GN],pair=PAIR,groups=GN,names=[ZH[g] for g in GN],lessons=out),open('lessons.json','w'),ensure_ascii=False,separators=(',',':'))
        json.dump({n:i for n,i in AI.items()},open('anchors.json','w'))
    for n in range(0,len(rs),6):
        r=rs[n:n+6];S=Image.new('RGB',(max(x.width for x in r),sum(x.height+6 for x in r)),(40,40,40));y=0
        for x in r: S.paste(x,(0,y));y+=x.height+6
        S.save(f'/tmp/L{n//6}.png')
