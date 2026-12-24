from m3 import *
# ---- 腿部器械：坐着，膝盖对准转轴
KH=.60;SH=.515
def seatm(curl=False):
    """原点在两个膝盖中间；人朝 +z"""
    m=PR.Mesh();h=-.075
    PR.pad(m,(0,h-.035,-.27),(.40,.07,.42));R=Rx(78);PR.pad(m,np.array([0,h+.01,-.470])+R@np.array([0,0,-.36]),(.36,.07,.70),R)
    f=-KH
    PR.rbox(m,(0,h-.12,-.30),(.060,.075,.52),.006,'frame2');PR.rbox(m,(0,(h-.12+f)/2+.02,-.44),(.070,h-.12-f-.02,.070),.006,'frame2');PR.rbox(m,(0,f+.03,-.45),(.060,.056,1.05),.006,'frame2');PR.rbox(m,(0,f+.03,.05),(.62,.056,.060),.006,'frame2');PR.rbox(m,(0,f+.03,-.95),(.62,.056,.060),.006,'frame2')
    PR.rbox(m,(0,h+.18,-.70),(.060,.62,.060),.006,'frame2',Rx(-12))
    for s in(-1,1):
        PR.tube(m,[(s*.05,h-.13,-.20),(s*.275,h-.13,-.20),(s*.275,h+.03,-.26)],.019,'frame2',fil=.05);PR.lathe(m,[(s*0,.019),(s*.0,.0)][::1],'frame2') if False else None
        PR.lathe(m,[(h+.03,.0165),(h+.145,.0165),(h+.15,.012),(h+.15,0)],'rubber',axis='y',n=24,c=(s*.275,0,-.26))
    # 转轴
    PR.tube(m,[(.05,h-.12,-.06),(.225,h-.12,-.04),(.225,0,0)],.022,'frame2',fil=.04);PR.lathe(m,[(.20,0),(.20,.040),(.203,.043),(.247,.043),(.25,.040),(.25,0)],'steel',n=36)
    if curl:
        PR.lathe(m,[(-.19,0),(-.19,.046),(-.183,.053),(.183,.053),(.19,.046),(.19,0)],'vinyl',n=36,c=(0,.120,-.10));PR.tube(m,[(.19,.120,-.10),(.262,.120,-.10),(.262,-.02,-.10),(.235,-.10,-.10)],.013,'chrome',fil=.03)
    PR.stack(m,-.0,-1.08,.95,.28,12);
    for s in(-1,1): PR.rbox(m,(s*.185,f+.80,-1.08),(.045,1.60,.060),.006,'frame2')
    PR.rbox(m,(0,f+1.60,-1.08),(.415,.05,.06),.006,'frame2')
    P=m.P;n=len(P)
    return m
def fixst(m): return m
def machine(curl):
    m=seatm(curl)
    # 配重是按地面算的，往下挪到地上
    return m
_st=PR.stack
def _stk(m,x,z,h=1.35,w=.30,n=15,up=0.):
    q=PR.Mesh();_st(q,x,z,h,w,n);m.join(q,t=(0,-KH,0))
def mk(curl):
    PR.stack=_stk
    try: return machine(curl)
    finally: PR.stack=_st
mesh('mext',lambda:mk(False));mesh('mcurl',lambda:mk(True))
def lever(front):
    m=PR.Mesh();L=.335;zr=.128 if front else -.052
    PR.lathe(m,[(-.165,0),(-.165,.040),(-.158,.047),(.158,.047),(.165,.040),(.165,0)],'vinyl',n=36,c=(0,-L,zr));PR.tube(m,[(.16,-L,zr),(.225,-L,zr),(.225,-.05,0),(.225,.01,0)],.017,'chrome',fil=.04);return m
mesh('lev_f',lambda:lever(True));mesh('lev_b',lambda:lever(False))
def T_mach(c,t):
    for sd in('_r','_l'):
        S=SIDE[sd];c.at(c.jp('shin'+sd),(S*.085,KH,0),2);c.eq(c.a('seat'+sd)[:,1],KH-.079,2);c.grip(sd,(S*.275,KH+.030,-.26),(0,-1,0),1.5,.1)
MFX={**GRIP,'root.flexion':-13,'spine.flexion':4,'neck.flexion':8,'scapula.protraction':0,'thigh.rotation':0}
MPR={'thigh.flexion':80,'thigh.abduction':3,'upper_arm.flexion':-8,'upper_arm.abduction':12,'upper_arm.rotation':10,'forearm.flexion':35,'radius.supination':-80,'hand.flexion':0}
def levp(name,front):
    def f(t,W,T):
        k=(T[J('shin_r')]+T[J('shin_l')])/2;a=(T[J('foot_r')]+T[J('foot_l')])/2;d=a-k;ang=np.degrees(np.arctan2(d[2],-d[1]));return name,Rx(-ang),k
    return f
