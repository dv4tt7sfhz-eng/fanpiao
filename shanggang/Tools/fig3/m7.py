from m6 import *
from m6 import ORDER as O6
# 2.6 龙门架：一根柱子一个能上下移的滑轮；要两边拉的动作放两根
def ccol():
    """滑轮在原点那一侧（+z），柱子在 -z；高度按地面算"""
    m=PR.Mesh();z=-.20
    for s in(-1,1): PR.rbox(m,(s*.17,1.13,z),(.055,2.20,.075),.007,'frame2');PR.rbox(m,(s*.17,.030,z+.02),(.060,.056,.74),.007,'frame2');PR.lathe(m,[(.10,.0135),(2.14,.0135)],'chrome',axis='y',n=16,c=(s*.105,0,z+.055))
    PR.rbox(m,(0,2.20,z),(.41,.075,.085),.007,'frame2');PR.rbox(m,(0,.075,z),(.36,.06,.07),.007,'frame2');PR.stack(m,0,z-.10,1.25,.26,14)
    for s in(-1,1): PR.rbox(m,(s*.17,.95,z-.10),(.05,1.72,.05),.006,'frame2')
    PR.rbox(m,(0,1.80,z-.10),(.39,.05,.05),.006,'frame2');return m
mesh('ccol',ccol)
def cpul():
    """滑轮，绳子从原点出来"""
    m=PR.Mesh();PR.rbox(m,(0,0,-.145),(.27,.11,.050),.008,'frame');PR.rbox(m,(0,0,-.075),(.045,.060,.13),.006,'frame2');PR.lathe(m,[(-.013,0),(-.013,.046),(-.009,.049),(-.004,.042),(.004,.042),(.009,.049),(.013,.046),(.013,0)],'rubber2',n=36,c=(0,0,-.030))
    for s in(-1,1): PR.rbox(m,(s*.022,0,-.040),(.008,.055,.09),.003,'steel')
    PR.lathe(m,[(-.045,0),(-.045,.012),(-.04,.016),(0,.016),(0,0)],'steel',axis='z',n=20,c=(.10,0,-.085));return m
mesh('cpul',cpul)
mesh('cbeam',lambda:(lambda m:(PR.rbox(m,(0,2.275,0),(2.86,.075,.085),.007,'frame2'),m)[1])(PR.Mesh()))
def dhand():
    """单手把手：握的那根沿 x，绳子往 +y"""
    m=PR.Mesh();PR.lathe(m,[(-.062,0),(-.062,.0155),(-.058,.0175),(.058,.0175),(.062,.0155),(.062,0)],'rubber',n=24)
    for s in(-1,1): PR.tube(m,[(s*.066,0,0),(s*.060,.045,0),(s*.008,.125,0)],.0055,'rubber2',n=10,fil=.02);PR.lathe(m,[(s*.060,0),(s*.060,.021),(s*.071,.021),(s*.071,0)][::s],'steel',n=24)
    PR.tube(m,[(0,.118,0),(0,.150,0)],.009,'chrome',n=14);return m
mesh('dhand',dhand)
def cuff():
    m=PR.Mesh();PR.lathe(m,[(-.034,.047),(-.034,.053),(.034,.053),(.034,.047)],'rubber2',axis='y',n=36);return m
mesh('cuff',cuff)
def col(x,y,z,yaw=0): return [('ccol',Ry(yaw),(x,0,z)),('cpul',Ry(yaw),(x,y,z))]
def unit(v): v=np.asarray(v,float);return v/np.linalg.norm(v)
def perp(ax,d): ax=unit(ax);d=np.asarray(d,float);d=d-ax*(d@ax);return frame(ax,unit(d)) if np.linalg.norm(d)>1e-4 else frame(ax)
def hnd(sd,P,name='dhand'):
    P=np.asarray(P,float)
    def f(t,W,T): p=palm(W,T,sd);d=unit(P-p);R=perp(alongv(W,T,sd),d);e=p+R@np.array([0,.150,0]);return [(name,R,p),seg('cable',e,P)]
    return f
def barc(P,name='sbar'):
    P=np.asarray(P,float)
    def f(t,W,T):
        a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;a[0]=0;d=unit(P-a);R=frame((1,0,0),d);return [(name,R,a),seg('cable',a+R@np.array([0,.085,0]),P)]
    return f
def ropec(P,k0=.16,k1=.12,via=None):
    P=np.asarray(P,float)
    def f(t,W,T):
        a,b=palm(W,T,'_r'),palm(W,T,'_l');m=(a+b)/2;d=unit(P-m);hub=m+d*lerp(k0,k1,t);o=[seg('cable',hub,P),('ropehub',I3,hub)]
        for p in(a,b): u=unit(p-hub);en=p+u*.055;s=seg('rope',hub,en);o+=[s,('ropeend',s[1]/np.array([1,np.linalg.norm(en-hub),1]),en)]
        return o
    return f
