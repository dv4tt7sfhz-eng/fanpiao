# 片子：每个动作六段，镜头一路走。build 算好镜头、灯、字的位置；at 给出第几秒的画面；手机上照着同一份数据放
import sys,json
from t3 import *
from films import F as TX
from lesson import vis,camdir,AN2,both,GH,ANN
import lesson
from fig import *
SV=np.array([.074,-.0745,.016]);TV=np.array([.134,-.0745,.243]);DV=TV-SV
if 'soleh_l' not in AI:
    both('soleh','foot',list(SV+DV*.06+[0,.006,0]));both('solet','toes',list(SV+DV*.93+[0,.010,0]))
NEARARM={'bbcurl','dbcurl','hammer','closebench'}      # 两只手臂离得远，只看近的那一只
YB={'bbcurl':(44,36,52)}
LOOPS={'lunge':(.27,.27,0,.27,.5),'bwlunge':(.25,.25,0,.25,.5),'climber':(0,0,0,.25,.75),'burpee':(.15,.27,.34,.62,.97),'plank':(0,0,0,0,0),'sideplank':(0,0,0,0,0)}
ONE={'dbrow','bulgarian','lunge','bwlunge','sideplank','onecalf'}
def ease(x): x=np.clip(x,0,1);return x*x*x*(x*(6*x-15)+10)
def ss_(x): x=np.clip(x,0,1);return x*x*(3-2*x)
def fi(k,t): return int(np.abs(PK[k]['ts']-t).argmin())
def pos(k,t,a): return apos(*sc(k,fi(k,t))[2:4],a)
FW,FH=2*np.tan(np.radians(15))*540/960,2*np.tan(np.radians(15))
def fit(pts,yaw,pitch,wide=.62,high=.36,lo=1.35,hi=5.6):
    e=camdir(yaw,pitch);R=np.cross(-e,[0,1,0]);R/=np.linalg.norm(R);U=np.cross(R,-e);p=np.asarray(pts);w=np.ptp(p@R);h=np.ptp(p@U);c=(p.max(0)+p.min(0))/2;return float(np.clip(max(w/FW/wide,h/FH/high),lo,hi)),c
