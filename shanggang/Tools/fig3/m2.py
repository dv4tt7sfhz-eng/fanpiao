from m1 import *
ARMS_DOWN={'upper_arm.flexion':0,'upper_arm.abduction':4,'upper_arm.rotation':0,'forearm.flexion':8,'radius.supination':-80,'hand.flexion':0,'hand.deviation':0}
KN={**HW,'root.flexion':.05,'shin.flexion':.03}
shz=lambda c:(c.jp('upper_arm_r')[:,2]+c.jp('upper_arm_l')[:,2])/2
# ---- 罗马尼亚硬拉、硬拉、划船
def T_rdl(c,t):
    stand_feet(c,.12,0,8);c.bar(.27,None,lerp(.072,.045,t));c.eq(shz(c),lerp(-.03,.10,t),.6)
add(Move('rdl','罗马尼亚硬拉',low=1,free=SF+CURL,w={**KN,'forearm.flexion':.06},fixed={**GRIP,'spine.flexion':-6,'neck.flexion':(0,-12),'scapula.protraction':-4},prior={**ARMS_DOWN,'forearm.flexion':3,'radius.supination':-150,'root.flexion':(2,70),'thigh.flexion':(6,88),'thigh.abduction':3,'thigh.rotation':6,'shin.flexion':(8,20),'foot.dorsiflexion':0},tg=T_rdl,props=[barAt('barbellL')],cam=dict(target=(0,.78,-.05),dist=4.1,yaw=55,pitch=7),main={'hamstrings':1,'glutes':.9,'lower_back':.45}))
def T_dl(c,t):
    stand_feet(c,.12,0,8);y=keys(t,(0,.2255),(.45,.47),(1,.834));z=keys(t,(0,.055),(.45,.06),(1,.078));c.bar(.28,y,z);c.eq(shz(c),keys(t,(0,.13),(.45,.10),(1,-.03)),.4)
add(Move('deadlift','硬拉',low=0,free=SF+CURL,w={**HW,'root.flexion':.03,'shin.flexion':.01,'forearm.flexion':.1},fixed={**GRIP,'spine.flexion':-5,'neck.flexion':(-14,0),'scapula.protraction':0},prior={**ARMS_DOWN,'forearm.flexion':3,'radius.supination':-150,'root.flexion':lambda t:keys(t,(0,70),(.45,56),(1,0)),'thigh.flexion':lambda t:keys(t,(0,118),(.45,80),(1,4)),'thigh.abduction':6,'thigh.rotation':8,'shin.flexion':lambda t:keys(t,(0,75),(.45,30),(1,4)),'foot.dorsiflexion':lambda t:keys(t,(0,14),(.45,4),(1,0))},tg=T_dl,props=[barAt('barbellL')],cam=dict(target=(0,.72,0),dist=4.2,yaw=50,pitch=8),main={'glutes':1,'hamstrings':.9,'quads':.5,'lower_back':.8,'traps':.4,'forearm_flexors':.3}))
BELLY=Sx('spine_01',0,.955,.222)
def T_row(c,t):
    stand_feet(c,.13,0,8);b=c.p(*BELLY);a=(c.a('palm_r')+c.a('palm_l'))/2;c.bar(.27,None,None);c.eq(shz(c),.13,.6)
    e=ss(t,0,1);y0=c.jp('upper_arm_r')[:,1]-.565;c.eq(a[:,1],y0*(1-e)+(b[:,1])*e,2);c.eq(a[:,2],.09*(1-e)+(b[:,2]+.03)*e,2)
add(Move('row','杠铃划船',low=0,free=SF+CURL,w={**KN,'forearm.flexion':.002},fixed={**GRIP,'spine.flexion':-5,'neck.flexion':-10,'scapula.protraction':(14,-16)},prior={**ARMS_DOWN,'forearm.flexion':(4,95),'upper_arm.flexion':(50,-45),'upper_arm.abduction':(4,30),'radius.supination':-150,'root.flexion':56,'thigh.flexion':80,'thigh.abduction':4,'thigh.rotation':6,'shin.flexion':28,'foot.dorsiflexion':6},tg=T_row,props=[barAt('barbell')],cam=dict(target=(0,.75,0),dist=4.0,yaw=140,pitch=12),main={'lats':1,'upper_back':1,'traps':.7,'biceps':.4,'deltoid_posterior':.5,'lower_back':.3}))
# ---- 臀推、臀桥
mesh('benchx',lambda:PR.bench(.40,L=1.15))
def hpad():
    m=PR.Mesh();PR.lathe(m,[(-.21,.0145),(-.21,.040),(-.204,.046),(.204,.046),(.21,.040),(.21,.0145)],'mat',n=36);return m