def ankle(sd,P):
    P=np.asarray(P,float)
    def f(t,W,T):
        k,a=T[J('shin'+sd)],T[J('foot'+sd)];u=unit(k-a);p=a+u*.075;R=np.stack([unit(np.cross(u,[0,0,1.])),u,unit(np.cross(unit(np.cross(u,[0,0,1.])),u))],1);d=unit(P-p);d=unit(d-u*(d@u));return [('cuff',R,p),seg('cable',p+d*.052,P)]
    return f
# 手从肩膀往哪个方向伸：out 往外、up 往上、fw 往前；R 是离肩膀多远
def sl(a,b,t):
    a,b=unit(a),unit(b);w=np.arccos(np.clip(a@b,-1,1));return (np.sin((1-t)*w)*a+np.sin(t*w)*b)/np.sin(w) if w>1e-4 else a
def reach(c,sd,d0,d1,R0,R1,t,al=None,w=2.,wd=.12):
    S=SIDE[sd];d=sl(d0,d1,t)*lerp(R0,R1,t);s=c.jp('upper_arm'+sd);p=c.a('palm'+sd)
    for k in range(3): c.eq(p[:,k]-s[:,k],d[k]*(S if k==0 else 1),w)
    if al is not None: a=np.asarray(al,float)*[S,1,1];c.dirto(c.d('hand'+sd,ALONG[sd]),a,wd)
def post(c,sd,p,w=1.5,wd=.10): c.grip(sd,p,(0,-1,0),w,wd)
def hiphand(c,sd,w=1.):
    S=SIDE[sd];c.eq(c.a('palm'+sd),c.p(*Sx('pelvis',S*.168,.925,.10)),w)
HIPA={'upper_arm_l.flexion':-25,'upper_arm_l.abduction':40,'upper_arm_l.rotation':-35,'forearm_l.flexion':95,'radius_l.supination':-100,'hand_l.flexion':-20}
LEGPR={'thigh.flexion':6,'thigh.abduction':3,'thigh.rotation':6,'shin.flexion':8,'foot.dorsiflexion':2}
def split(c,z=0,f=.20,b=-.24,x=.11,L='_l',w=1.):
    """前后站：L 在前面，后脚踮起来"""
    R='_r' if L=='_l' else '_l';c.foot(L,(SIDE[L]*x,0,z+f),5,w);ballfoot(c,R,x,FLOOR-.073,z+b+.06,.055,w=1.4*w)
SPLF=['root.flexion']+SFr+SFl+LGX
SPLP={'thigh_l.flexion':24,'shin_l.flexion':22,'foot_l.dorsiflexion':8,'thigh_r.flexion':-12,'shin_r.flexion':16,'foot_r.dorsiflexion':0,'toes_r.extension':26,'thigh_r.abduction':3,'thigh_l.abduction':3,'thigh_r.rotation':4,'thigh_l.rotation':4}
SPLW={a:.02 for a in SPLF if 'rotation' in a or 'abduction' in a or 'inversion' in a or a in('toes_r.extension','toes_l.extension')}
GX=1.22
def flym(id,name,py,d0,d1,lean,el,main,al0=(.05,-.1,1),al1=(.1,-1,.1),R0=.50,R1=.50,cam=None,pz=-.10,arm=None):
    Pr,Pl=(-GX,py,pz),(GX,py,pz)
    def T(c,t):
        split(c);c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,-.02,1);c.eq(hipy(c),.845,1.2)
        for sd in('_r','_l'): reach(c,sd,d0,d1,R0,R1,t,lerp(np.array(al0,float),np.array(al1,float),t))
    add(Move(id,name,low=0,free=SPLF+(CURL if arm else PRESS),w={**HW,**SPLW,'root.flexion':.05,'forearm.flexion':.03},fixed={**GRIP,'spine.flexion':(-4,2),'neck.flexion':(-6,-4),'scapula.protraction':(-14,12),'scapula.elevation':-5},
      prior={**SPLP,'root.flexion':lean,'upper_arm.horizontal':(-5,80),'upper_arm.abduction':el,'upper_arm.rotation':(0,0),'forearm.flexion':(28,26),'radius.supination':-85,'hand.flexion':0,**(arm or {})},tg=T,
      props=col(-GX,py,pz,90)+col(GX,py,pz,-90)+[('cbeam',I3,(0,0,pz)),hnd('_r',Pr),hnd('_l',Pl)],cam=cam or dict(target=(0,1.10,.05),dist=6.1,yaw=24,pitch=7),dy=150,main=main))
