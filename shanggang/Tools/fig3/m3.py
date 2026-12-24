from m2 import *
# ---- 单杠
HB=2.25
mesh('pullbar',lambda:PR.pullbar(HB));PB=('pullbar',I3,(0,0,0))
PULL=['upper_arm.abduction','upper_arm.horizontal','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation']
S5=lambda c:c.jp('spine_05')
def T_pull(g,under,y0,y1,z0,z1):
    def f(c,t): c.bar(g,HB,0,under=under);c.at(S5(c),(0,lerp(y0,y1,t),lerp(z0,z1,t)),2)
    return f
HL={'thigh.abduction':2,'thigh.rotation':2,'shin.rotation':0}
CP=dict(target=(0,1.45,0),dist=5.0,yaw=150,pitch=2)
add(Move('pullup','引体向上',low=0,free=PULL,w=HW,fixed={**GRIP,**HL,'root.flexion':(0,-16),'spine.flexion':(0,-14),'neck.flexion':(-6,-20),'thigh.flexion':(4,-6),'shin.flexion':(28,60),'foot.dorsiflexion':-28,'scapula.elevation':(8,-8),'scapula.protraction':(0,-12)},prior={'upper_arm.abduction':(155,62),'upper_arm.horizontal':(20,8),'upper_arm.rotation':(20,45),'forearm.flexion':(8,120),'radius.supination':-150,'hand.flexion':0},root0=(0,.36,-.1),tg=T_pull(.34,False,1.575,1.995,-.03,-.185),props=[PB],cam=CP,main={'lats':1,'upper_back':.8,'traps':.5,'biceps':.5,'deltoid_posterior':.4,'forearm_flexors':.3}))
add(Move('chinup','反手引体',low=0,free=['upper_arm.flexion','upper_arm.abduction','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation'],w=HW,fixed={**GRIP,**HL,'root.flexion':(0,-12),'spine.flexion':(0,-12),'neck.flexion':(-6,-18),'thigh.flexion':(4,-4),'shin.flexion':(28,60),'foot.dorsiflexion':-28,'scapula.elevation':(8,-8),'scapula.protraction':(4,-8)},prior={'upper_arm.flexion':(168,35),'upper_arm.abduction':(-4,8),'upper_arm.rotation':(0,0),'forearm.flexion':(8,135),'radius.supination':(-10,-10),'hand.flexion':0},root0=(0,.36,-.1),tg=T_pull(.165,True,1.562,2.0,-.02,-.19),props=[PB],cam=CP,main={'lats':1,'biceps':1,'upper_back':.6,'forearm_flexors':.3}))
def T_leg(c,t): c.bar(.27,HB,0);c.at(S5(c),(0,1.575,lerp(-.02,-.10,t)),2)
add(Move('legraise','悬垂举腿',low=0,free=PULL,w=HW,fixed={**GRIP,**HL,'root.flexion':(0,-14),'spine.flexion':(-4,26),'neck.flexion':(0,12),'thigh.flexion':(0,86),'shin.flexion':(6,8),'foot.dorsiflexion':-28,'scapula.elevation':4,'scapula.protraction':(0,0)},prior={'upper_arm.abduction':160,'upper_arm.horizontal':20,'upper_arm.rotation':20,'forearm.flexion':5,'radius.supination':-150,'hand.flexion':0},root0=(0,.36,-.1),tg=T_leg,props=[PB],cam=dict(target=(0,1.35,.1),dist=4.9,yaw=48,pitch=3),dy=-125,main={'abs':1,'hip_flexors':.6,'obliques':.4}))
# ---- 高位下拉、绳索下压
mesh('tower',lambda:PR.tower(2.25,-.62,True,.62,.47));mesh('towerS',lambda:PR.tower(2.25,-.62,False,.62));mesh('kpad',lambda:PR.kneepads(0,0));mesh('latbar',lambda:PR.latbar(1.22));mesh('sbar',lambda:PR.straightbar(.52))
TW=Ry(180);PUL=np.array([0,2.17,.0])
def T_down(g,bx,by,top=1.60):
    BC=Sx('spine_05',0,by,bx)
    def f(c,t):
        e=ss(t);sit(c,.02);b=c.p(*BC);y=top*(1-e)+b[:,1]*e;z=.04*(1-e)+b[:,2]*e;a=(c.a('palm_r')+c.a('palm_l'))/2;c.bar(g,None,None);c.eq(a[:,1],y,2);c.eq(a[:,2],z,2)
    return f
