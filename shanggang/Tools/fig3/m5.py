from m4 import *
def K(t,*k): return keys(t,*k)
def ballfoot(c,sd,x,y,z,hl,w=1.5,yaw=4):
    """前脚掌在 (x,y,z)，脚跟比平放高 hl"""
    S=SIDE[sd];b=c.a('ball'+sd);h=c.a('heel'+sd);toeflat(c,sd,.12*max(0,1-abs(y-FLOOR+.073)*30));c.at(b,(S*x,y-.0012,z),w);c.eq(h[:,1]-b[:,1],hl+.006,w);
    d=np.sqrt(max(.125**2-hl**2,1e-4));c.eq(h[:,0]-b[:,0],-S*(np.sin(np.radians(yaw))*d-.045),w*.6)
def lunge_par(t,walk,St=.66):
    """t 0..1 = 右一步 + 左一步。返回：前腿是哪边、各脚位置、骨盆"""
    h=t*2;k=int(h)%2;u=h-int(h)
    if walk:
        fz=K(u,(0,0),(.06,0),(.30,St),(1,St));fy=.05*np.sin(np.pi*np.clip(u/.30,0,1))**1.0;fh=0
        rz=K(u,(0,0),(.70,0),(1,St));ry=.06*np.sin(np.pi*np.clip((u-.70)/.30,0,1));rh=K(u,(0,0),(.12,.0),(.32,.075),(.52,.105),(.70,.10),(.88,.02),(1,0))
        pz=K(u,(0,0),(.32,St*.50),(.62,St*.52),(1,St));py=K(u,(0,.876),(.30,.80),(.52,.50),(.58,.50),(1,.876))
        base=(int(h)*St);cont=1-ss(u,.62,.86)
    else:
        fz=K(u,(0,0),(.04,0),(.26,St),(.72,St),(.96,0),(1,0));fy=.05*(np.sin(np.pi*np.clip((u-.04)/.22,0,1))+np.sin(np.pi*np.clip((u-.72)/.24,0,1)));fh=0
        rz=0;ry=0;rh=K(u,(0,0),(.10,0),(.28,.075),(.46,.105),(.56,.105),(.72,.07),(.92,0),(1,0))
        pz=K(u,(0,0),(.28,St*.50),(.70,St*.48),(1,0));py=K(u,(0,.876),(.26,.80),(.47,.50),(.53,.50),(.74,.80),(1,.876));base=0;cont=1
    return k,u,fz+base,fy,fh,rz+base,ry,rh,pz+base,py,cont
def T_lunge(walk):
    def f(c,t):
        k,u,fz,fy,fh,rz,ry,rh,pz,py,cont=lunge_par(t,walk);F,R=('_r','_l') if k==0 else('_l','_r')
        ballfoot(c,F,.10,FLOOR-.075+.002+fy,fz+.06,fh);ballfoot(c,R,.10,FLOOR-.075+.002+ry,rz+.06,rh)
        c.eq(hipy(c),py,2);c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,pz-.03,2);c.at(c.T[:,J('spine_05')],(0,None,None),1)
        if walk: 
            for sd in('_r','_l'): c.dirto(c.d('hand'+sd,ALONG[sd]),(0,0,-1),.12)
        else:
            for sd in('_r','_l'): S=SIDE[sd];c.eq(c.a('palm'+sd),c.p(*Sx('pelvis',S*.168,.925,.10)),1)
    return f
def lpr(walk,name):
    j,ang=name.split('.')
    def f(t):
        k,u,fz,fy,fh,rz,ry,rh,pz,py,cont=lunge_par(t,walk);side='_r' if j.endswith('_r') else '_l';front=(side=='_r')==(k==0);d=np.clip((.876-py)/.376,0,1)
        if ang=='extension': return 0. if front else np.degrees(np.arcsin(min(rh/.139,1)))*cont
        if j.startswith('thigh') and ang=='flexion': return 5+88*d if front else 5-12*d
        if j.startswith('shin') and ang=='flexion': return 5+92*d if front else 5+95*d
        if ang=='dorsiflexion': return 5 if front else -10*(1-cont)
        return 0.
    return f