flym('cablehigh','龙门架从高往低夹胸',2.02,(.93,.28,.10),(-.20,-.68,.72),14,(95,40),{'chest':1,'deltoid_anterior':.35,'triceps':.2})
flym('cablemid','龙门架平着夹胸',1.36,(.97,-.02,.12),(-.24,-.08,.96),8,(86,80),{'chest':1,'deltoid_anterior':.45})
flym('cablelow','龙门架从低往高夹胸',.38,(.74,-.66,.10),(-.20,.20,.95),4,(48,100),{'chest':1,'deltoid_anterior':.8,'biceps':.2},al0=(-.1,.2,1) if 0 else (-1,-.1,.3),al1=(-1,.1,0),R0=.53,R1=.52,arm={'upper_arm.flexion':(-8,98),'upper_arm.abduction':(42,-12),'upper_arm.rotation':(5,0),'forearm.flexion':(22,24),'radius.supination':-10})
# ---- 背
CZ=.62
def T_sp(c,t):
    stand_feet(c,.13,-.32,8);c.eq(hipy(c),.845,1.2);c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,-.44,1)
    for sd in('_r','_l'): reach(c,sd,(.10,.50,.86),(.12,-.97,.20),.555,.555,ss(t,0,1),(1,0,0))
P_=(0,2.06,CZ)
add(Move('straightpull','龙门架直臂下压',low=0,free=SF+CURL,w={**HW,'root.flexion':.08,'forearm.flexion':.04},fixed={**GRIP,'spine.flexion':(0,-6),'neck.flexion':(-12,-6),'scapula.protraction':(10,-8),'scapula.elevation':(8,-8)},prior={**LEGPR,'thigh.flexion':(40,28),'shin.flexion':22,'root.flexion':(32,16),'upper_arm.flexion':(145,5),'upper_arm.abduction':4,'upper_arm.rotation':-15,'forearm.flexion':14,'radius.supination':-150,'hand.flexion':0},root0=(0,FLOOR,-.45),tg=T_sp,props=col(0,2.06,CZ,180)+[barc(P_)],cam=dict(target=(0,1.10,.05),dist=5.2,yaw=118,pitch=6),dy=75,main={'lats':1,'triceps':.35,'abs':.3,'deltoid_posterior':.35}))
RBR=Sx('spine_01',-.20,1.0,.16)
def T_ocr(c,t):
    split(c,z=-.35);c.eq(hipy(c),.825,1.2);c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,-.38,1);e=ss(t);s=c.jp('upper_arm_r');b=c.p(*RBR);p=c.a('palm_r');a=s+np.array([.0,-.17,.53])
    c.eq(p,a*(1-e)+b*e,2);c.dirto(c.d('hand_r',ALONG['_r']),(0,-1,.05),.12);hiphand(c,'_l')
P_=(-.17,1.02,CZ+.02)
ONE=one(CURL,'_r')+one(CURL,'_l')
def onefix(k=.55): return {**{a.replace('.','_r.'):v for a,v in GRIP.items()},**{a+'_l.flexion':v*k for a,v in FIST.items()}}
OW={**{a+b:.03 for a in('hand_r','hand_l') for b in('.flexion','.deviation')}}
add(Move('cablerow1','龙门架单手划船',low=0,free=SPLF+ONE,w={**OW,**SPLW,'root.flexion':.06},fixed={**onefix(),'spine.flexion':-3,'neck.flexion':-4,'scapula_r.protraction':(20,-16),'scapula_l.protraction':0,'scapula_r.elevation':(3,-6),'spine.rotation':(-5,8)},prior={**SPLP,**HIPA,'root.flexion':10,'upper_arm_r.flexion':(78,-38),'upper_arm_r.abduction':(2,10),'forearm_r.flexion':(6,88),'radius_r.supination':-80},root0=(0,FLOOR,-.4),tg=T_ocr,props=col(-.17,1.02,CZ+.02,180)+[hnd('_r',P_)],cam=dict(target=(0,1.0,.0),dist=5.0,yaw=-118,pitch=9),dy=-60,main={'lats':1,'upper_back':.8,'biceps':.4,'deltoid_posterior':.45}))
# 跪着：两个膝盖着地，屁股不坐下去
def kneel(c,z=0,x=.10,hy=.515,hz=None):
    for sd in('_r','_l'): S=SIDE[sd];c.at(c.a('knee'+sd),(S*x,.055,z),1.5);c.at(c.a('ball'+sd),(S*x,.03,z-.40),1.2)
    c.eq(hipy(c),hy,1.2)
    if hz is not None: c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,z+hz,1.2)
