from mv import *
MV={}
def add(m): MV[m.id]=m;return m
BH=.43  # 凳子高
mesh('benchrack',lambda:PR.bench(BH,racks=True,L=1.25));mesh('bench',lambda:PR.bench(BH,L=1.25));mesh('bench0',lambda:PR.bench(BH,L=1.15))
BK=Sx('pelvis',0,.85,-.030);TH=Sx('spine_05',0,1.20,-.033);HD=Sx('head',0,1.53,-.0195)
GRIP=grip(1.0)
# ---- 躺在凳子上
LIE={**GRIP,'root.flexion':-90,'spine.flexion':-9,'neck.flexion':10,'scapula.protraction':-13,'scapula.elevation':-5,'toes.extension':0}
def lie(c,t,fx=.27,fz=.36,yaw=20):
    c.at(c.p(*TH),(0,BH-.004,-.36),2);c.at(c.p(*BK),(0,BH-.006,None),1.5);c.at(c.p(*HD),(None,BH-.004,None),.8)
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*fx,0,fz),yaw,.8)
LP={'thigh.flexion':10,'thigh.abduction':22,'thigh.rotation':12,'shin.flexion':80,'foot.dorsiflexion':5,'upper_arm.abduction':(64,86),'upper_arm.horizontal':(-38,74),'upper_arm.rotation':(0,20),'forearm.flexion':(95,6),'radius.supination':-150,'hand.flexion':-22,'hand.deviation':0,'spine.flexion':-9,'neck.flexion':10}
LF=['root.flexion','neck.flexion']+LEGS+PRESS
HW={'hand.flexion':.03,'hand.deviation':.03,'radius.supination':.004}
LPR={**LP,'root.flexion':-90}
def r_lie(t): return np.array([0,BH+.03,-.36+1.2-1.2+.84])
def bpath(t,y0,y1,z0,z1): # 从胸口往上、往头的方向走一点弧
    return lerp(y0,y1,t),lerp(z0,z1,ss(t,0,.85))
def T_bench(g,y0,z0,ytop):
    def f(c,t):
        lie(c,t);y,z=bpath(t,y0,ytop,z0,-.385);c.bar(g,y,z);c.stack(.25*(1-t)+.02)
    return f
def fx(d,*drop): return {k:v for k,v in d.items() if k not in drop}
FXL=fx(LIE,'root.flexion','neck.flexion')
CB=dict(target=(0,.58,-.18),dist=4.7,yaw=36,pitch=19)
CHESTY=BH+.262+.012
add(Move('bench','卧推',free=LF,w=HW,fixed=FXL,prior=LPR,root0=r_lie,tg=T_bench(.375,CHESTY+.004,-.245,1.035),props=[('benchrack',I3,(0,0,0)),barAt('barbell')],cam=CB,main={'chest':1,'triceps':.45,'deltoid_anterior':.5}))
add(Move('closebench','窄距卧推',free=LF,w=HW,fixed=FXL,prior={**LPR,'upper_arm.abduction':(38,75),'upper_arm.horizontal':(-20,85),'upper_arm.rotation':(20,40)},root0=r_lie,tg=T_bench(.205,CHESTY+.002,-.20,1.065),props=[('benchrack',I3,(0,0,0)),barAt('barbellS')],cam=CB,main={'triceps':1,'chest':.6,'deltoid_anterior':.4}))
def T_dbbench(c,t):
    lie(c,t);g=lerp(.405,.215,ss(t,0,1)**1.2);y=lerp(BH+.225,1.07,t);z=lerp(-.255,-.385,ss(t,0,.85))
    for sd in('_r','_l'): c.grip(sd,(SIDE[sd]*g,y,z),(SIDE[sd],0,lerp(.35,.05,t)))
    c.stack(.35*(1-t)+.02)
add(Move('dbbench','哑铃卧推',free=LF,w=HW,fixed=FXL,prior=LPR,root0=r_lie,tg=T_dbbench,props=[('bench',I3,(0,0,0)),dbs('db')],cam=CB,main={'chest':1,'triceps':.4,'deltoid_anterior':.5}))
def T_fly(c,t):
    lie(c,t);a=np.radians(lerp(4,83,t));R=.525;sx=.165;sy=BH+.115;g=sx+R*np.cos(a)*1.0-lerp(0,.045,t);y=sy+R*np.sin(a);z=-.385
    for sd in('_r','_l'):
        S=SIDE[sd];c.grip(sd,(S*g,y,lerp(-.33,-.385,t)),(0,0,1));  # 手心相对，杆顺着身体
        c.eq(c.Q[:,0,:1]*0,0)
    for k,sd in enumerate(('_r','_l')): c.s=None
