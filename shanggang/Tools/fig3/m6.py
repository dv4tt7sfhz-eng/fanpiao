from m5 import *
# 1.10 补的动作：空手练背和肩、哑铃练小腿，还有几个常见器械
# ---- 低杠划船：身体一条线，脚跟着地
LB=.95
def lowbar():
    m=PR.Mesh();w=1.35;PR.lathe(m,[(-w/2,.0165),(w/2,.0165)],'knurl',n=28,c=(0,LB,0))
    for s in(-1,1): PR.rbox(m,(s*w/2,LB/2+.03,0),(.07,LB+.06,.07),.007,'frame2');PR.rbox(m,(s*w/2,.030,0),(.07,.056,.80),.007,'frame2');PR.tube(m,[(s*w/2,LB*.62,0),(s*w/2,.06,-.34)],.02,'frame2')
    return m
mesh('lowbar',lowbar)
LSPX={'thigh.flexion':0,'thigh.abduction':2,'thigh.rotation':4,'shin.flexion':2}
def T_inv(c,t):
    for sd in('_r','_l'): c.at(c.a('heel'+sd),(SIDE[sd]*.09,.014,1.0),2)
    c.bar(.31,LB,0);s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.eq(s[:,1],lerp(.475,.812,t),2)
add(Move('invrow','低杠划船',low=0,free=['root.flexion','foot.dorsiflexion']+PULL,w={**HW,'root.flexion':.001,'foot.dorsiflexion':.03},fixed={**GRIP,**LSPX,'spine.flexion':(0,-6),'neck.flexion':(6,2),'scapula.protraction':(14,-16)},prior={'root.flexion':(-70,-56),'foot.dorsiflexion':0,'upper_arm.abduction':(60,60),'upper_arm.horizontal':(70,-24),'upper_arm.rotation':(0,0),'forearm.flexion':(5,100),'radius.supination':-150,'hand.flexion':0},root0=(0,.1,.6),tg=T_inv,props=[('lowbar',I3,(0,0,0))],cam=dict(target=(0,.55,.25),dist=4.6,yaw=58,pitch=9),dy=-100,main={'lats':1,'upper_back':1,'biceps':.45,'deltoid_posterior':.5,'traps':.4,'abs':.2}))
# ---- 趴着下拉、趴着展臂
def belly(c): c.at(c.p(*Sx('pelvis',0,.86,.193)),(0,.013,0),2)
def T_ppull(c,t):
    belly(c);c.eq((c.a('instep_r')+c.a('instep_l'))[:,1]/2,.056,1.5);e=ss(t)
    for sd in('_r','_l'):
        S=SIDE[sd];p=c.a('palm'+sd);s=c.jp('upper_arm'+sd);c.eq(p[:,0],S*lerp(.20,.37,e),1);c.eq(p[:,1],lerp(.085,.105,t),1.5);c.eq(p[:,2]-s[:,2],lerp(.555,.02,e),1);c.dirto(c.d('hand'+sd,BACK[sd]),(0,1,0),.15)
PRN={**FLAT,'thigh.abduction':4,'shin.flexion':1,'foot.dorsiflexion':-50}
CPR=dict(target=(0,.20,.15),dist=4.3,yaw=-140,pitch=24)
MT5=('mat',I3,(0,0,.05))
add(Move('pronepull','趴着下拉',low=0,free=['root.flexion']+PULL,w={**HW,'root.flexion':.05,'upper_arm.rotation':.01},fixed={**PRN,'spine.flexion':-17,'neck.flexion':-12,'thigh.flexion':-4,'scapula.elevation':(10,-10),'scapula.protraction':(4,-16)},prior={'root.flexion':84,'upper_arm.abduction':(158,38),'upper_arm.horizontal':(20,-10),'upper_arm.rotation':(20,70),'forearm.flexion':(8,120),'radius.supination':-150,'hand.flexion':0},root0=(0,.2,-.85),tg=T_ppull,props=[MT5],cam=CPR,dy=60,main={'lats':1,'upper_back':.9,'traps':.6,'deltoid_posterior':.5,'lower_back':.45}))
def T_pt(c,t):
    belly(c);c.eq((c.a('instep_r')+c.a('instep_l'))[:,1]/2,.056,1.5)
    for sd in('_r','_l'):
        S=SIDE[sd];p=c.a('palm'+sd);s=c.jp('upper_arm'+sd);c.eq(p[:,1],lerp(.066,.335,t),1.5);c.eq(p[:,2]-s[:,2],.03,1);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,1,0),.12)