KNF=['root.flexion']+LEGS+['toes.extension']
KNP={'thigh.flexion':8,'thigh.abduction':4,'thigh.rotation':0,'shin.flexion':98,'foot.dorsiflexion':15,'toes.extension':60}
KNW={'thigh.rotation':.03,'foot.inversion':.03,'shin.rotation':.03,'toes.extension':.01}
KZ=-.30
def T_kp(c,t):
    kneel(c,KZ,hz=-.06);e=ss(t);s=c.jp('upper_arm_r');p=c.a('palm_r');a=s+np.array([.0,.46,.31]);b=s+np.array([-.085,-.05,.17]);c.eq(p,a*(1-e)+b*e,2);el=c.jp('forearm_r');c.eq(el,(s+np.array([-.02,.235,.12]))*(1-e)+(s+np.array([-.075,-.255,.02]))*e,1.2);hiphand(c,'_l')
P_=(-.16,2.06,.42)
mesh('kmat',lambda:PR.matt(.52,.80))
add(Move('kneelpull','跪着单手下拉',low=0,free=KNF+['root.side_bend']+ONE,w={**OW,**KNW,'hand_r.flexion':.1,'hand_r.deviation':.1,'radius_r.supination':.02,'root.flexion':.05,'root.side_bend':.06},fixed={**onefix(),'spine.flexion':(-2,-8),'neck.flexion':(-12,-4),'scapula_r.elevation':(14,-8),'scapula_r.protraction':(6,-10)},prior={**KNP,**HIPA,'root.flexion':(8,0),'upper_arm_r.flexion':(150,10),'upper_arm_r.abduction':(0,14),'upper_arm_r.rotation':0,'forearm_r.flexion':(8,128),'radius_r.supination':(-90,-80)},root0=(0,-.28,KZ),tg=T_kp,props=[('kmat',I3,(0,0,KZ-.18))]+col(-.16,2.06,.42,180)+[hnd('_r',P_)],cam=dict(target=(0,1.0,.0),dist=5.1,yaw=-142,pitch=8),dy=70,main={'lats':1,'biceps':.4,'upper_back':.5}))
# ---- 肩
def T_cl(c,t):
    stand_feet(c,.11,0,8);c.eq(hipy(c),.880,1);c.at(c.jp('spine_05'),(0,None,-.04),1);reach(c,'_r',(-.42,-.86,.30),(.96,.02,.22),.535,.56,t,(lerp(.2,.0,t),lerp(-.5,0,t),1) if False else (.1,lerp(-.2,.05,t),1));post(c,'_l',(.665,1.13,.07),1.2,.05)
P_=(.465,.22,.24)
def colL(y,x=.465,z=.24): return col(x,y,z,-90)
add(Move('cablelat','龙门架侧平举',low=0,free=LEGS+one(PRESS,'_r')+one(CURL,'_l'),w={**OW,'forearm_r.flexion':.05,'upper_arm_r.rotation':.02},fixed={**{k.replace('.','_r.'):v for k,v in GRIP.items()},**{k.replace('.','_l.'):v*.7 for k,v in GRIP.items()},'root.flexion':2,'spine.flexion':0,'neck.flexion':0,'scapula.elevation':-4},prior={**LEGPR,'shin.flexion':3,'thigh.flexion':3,'root.flexion':2,'upper_arm_r.horizontal':(70,18),'upper_arm_r.abduction':(28,90),'upper_arm_r.rotation':0,'forearm_r.flexion':(16,14),'radius_r.supination':(-90,-100),'upper_arm_l.flexion':20,'upper_arm_l.abduction':60,'forearm_l.flexion':40,'radius_l.supination':-80},tg=T_cl,props=colL(.22)+[hnd('_r',P_)],cam=dict(target=(.05,1.0,.1),dist=4.9,yaw=18,pitch=7),dy=165,main={'deltoid_lateral':1,'deltoid_anterior':.3,'traps':.3}))
def T_cf(c,t):
    stand_feet(c,.17,.10,10);c.eq(hipy(c),.872,1);c.at(c.jp('spine_05'),(0,None,.05),1)
    for sd in('_r','_l'): reach(c,sd,(.06,-.97,.24),(.02,.06,1),.555,.56,t,(1,0,0))