add(Move('fly','哑铃飞鸟',free=LF,fixed=FXL,prior={**LPR,'forearm.flexion':(30,22),'upper_arm.abduction':(80,85),'upper_arm.horizontal':(-6,80),'upper_arm.rotation':(-15,-5),'radius.supination':(-80,-85),'hand.flexion':-5},w={**HW,'forearm.flexion':.05},root0=r_lie,tg=T_fly,props=[('bench',I3,(0,0,0)),dbs('dbS')],cam=CB,main={'chest':1,'deltoid_anterior':.45,'biceps':.25}))
# ---- 站着蹲
def stand_feet(c,x,z=0,yaw=12,w=1.):
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*x,0,z),yaw,w)
FT0=.11 # 站着时脚中间的 z（身体自己的坐标）
BARB=Sx('spine_05',0,1.375,-.037)
SF=['root.flexion']+LEGS
SPR={'root.flexion':(0,40),'thigh.flexion':(3,105),'thigh.abduction':(6,18),'thigh.rotation':(10,16),'shin.flexion':(4,115),'foot.dorsiflexion':(0,26)}
def hipy(c): return (c.jp('thigh_r')[:,1]+c.jp('thigh_l')[:,1])/2
def T_squat(yb,arm=True,x=.16,yaw=16):
    def f(c,t):
        stand_feet(c,x,0,yaw);b=c.p(*BARB);c.at(b,(0,None,.004),2);c.eq(hipy(c),lerp(.878,yb,t),2)
        if arm:
            c.bar(.36,None,None);
            for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,1:],b[:,1:],2)
    return f
BSA=['upper_arm.horizontal','upper_arm.abduction','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation']
BSP={'upper_arm.horizontal':-30,'upper_arm.abduction':38,'upper_arm.rotation':75,'forearm.flexion':125,'radius.supination':-120,'hand.flexion':-15,'hand.deviation':0}
BSX={**GRIP,'scapula.protraction':-16,'scapula.elevation':6,'spine.flexion':-3,'neck.flexion':(0,-14)}
CS=dict(target=(0,.86,0),dist=4.3,yaw=42,pitch=8)
def barBack(name): 
    def f(t,W,T): j,o=BARB;p=T[j]+qr(W[j],o);return name,I3,np.array([0,p[1],p[2]])
    return f
add(Move('squat','深蹲',low=1,free=SF+BSA,w=HW,fixed=BSX,prior={**SPR,**BSP},tg=T_squat(.455),props=[barBack('barbellL')],cam=CS,main={'quads':1,'glutes':1,'adductors':.4,'lower_back':.3}))
BARF=Sx('spine_05',0,1.345,.178)
def T_front(c,t):
    stand_feet(c,.16,0,16);b=c.p(*BARF);c.at(b,(0,None,lerp(.07,.04,t)),1);c.eq(hipy(c),lerp(.878,.45,t),2)
    for sd in('_r','_l'):
        p=c.p(J('middle_01'+sd),np.array([0,-.012,.016]));c.at(p,(SIDE[sd]*.215,None,None),.4);c.eq(p[:,1:],b[:,1:],.4);c.dirto(c.d('hand'+sd,ALONG[sd]),(SIDE[sd],0,0),.05)
        e=c.jp('forearm'+sd)-c.jp('upper_arm'+sd);c.dirto(e/np.linalg.norm(e,axis=1,keepdims=True),(SIDE[sd]*.12,-.10,1),.05)
FPR={'upper_arm.flexion':80,'upper_arm.abduction':0,'upper_arm.rotation':-20,'forearm.flexion':135,'radius.supination':-130,'hand.flexion':-65}
def loose(k): return {**grip(k),'thumb_01.flexion':0,'thumb_01.abduction':20,'thumb_03.flexion':20}
def barFront(name): 
    def f(t,W,T): j,o=BARF;p=T[j]+qr(W[j],o);return name,I3,np.array([0,p[1],p[2]])
    return f
add(Move('frontsquat','前蹲',low=1,free=SF+CURL,w={'root.flexion':.06},fixed={**loose(.62),'scapula.protraction':8,'scapula.elevation':8,'spine.flexion':-4,'neck.flexion':(0,-6)},prior={**SPR,**FPR,'root.flexion':(0,22)},tg=T_front,props=[barFront('barbell')],cam=CS,main={'quads':1,'glutes':.6,'abs':.35,'upper_back':.35}))