FV_={'sumo':(38,8),'incline':(24,26),'bbcurl':(40,8),'dbcurl':(74,8)}      # 自动挑的不好看，自己定：看那块肉的方向
AV_={**{k:(40,8) for k in('cablehigh','cablemid','cablelow')},'smithpress':(50,8)};C2_={'cablecrunch':(70,10),'smithincline':(15,30),'smithbench':(15,30),'backext':(90,14)};FV_.update(pullthrough=(145,12),crunchm=(90,6))      # 第二个要踩稳抓稳的地方、放回去那一段，被架子挡住的自己定方向（度，俯角）
def build(k):
    x=TX[k];m=MV[k];near=1 if np.sin(np.radians(m.cam['yaw']))>=0 else -1;cy,cp=float(m.cam['yaw']),float(m.cam['pitch']);near=-1 if k in('cablelat','cableabd','cabletwist','pallof') else near;sgn=near      # 柱子在左边的，从右边看
    a0=1. if k in START1 else 0.;down=(k in START1) or m.low>.5;L=LOOPS.get(k)
    tA=(L[0],L[1]) if L else (0.,0.)
    def ra(n): return AI[n] if n in AI else AI[n+('_l' if sgn>0 else '_r')]
    main=[[GN.index(g),round(float(v),3)] for g,v in m.main.items()];g0=max(m.main,key=lambda g:m.main[g])
    def mark(s):
        """→ 要看的点、灯照哪一段、画什么"""
        h=s.split(' ',1)[0] if not s.startswith('sole') else s.split(':')[0]
        if s.startswith('sole'):
            sd=[s.split(':')[0][-2:]] if '_' in s.split(':')[0] else ['_l' if sgn>0 else '_r','_r' if sgn>0 else '_l'];n=sd[0];return dict(pts=[ra('soleh'+n),ra('solet'+n),ra('shin_low'+n)],foc=[ra('foot'+n),ra('shin_low'+n),.23],mk=[['sole',AI['soleh'+q],AI['solet'+q]] for q in sd],tag=[AI['solet'+n],s.split(':')[1],AI['soleh'+n]],d=1.75,lift=.10)
        if s.startswith('tag'):
            a,t=s[4:].split(':');q=ra(a);big={'shoulder','shoulder_top','hip_side','scap','low_back','chest_mid','abs','sacrum'};return dict(pts=[q],foc=[q,q,.30 if a in big else .23],mk=[],tag=[q,t],d=2.3 if a in big else 1.95,lift=0)
        p=s.split(' ');q=[ra(p[1]),ra(p[2])];return dict(pts=q,foc=[q[0],q[1],.17 if p[0]=='line' else .26],mk=[[p[0],q[0],q[1],p[3],p[4]]],tag=None,d=None,lift=0)
    def look(t,mk,yaws,pit=(3,9,16),pen=.004,also=()):
        i=fi(k,t);W,T=sc(k,i)[2:4];pts=np.array([apos(W,T,q) for q in mk['pts']]);b=None;nrm_=None
        if mk['mk'] and mk['mk'][0][0]=='line':
            l=mk['mk'][0];nm={v:n for n,v in AI.items()};n1,n2=nm[l[1]],nm[l[2]];sd=n1[-2:];tr=next((c for a_,c in ((('wrist','elbow'),'shoulder'),(('shoulder','elbow'),'wrist'),(('knee','ankle'),'thigh_top'),(('knee','ball'),'thigh_top'),(('heel','knee'),'thigh_top'),(('shoulder','palm'),'elbow'),(('palm','elbow'),'shoulder')) if {n1[:-2],n2[:-2]}==set(a_)),None)
            if tr: q_=apos(W,T,AI[tr+sd]);cr=np.cross(pts[1]-pts[0],q_-pts[0]);ln_=np.linalg.norm(cr);nrm_=cr/ln_ if ln_>.012 else None
        def lng(y,p): # 线要看得够长，不能是朝着镜头的
            if not mk['mk'] or mk['mk'][0][0]=='sole': return 0
            g=pts[1]-pts[0];e=camdir(y,p);return .8*np.linalg.norm(g-e*(g@e))/np.linalg.norm(g)
        for y in yaws:
            for p in pit:
                d,c=fit(pts,y,p);d=max(d,mk['d'] or 1.9);v=vis(k,i,c+[0,mk['lift'],0],d,y,p,np.repeat(pts,1,0),None);s=lng(y,p)+v-pen*abs(y-yaws[0])*.25-.006*abs(p-pit[0])+(.45*abs(float(camdir(y,p)@nrm_)) if nrm_ is not None else 0)
                if b is None or s>b[0]: b=(s,y,p,d,c+np.array([0,mk['lift'],0]),v)
        return b
    side=sgn*86;Y1=[side,sgn*72,sgn*58,sgn*104,sgn*44,sgn*122,sgn*30,sgn*140,sgn*15,sgn*160]
    S=[];add=lambda **q:S.append(q)
    V=lambda c,d,y,p:[round(float(c[0]),3),round(float(c[1]),3),round(float(c[2]),3),round(float(d),3),round(float(y),1),round(float(p),1)]
    # A
    m1,m2=mark(x[2]),mark(x[3]);best_=None
    for y in Y1: # 两个地方用同一个方向看，镜头才能一路滑过去
        a=look(tA[0],m1,[y]);b=look(tA[1],m2,[y]);s=min(a[5],1)*(1.6 if x[2].startswith('sole') else 1)+min(b[5],1)-abs(y-side)*.004-(.5 if x[2].startswith('sole') and a[5]<.6 else 0)
        if best_ is None or s>best_[0]+.02: best_=(s,a,b)
    a,b=best_[1:];by=a[1]
    if k in AV_: b=look(tA[1],m2,[AV_[k][0]],(AV_[k][1],));by=b[1]
    pa=min(a[2],b[2]);T1,T2,T3=2.35,1.25,2.0
    add(ch='',title=x[0],sub=x[1],dur=T1+T2+T3,cut=1,x=[[0,tA[0]],[T1,tA[0]],[T1+T2,tA[1]]],cam=[[0,*V(a[4],a[3]*1.06,a[1],a[2])],[T1,*V(a[4],a[3],a[1]+sgn*2,a[2])],[T1+T2,*V(b[4],b[3]*1.03,by+sgn*2,b[2])],[T1+T2+T3,*V(b[4],b[3]*.97,by+sgn*5,b[2])]],
        foc=[[0,*m1['foc'],1],[T1,*m1['foc'],1],[T1+T2*.8,*m2['foc'],1]],heat=[[0,.15],[T1,.2],[T1+T2,.5]],marks=[dict(u=[.35,T1+.15],mk=m1['mk'],tag=m1['tag'],t=tA[0]),dict(u=[T1+T2*.75,T1+T2+T3-.25],mk=m2['mk'],tag=m2['tag'],t=tA[1])])
    # B
    mb=mark(x[6]);tb=float(x[7]);Yb=[sgn*62,sgn*78,sgn*48,sgn*92,sgn*34,sgn*110,sgn*125,sgn*18,sgn*145,sgn*165] if x[6][:4] in('line','tag ') else [side,sgn*74,sgn*100,sgn*60,sgn*115]
    if k in YB: Yb=[sgn*v for v in YB[k]]
    b=look(tb,mb,Yb,(5,12,20));D=3.9
    add(ch='动作准备',title=x[4],sub=x[5],dur=D,cut=1,x=[[0,tb]],cam=[[0,*V(b[4],b[3]*1.05,b[1]-sgn*3,b[2])],[D,*V(b[4],b[3]*.96,b[1]+sgn*4,b[2]+1)]],foc=[[0,*mb['foc'],1]],heat=[[0,.35],[D,.55]],marks=[dict(u=[.45,D-.25],mk=mb['mk'],tag=mb['tag'],t=tb)])
    # P1、P2
    if L: q0,q1,q2=L[2:]
    else: q0,q1,q2=a0,1-a0,a0
    U1,U2=(3.0,1.9) if down else (1.9,3.0);still=q0==q1
    W0,W1=[sc(k,fi(k,t))[2:4] for t in(q0,q1)]
    mv=sorted([n for n in('palm','elbow','knee','foot','hip_front','chin','chest_mid','shoulder')],key=lambda n:-np.linalg.norm(apos(*W0,ra(n))-apos(*W1,ra(n))));mu=[AI[g0+('_l' if sgn>0 else '_r')],AI[g0+('_r' if sgn>0 else '_l')]]
    if k in('dbrow','bulgarian','lunge','bwlunge','sideplank','onecalf',*ONEL): mu=[AI[g0+'_r']]*2
    pts=np.array([apos(*w,q) for w in(W0,W1) for q in mu+[ra(n) for n in mv[:3]]])
    def cam2(y,p,t):
        d,c=fit(pts,y,p,.66,.42,2.4,5.2);i=fi(k,t);P,N=sc(k,i)[:2];h=GH[g0]>.55;j=np.nonzero(h)[0][::9];return vis(k,i,c,d,y,p,P[j],N[j]),d,c
    def pickm(ys,ps,t):
        r=[]
        for y in ys:
            for p in ps: v,d,c=cam2(y,p,t);r.append((v-abs(y-ys[0])*.0012-abs(p-ps[0])*.004,y,p,d,c))
        return max(r,key=lambda q:q[0])
    fam=[cy,cy+18,cy-18,cy+36,cy-36];c1=pickm(fam,(min(cp,14),6,20),q1);c2=pickm([c1[1]+sgn*26,c1[1]-sgn*26,c1[1]+sgn*44,c1[1]-sgn*44],(min(cp,14),8,22),q2 if q2 is not None else q0)
    if k in C2_: v_,d_,c_=cam2(*C2_[k],q2 if q2 is not None else q0);c2=(v_,*C2_[k],d_,c_)
    ph=('往下放','推起来') if down else ('用力','放回去')
    if k in('squat','frontsquat','rdl','dbrdl','bulgarian','sumo','airsquat','lunge','bwlunge','hacksquat','smithsquat'): ph=('往下','起来')
    if k in('plank','sideplank'): ph=('撑住','呼吸')
    if k in('climber','burpee'): ph=('动起来','接着做')
    if k in('pushup','narrowpush','pike','dips','assistdip'): ph=('往下','推起来')
    if k=='burpee': U2=3.5      # 跳起来手甩得快，放慢看
    D1,D2=U1+1.5,U2+1.7;fr=AI[g0+('_l' if sgn>0 else '_r')] if mu[0]!=mu[1] else mu[0]
    TR={**{q:'hip_side' for q in('hacksquat','smithsquat')},'pronecurl':'ankle','hipabd':'knee','hipadd':'knee','hipthrustm':'hip_front','pullthrough':'hip_front',**{q:'heel_r' for q in('kickbackm','cablekick','cableabd')},'seatcalf':'heel','standcalf':'heel',**{q:'chin' for q in('crunchm','cablecrunch','backext')},**{q:'elbow' for q in('assistpull','assistdip','latraisem')},**{q:'palm_r' for q in('cablerow1','kneelpull','cablelat','onepush')},**{q:'hip_side' for q in('squat','frontsquat','airsquat','bulgarian','sumo','lunge','bwlunge')},**{q:'elbow' for q in('pullup','chinup','dips')},**{q:'shoulder' for q in('pushup','narrowpush','pike','invrow')},**{q:'ankle' for q in('legext','legcurl','liftleg')},'legraise':'knee','legpress':'ankle',**{q:'heel' for q in('calf','dbcalf')},'onecalf':'heel_r',**{q:'hip_front' for q in('hipthrust','bridge')},'crunch':'chin','dbrow':'palm_r'}
    hand=ra(TR.get(k,'palm')) if not still else fr
    trail=lambda a_,b_:[['trail',hand,round(float(a_),3),round(float(b_),3)]] if not still and k not in('burpee','climber') else []
    add(ch=ph[0],title=x[8],sub=x[9],dur=D1,cut=1,x=[[0,q0],[.7,q0],[.7+U1,q1]],cam=[[0,*V(c1[4],c1[3]*1.05,c1[1]-sgn*4,c1[2])],[D1,*V(c1[4],c1[3]*.98,c1[1]+sgn*3,c1[2])]],foc=[[0,mu[0],mu[1],.42,1]],heat=[[0,.45],[.7+U1,.8]],marks=[dict(u=[.7,D1-.1],mk=trail(q0,q1),tag=None,t=q0,go=[.7,.7+U1])])
    add(ch=ph[1],title=x[10],sub=x[11],dur=D2,cut=0,x=[[0,q1],[.8,q1],[.8+U2,q2]],cam=[[0,*V(c1[4],c1[3]*.98,c1[1]+sgn*3,c1[2])],[1.5,*V(c2[4],c2[3],c2[1],c2[2])],[D2,*V(c2[4],c2[3]*.96,c2[1]+sgn*4,c2[2])]],foc=[[0,mu[0],mu[1],.42,1]],heat=[[0,.8],[.8+U2*.6,1.],[D2,.7]],marks=[dict(u=[.8,D2-.2],mk=trail(q1,q2),tag=None,t=q1,go=[.8,.8+U2])])
    # F 找发力：走近看那块肉
    pk=PEAK.get(k);tf=(float(m.low) if pk else 1.-m.low) if not L else L[3]
    i=fi(k,tf);P,N,W,T,pr=sc(k,i);h=GH[g0]>.55
    if mu[0]==mu[1]: h&=P0[:,0]<0
    elif k in NEARARM: h&=P0[:,0]*sgn>0;mu=(fr,fr)
    j=np.nonzero(h)[0][::6];pp,nn=P[j],N[j];ctr=(pp.max(0)+pp.min(0))/2;rad=np.linalg.norm(pp-ctr,axis=1).max();df=float(np.clip(rad*4.6+.45,1.35,3.0));b=None
    ts_=[tf] if still else ([q0,q1,(q0+q1)/2] if not L else [tf]);cand=[]
    for t_ in ts_:
        i_=fi(k,t_);P_,N_=sc(k,i_)[:2];cand.append((i_,P_[j],N_[j]))
    for y in range(-180,180,15):
        for p in(2,10,20,32,44):
            v=np.mean([vis(k,i_,ctr,df,y,p,a_,n_) for i_,a_,n_ in cand])-.0008*abs((y-cy+180)%360-180)-.002*abs(p-14)
            if b is None or v>b[0]: b=(v,y,p)
    if k in FV_: b=(1,)+FV_[k]
    if not still and not L: # 会动的肉：取中间的位置看
        c_=np.concatenate([a_ for _,a_,_ in cand]);ctr=(c_.max(0)+c_.min(0))/2;rad=np.linalg.norm(c_-ctr,axis=1).max();df=float(np.clip(rad*4.0+.55,1.4,3.2))
    yf,pf=b[1],b[2];yf=cy+((yf-cy+180)%360-180);DF=5.2
    osc=[[0,q1],[.5,q1],[1.9,q2],[3.2,q1],[4.9,q0]] if not L else [[0,tf]]
    add(ch='找发力',title=x[12],sub=x[13],dur=DF,cut=1,x=osc,cam=[[0,*V(ctr,df*1.08,yf-sgn*7,pf)],[DF,*V(ctr,df*.95,yf+sgn*7,pf)]],foc=[[0,mu[0],mu[1],min(.42,rad*.95+.08),1]],heat=[[0,.55],[1.0,1.],[2.2,.75],[3.3,1.],[DF,.85]],marks=[dict(u=[.6,3.6],mk=[],tag=[fr if vis(k,i,ctr,df,yf,pf,apos(W,T,fr)[None],None)>.2 else (mu[1] if mu[0]!=mu[1] else fr),lesson.ZH[g0]],t=tf)])
    # E 完整
    DE=6.0;full=dict(m.cam);end=('下去吸气，用力的时候吐气' if down else '用力的时候吐气，放回去吸气') if k not in('plank','sideplank','climber','burpee','lunge','bwlunge') else {'plank':'先撑 20 秒，不塌腰就好','sideplank':'先撑 15 秒，再换另一边','climber':'一直呼吸，不要憋气','burpee':'累了就慢一点，不要停'}.get(k,'下去吸气，起来吐气')
    ye=cy+((yf-cy+180)%360-180)
    add(ch='完整做一次',title='连起来做一次',sub=end,dur=DE,cut=0,rep=1,x=[[0,osc[-1][1]]],cam=[[0,*V(ctr,df*.95,yf+sgn*7,pf)],[1.7,*V(full['target'],full['dist']*1.06,cy+sgn*4,cp)],[DE,*V(full['target'],full['dist']*1.0,cy-sgn*12,cp)]],foc=[[0,mu[0],mu[1],min(.42,rad*.95+.08),1],[1.5,mu[0],mu[1],.9,.75]],heat=[[0,.85],[1,.9]],marks=[])
    r=dict(id=k,main=main,shots=S,dur=round(sum(s['dur'] for s in S),2));place(k,r);return r