def sit(c,z,h=.47,fx=.15,fz=.40):
    for sd in('_r','_l'): c.at(c.a('seat'+sd),(SIDE[sd]*.04,h-.006,z),2);c.foot(sd,(SIDE[sd]*fx,0,fz),6,1)
def latb(t,W,T):
    a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;a[0]=0;return [('latbar',I3,a),seg('cable',a+[0,.10,0],PUL)]
LAT=dict(free=LEGS+PULL,w=HW)
LSP={'thigh.flexion':85,'thigh.abduction':4,'thigh.rotation':0,'shin.flexion':90,'foot.dorsiflexion':0}
TP=[('tower',TW,(0,0,0)),('kpad',I3,(0,.638,.27)),latb]
CT=dict(target=(0,1.12,.12),dist=5.4,yaw=145,pitch=7)
add(Move('pulldown','高位下拉',low=0,**LAT,fixed={**GRIP,'root.flexion':(-4,-17),'spine.flexion':(-4,-14),'neck.flexion':(-8,-6),'scapula.elevation':(8,-8),'scapula.protraction':(0,-12)},prior={**LSP,'upper_arm.abduction':(150,60),'upper_arm.horizontal':(25,5),'upper_arm.rotation':(20,30),'forearm.flexion':(8,115),'radius.supination':-150,'hand.flexion':0},root0=(0,-.25,0),tg=T_down(.40,.235,1.325),props=TP,cam=CT,main={'lats':1,'upper_back':.7,'biceps':.45,'traps':.35,'deltoid_posterior':.35}))
add(Move('closepull','窄握下拉',low=0,free=LEGS+['upper_arm.flexion','upper_arm.abduction','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation'],w=HW,fixed={**GRIP,'root.flexion':(-4,-15),'spine.flexion':(-4,-12),'neck.flexion':(-8,-6),'scapula.elevation':(8,-8),'scapula.protraction':(6,-10)},prior={**LSP,'upper_arm.flexion':(165,20),'upper_arm.abduction':(0,12),'upper_arm.rotation':(-10,-25),'forearm.flexion':(8,125),'radius.supination':-150,'hand.flexion':0},root0=(0,-.25,0),tg=T_down(.13,.25,1.27,1.665),props=TP,cam=CT,main={'lats':1,'upper_back':.5,'biceps':.5}))
def T_pd(c,t):
    stand_feet(c,.11,-.27,8);c.at(c.jp('spine_05'),(0,None,-.27+.02),1);c.bar(.14,None,None)
    for sd in('_r','_l'): e=c.jp('forearm'+sd)-c.jp('upper_arm'+sd);
    c.eq(hipy(c),.872,1)
def pdb(t,W,T):
    a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;a[0]=0;d=PUL-a;d/=np.linalg.norm(d);R=frame((1,0,0),d);return [('sbar',R,a),seg('cable',a+R@np.array([0,.085,0]),PUL)]
add(Move('pushdown','绳索下压',low=0,free=SF+CURL,w={**HW,'root.flexion':.05,'forearm.flexion':.06,'upper_arm.flexion':.06,'upper_arm.abduction':.03},fixed={**GRIP,'spine.flexion':0,'neck.flexion':(0,4),'scapula.protraction':0,'scapula.elevation':-6},prior={**ARMS_DOWN,'root.flexion':10,'thigh.flexion':18,'thigh.abduction':3,'thigh.rotation':5,'shin.flexion':14,'foot.dorsiflexion':0,'upper_arm.flexion':(16,10),'upper_arm.abduction':4,'upper_arm.rotation':(-15,-20),'forearm.flexion':(108,8),'radius.supination':-150,'hand.flexion':-8},root0=(0,FLOOR,-.35),tg=T_pd,props=[('towerS',TW,(0,0,0)),pdb],cam=dict(target=(0,1.10,.0),dist=5.2,yaw=118,pitch=6),dy=-60,main={'triceps':1,'forearm_extensors':.25}))
# ---- 肩
def T_ohp(c,t):
    stand_feet(c,.13,0,10);b=c.p(*Sx('spine_05',0,1.352,.205));e=ss(t,0,.35);y=lerp(1.352+FLOOR+.0,2.012,t);z=keys(t,(0,.085),(.35,.095),(1,-.005));c.bar(.265,y,z);c.stack(.06);c.eq(hipy(c),.884,1);c.at(c.jp('spine_05'),(0,None,lerp(-.075,-.05,t)),1)