P_=(0,.22,-.62)
add(Move('cablefront','龙门架前平举',low=0,free=SF+CURL,w={**HW,'root.flexion':.06,'forearm.flexion':.05},fixed={**GRIP,'spine.flexion':0,'neck.flexion':0,'scapula.elevation':-3},prior={**LEGPR,'root.flexion':4,'upper_arm.flexion':(14,95),'upper_arm.abduction':0,'upper_arm.rotation':-10,'forearm.flexion':10,'radius.supination':-150,'hand.flexion':0},tg=T_cf,props=col(0,.22,-.62,0)+[barc(P_)],cam=dict(target=(0,1.0,-.05),dist=5.1,yaw=52,pitch=7),dy=80,main={'deltoid_anterior':1,'deltoid_lateral':.4,'chest':.25}))
def T_cr(c,t):
    stand_feet(c,.13,-.25,8);c.eq(hipy(c),.870,1);c.at(c.jp('spine_05'),(0,None,-.29),1)
    for sd in('_r','_l'): reach(c,sd,(-.20,.06,.97),(.95,.03,.18),.555,.56,t,(0,-1,.1))
Pr,Pl=(1.10,1.56,.42),(-1.10,1.56,.42)
add(Move('cablerear','龙门架反向飞鸟',low=0,free=SF+PRESS,w={**HW,'root.flexion':.06,'forearm.flexion':.05},fixed={**GRIP,'spine.flexion':(0,-4),'neck.flexion':-2,'scapula.protraction':(16,-14),'scapula.elevation':-4},prior={**LEGPR,'root.flexion':3,'upper_arm.horizontal':(88,8),'upper_arm.abduction':90,'upper_arm.rotation':10,'forearm.flexion':12,'radius.supination':-85,'hand.flexion':0},root0=(0,FLOOR,-.3),tg=T_cr,props=col(-1.10,1.56,.42,122)+col(1.10,1.56,.42,-122)+[hnd('_r',Pr),hnd('_l',Pl)],cam=dict(target=(0,1.12,-.02),dist=5.8,yaw=158,pitch=10),dy=170,main={'deltoid_posterior':1,'upper_back':.6,'rotator_cuff':.5,'traps':.4}))
# ---- 手臂
CCZ=.46
def T_cc(rp):
    def f(c,t):
        stand_feet(c,.11,-.18,8);c.eq(hipy(c),.880,1);c.at(c.jp('spine_05'),(0,None,-.25),1)
        if rp:
            for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,0],SIDE[sd]*lerp(.10,.125,t),1.5);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,lerp(-.35,.55,t),lerp(-1,-.8,t)) if False else (0,lerp(-.3,.9,t),-.6),.02)
        else: c.bar(.19,None,None,under=True)
    return f
P_=(0,.22,CCZ)
add(Move('cablecurl','龙门架弯举',low=0,free=SF+CURL,w={**CW,'radius.supination':.004},fixed={**GRIP,'spine.flexion':-2,'neck.flexion':0},prior={**cpr(-5),'upper_arm.flexion':(4,16)},root0=(0,FLOOR,-.2),tg=T_cc(0),props=col(0,.22,CCZ,180)+[barc(P_)],cam=dict(target=(0,1.0,.05),dist=4.9,yaw=128,pitch=7),dy=-70,main={'biceps':1,'brachialis':.8,'forearm_flexors':.4}))
add(Move('ropehammer','龙门架绳子锤式弯举',low=0,free=SF+CURL,w=CW,fixed={**GRIP,'spine.flexion':-2,'neck.flexion':0},prior={**cpr(-84,-12),'upper_arm.flexion':(6,16)},root0=(0,FLOOR,-.2),tg=T_cc(1),props=col(0,.22,CCZ,180)+[ropec(P_,.17,.15)],cam=dict(target=(0,1.0,.05),dist=4.9,yaw=128,pitch=7),dy=-70,main={'brachialis':1,'brachioradialis':1,'biceps':.7,'forearm_extensors':.4}))
def T_rp(c,t):
    stand_feet(c,.11,-.18,8);c.at(c.jp('spine_05'),(0,None,-.15),1);c.eq(hipy(c),.868,1)
    for sd in('_r','_l'): S=SIDE[sd];p=c.a('palm'+sd);c.eq(p[:,0],S*keys(t,(0,.065),(.5,.09),(1,.235)),2);s_=c.jp('upper_arm'+sd);e=ss(t,.45,1);c.eq((p[:,1]-s_[:,1])*e,-.545*e,1.2);c.eq((p[:,2]-s_[:,2])*e,.13*e,1.2);c.dirto(c.d('hand'+sd,ALONG[sd]),(S*lerp(.1,.5,t),-1,lerp(.5,-.1,t)),.06)