# ---- 第几秒是什么样 ----
def lerp(keys,u,ang=False):
    u=max(u,keys[0][0])
    for a,b in zip(keys,keys[1:]):
        if u<=b[0]: t=ease((u-a[0])/(b[0]-a[0]));return a,b,t
    return keys[-1],keys[-1],0.
def drift(keys,u):
    """头尾两段慢慢推，匀速；中间的滑动用缓进缓出"""
    u=max(u,keys[0][0])
    for a,b in zip(keys,keys[1:]):
        if u<=b[0]:
            t=(u-a[0])/(b[0]-a[0]);mv=abs(a[4]-b[4])/max(a[4],b[4])+np.linalg.norm(np.array(a[1:4])-b[1:4])*.8+abs(a[5]-b[5])/40;t=t if mv<.35 else float(ease(t));return np.array(a[1:])*(1-t)+np.array(b[1:])*t
    return np.array(keys[-1][1:])
def rep(k,s,x0):
    """接着做：先回到起点，再一下一下做"""
    m=MV[k]
    if m.loop: return (x0+s*.75/max(m.secs,.1))%1. if getattr(m,'secs',0) else x0
    a=1. if k in START1 else 0.;b=1-a;dn=(k in START1) or m.low>.5;q=max(0,s-.5);q=q-np.floor(q/3.9)*3.9
    t=(ss_(q/2) if q<2 else 1 if q<2.35 else 1-ss_((q-2.35)/1.1) if q<3.45 else 0) if dn else (ss_(q/1.1) if q<1.1 else 1 if q<1.6 else 1-ss_((q-1.6)/2) if q<3.6 else 0);return a+(b-a)*t