add(Move('ohp','杠铃推举',low=0,free=SF+PRESS,w={**HW,'root.flexion':.05},fixed={**GRIP,'spine.flexion':(-6,-2),'neck.flexion':(-12,2),'scapula.protraction':(6,0),'scapula.elevation':(0,10)},prior={**ARMS_DOWN,'root.flexion':(-1,1),'thigh.flexion':3,'thigh.abduction':3,'thigh.rotation':8,'shin.flexion':2,'foot.dorsiflexion':0,'upper_arm.horizontal':(50,20),'upper_arm.abduction':(35,160),'upper_arm.rotation':(30,30),'forearm.flexion':(135,6),'radius.supination':-150,'hand.flexion':-25},tg=T_ohp,props=[barAt('barbell')],cam=dict(target=(0,1.05,0),dist=4.9,yaw=32,pitch=5),main={'deltoid_anterior':1,'deltoid_lateral':1,'triceps':.6,'traps':.4,'abs':.2}))
mesh('bench75',lambda:PR.bench(.43,back=75))
def T_dbp(c,t):
    for sd in('_r','_l'): c.at(c.a('seat'+sd),(SIDE[sd]*.04,.424,.115),2);c.foot(sd,(SIDE[sd]*.19,0,.50),16,1);c.grip(sd,(SIDE[sd]*lerp(.33,.19,ss(t)),lerp(1.245,1.628,t),lerp(.055,.03,t)),(SIDE[sd],0,.12))
    c.stack(.25*(1-t)+.03)
add(Move('dbpress','哑铃推举',low=0,free=LEGS+PRESS,w=HW,fixed={**GRIP,'root.flexion':-12,'spine.flexion':-3,'neck.flexion':6,'scapula.protraction':-6,'scapula.elevation':(0,8)},prior={**LSP,'thigh.abduction':14,'thigh.rotation':8,'upper_arm.horizontal':(18,20),'upper_arm.abduction':(70,165),'upper_arm.rotation':(70,40),'forearm.flexion':(105,8),'radius.supination':-150,'hand.flexion':-15},root0=(0,-.3,.1),tg=T_dbp,props=[('bench75',I3,(0,0,0)),dbs('db')],cam=dict(target=(0,.88,.1),dist=4.5,yaw=32,pitch=7),main={'deltoid_anterior':1,'deltoid_lateral':1,'triceps':.55,'traps':.3}))
def stnd(c,x=.10,z=0,yaw=8,h=.884): stand_feet(c,x,z,yaw);c.eq(hipy(c),h,1);c.at(c.jp('spine_05'),(0,None,-.06),1)
STP={**ARMS_DOWN,'root.flexion':0,'thigh.flexion':3,'thigh.abduction':2,'thigh.rotation':5,'shin.flexion':2,'foot.dorsiflexion':0}
def T_lat(c,t):
    stnd(c)
    for sd in('_r','_l'): c.dirto(c.d('hand'+sd,ALONG[sd]),(0,lerp(0,.10,t),-1),.12)
AW={**HW,'root.flexion':.05,'forearm.flexion':.06,'upper_arm.flexion':.06,'upper_arm.abduction':.06,'upper_arm.horizontal':.06,'upper_arm.rotation':.01}
add(Move('lateral','哑铃侧平举',low=0,free=SF+PRESS,w=AW,fixed={**GRIP,'spine.flexion':0,'neck.flexion':0,'scapula.elevation':(-4,-4)},prior={**STP,'root.flexion':3,'upper_arm.horizontal':(20,16),'upper_arm.abduction':(9,88),'upper_arm.rotation':(0,0),'forearm.flexion':(14,16),'radius.supination':(-80,-100)},tg=T_lat,props=[dbs('dbS')],cam=dict(target=(0,.95,0),dist=4.4,yaw=22,pitch=6),main={'deltoid_lateral':1,'deltoid_anterior':.35,'traps':.35}))
def T_rf(c,t):
    stand_feet(c,.12,0,8);c.eq(shz(c),.17,.6)
    for sd in('_r','_l'):
        c.dirto(c.d('hand'+sd,ALONG[sd]),(0,0,-1),.12)