LGX=['toes_r.extension','toes_l.extension'];LGF=SFr+SFl+LGX
LGW={**{a:.02 for a in LGF if 'rotation' in a or 'abduction' in a or 'inversion' in a},**{a:.004 for a in LGF if a.endswith('flexion')},'toes_r.extension':.02,'toes_l.extension':.02}
add(Move('lunge','哑铃弓步走',loop=True,secs=6.0,n=49,stride=1.32,low=.27,free=LGF+CURL,w={**HW,**LGW,'upper_arm.flexion':.05,'upper_arm.abduction':.05,'forearm.flexion':.05,'upper_arm.rotation':.02},fixed={**GRIP,'root.flexion':4,'spine.flexion':-1},prior={**{a:lpr(True,a) for a in LGF},**ARMS_DOWN,'upper_arm.abduction':8},tg=T_lunge(True),props=[dbs('db')],cam=dict(target=(0,.82,.0),dist=4.5,yaw=58,pitch=8),show=[.12,.27,.42],main={'quads':1,'glutes':1,'adductors':.35,'hamstrings':.3}))
add(Move('bwlunge','徒手弓步蹲',loop=True,secs=6.4,n=49,low=.25,free=LGF+CURL,w={**HW,**LGW,'hand.flexion':.01,'hand.deviation':.01},fixed={**{k:v*.6 for k,v in FIST.items() for k in[k+'.flexion']},'root.flexion':3,'spine.flexion':-1},prior={**{a:lpr(False,a) for a in LGF},'upper_arm.flexion':-25,'upper_arm.abduction':40,'upper_arm.rotation':-35,'forearm.flexion':95,'radius.supination':-100,'hand.flexion':-20},tg=T_lunge(False),props=[],cam=dict(target=(0,.82,.15),dist=4.4,yaw=52,pitch=8),show=[.13,.25,.40],main={'quads':1,'glutes':1,'adductors':.35}))
# ---- 登山跑
def T_climb(c,t):
    s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.eq(s[:,1],.532,1.5);c.eq(s[:,2],.01,1.0);c.eq(hipy(c),lerp(.425,.462,abs(np.sin(2*np.pi*t))**2),1.5)
    for sd in('_r','_l'):
        c.flat(sd,(SIDE[sd]*.20,.016,0),(-SIDE[sd]*.05,0,1),wd=.2);ph=t if sd=='_r' else t+.5;a=max(0,np.sin(2*np.pi*ph))**1.8;wb=1.5*max(0,1-a*6)+.05
        c.at(c.a('ball'+sd),(SIDE[sd]*lerp(.085,.07,a),lerp(.026,.15,a**.6),lerp(-1.285,-.62,a)),wb);(toeflat(c,sd) if a<.02 else None)
def cpr2(sd,k):
    def f(t): ph=t if sd=='_r' else t+.5;a=max(0,np.sin(2*np.pi*ph))**1.8;return {'thigh':lerp(2,104,a),'shin':lerp(2,118,a**.5),'foot':lerp(6,10,a),'toes':lerp(74,5,min(1,a*3))}[k]
    return f