mesh('hpad',hpad)
SCP_=Sx('spine_04',0,1.155,-.0265);HIPF=Sx('pelvis',0,.850,.236)
def T_ht(c,t):
    c.at(c.p(*SCP_),(0,.402,.095),2)
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*.17,0,.86),14,1)
    b=c.p(*HIPF);c.bar(.37,None,None)
    for sd in('_r','_l'): c.eq(c.a('palm'+sd)[:,1:],b[:,1:],2)
def barHip(name):
    def f(t,W,T): j,o=HIPF;p=T[j]+qr(W[j],o);p[0]=0;return [(name,I3,p),('hpad',I3,p)]
    return f
add(Move('hipthrust','臀推',low=0,free=LEGS+CURL,w=HW,fixed={**GRIP,'root.flexion':(-48,-90),'spine.flexion':(4,-2),'neck.flexion':(24,40)},prior={**ARMS_DOWN,'upper_arm.abduction':30,'upper_arm.flexion':(-5,10),'forearm.flexion':35,'radius.supination':-150,'thigh.flexion':(70,2),'thigh.abduction':10,'thigh.rotation':10,'shin.flexion':90,'foot.dorsiflexion':5},root0=(0,-.0,-.4),tg=T_ht,props=[('benchx',Ry(90),(0.12,0,0)),barHip('barbellS')],cam=dict(target=(0,.42,.45),dist=4.0,yaw=60,pitch=14),main={'glutes':1,'hamstrings':.5,'quads':.35}))
def T_bridge(c,t):
    c.at(c.p(*Sx('spine_05',0,1.25,-.031)),(0,.014,-.45),2);c.at(c.p(*HD),(None,.013,None),1.5)
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*.12,.012,.35),6,1);c.flat(sd,(SIDE[sd]*.30,.016,.02),(0,0,1),wd=.15)
MATP=('mat',I3,(0,0,0))
add(Move('bridge','臀桥',low=0,free=LEGS+CURL+['neck.flexion'],w={**HW,'upper_arm.abduction':.02,'upper_arm.rotation':.02,'upper_arm.flexion':.01},fixed={**FLAT,'root.flexion':(-88,-117),'spine.flexion':(0,-2)},prior={**ARMS_DOWN,'neck.flexion':(5,30),'upper_arm.abduction':18,'upper_arm.flexion':(0,-28),'upper_arm.rotation':-25,'forearm.flexion':5,'radius.supination':-150,'thigh.flexion':(50,-2),'thigh.abduction':4,'thigh.rotation':4,'shin.flexion':(105,85),'foot.dorsiflexion':0},root0=(0,.05,.4),tg=T_bridge,props=[MATP],cam=dict(target=(0,.25,0),dist=3.7,yaw=62,pitch=14),main={'glutes':1,'hamstrings':.5}))
# ---- 提踵
def T_calf(c,t):
    for sd in('_r','_l'):
        S=SIDE[sd];h,b=[POS[AN[n+sd][0]]+AN[n+sd][1]+[0,FLOOR,0] for n in('heel','ball')];o=np.array([S*.11-b[0]*1.0,0,-.175+.065]);R=Ry(S*6);p=R@np.array([0,0,b[2]-.11])+[S*.12,b[1]+.003,0];c.at(c.a('ball'+sd),p,2);v=qr(c.Q[:,J('toes'+sd)],np.array([[0,1.,0]]));c.dirto(v,(0,1,0),.3);f=qr(c.Q[:,J('toes'+sd)],np.array([[0,0,1.]]));c.dirto(f,R@np.array([0,0,1.]),.3);hh=c.a('heel'+sd);c.eq(hh[:,1],h[1]+.105*t,1.5)
    b=c.p(*BARB);c.at(b,(0,None,lerp(-.12,-.055,t)),1);c.bar(.36,None,None)
    for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,1:],b[:,1:],2)
add(Move('calf','杠铃提踵',low=0,free=['thigh.flexion','thigh.abduction','thigh.rotation','shin.rotation','foot.dorsiflexion','foot.inversion','toes.extension']+BSA,w=HW,fixed={**BSX,'root.flexion':4,'spine.flexion':-3,'neck.flexion':0,'shin.flexion':3},prior={**BSP,'thigh.flexion':5,'foot.dorsiflexion':(0,-35),'toes.extension':(0,35)},tg=T_calf,props=[barBack('barbellS')],cam=dict(target=(0,.8,0),dist=4.3,yaw=140,pitch=6),main={'calves':1,'peroneals':.4}))
# ---- 哑铃腿部
def hang(c,x,z=None):
    for sd in('_r','_l'): c.at(c.a('palm'+sd),(SIDE[sd]*x,None,z),1);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,0,-1),.3)