add(Move('rearfly','俯身飞鸟',low=0,free=SF+PRESS,w={**AW,'shin.flexion':.03},fixed={**GRIP,'spine.flexion':-6,'neck.flexion':-8,'scapula.protraction':(16,-14)},prior={**ARMS_DOWN,'root.flexion':68,'thigh.flexion':90,'thigh.abduction':3,'thigh.rotation':5,'shin.flexion':24,'foot.dorsiflexion':0,'upper_arm.horizontal':(70,0),'upper_arm.abduction':(72,84),'upper_arm.rotation':(0,0),'forearm.flexion':(16,18),'radius.supination':-85},tg=T_rf,props=[dbs('dbS')],cam=dict(target=(0,.80,.0),dist=4.1,yaw=150,pitch=22),main={'deltoid_posterior':1,'upper_back':.6,'traps':.5,'rotator_cuff':.5}))
# ---- 手臂
def T_curl(kind):
    def f(c,t):
        stnd(c)
        if kind=='bar': c.bar(.20,None,None,under=True)
        elif kind=='db':
            for sd in('_r','_l'): c.dirto(c.d('hand'+sd,ALONG[sd]),(-SIDE[sd],0,-.25),.05)
    return f
CW={**AW,'radius.supination':.02}
CC=dict(target=(0,.98,0),dist=4.2,yaw=30,pitch=5)
def cpr(sup,rot=0): return {**STP,'upper_arm.flexion':(2,14),'upper_arm.abduction':(6,6),'upper_arm.rotation':rot,'forearm.flexion':(6,132),'radius.supination':sup,'hand.flexion':4}
add(Move('bbcurl','杠铃弯举',low=0,free=SF+CURL,w={**CW,'radius.supination':.004},fixed={**GRIP,'spine.flexion':-2,'neck.flexion':0},prior=cpr(-5),tg=T_curl('bar'),props=[barAt('barbellS')],cam=CC,main={'biceps':1,'brachialis':.8,'forearm_flexors':.4}))
add(Move('dbcurl','哑铃弯举',low=0,free=SF+CURL,w=CW,fixed={**GRIP,'spine.flexion':-2,'neck.flexion':0},prior=cpr(-8,5),tg=T_curl('db'),props=[dbs('dbS')],cam=CC,main={'biceps':1,'brachialis':.8,'forearm_flexors':.35}))
add(Move('hammer','锤式弯举',low=0,free=SF+CURL,w=CW,fixed={**GRIP,'spine.flexion':-2,'neck.flexion':0},prior=cpr(-86,0),tg=T_curl('ham'),props=[dbs('dbS')],cam=CC,main={'brachialis':1,'brachioradialis':1,'biceps':.7,'forearm_extensors':.4}))
def T_oh(c,t):
    stnd(c,.12)
    for sd in('_r','_l'):
        S=SIDE[sd];e=c.jp('forearm'+sd);p=c.a('flat_palm'+sd);c.eq(p[:,0],S*.048,2);c.eq(e[:,0],S*.17,.4);c.dirto(c.d('hand'+sd,BACK[sd]),(S*.25,-1,lerp(-.15,0,t)),.10)
def dbOver(name):
    def f(t,W,T):
        j,o=AN['flat_palm_r'];a=T[j]+qr(W[j],o);j,o=AN['flat_palm_l'];b=T[j]+qr(W[j],o);p=(a+b)/2;p[0]=0;n=-(qr(W[J('hand_r')],BACK['_r'])+qr(W[J('hand_l')],BACK['_l']));n[0]=0;n/=np.linalg.norm(n);R=frame(n,(0,0,1) if abs(n[2])<.9 else (0,1,0));return name,R,p-n*.0705+n*.0
    return f
add(Move('overhead','哑铃颈后臂屈伸',low=0,free=SF+CURL,w={**HW,'root.flexion':.05,'forearm.flexion':.06,'upper_arm.flexion':.03,'upper_arm.abduction':.02,'upper_arm.rotation':.01,'hand.flexion':.004},fixed={**FLAT,'spine.flexion':-3,'neck.flexion':6,'scapula.elevation':8},prior={**STP,'upper_arm.flexion':(166,172),'upper_arm.abduction':(-6,-4),'upper_arm.rotation':(-10,-10),'forearm.flexion':(122,14),'radius.supination':(-30,-40),'hand.flexion':(-60,-75)},tg=T_oh,props=[dbOver('db')],cam=dict(target=(0,1.12,0),dist=4.6,yaw=125,pitch=6),dy=-70,main={'triceps':1}))