P_=(0,2.06,CCZ)
add(Move('ropepush','龙门架绳子下压',low=0,free=SF+CURL,w={**HW,'root.flexion':.05,'forearm.flexion':.06,'upper_arm.flexion':.06,'upper_arm.abduction':.03},fixed={**GRIP,'spine.flexion':0,'neck.flexion':(0,4),'scapula.elevation':-6},prior={**ARMS_DOWN,**LEGPR,'thigh.flexion':18,'shin.flexion':14,'root.flexion':10,'upper_arm.flexion':(16,8),'upper_arm.abduction':4,'upper_arm.rotation':(-20,-10),'forearm.flexion':(112,6),'radius.supination':-95,'hand.flexion':0},root0=(0,FLOOR,-.25),tg=T_rp,props=col(0,2.06,CCZ,180)+[ropec(P_,.15,.15)],cam=dict(target=(0,1.10,.05),dist=5.1,yaw=118,pitch=6),dy=-62,main={'triceps':1,'forearm_extensors':.3}))
def T_op(c,t):
    stand_feet(c,.11,-.18,8);c.at(c.jp('spine_05'),(0,None,-.16),1);c.eq(hipy(c),.868,1);c.eq(c.a('palm_r')[:,0],-.215,1.5);c.dirto(c.d('hand_r',ALONG['_r']),(-1,0,.1),.08);hiphand(c,'_l')
P_=(-.20,2.06,CCZ)
add(Move('onepush','龙门架单手下压',low=0,free=SF+ONE,w={**OW,'root.flexion':.05,'forearm_r.flexion':.06,'upper_arm_r.flexion':.06,'upper_arm_r.abduction':.03},fixed={**onefix(),'spine.flexion':0,'neck.flexion':(0,4),'scapula_r.elevation':-6},prior={**LEGPR,**HIPA,'thigh.flexion':18,'shin.flexion':14,'root.flexion':9,'upper_arm_r.flexion':(14,6),'upper_arm_r.abduction':5,'upper_arm_r.rotation':-5,'forearm_r.flexion':(110,6),'radius_r.supination':-150,'hand_r.flexion':-4},root0=(0,FLOOR,-.25),tg=T_op,props=col(-.20,2.06,CCZ,180)+[hnd('_r',P_)],cam=dict(target=(0,1.10,.05),dist=5.1,yaw=-118,pitch=6),dy=62,main={'triceps':1,'forearm_extensors':.3}))
def T_co(c,t):
    split(c,z=.12,f=.24,b=-.26);c.eq(hipy(c),.825,1.2);c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,.06,1)
    for sd in('_r','_l'):
        S=SIDE[sd];e=c.jp('forearm'+sd);p=c.a('palm'+sd);c.eq(e[:,0],S*.17,1);c.eq(p[:,0],S*lerp(.055,.13,ss(t,.3,1)),1.5);c.dirto(c.d('hand'+sd,ALONG[sd]),(S*.25,lerp(.5,-1,t),lerp(.9,.3,t)),.02)
P_=(0,1.62,-.58)
add(Move('cableover','龙门架过头臂屈伸',low=0,free=SPLF+CURL,w={**HW,**SPLW,'root.flexion':.1,'forearm.flexion':.06,'upper_arm.flexion':.05,'upper_arm.abduction':.02,'upper_arm.rotation':.01},fixed={**GRIP,'spine.flexion':2,'neck.flexion':(4,-2),'scapula.elevation':8},prior={**SPLP,'thigh_l.flexion':50,'shin_l.flexion':30,'root.flexion':28,'upper_arm.flexion':(156,158),'upper_arm.abduction':-4,'upper_arm.rotation':-10,'forearm.flexion':(122,8),'radius.supination':-85,'hand.flexion':0},root0=(0,FLOOR,.05),tg=T_co,props=col(0,1.62,-.58,0)+[ropec(P_,.15,.15)],cam=dict(target=(0,1.10,.05),dist=5.2,yaw=72,pitch=7),dy=70,main={'triceps':1,'forearm_extensors':.2}))
# ---- 腿臀
def T_ck(c,t):
    c.foot('_l',(.08,0,-.20),4,1);c.eq(c.jp('thigh_l')[:,2],-.26,1);c.eq(c.jp('thigh_l')[:,1],.862,2);c.eq(c.T[:,J('spine_05')][:,0],0,1)
    for sd in('_r','_l'): post(c,sd,(SIDE[sd]*.17,1.18,CCZ+.20-.02),1.2,.05)