def T_sumo(c,t):
    stand_feet(c,.37,0,38);c.eq(hipy(c),lerp(.815,.50,t),2);c.eq(shz(c),lerp(-.02,.05,t),.8)
    sh=c.jp('upper_arm_r')[:,1];y=sh-.60;z=lerp(.10,.13,t)
    for sd in('_r','_l'):
        S=SIDE[sd];p=c.a('palm'+sd);c.eq(p[:,0],S*.082,2);c.eq(p[:,2],z,2);c.eq(p[:,1]-sh,-.565,.6);c.dirto(c.d('hand'+sd,BACK[sd]),(S,0,.15),.25)
HOOK={**{f+'_01.flexion':18 for f in('index','middle','ring','little')},**{f+'_02.flexion':72 for f in('index','middle','ring','little')},**{f+'_03.flexion':35 for f in('index','middle','ring','little')},'thumb_01.flexion':5,'thumb_01.abduction':30}
def dbHang(name,dy=0):
    def f(t,W,T): a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;a[0]=0;return name,Rz(90),a+np.array([0,-.068-.031+dy,0])
    return f
add(Move('sumo','哑铃相扑蹲',low=1,free=SF+CURL,w={**HW,'root.flexion':.02},fixed={**HOOK,'spine.flexion':-4},prior={**ARMS_DOWN,'forearm.flexion':6,'radius.supination':-80,'upper_arm.abduction':-8,'root.flexion':(2,16),'thigh.flexion':(8,80),'thigh.abduction':(26,42),'thigh.rotation':(32,38),'shin.flexion':(5,85),'foot.dorsiflexion':(0,12)},tg=T_sumo,props=[dbHang('dbL')],cam=dict(target=(0,.80,0),dist=4.1,yaw=24,pitch=8),main={'adductors':1,'glutes':1,'quads':.6}))
mesh('benchlow',lambda:PR.bench(.42,L=1.05))
def T_bulg(c,t):
    c.foot('_r',(-.09,0,.27),4,1);c.at(c.a('instep_l'),(.10,.432,-.60),2);v=qr(c.Q[:,J('foot_l')],np.array([[0,0,1.]]));c.dirto(v,(0,-.30,-1),.12)
    c.eq(c.jp('thigh_r')[:,1],lerp(.80,.475,t),2);c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,lerp(-.03,-.10,t),1);hang(c,.27);k=c.a('knee_l');
SFr=one(LEGS,'_r');SFl=one(LEGS,'_l')
add(Move('bulgarian','保加利亚分腿蹲',low=1,free=['root.flexion']+SFr+SFl+CURL,w={**HW,'root.flexion':.05,'thigh_l.rotation':.05,'thigh_l.abduction':.05,'foot_l.inversion':.05},fixed={**GRIP,'spine.flexion':-3},prior={**ARMS_DOWN,'root.flexion':(6,16),'thigh_r.flexion':(20,95),'shin_r.flexion':(20,95),'thigh_l.flexion':(-15,-5),'shin_l.flexion':(80,105),'foot_l.dorsiflexion':-30,'foot_r.dorsiflexion':10},tg=T_bulg,props=[('benchlow',Ry(90),(.10,0,-.60)),dbs('db')],cam=dict(target=(0,.75,-.12),dist=4.1,yaw=52,pitch=9),main={'quads':1,'glutes':1,'adductors':.35}))
CLASP={**SOFT}
def T_air(c,t):
    stand_feet(c,.16,0,16);c.eq(hipy(c),lerp(.878,.475,t),2);c.eq((c.jp('spine_04')[:,2]),lerp(-.05,.02,t),.3);b=c.p(*Sx('spine_04',0,1.22,.33+.0))
    for sd in('_r','_l'): S=SIDE[sd];p=c.a('palm'+sd);c.eq(p[:,0],S*.030,2);c.eq(p[:,1:],b[:,1:],1.5);c.dirto(c.d('hand'+sd,BACK[sd]),(S,-.3,.5),.2)
add(Move('airsquat','徒手深蹲',low=1,free=SF+CURL,w={**HW,'root.flexion':.05,'thigh.abduction':.05,'thigh.rotation':.03,'foot.inversion':.02},fixed={**grip(.55),'spine.flexion':-3,'neck.flexion':(0,-10)},prior={**SPR,'root.flexion':(2,36),'upper_arm.flexion':40,'upper_arm.abduction':12,'upper_arm.rotation':-35,'forearm.flexion':105,'radius.supination':-80,'hand.flexion':0},tg=T_air,props=[],cam=CS,main={'quads':1,'glutes':1,'adductors':.35}))