add(Move('pronet','趴着展臂',low=0,free=['root.flexion']+PRESS,w={**HW,'root.flexion':.05,'forearm.flexion':.05},fixed={**PRN,'spine.flexion':(-6,-12),'neck.flexion':-10,'thigh.flexion':-3,'scapula.protraction':(12,-18)},prior={'root.flexion':84,'upper_arm.horizontal':(10,-22),'upper_arm.abduction':88,'upper_arm.rotation':0,'forearm.flexion':8,'radius.supination':-60,'hand.flexion':0},root0=(0,.2,-.85),tg=T_pt,props=[MT5],cam={**CPR,'yaw':-150},dy=60,main={'deltoid_posterior':1,'upper_back':1,'traps':.7,'rotator_cuff':.5}))
# ---- 提踵：哑铃、单腿
def calffoot(c,sd,x,t,w=2):
    S=SIDE[sd];h,b=[POS[AN[n+sd][0]]+AN[n+sd][1]+[0,FLOOR,0] for n in('heel','ball')];R=Ry(S*6);p=R@np.array([0,0,b[2]-.11])+[S*x,b[1]+.003,0];c.at(c.a('ball'+sd),p,w);v=qr(c.Q[:,J('toes'+sd)],np.array([[0,1.,0]]));c.dirto(v,(0,1,0),.3);f=qr(c.Q[:,J('toes'+sd)],np.array([[0,0,1.]]));c.dirto(f,R@np.array([0,0,1.]),.3);c.eq(c.a('heel'+sd)[:,1],h[1]+.105*t,1.5)
def T_dbcalf(c,t):
    for sd in('_r','_l'): calffoot(c,sd,.11,t)
    c.at(c.jp('spine_05'),(0,None,lerp(-.055,.015,t)),1);hang(c,.27)
CLF=['thigh.flexion','thigh.abduction','thigh.rotation','shin.rotation','foot.dorsiflexion','foot.inversion','toes.extension']
add(Move('dbcalf','哑铃提踵',low=0,free=['root.flexion']+CLF+CURL,w={**AW,'root.flexion':.05},fixed={**GRIP,'spine.flexion':-1,'neck.flexion':0,'shin.flexion':3},prior={**ARMS_DOWN,'root.flexion':1,'thigh.flexion':4,'foot.dorsiflexion':(0,-35),'toes.extension':(0,35)},tg=T_dbcalf,props=[dbs('db')],cam=dict(target=(0,.80,0),dist=4.2,yaw=142,pitch=6),main={'calves':1,'peroneals':.4}))
def T_onecalf(c,t):
    calffoot(c,'_r',.035,t);c.eq(c.jp('thigh_r')[:,0],-.075,.6);c.at(c.jp('spine_05'),(-.02,None,lerp(-.055,.015,t)),1)
    for sd in('_r','_l'): S=SIDE[sd];c.eq(c.a('palm'+sd),c.p(*Sx('pelvis',S*.168,.925,.10)),1)