P_=(0,.20,CCZ)
add(Move('cablekick','龙门架后踢腿',low=0,free=['root.flexion']+SFl+CURL,w={**HW,'root.flexion':.25,'thigh_l.rotation':.03,'thigh_l.abduction':.03},fixed={**GRIP,'spine.flexion':(4,-3),'neck.flexion':-6,'thigh_r.flexion':(58,0),'thigh_r.abduction':(2,7),'thigh_r.rotation':(0,6),'shin_r.flexion':(46,24),'foot_r.dorsiflexion':(20,5),'scapula.protraction':10},prior={'root.flexion':(20,30),'thigh_l.flexion':28,'shin_l.flexion':10,'foot_l.dorsiflexion':8,'upper_arm.flexion':75,'upper_arm.abduction':8,'upper_arm.rotation':-10,'forearm.flexion':20,'radius.supination':-85},root0=(0,FLOOR,-.25),tg=T_ck,props=col(0,.20,CCZ,180)+[ankle('_r',P_)],cam=dict(target=(0,.90,.02),dist=5.0,yaw=-112,pitch=8),dy=-55,main={'glutes':1,'hamstrings':.45}))
def T_ca(c,t):
    c.foot('_l',(.045,0,0),4,1);c.eq(c.jp('thigh_l')[:,1],.884,2);c.at(c.jp('spine_05'),(lerp(.02,.06,t),None,-.04),1);post(c,'_l',(.665,1.13,-.07),1.2,.05);hiphand(c,'_r');c.eq(c.jp('pelvis')[:,2],-.03,.6)
P_=(.465,.20,.10)
add(Move('cableabd','龙门架侧抬腿',low=0,free=['root.flexion','root.side_bend']+SFl+ONE,w={**OW,'root.flexion':.15,'root.side_bend':.10,'thigh_l.rotation':.03},fixed={**{k.replace('.','_l.'):v for k,v in GRIP.items()},**{a+'_r.flexion':v*.55 for a,v in FIST.items()},'spine.flexion':0,'neck.flexion':0,'thigh_r.flexion':(22,2),'thigh_r.abduction':(-2,36),'thigh_r.rotation':0,'shin_r.flexion':(22,5),'foot_r.dorsiflexion':(16,6)},prior={'root.flexion':3,'root.side_bend':(0,-4),'thigh_l.flexion':5,'shin_l.flexion':5,**{k.replace('_l','_r'):v for k,v in HIPA.items()},'upper_arm_l.flexion':20,'upper_arm_l.abduction':60,'forearm_l.flexion':40,'radius_l.supination':-80},tg=T_ca,props=col(.465,.20,.10,-90)+[ankle('_r',P_)],cam=dict(target=(.06,.92,.05),dist=4.9,yaw=14,pitch=7),dy=165,main={'hip_abductors':1,'glutes':.6}))
def T_pt2(c,t):
    stand_feet(c,.21,.16,12);e=ss(t);b=c.p(*Sx('pelvis',0,.74,.215));
    for sd in('_r','_l'): S=SIDE[sd];p=c.a('palm'+sd);a=np.array([S*.045,.60,-.10]);c.eq(p[:,0],S*.045,2);c.eq(p[:,1],lerp(.585,.80,e),1.5);c.eq(p[:,2],lerp(-.07,.315,e),2);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,lerp(-.5,-.2,t),lerp(.9,1,t)),.05)
P_=(0,.30,-.62)
add(Move('pullthrough','龙门架胯下拉绳',low=0,free=SF+CURL,w={**KN,'root.flexion':.01,'forearm.flexion':.04},fixed={**GRIP,'spine.flexion':-5,'neck.flexion':(-12,0),'scapula.protraction':4},prior={**ARMS_DOWN,'root.flexion':(74,0),'thigh.flexion':(88,2),'thigh.abduction':10,'thigh.rotation':10,'shin.flexion':(24,6),'foot.dorsiflexion':0,'upper_arm.flexion':(40,10),'upper_arm.abduction':-8,'forearm.flexion':5,'radius.supination':-95},root0=(0,FLOOR,.05),tg=T_pt2,props=col(0,.30,-.62,0)+[ropec(P_,.15,.17)],cam=dict(target=(0,.85,-.05),dist=5.0,yaw=64,pitch=8),dy=70,main={'glutes':1,'hamstrings':.8,'lower_back':.35}))
# ---- 肚子
def T_ccr(c,t):
    kneel(c,-.36,hy=lerp(.50,.495,t),hz=lerp(-.07,-.09,t))
    for sd in('_r','_l'): S=SIDE[sd];c.eq(c.a('palm'+sd),c.p(*Sx('head',S*.125,1.455,.19)),1.5);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,-1,lerp(0,-.8,t)) ,.03)