add(Move('climber','登山跑',loop=True,secs=1.9,n=33,low=.25,free=['root.flexion']+[k+sd+'.'+a for sd in('_r','_l') for k,a in(('thigh','flexion'),('shin','flexion'),('foot','dorsiflexion'),('thigh','abduction'),('toes','extension'))]+PRESS,w={**FW,'root.flexion':.02,**{x+y:.02 for x in('thigh_r.','thigh_l.','shin_r.','shin_l.') for y in('flexion',)},'foot_r.dorsiflexion':.01,'foot_l.dorsiflexion':.01,'toes_r.extension':.01,'toes_l.extension':.01,'thigh_r.abduction':.03,'thigh_l.abduction':.03},fixed={**FLAT,'spine.flexion':lambda t:2+7*abs(np.sin(2*np.pi*t)),'neck.flexion':-10,'scapula.protraction':12},prior={**PPR,'root.flexion':74,**{k:v[0] for k,v in PPR.items() if isinstance(v,tuple) and k!='root.flexion'},**{f'{k}{sd}.{a}':cpr2(sd,k) for sd in('_r','_l') for k,a in(('thigh','flexion'),('shin','flexion'),('foot','dorsiflexion'),('toes','extension'))}},root0=(0,.45,-1.2),tg=T_climb,props=[MATF],cam=CF,show=[0,.12,.25],main={'abs':1,'hip_flexors':.7,'quads':.5,'deltoid_anterior':.35,'serratus':.35}))
# ---- 波比跳
HZ=.34
def bp(t):
    fz=K(t,(0,0),(.17,0),(.27,-.90),(.42,-.90),(.53,0),(1,0));air=np.sin(np.pi*np.clip((t-.17)/.10,0,1))*.07+np.sin(np.pi*np.clip((t-.42)/.11,0,1))*.08
    j=np.clip((t-.735)/.15,0,1);jy=.26*4*j*(1-j);hl=K(t,(0,0),(.10,.02),(.17,.05),(.25,.115),(.44,.115),(.53,.05),(.62,.0),(.70,0),(.735,.11),(.885,.10),(.93,.0),(1,0))
    hw=K(t,(0,0),(.09,0),(.15,1),(.55,1),(.61,0),(1,0));return fz,air+jy,hl,hw
def T_burpee(c,t):
    fz,ay,hl,hw=bp(t)
    for sd in('_r','_l'):
        ballfoot(c,sd,lerp(.13,.10,min(1,abs(fz)/.9)),FLOOR-.073+ay+(.012 if abs(fz)>.4 else .0),fz+.06,hl,yaw=lerp(42,8,min(1,abs(fz)/.5)))
        if hw>.01:
            S=SIDE[sd];lift=(1-hw)*.45;c.flat(sd,(S*.20,.016+lift,HZ-.10*(1-hw)),(-S*.05,0,1),w=2*hw,wd=.15*hw)
    c.eq(c.T[:,J('spine_05')][:,0],0,1)
    hy=K(t,(0,.878),(.09,.60),(.16,.50),(.18,.50),(.27,.43),(.42,.43),(.53,.50),(.57,.50),(.67,.878),(.70,.72),(.735,.93),(.885,.93),(.93,.70),(1,.878))
    hz=K(t,(0,-.035),(.09,-.17),(.16,-.13),(.42,-.13),(.53,-.13),(.57,-.15),(.67,-.035),(.70,-.14),(.735,-.03),(.885,-.03),(.93,-.15),(1,-.035))
    sz=K(t,(0,-.055),(.09,.14),(.16,.26),(.42,.28),(.53,.28),(.57,.22),(.67,-.055),(.70,.05),(.735,-.05),(.885,-.05),(.93,.05),(1,-.055))
    kw=.45*(1-min(1,abs(fz)/.45))
    if kw>.02:
        for sd in('_r','_l'): c.eq(c.jp('shin'+sd)[:,0],SIDE[sd]*(.10+.10*np.clip((.878-hy)/.30,0,1)),kw)      # 蹲下去膝盖往外打开，不会交叉
    if not .735<t<.885: c.eq(hipy(c),hy,1.5)
    c.eq((c.jp('thigh_r')[:,2]+c.jp('thigh_l')[:,2])/2,hz,1.2);c.eq(c.jp('spine_05')[:,2],sz,.8)