add(Move('onecalf','单腿提踵',low=0,free=['root.flexion','root.side_bend']+one(CLF,'_r')+CURL,w={**HW,'root.flexion':.05,'root.side_bend':.03,'hand.flexion':.01,'hand.deviation':.01},fixed={**{k+'.flexion':v*.6 for k,v in FIST.items()},'spine.flexion':-1,'neck.flexion':0,'shin_r.flexion':3,'thigh_l.flexion':12,'thigh_l.abduction':0,'shin_l.flexion':72,'foot_l.dorsiflexion':-25},prior={'root.flexion':1,'root.side_bend':0,'thigh_r.flexion':4,'foot_r.dorsiflexion':(0,-35),'toes_r.extension':(0,35),'upper_arm.flexion':-25,'upper_arm.abduction':40,'upper_arm.rotation':-35,'forearm.flexion':95,'radius.supination':-100,'hand.flexion':-20},tg=T_onecalf,props=[],cam=dict(target=(0,.80,0),dist=4.2,yaw=146,pitch=6),main={'calves':1,'peroneals':.5}))
# ---- 哑铃罗马尼亚硬拉
def T_dbrdl(c,t):
    stand_feet(c,.12,0,8);c.eq(shz(c),lerp(-.03,.10,t),.6)
    for sd in('_r','_l'): c.at(c.a('palm'+sd),(SIDE[sd]*lerp(.20,.165,t),None,lerp(.115,.075,t)),2);c.dirto(c.d('hand'+sd,ALONG[sd]),(SIDE[sd],0,-.45),.13)
add(Move('dbrdl','哑铃罗马尼亚硬拉',low=1,free=SF+CURL,w={**KN,'forearm.flexion':.06},fixed={**GRIP,'spine.flexion':-6,'neck.flexion':(0,-12),'scapula.protraction':-2},prior={**ARMS_DOWN,'forearm.flexion':4,'radius.supination':-130,'root.flexion':(2,70),'thigh.flexion':(6,88),'thigh.abduction':3,'thigh.rotation':6,'shin.flexion':(8,20),'foot.dorsiflexion':0},tg=T_dbrdl,props=[dbs('db')],cam=dict(target=(0,.78,-.05),dist=4.1,yaw=55,pitch=7),main={'hamstrings':1,'glutes':.9,'lower_back':.45}))
# ---- 双杠臂屈伸
DP=1.28
def dipbars():
    m=PR.Mesh()
    for s in(-1,1):
        PR.tube(m,[(s*.275,DP,-.42),(s*.275,DP,.42)],.019,'steel',n=20)
        for z in(-.34,.34): PR.rbox(m,(s*.275,DP/2,z),(.050,DP-.02,.050),.007,'frame2')
        PR.rbox(m,(s*.275,.028,0),(.055,.052,1.10),.007,'frame2')
    PR.rbox(m,(0,.028,-.50),(.60,.052,.055),.007,'frame2');PR.rbox(m,(0,.50,-.34),(.50,.045,.045),.006,'frame2');return m
mesh('dipbars',dipbars)
def T_dip(c,t):
    for sd in('_r','_l'): c.grip(sd,(SIDE[sd]*.275,DP+.018,.02),(0,0,-1))
    s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.eq(s[:,1],lerp(DP+.555,DP+.265,t),2);c.eq(s[:,2],lerp(.03,.12,t),1.2)