MC=dict(target=(0,.72,-.22),dist=4.2,yaw=48,pitch=10)
def T_legm(c,t): T_mach(c,t)
MB=['thigh.flexion','thigh.abduction']+CURL
add(Move('legext','腿屈伸',low=0,free=MB,w=HW,fixed={**MFX,'shin.flexion':(98,6),'foot.dorsiflexion':(-5,6)},prior=MPR,root0=(0,-.2,-.4),tg=T_legm,props=[('mext',I3,(0,KH,0)),levp('lev_f',True)],cam=MC,main={'quads':1}))
add(Move('legcurl','腿弯举',low=0,free=MB,w=HW,fixed={**MFX,'shin.flexion':(6,104),'foot.dorsiflexion':(4,-8)},prior=MPR,root0=(0,-.2,-.4),tg=T_legm,props=[('mcurl',I3,(0,KH,0)),levp('lev_b',False)],cam={**MC,'yaw':125},main={'hamstrings':1,'calves':.3}))
# ---- 单手划船：左手左膝在凳子上
def T_dbrow(c,t):
    c.at(c.a('knee_l'),(.05,BH+.012,-.20),2);c.at(c.a('instep_l'),(.06,BH+.010,-.59),1);c.eq(c.jp('thigh_l')[:,1],BH+.385,1.5);c.flat('_l',(.075,BH+.004,.36),(0.0,0,1),wd=.15);c.foot('_r',(-.31,0,-.16),6,1)
    c.at(c.jp('spine_05'),(-.03,None,None),1);e=ss(t);sh=c.jp('upper_arm_r');p=c.a('palm_r');h=c.p(*Sx('pelvis',-.155,.93,.13))
    y=(sh[:,1]-.565)*(1-e)+(h[:,1]-.01)*e;z=(sh[:,2]+.02)*(1-e)+(h[:,2]+.10)*e;c.eq(p[:,1],y,2);c.eq(p[:,2],z,2);c.eq(p[:,0],lerp(-.235,-.255,t),2);c.dirto(c.d('hand_r',ALONG['_r']),(0,0,-1),.12)
add(Move('dbrow','哑铃划船',low=0,free=['root.flexion','root.side_bend','root.rotation']+SFr+SFl+one(CURL,'_r')+one(CURL,'_l'),w={**HW,'root.flexion':.05,'root.side_bend':.05,'root.rotation':.05,'shin_l.rotation':.04,'shin_r.rotation':.03,**{a+b:.03 for a in('hand_r','hand_l') for b in('.flexion','.deviation')},'hand_l.flexion':.004},
 fixed={**{k.replace('.','_r.'):v for k,v in GRIP.items()},**{k.replace('.','_l.'):v for k,v in FLAT.items()},'spine.flexion':-5,'neck.flexion':-14,'scapula_r.protraction':(18,-16),'scapula_l.protraction':6},
 prior={'root.flexion':76,'thigh_l.flexion':84,'shin_l.flexion':92,'thigh_r.flexion':62,'thigh_r.abduction':16,'shin_r.flexion':22,'foot_l.dorsiflexion':-50,'upper_arm_l.flexion':80,'upper_arm_l.abduction':0,'forearm_l.flexion':8,'radius_l.supination':-120,'hand_l.flexion':-80,'upper_arm_r.flexion':(78,-38),'upper_arm_r.abduction':(4,12),'forearm_r.flexion':(6,82),'radius_r.supination':-80},root0=(0,.1,-.65),tg=T_dbrow,props=[('bench',I3,(0,0,-.05)),db1('_r','db')],cam=dict(target=(0,.60,.10),dist=4.4,yaw=-48,pitch=16),dy=-100,main={'lats':1,'upper_back':.8,'biceps':.4,'deltoid_posterior':.45}))
# ---- 趴着、躺着
FZ=-1.285
def toes(c,z=FZ,x=.075,y=.012):
    for sd in('_r','_l'): c.at(c.a('ball'+sd),(SIDE[sd]*x,y+.014,z),1.5);toeflat(c,sd)
PU=['root.flexion','foot.dorsiflexion','toes.extension']+PRESS
def T_push(g,y1,zs):
    def f(c,t):
        toes(c);s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.eq(s[:,1],lerp(.532,y1,t),2);c.eq(s[:,2],lerp(-.005,.065,t),.7)
        for sd in('_r','_l'): c.flat(sd,(SIDE[sd]*g,.016,zs),(-SIDE[sd]*.12,0,1),wd=.2)
    return f