P_=(0,2.06,.16)
add(Move('cablecrunch','龙门架跪着卷腹',low=0,free=KNF+CURL,w={**HW,**KNW,'root.flexion':.1,'forearm.flexion':.02},fixed={**GRIP,'spine.flexion':(-4,58),'neck.flexion':(4,14),'scapula.elevation':4},prior={**KNP,'root.flexion':(10,12),'thigh.flexion':(16,20),'upper_arm.flexion':(95,95),'upper_arm.abduction':10,'upper_arm.rotation':-10,'forearm.flexion':135,'radius.supination':-85,'hand.flexion':0},root0=(0,-.28,-.36),tg=T_ccr,props=[('kmat',I3,(0,0,-.54))]+col(0,2.06,.16,180)+[ropec(P_,.20,.20)],cam=dict(target=(0,.95,-.15),dist=5.1,yaw=62,pitch=7),dy=-125,main={'abs':1,'obliques':.45}))
def both_at(c,f,al=(0,-1,0),g=.045,w=2.):
    for sd in('_r','_l'): p=c.a('palm'+sd);S=SIDE[sd];c.eq(p,np.asarray(f)+[0,-S*g*.9,0],w);c.dirto(c.d('hand'+sd,ALONG[sd]),al,.05)
def hnd2(P):
    P=np.asarray(P,float)
    def f(t,W,T): a,b=palm(W,T,'_r'),palm(W,T,'_l');p=(a+b)/2;ax=unit(alongv(W,T,'_r')+alongv(W,T,'_l'));d=unit(P-p);R=perp(ax,d);e=p+R@np.array([0,.150,0]);return [('dhand',R,p),seg('cable',e,P)]
    return f
def T_tw(c,t):
    stand_feet(c,.20,0,10);c.eq(hipy(c),.855,1.2);a=np.radians(lerp(48,-42,t));s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.at(c.jp('pelvis'),(0,None,-.04),1)
    both_at(c,s+np.array([np.sin(a)*.50,-.06,np.cos(a)*.50]))
P_=(.98,1.32,.20)
RF=['root.flexion','root.rotation']+SFr+SFl+ONE
add(Move('cabletwist','龙门架转体',low=0,free=RF,w={**OW,'root.flexion':.06,'root.rotation':.05,**{a:.02 for a in SFr+SFl if 'rotation' in a or 'inversion' in a}},fixed={**GRIP,'spine.flexion':0,'neck.rotation':(18,-16),'spine.rotation':(30,-28),'scapula_r.protraction':(18,2),'scapula_l.protraction':(2,18)},prior={'thigh_r.flexion':10,'thigh_l.flexion':10,'shin_r.flexion':16,'shin_l.flexion':16,'root.rotation':(14,-14),'root.flexion':3,'upper_arm_r.flexion':85,'upper_arm_l.flexion':85,'upper_arm_r.abduction':(-25,-5),'upper_arm_l.abduction':(-5,-25),'forearm_r.flexion':15,'forearm_l.flexion':15,'radius_r.supination':-85,'radius_l.supination':-85},tg=T_tw,props=col(.98,1.32,.20,-100)+[hnd2(P_)],cam=dict(target=(.12,1.0,.08),dist=5.3,yaw=16,pitch=8),dy=-50,main={'obliques':1,'abs':.6}))
def T_pal(c,t):
    stand_feet(c,.17,0,8);c.eq(hipy(c),.862,1.2);s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.at(c.jp('spine_05'),(0,None,-.05),1);e=ss(t);both_at(c,s*[0,1,1]+np.array([0,lerp(-.17,-.14,e),lerp(.30,.545,e)]))
P_=(.86,1.24,.20)
add(Move('pallof','龙门架抗旋转推',low=0,free=SF+CURL,w={**HW,'root.flexion':.05},fixed={**GRIP,'spine.flexion':0,'neck.flexion':0,'scapula.protraction':(-4,14)},prior={**LEGPR,'thigh.flexion':10,'shin.flexion':14,'root.flexion':2,'upper_arm.flexion':(20,78),'upper_arm.abduction':(34,-10),'upper_arm.rotation':(-70,-15),'forearm.flexion':(112,12),'radius.supination':-85},tg=T_pal,props=col(.86,1.24,.20,-90)+[hnd2(P_)],cam=dict(target=(.10,1.0,.10),dist=5.2,yaw=22,pitch=8),dy=-60,main={'abs':1,'obliques':1,'deep_core':.8}))
CAB='cablehigh cablemid cablelow straightpull cablerow1 kneelpull cablelat cablefront cablerear cablecurl ropehammer ropepush onepush cableover cablekick cableabd pullthrough cablecrunch cabletwist pallof'.split()