add(Move('dips','双杠臂屈伸',low=1,free=CURL,w=HW,fixed={**GRIP,'thigh.abduction':3,'thigh.rotation':3,'root.flexion':(8,26),'spine.flexion':(2,8),'neck.flexion':(-4,-8),'thigh.flexion':(8,14),'shin.flexion':78,'foot.dorsiflexion':-25,'scapula.elevation':(-8,2),'scapula.protraction':(4,-6)},prior={'upper_arm.flexion':(6,-52),'upper_arm.abduction':(8,14),'upper_arm.rotation':-5,'forearm.flexion':(5,95),'radius.supination':-80,'hand.flexion':0},root0=(0,.55,-.05),tg=T_dip,props=[('dipbars',I3,(0,0,0))],cam=dict(target=(0,1.18,.0),dist=4.7,yaw=48,pitch=5),dy=-110,main={'triceps':1,'chest':.9,'deltoid_anterior':.6}))
# ---- 坐姿划船：下面的滑轮
CRP=np.array([0,.62,1.02])
def rowm():
    m=PR.Mesh();PR.pad(m,(0,.40-.035,-.10),(.34,.07,.62));PR.rbox(m,(0,.17,-.10),(.060,.30,.060),.006,'frame2');PR.rbox(m,(0,.030,.36),(.060,.056,1.75),.006,'frame2');PR.rbox(m,(0,.030,-.34),(.50,.056,.060),.006,'frame2')
    R=Rx(-68)
    for s in(-1,1): PR.rbox(m,(s*.165,.30,.735),(.15,.30,.022),.006,'rubber',Rx(-18));PR.rbox(m,(s*.165,.17,.78),(.045,.045,.10),.005,'frame2')
    PR.rbox(m,(0,.17,.80),(.42,.05,.05),.006,'frame2')
    PR.stack(m,0,1.34,1.05,.30,13)
    for s in(-1,1): PR.rbox(m,(s*.205,.86,1.34),(.055,1.72,.075),.007,'frame2')
    PR.rbox(m,(0,1.71,1.34),(.465,.06,.075),.007,'frame2');PR.rbox(m,(0,.62,1.20),(.055,.07,.34),.006,'frame2');PR.lathe(m,[(-.013,.0),(-.013,.05),(-.009,.053),(-.004,.046),(.004,.046),(.009,.053),(.013,.05),(.013,0)],'rubber2',n=36,c=(0,.62,1.045));PR.rbox(m,(0,.80,1.255),(.38,1.30,.006),.002,'frame');return m
mesh('rowm',rowm);mesh('vbar',lambda:PR.vbar())
RBEL=Sx('spine_01',0,1.0,.235)
def T_crow(c,t):
    e=ss(t)
    for sd in('_r','_l'):
        S=SIDE[sd];c.at(c.a('seat'+sd),(S*.04,.396,-.12),2);h=c.a('heel'+sd);b=c.a('ball'+sd);c.at(h,(S*.165,.235,.700),1.2);c.at(b,(S*.165,.360,.690),1)
    s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;b=c.p(*RBEL)
    for sd in('_r','_l'):
        S=SIDE[sd];p=c.a('palm'+sd);c.eq(p[:,0],S*.085,2);c.eq(p[:,1],(s[:,1]-.19)*(1-e)+(b[:,1]+.02)*e,2);c.eq(p[:,2],(s[:,2]+.535)*(1-e)+(b[:,2]+.03)*e,2);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,-1,-.25*0),.12)
def vb(t,W,T):
    a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;a[0]=0;d=CRP-a;d/=np.linalg.norm(d);R=np.stack([np.array([1,0,0.]),d,np.cross([1,0,0.],d)],1);return [('vbar',R,a+d*.02),seg('cable',a+d*.135,CRP)]