PFX={**FLAT,'spine.flexion':0,'neck.flexion':-6,'thigh.flexion':0,'thigh.abduction':0,'shin.flexion':0,'scapula.protraction':(12,-8)}
PPR={'toes.extension':74,'root.flexion':(72,84),'foot.dorsiflexion':10,'upper_arm.horizontal':(78,-20),'upper_arm.abduction':(80,52),'upper_arm.rotation':(0,0),'forearm.flexion':(6,105),'radius.supination':-150,'hand.flexion':(-85,-70)}
MATF=('mat',I3,(0,0,-.60))
CF=dict(target=(0,.25,-.60),dist=4.9,yaw=42,pitch=13)
FW={**HW,'root.flexion':.001,'hand.flexion':.002,'hand.deviation':.01,'foot.dorsiflexion':.03}
add(Move('pushup','俯卧撑',low=1,free=PU,w=FW,fixed=PFX,prior=PPR,root0=(0,.14,-1.25),tg=T_push(.27,.235,.0),props=[MATF],cam=CF,main={'chest':1,'triceps':.55,'deltoid_anterior':.5,'abs':.3,'serratus':.35}))
add(Move('narrowpush','窄距俯卧撑',low=1,free=['root.flexion','foot.dorsiflexion','toes.extension']+CURL,w={**FW,'upper_arm.abduction':.012,'upper_arm.rotation':.012},fixed=PFX,prior={'toes.extension':74,'root.flexion':(72,84),'foot.dorsiflexion':10,'upper_arm.flexion':(76,-32),'upper_arm.abduction':(2,18),'upper_arm.rotation':(0,-5),'forearm.flexion':(6,108),'radius.supination':-150,'hand.flexion':(-85,-70)},root0=(0,.14,-1.25),tg=T_push(.165,.245,-.03),props=[MATF],cam=CF,main={'triceps':1,'chest':.7,'deltoid_anterior':.45,'abs':.3}))
def T_plank(c,t):
    toes(c,-1.355)
    for sd in('_r','_l'):
        S=SIDE[sd];c.at(c.a('forearm'+sd),(S*.165,.022,0),1.5);c.at(c.jp('hand'+sd),(S*.135,.044,None),1.5);h=c.jp('hand'+sd)-c.jp('forearm'+sd);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,-1,.1),.08)
    c.eq((c.jp('upper_arm_r')[:,2]),0,.6)
BR=lambda a,b:(lambda t:a+(b-a)*(.5-.5*np.cos(2*np.pi*t)))
add(Move('plank','平板支撑',loop=True,secs=4,n=9,free=['root.flexion','foot.dorsiflexion','toes.extension']+CURL,w={**FW,'hand.flexion':.03},fixed={**grip(1.12),'spine.flexion':BR(4,1.5),'neck.flexion':-4,'thigh.flexion':-1,'shin.flexion':0,'scapula.protraction':BR(14,11)},prior={'toes.extension':78,'root.flexion':84,'foot.dorsiflexion':10,'upper_arm.flexion':84,'upper_arm.abduction':0,'upper_arm.rotation':-15,'forearm.flexion':92,'radius.supination':-80},root0=(0,.14,-1.3),tg=T_plank,props=[MATF],cam={**CF,'target':(0,.2,-.5),'pitch':11},main={'abs':1,'deep_core':1,'obliques':.7,'glutes':.4,'serratus':.35}))
def lieb(c,z=0.):
    c.at(c.p(*BK),(0,.014,z),2)
def T_crunch(c,t):
    lieb(c,.05)
    for sd in('_r','_l'):
        S=SIDE[sd];c.foot(sd,(S*.13,.012,.52),6,1);h=c.p(J('head'),np.array([S*.098,.058,.012]));p=c.a('palm'+sd);c.eq(p,h,1.2);e=c.jp('forearm'+sd);sh=c.jp('upper_arm'+sd);c.eq(e[:,0]-sh[:,0],S*.17,.25)
add(Move('crunch','卷腹',low=0,free=['root.flexion']+LEGS+PRESS,w={**HW,'root.flexion':.05,'hand.flexion':.01,'hand.deviation':.01},fixed={**SOFT,'spine.flexion':(-3,42),'neck.flexion':(8,26),'scapula.protraction':(0,8)},prior={'root.flexion':(-90,-87),'thigh.flexion':55,'thigh.abduction':3,'thigh.rotation':3,'shin.flexion':100,'foot.dorsiflexion':0,'upper_arm.horizontal':(20,35),'upper_arm.abduction':(100,95),'upper_arm.rotation':(60,50),'forearm.flexion':(138,138),'radius.supination':-90},root0=(0,.05,.9),tg=T_crunch,props=[MATP],cam=dict(target=(0,.25,-.05),dist=3.7,yaw=60,pitch=15),main={'abs':1,'obliques':.45}))
def T_liftleg(c,t):
    lieb(c,-.02);c.at(c.p(*TH),(0,.014,None),1)
    for sd in('_r','_l'): c.flat(sd,(SIDE[sd]*.24,.016,.06),(0,0,1),wd=.15)