def at(r,t):
    k=r['id'];s=0
    for i,q in enumerate(r['shots']):
        if t<s+q['dur'] or i==len(r['shots'])-1: break
        s+=q['dur']
    u=t-s
    if q.get('rep'): x=rep(k,u,q['x'][0][1])
    else: a,b,f=lerp(q['x'],u);x=a[1]+(b[1]-a[1])*f
    c=drift(q['cam'],u);fi_=fi(k,x);W,T=scf(k,x)[2:4]
    if q.get('rep') and getattr(MV[k],'stride',0): c=c.copy();c[2]+=(MV[k].stride*x-.12)*ss_(u/1.7)
    a,b,f=lerp(q['foc'],u);A=apos(W,T,a[1])*(1-f)+apos(W,T,b[1])*f;B=apos(W,T,a[2])*(1-f)+apos(W,T,b[2])*f;R=a[3]+(b[3]-a[3])*f;am=a[4]+(b[4]-a[4])*f
    a,b,f=lerp(q['heat'],u);h=a[1]+(b[1]-a[1])*f;nx=r['shots'][i+1] if i+1<len(r['shots']) else None
    dim=(ss_(u/.32) if q['cut'] else 1.)*(ss_((q['dur']-u)/.22) if nx is None or nx['cut'] else 1.)
    flash=np.exp(-u*5) if q['cut'] and i else 0
    return dict(i=i,u=u,x=x,fi=fi_,W=W,T=T,cam=c,foc=(A,B,R,am),heat=h,dim=dim,q=q,flash=flash,ti=ss_(u/.5)*ss_((q['dur']-u)/.28))