add(Move('cablerow','坐姿划船',low=0,free=LEGS+CURL,w={**HW,'thigh.rotation':.02,'thigh.abduction':.02},fixed={**GRIP,'root.flexion':(8,-5),'spine.flexion':(2,-8),'neck.flexion':(-6,-2),'scapula.protraction':(16,-16),'scapula.elevation':(2,-6)},prior={**ARMS_DOWN,'thigh.flexion':82,'thigh.abduction':6,'thigh.rotation':2,'shin.flexion':38,'foot.dorsiflexion':0,'upper_arm.flexion':(72,-32),'upper_arm.abduction':(0,8),'upper_arm.rotation':0,'forearm.flexion':(6,92),'radius.supination':-80},root0=(0,-.45,-.15),tg=T_crow,props=[('rowm',I3,(0,0,0)),vb],cam=dict(target=(0,.72,.30),dist=4.9,yaw=128,pitch=11),dy=-75,main={'lats':1,'upper_back':1,'traps':.5,'biceps':.4,'deltoid_posterior':.45}))
# ---- 上斜哑铃卧推
IA=32
mesh('bench32',lambda:PR.bench(.43,back=IA,seat=8))
IR=Rx(IA)
def ip(x,up,al): return np.array([x,0,0])+np.array([0,.43,.03])+IR@np.array([0,up,-al])      # 靠背上的位置：离背多高、往上多远
def T_inc(c,t):
    c.at(c.p(*TH),ip(0,-.004,.455),2);c.at(c.p(*BK),ip(0,.0,.075),1.2)
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*.24,0,.55),18,.8)
    g=lerp(.405,.215,ss(t)**1.2);s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;y=s[:,1]+lerp(.135,.565,t);z=s[:,2]+lerp(.16,.035,ss(t,0,.85))
    for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,0],SIDE[sd]*g,2);c.eq(p[:,1],y,2);c.eq(p[:,2],z,2);c.dirto(c.d('hand'+sd,ALONG[sd]),(SIDE[sd],0,lerp(.30,.05,t)),.13)
    c.stack(.30*(1-t)+.02)
add(Move('incline','上斜哑铃卧推',free=['root.flexion','neck.flexion']+LEGS+PRESS,w=HW,fixed=fx(LIE,'root.flexion','neck.flexion'),prior={**LPR,'root.flexion':-(90-IA),'thigh.flexion':62,'thigh.abduction':16,'shin.flexion':78,'neck.flexion':8},root0=(0,-.35,-.05),tg=T_inc,props=[('bench32',I3,(0,0,0)),dbs('db')],cam=dict(target=(0,.72,-.02),dist=4.5,yaw=38,pitch=11),main={'chest':1,'deltoid_anterior':.85,'triceps':.45}))
# ---- 面拉：绳子拉到脸前
def rope():
    m=PR.Mesh();PR.tube(m,[(0,0,0),(0,-.03,0)],.012,'chrome');return m
mesh('ropehub',rope)
def ropeS():
    m=PR.Mesh();PR.lathe(m,[(0,.0125),(1,.0125)],'rubber2',axis='y',n=14);return m
mesh('rope',ropeS)
def ropeK():
    m=PR.Mesh();PR.lathe(m,[(-.022,0),(-.022,.016),(-.016,.022),(.016,.022),(.022,.016),(.022,0)],'rubber2',axis='y',n=20);return m
mesh('ropeend',ropeK)
FPZ=-.62
def T_fp(c,t):
    stand_feet(c,.13,FPZ,10);c.eq(hipy(c),.870,1);c.at(c.jp('spine_05'),(0,None,FPZ-lerp(.03,.09,t)),1);h=c.jp('head');s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;e=ss(t)
    for sd in('_r','_l'):
        S=SIDE[sd];p=c.a('palm'+sd);c.eq(p[:,0],S*lerp(.055,.225,e),2);c.eq(p[:,1],s[:,1]+lerp(.20,.21,e),2);c.eq(p[:,2],s[:,2]+lerp(.525,.145,e),2);c.dirto(c.d('hand'+sd,ALONG[sd]),(S*lerp(-.1,.35,t)*-1,-1,-lerp(.25,.05,t)),.10)
        el=c.jp('forearm'+sd);c.eq(el[:,1],s[:,1]+lerp(.10,.04,e),.5*t)
def fpr(t,W,T):
    a,b=palm(W,T,'_r'),palm(W,T,'_l');m=(a+b)/2;m[0]=0;d=PUL-m;d/=np.linalg.norm(d);k=lerp(.16,.12,t);hub=m+d*k;o=[seg('cable',hub,PUL),('ropehub',I3,hub)]
    for p in(a,b): u=p-hub;u/=np.linalg.norm(u);en=p+u*.055;o+=[seg('rope',hub,en),('ropeend',seg('rope',hub,en)[1]/np.array([1,np.linalg.norm(en-hub),1]),en)]
    return o