B=lambda *k:(lambda t:K(t,*k))
BFR=['toes.extension','shin.rotation','root.flexion','spine.flexion','thigh.flexion','thigh.abduction','thigh.rotation','shin.flexion','foot.dorsiflexion','foot.inversion']+['upper_arm.flexion','upper_arm.abduction','upper_arm.rotation','forearm.flexion','radius.supination','hand.flexion','hand.deviation']
add(Move('burpee','波比跳',loop=True,secs=5.4,n=81,low=.62,free=BFR,w={'shin.rotation':.02,'root.flexion':.02,'spine.flexion':.02,'thigh.flexion':.004,'shin.flexion':.004,'thigh.abduction':.02,'thigh.rotation':.02,'foot.inversion':.02,'foot.dorsiflexion':.004,'hand.deviation':.01,'upper_arm.flexion':.01,'upper_arm.abduction':.02,'upper_arm.rotation':.01,'forearm.flexion':.01,'hand.flexion':.004},
 fixed={**FLAT,'neck.flexion':B((0,0),(.15,-24),(.27,-10),(.42,-10),(.53,-24),(.67,0),(1,0)),'scapula.elevation':B((0,0),(.70,0),(.80,12),(.90,0),(1,0))},
 prior={'toes.extension':lambda t:(lambda q:np.degrees(np.arcsin(min(q[2]/.139,1)))*(1 if q[1]<.004 else max(0,1-q[1]*20)))(bp(t)),'root.flexion':B((0,0),(.09,40),(.16,58),(.27,73),(.42,73),(.53,60),(.67,2),(.705,22),(.745,0),(1,0)),'spine.flexion':B((0,0),(.16,26),(.27,0),(.42,0),(.53,26),(.67,0),(1,0)),'thigh.flexion':B((0,3),(.09,95),(.16,128),(.27,2),(.42,2),(.53,128),(.67,4),(.705,45),(.745,-4),(.86,8),(.93,45),(1,3)),'thigh.abduction':B((0,6),(.09,20),(.16,22),(.27,6),(.42,6),(.53,22),(.67,6),(.705,16),(.745,6),(.93,16),(1,6)),'thigh.rotation':B((0,8),(.09,16),(.16,18),(.27,8),(.42,8),(.53,18),(.67,8),(1,8)),'shin.flexion':B((0,3),(.09,95),(.16,125),(.27,2),(.42,2),(.53,125),(.67,4),(.705,50),(.745,2),(.86,12),(.93,50),(1,3)),'foot.dorsiflexion':B((0,2),(.16,15),(.27,5),(.42,5),(.53,15),(.67,2),(.75,-40),(.86,-35),(.93,12),(1,2)),
 'upper_arm.flexion':B((0,2),(.08,45),(.16,88),(.27,92),(.42,92),(.55,88),(.67,-8),(.70,-22),(.805,166),(.87,150),(.965,14),(1,2)),'upper_arm.abduction':6,'upper_arm.rotation':-5,'forearm.flexion':B((0,12),(.16,8),(.55,8),(.67,18),(.705,20),(.80,8),(1,12)),'radius.supination':B((0,-85),(.15,-145),(.55,-145),(.67,-85),(1,-85)),'hand.flexion':B((0,0),(.13,-60),(.16,-82),(.55,-82),(.62,0),(1,0))},tg=T_burpee,props=[],cam=dict(target=(0,.80,-.22),dist=5.4,yaw=52,pitch=8),show=[.16,.34,.80],main={'abs':.8,'quads':1,'glutes':.6,'chest':.6,'deltoid_anterior':.5,'calves':.5}))
def T_stand(c,t):
    stand_feet(c,.11,0,10);c.eq(hipy(c),.884,1);c.at(c.jp('spine_05'),(0,None,-.055),1)
add(Move('stand','站着',loop=True,secs=4.5,n=9,free=SF+CURL,w={**AW,'radius.supination':.03,'hand.flexion':.03,'hand.deviation':.03},fixed={**SOFT,'spine.flexion':BR(-2,-4),'neck.flexion':BR(0,1),'scapula.elevation':BR(-3,-1)},prior={**STP,'upper_arm.abduction':16,'upper_arm.flexion':0,'forearm.flexion':14,'radius.supination':-70},tg=T_stand,props=[],cam=dict(target=(0,.88,0),dist=4.3,yaw=28,pitch=6),main={}))
ORDER='squat frontsquat rdl deadlift hipthrust legext legcurl bulgarian lunge sumo calf bridge bench closebench dbbench fly pushup pullup chinup pulldown closepull row dbrow dbpress ohp lateral rearfly bbcurl dbcurl hammer overhead pushdown legraise crunch plank airsquat bwlunge narrowpush superman climber burpee sideplank liftleg'.split()
assert set(ORDER)|{'stand'}==set(MV),set(ORDER)^set(MV)