add(Move('liftleg','仰卧抬腿',low=0,free=['root.flexion','spine.flexion','neck.flexion']+CURL,w={**HW,'spine.flexion':.02},fixed={**FLAT,'thigh.flexion':(6,86),'thigh.abduction':0,'shin.flexion':(3,6),'foot.dorsiflexion':-30},prior={'root.flexion':(-90,-92),'spine.flexion':4,'neck.flexion':10,'upper_arm.flexion':-4,'upper_arm.abduction':12,'upper_arm.rotation':-25,'forearm.flexion':8,'radius.supination':-150},root0=(0,.05,.8),tg=T_liftleg,props=[MATP],cam=dict(target=(0,.38,.05),dist=4.2,yaw=62,pitch=12),main={'abs':1,'hip_flexors':.6,'obliques':.35}))
def T_super(c,t):
    c.at(c.p(*Sx('pelvis',0,.86,.193)),(0,.013,0),2)
    for sd in('_r','_l'):
        S=SIDE[sd];h=c.a('palm'+sd);c.eq(h[:,0],S*.17,1);c.eq(h[:,1],lerp(.03,.30,t),1);c.dirto(c.d('hand'+sd,BACK[sd]),(0,1,-.2*t),.08)
add(Move('superman','俯卧两头起',low=0,free=['root.flexion']+PULL,w={**HW,'root.flexion':.06,'forearm.flexion':.05},fixed={**FLAT,'spine.flexion':(0,-32),'neck.flexion':(-10,-20),'thigh.flexion':(-1,-17),'thigh.abduction':4,'shin.flexion':(0,3),'foot.dorsiflexion':-50,'scapula.elevation':8},prior={'root.flexion':(84,82),'upper_arm.abduction':(158,160),'upper_arm.horizontal':(30,20),'upper_arm.rotation':20,'forearm.flexion':6,'radius.supination':-150,'hand.flexion':0},root0=(0,.2,-.85),tg=T_super,props=[('mat',I3,(0,0,.05))],cam=dict(target=(0,.22,.10),dist=4.5,yaw=-122,pitch=16),dy=-110,main={'lower_back':1,'glutes':.8,'hamstrings':.4,'traps':.35,'deltoid_posterior':.3}))
def T_sidep(c,t):
    c.at(c.a('forearm_r'),(-.50,.028,.0),1.5);c.at(c.jp('hand_r'),(-.48,.050,None),1.5);c.at(c.jp('upper_arm_r'),(-.505,None,0),1);c.at(c.a('foot_edge_r'),(.86,.026,.03),1.5);c.at(c.a('foot_edge_l'),(.86,.100,.045),.8)
    for sd in('_r','_l'): c.dirto(qr(c.Q[:,J('foot'+sd)],np.array([[0,0,1.]])),(0,.06,1),.25)
    k=c.T[:,J('spine_01')];s5=c.T[:,J('spine_05')];f=(c.T[:,J('foot_r')]);c.eq(s5[:,2],.0,.4);c.eq(f[:,2],-.03,.4)
    p=c.a('palm_l');h=c.p(*Sx('pelvis',.165,.90,.10));c.eq(p,h,1)
add(Move('sideplank','侧平板支撑',loop=True,secs=4,n=9,free=['root.flexion','root.side_bend','root.rotation','thigh_r.abduction','thigh_l.abduction','thigh_r.rotation','thigh_l.rotation','foot_r.inversion','foot_l.inversion']+one(PRESS,'_r')+one(CURL,'_l'),w={'root.flexion':.05,'root.rotation':.05,'root.side_bend':.002,'hand_r.flexion':.03,'hand_r.deviation':.03,'hand_l.flexion':.01,'hand_l.deviation':.02,'foot_r.inversion':.01,'foot_l.inversion':.02},fixed={**{k.replace('.','_r.'):v for k,v in grip(1.12).items()},**{k.replace('.','_l.'):v for k,v in SOFT.items()},'spine.side_bend':BR(-3,1),'neck.side_bend':8,'thigh.flexion':0,'shin.flexion':0,'foot.dorsiflexion':4},prior={'root.side_bend':-72,'upper_arm_r.horizontal':0,'upper_arm_r.abduction':80,'upper_arm_r.rotation':0,'forearm_r.flexion':90,'radius_r.supination':-80,'upper_arm_l.flexion':-20,'upper_arm_l.abduction':35,'upper_arm_l.rotation':-30,'forearm_l.flexion':95,'radius_l.supination':-60},root0=(.6,.2,0),tg=T_sidep,props=[('mat',Ry(90),(.20,0,0))],cam=dict(target=(.10,.32,0),dist=5.0,yaw=24,pitch=10),dy=-150,main={'obliques':1,'deep_core':.8,'abs':.6,'hip_abductors':.8,'deltoid_lateral':.3}))