add(Move('facepull','面拉',low=0,free=SF+PRESS,w={**HW,'root.flexion':.05},fixed={**GRIP,'spine.flexion':(0,-5),'neck.flexion':(-4,-4),'scapula.protraction':(14,-16),'scapula.elevation':(4,-2)},prior={**ARMS_DOWN,'root.flexion':(0,-4),'thigh.flexion':8,'thigh.abduction':3,'thigh.rotation':6,'shin.flexion':10,'foot.dorsiflexion':2,'upper_arm.horizontal':(85,2),'upper_arm.abduction':(92,88),'upper_arm.rotation':(20,70),'forearm.flexion':(6,112),'radius.supination':-80,'hand.flexion':0},root0=(0,FLOOR,FPZ-.1),tg=T_fp,props=[('towerS',TW,(0,0,0)),fpr],cam=dict(target=(0,1.12,-.15),dist=5.1,yaw=140,pitch=7),dy=-95,main={'deltoid_posterior':1,'upper_back':.8,'rotator_cuff':.8,'traps':.6}))
# ---- 折刀俯卧撑
def T_pike(c,t):
    for sd in('_r','_l'):
        S=SIDE[sd];c.at(c.a('ball'+sd),(S*.10,.026,-1.17),2);toeflat(c,sd);c.flat(sd,(S*.24,.016,0),(-S*.10,0,1),wd=.15)
    s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.eq(s[:,1],lerp(.545,.305,t),2);c.eq(s[:,2],lerp(-.165,.02,t),1.2);c.eq(hipy(c),lerp(.79,.67,t),1)
add(Move('pike','折刀俯卧撑',low=1,free=['root.flexion','thigh.flexion','shin.flexion','foot.dorsiflexion','toes.extension']+PRESS,w={**FW,'root.flexion':.004,'thigh.flexion':.004,'shin.flexion':.01,'foot.dorsiflexion':.05},fixed={**FLAT,'spine.flexion':(-4,2),'neck.flexion':(8,-6),'thigh.abduction':3,'scapula.protraction':(6,0),'scapula.elevation':(12,-4)},prior={'root.flexion':(128,132),'thigh.flexion':(82,86),'shin.flexion':10,'foot.dorsiflexion':-5,'toes.extension':60,'upper_arm.horizontal':(40,25),'upper_arm.abduction':(150,88),'upper_arm.rotation':(20,40),'forearm.flexion':(6,98),'radius.supination':-150,'hand.flexion':(-60,-75)},root0=(0,.1,-.75),tg=T_pike,props=[('mat',I3,(0,0,-.55))],cam=dict(target=(0,.40,-.52),dist=4.6,yaw=55,pitch=11),dy=-110,main={'deltoid_anterior':1,'deltoid_lateral':.7,'triceps':.7,'chest':.35}))
# ---- 腿举：躺着往斜上方蹬
LA=45
SR=Rx(-LA);LPO=np.array([0,.965,.185])      # 踏板最低的位置
def spos(t): return LPO+SR@np.array([0,0,lerp(.0,.345,t)])
def lpframe():
    m=PR.Mesh();R=Rx(-LA)
    PR.pad(m,(0,.30,.10),(.40,.075,.36),Rx(-14));B=Rx(28);PR.pad(m,np.array([0,.345,-.08])+B@np.array([0,.0,-.42]),(.40,.075,.82),B)
    PR.rbox(m,(0,.12,.0),(.07,.24,.07),.006,'frame2');PR.rbox(m,(0,.36,-.62),(.07,.72,.07),.006,'frame2');PR.rbox(m,(0,.030,.03),(.07,.056,1.33),.006,'frame2')
    for z in(-.62,.68): PR.rbox(m,(0,.030,z),(.80,.056,.07),.006,'frame2')
    for s in(-1,1):
        c=LPO+SR@np.array([s*.36,-.02,.085]);a=c+SR@np.array([0,0,-.20]);b=c+SR@np.array([0,0,.60]);PR.tube(m,[a,b],.021,'chrome',n=20);PR.rbox(m,(s*.36,a[1]/2,a[2]),(.06,a[1]+.03,.065),.006,'frame2');PR.rbox(m,(s*.36,b[1]/2,b[2]+.02),(.065,b[1]+.04,.065),.006,'frame2');PR.rbox(m,(s*.36,.030,(a[2]+b[2])/2),(.065,.056,b[2]-a[2]+.10),.006,'frame2')
        PR.tube(m,[(s*.255,.27,.02),(s*.255,.40,.02),(s*.255,.40,.13)],.014,'chrome',fil=.03)
    return m