MID=.415
def proj(c,p,W,H):
    v,(R,U,Fw)=cam(c[:3],c[3],c[4],c[5],W,H,30,(0,MID-.5));d=np.asarray(p)-v[:3];z=d@Fw;return np.array([v[13]+v[12]*(d@R)/z,v[14]-v[12]*(d@U)/z])
def image(r,s,W=540,H=960,ss=2):
    k=r['id'];return draw(basex(k,s['x'],heatx(k,s['x'],s['heat']))[0],target=s['cam'][:3],dist=s['cam'][3],yaw=s['cam'][4],pitch=s['cam'][5],W=W,H=H,ss=ss,shift=(0,MID-.5),film=film(s['foc'][0],s['foc'][1],s['foc'][2],s['foc'][3],dim=.26,rim=1.+1.2*s['flash'],red=1.),fibre=.55)
def place(k,r):
    """字放在哪边：挑暗的、不出画面的地方"""
    t0=0;W,H=270,480
    for q in r['shots']:
        for m in q['marks']:
            u=(m['u'][0]+m['u'][1])/2;s=at(r,t0+u)
            if len([l for l in m['mk'] if l[0]=='sole'])>1: # 被前面那只脚挡住的就不画
                l=m['mk'][1];mid=(apos(s['W'],s['T'],l[1])+apos(s['W'],s['T'],l[2]))/2+[0,.004,0]
                if vis(k,s['fi'],s['cam'][:3],s['cam'][3],s['cam'][4],s['cam'][5],np.array([mid,mid*.7+apos(s['W'],s['T'],l[2])*.3,mid*.7+apos(s['W'],s['T'],l[1])*.3]),None)<.6: m['mk'].remove(l)
            im=np.asarray(image(r,s,W,H,1).convert('L')).astype(float);Wq,T=sc(k,s['fi'])[2:4]
            def lum(x,y,w,h): x0,x1,y0,y1=int(max(0,x-w/2)),int(min(W,x+w/2)),int(max(0,y-h/2)),int(min(H,y+h/2));return im[y0:y1,x0:x1].mean() if x1>x0 and y1>y0 else 255
            if m['tag']:
                w=len(m['tag'][1])*.037*W;cost={}
                for uu in((u,) if len(q['x'])<2 or q['ch']=='' else (m['u'][0]+.35,u,m['u'][1]-.35)): # 人在动的时候，字跟着走，几个时候都不能挡到
                    s2=at(r,t0+uu);im2=im if uu==u else np.asarray(image(r,s2,W,H,1).convert('L')).astype(float);p=proj(s2['cam'],apos(s2['W'],s2['T'],m['tag'][0]),W,H)
                    if len(m['tag'])>2: p=(p+proj(s2['cam'],apos(s2['W'],s2['T'],m['tag'][2]),W,H))/2
                    lm=lambda x,y,w_,h_:(lambda x0,x1,y0,y1:im2[y0:y1,x0:x1].mean() if x1>x0 and y1>y0 else 255)(int(max(0,x-w_/2)),int(min(W,x+w_/2)),int(max(0,y-h_/2)),int(min(H,y+h_/2)))
                    for dx in(-.24,-.17,-.10,.10,.17,.24):
                        for dy in(-.20,-.15,-.10,-.07,.07,.10,.15):
                            x,y=p[0]+dx*W,p[1]+dy*H;tx=x+(w/2 if dx>0 else -w/2)*.55;out=max(0,.05*W-(tx-w/2))+max(0,tx+w/2-.95*W)+max(0,.13*H-y)+max(0,y-.635*H)
                            cost[(dx,dy)]=cost.get((dx,dy),0)+1.7*lm(tx,y,w,.035*H)+.25*lm((p[0]+x)/2,(p[1]+y)/2,8,8)+abs(abs(dx)-.17)*40+abs(abs(dy)-.10)*60+(4 if dy<0 else 0)+out*14+(60 if out>0 else 0)
                m['d']=list(min(cost,key=cost.get))
            for l in m['mk']:
                if l[0] in('line','body'):
                    a,b_=[proj(s['cam'],apos(Wq,T,l[j]),W,H) for j in(1,2)];v=b_-a;n=np.array([-v[1],v[0]])/(np.linalg.norm(v)+1e-6);best=None
                    for o in(-.13,-.10,.10,.13) if l[0]=='line' else (-.12,-.085,.085,.12):
                        c0,c1=a+n*o*W,b_+n*o*W;mm=(c0+c1)/2
                        if min(c0[0],c1[0])<.07*W or max(c0[0],c1[0])>.93*W: continue
                        c=lum(*mm,.05*W,.05*W)+lum(*c0,.12*W,.03*H)+lum(*c1,.12*W,.03*H)+abs(o)*100
                        if best is None or c<best[0]: best=(c,o)
                    l.append(best[1] if best else .10)
        t0+=q['dur']
    for q in r['shots']:
        for m in q['marks']: m.pop('t',None)
if __name__=='__main__':
    k=sys.argv[1];r=build(k);json.dump(r,open(f'/tmp/film-{k}.json','w'),ensure_ascii=False);print(r['dur']);print(json.dumps(r,ensure_ascii=False)[:1800])