def lpsled():
    """原点：踏板中间；法线朝着人（-z 方向再转 45 度）"""
    m=PR.Mesh();PR.rbox(m,(0,0,.018),(.62,.46,.030),.008,'rubber');PR.rbox(m,(0,0,.055),(.70,.10,.05),.006,'frame2');PR.rbox(m,(0,-.16,.055),(.70,.06,.05),.006,'frame2')
    for s in(-1,1):
        PR.rbox(m,(s*.36,-.02,.075),(.075,.30,.085),.008,'frame2');L=.17;PR.lathe(m,[(s*.40,.0245),(s*(.40+L),.0245),(s*(.40+L),0)][::s],'chrome',n=24,c=(0,-.02,.085));m.join(PR.plate(.225,.052),t=(s*.435,-.02,.085))
    return m
mesh('lpframe',lpframe);mesh('lpsled',lpsled)
def T_lp(c,t):
    B=Rx(28);c.at(c.p(*TH),np.array([0,.345,-.08])+B@np.array([0,.04,-.56]),2);
    for sd in('_r','_l'):
        S=SIDE[sd];c.at(c.a('seat'+sd),(S*.05,.352,.045),1.5);o=spos(t)
        h=o+SR@np.array([S*.15,-.09,-.004]);b=o+SR@np.array([S*.175,.085,-.004]);c.at(c.a('heel'+sd),h,1.5);c.at(c.a('ball'+sd),b,1.5)
        c.grip(sd,(S*.255,.408,.085),(0,0,-1),1.2,.08)
add(Move('legpress','腿举',low=0,free=['root.flexion']+LEGS+CURL,w={**HW,'root.flexion':.02,'shin.rotation':.02,'thigh.rotation':.02,'thigh.abduction':.04,'foot.inversion':.02},fixed={**GRIP,'spine.flexion':(6,2),'neck.flexion':18,'scapula.protraction':0},prior={**ARMS_DOWN,'root.flexion':-62,'thigh.flexion':(132,88),'thigh.abduction':12,'thigh.rotation':10,'shin.flexion':(96,8),'foot.dorsiflexion':(8,0),'upper_arm.flexion':0,'upper_arm.abduction':10,'forearm.flexion':20,'radius.supination':-80},root0=(0,-.45,.05),tg=T_lp,props=[('lpframe',I3,(0,0,0)),lambda t,W,T:('lpsled',SR,spos(t))],cam=dict(target=(0,.75,.10),dist=4.6,yaw=-150,pitch=15),dy=205,main={'quads':1,'glutes':.8,'adductors':.4,'hamstrings':.3}))
ORDER=[]
_AFTER=dict(calf=['dbcalf','onecalf'],legcurl=['legpress'],rdl=['dbrdl'],dbbench=['incline'],pushup=['dips','pike'],dbrow=['cablerow','invrow','pronepull'],rearfly=['facepull','pronet'])
from m5 import ORDER as _O
for k in _O: ORDER.append(k);ORDER+=_AFTER.get(k,[])
assert set(ORDER)|{'stand'}==set(MV),set(ORDER)^set(MV)
