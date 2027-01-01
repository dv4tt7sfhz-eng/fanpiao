from m7 import *
# 2.6 固定器械。身体坐标：坐着时肩膀大约在座椅上面 0.59
mesh('marm',lambda:(lambda m:(PR.lathe(m,[(0,.021),(1,.021)],'frame2',axis='y',n=20),m)[1])(PR.Mesh()))
mesh('mrod',lambda:(lambda m:(PR.lathe(m,[(0,.013),(1,.013)],'chrome',axis='y',n=16),m)[1])(PR.Mesh()))
def mgrip():
    m=PR.Mesh();PR.lathe(m,[(-.068,0),(-.068,.0165),(-.064,.0185),(.064,.0185),(.068,.0165),(.068,0)],'rubber',n=24);return m
mesh('mgrip',mgrip)
def mjoint():
    m=PR.Mesh();PR.lathe(m,[(-.035,0),(-.035,.034),(-.030,.040),(.030,.040),(.035,.034),(.035,0)],'steel',n=32);return m
mesh('mjoint',mjoint)
def mroll(w=.30,r=.055): return PR.roller(w,r)
mesh('mroll',mroll);mesh('mrollS',lambda:PR.roller(.20,.055))
def mpad(w,h,d=.07):
    m=PR.Mesh();PR.rbox(m,(0,0,0),(w,h,d),.022,'vinyl');PR.rbox(m,(0,0,-d/2-.006),(w*.9,h*.93,.014),.004,'frame');return m
mesh('mpadK',lambda:mpad(.16,.24));mesh('mpadC',lambda:mpad(.30,.34));mesh('mpadF',lambda:mpad(.34,.30,.04))
def mstk():
    """一叠重量片，带框"""
    m=PR.Mesh();PR.stack(m,0,0,1.05,.28,13)
    for s in(-1,1): PR.rbox(m,(s*.185,.86,0),(.05,1.72,.085),.007,'frame2');PR.rbox(m,(s*.185,.030,0),(.06,.056,.46),.007,'frame2')
    PR.rbox(m,(0,1.72,0),(.42,.06,.085),.007,'frame2');PR.rbox(m,(0,.85,-.055),(.33,1.55,.006),.002,'frame');return m
mesh('mstk',mstk)
SZ=.115
def mseat(back=82,h=.47,L=.74,sz=.14,post=True,wid=.34,sl=.40,base=(.50,-.62)):
    """座椅加靠背。back：靠背和地面的角度"""
    m=PR.Mesh();PR.pad(m,(0,h-.035,sz),(wid+.04,.07,sl));b=h-.10;PR.rbox(m,(0,b,(sz-.45)/2),(.065,.065,sz+.45+.10),.006,'frame2')
    if back: R=rot2(back);PR.pad(m,np.array([0,h-.03,.03])+R@np.array([0,0,-L/2-.02]),(wid,.07,L),R);a=np.array([0,h-.03,.03])+R@np.array([0,-.06,-L*.62]);PR.tube(m,[a,(0,a[1]-.06,-.46),(0,.05,-.46)],.026,'frame2',fil=.05)
    PR.rbox(m,(0,b/2,sz),(.07,b,.07),.006,'frame2');PR.rbox(m,(0,.030,(base[0]+base[1])/2),(.07,.056,base[0]-base[1]),.006,'frame2')
    for z in base: PR.rbox(m,(0,.030,z),(.66,.056,.07),.006,'frame2')
    return m
rot2=lambda d:PR.rot('x',d)
mesh('mseat82',lambda:mseat(82));mesh('mseat62',lambda:mseat(62));mesh('mseat0',lambda:mseat(0))
def arcc(p0,p1,k):
    """(y,z) 平面上过 p0、p1 的圆，圆心在中点旁边 k 米"""
    p0,p1=np.array(p0,float),np.array(p1,float);m=(p0+p1)/2;d=p1-p0;n=np.array([-d[1],d[0]]);n/=np.linalg.norm(n);return m+n*k
def arcp(p0,p1,c,t):
    a,b=np.array(p0,float)-c,np.array(p1,float)-c;w=np.arctan2(a[0]*b[1]-a[1]*b[0],a@b)*t;return c+np.array([a[0]*np.cos(w)-a[1]*np.sin(w),a[0]*np.sin(w)+a[1]*np.cos(w)])
class Lev:
    """两只手握的把手绕着轴转：手的位置和杆都从这里来"""
    def __init__(s,x,p0,p1,k,lx=.44,ax=(1,0,0),x1=None): s.x=x;s.x1=x if x1 is None else x1;s.p0=p0;s.p1=p1;s.c=arcc(p0,p1,k);s.lx=lx;s.ax=np.array(ax,float)
    def at(s,t): y,z=arcp(s.p0,s.p1,s.c,t);return np.array([lerp(s.x,s.x1,t),y,z])
    def hands(s,c,t,w=2.,wd=.10):
        p=s.at(t)
        for sd in('_r','_l'): S=SIDE[sd];c.grip(sd,(S*p[0],p[1],p[2]),s.ax*[S,1,1],w,wd)
    def prop(s,t,W,T):
        o=[];p=s.at(t)
        for S in(-1,1):
            h=np.array([S*p[0],p[1],p[2]]);a=np.array([S*s.lx,p[1],p[2]]);c=np.array([S*s.lx,*s.c]);ax=s.ax*[S,1,1];o+=[('mgrip',frame(ax,(0,0,1) if abs(ax[1])>.6 else (0,1,0)),h),seg('marm',c,a),('mjoint',I3,c)]
            if abs(ax[0])<.5: o+=[seg('mrod',h+ax*.072,a),seg('mrod',h-ax*.072,a)]
            else: o.append(seg('mrod',h+np.array([S*.06,0,0]),a+np.array([S*.001,0,0])))
        return o
def sitb(c,lean=True,h=.47,z=SZ,fx=.19,fz=.50,yaw=12,fy=0):
    for sd in('_r','_l'): c.at(c.a('seat'+sd),(SIDE[sd]*.04,h-.006,z),2);c.foot(sd,(SIDE[sd]*fx,fy,fz),yaw,1)
def mk2(f):
    m=PR.Mesh();f(m);return m
def posts(*P,top=None):
    """竖着的架子：每根 (x, z, 高)"""
    def f(m):
        for x,z,h in P: PR.rbox(m,(x,h/2,z),(.065,h,.075),.007,'frame2');PR.rbox(m,(x,.030,z+.12),(.065,.056,.60),.007,'frame2')
        if top: PR.rbox(m,top[0],top[1],.007,'frame2')
    return lambda:mk2(f)
def seated(id,name,lev,lean,prior,main,cam,props=(),free=PRESS,back='mseat82',fx2={},w={},low=0,T=None,dy=150,stk=(0,-.98),yaw=12,sit=sitb):
    def tg(c,t): sit(c);lev.hands(c,t);(T and T(c,t))
    add(Move(id,name,low=low,free=LEGS+free,w={**HW,'thigh.rotation':.02,'shin.rotation':.02,'foot.inversion':.02,**w},fixed={**GRIP,'root.flexion':lean,'spine.flexion':-3,'neck.flexion':5,'scapula.protraction':(-12,4),'scapula.elevation':-5,**fx2},prior={**LSP,'thigh.abduction':12,'thigh.rotation':6,'radius.supination':-150,'hand.flexion':-8,**prior},root0=(0,-.3,.1),tg=tg,props=[(back,I3,(0,0,0))]+([('mstk',I3,(stk[0],0,stk[1]))] if stk else [])+list(props)+[lev.prop],cam=cam,dy=dy,main=main))
CMQ=dict(target=(0,.95,-.05),dist=5.0,yaw=38,pitch=9)
# ---- 胸
L1=Lev(.30,(.90,.215),(.985,.585),1.02,.46,x1=.19);assert L1.c[0]>1.2 or True
def up(l,k): # 圆心要在上面
    l.c=arcc(l.p0,l.p1,k);l.c=l.c if l.c[0]>l.p0[0] else arcc(l.p0,l.p1,-k);return l
up(L1,1.0)
mesh('fr_top',posts((-.46,-.45,2.02),(.46,-.45,2.02),top=((0,2.0,-.45),(.98,.07,.08))))
def overarm(l):
    """从后面的立柱伸到转轴的横梁"""
    c=l.c
    def f(m):
        for s in(-1,1): PR.tube(m,[(s*.50,c[0],-.45),(s*.50,c[0],c[1]+.03)],.030,'frame2');PR.rbox(m,(s*.50,(c[0]+.06)/2,-.45),(.065,c[0]+.06,.075),.007,'frame2');PR.rbox(m,(s*.50,.030,-.25),(.065,.056,.72),.007,'frame2')
        PR.rbox(m,(0,c[0],-.45),(.98,.07,.075),.007,'frame2');PR.rbox(m,(0,.030,-.56),(.98,.056,.07),.007,'frame2')
    return lambda:mk2(f)
mesh('fr_chest',overarm(L1))
seated('chestpress','坐姿推胸',L1,-9,{'upper_arm.horizontal':(-32,68),'upper_arm.abduction':(68,80),'upper_arm.rotation':(0,15),'forearm.flexion':(100,10)},{'chest':1,'triceps':.45,'deltoid_anterior':.5},CMQ,[('fr_chest',I3,(0,0,0))])
L2=up(Lev(.30,(1.035,.075),(1.375,.215),.95,.46,x1=.20),.95);mesh('fr_inc',overarm(L2))
seated('inclinepress','上斜推胸',L2,-28,{'upper_arm.horizontal':(-25,62),'upper_arm.abduction':(64,112),'upper_arm.rotation':(10,20),'forearm.flexion':(110,10)},{'chest':1,'deltoid_anterior':.85,'triceps':.45},CMQ,[('fr_inc',I3,(0,0,0))],back='mseat62',stk=(0,-1.05))
def pecp(y=.50):
    def f(t,W,T):
        o=[]
        for sd in('_r','_l'):
            S=SIDE[sd];p=palm(W,T,sd);s=T[J('upper_arm'+sd)];a=p+[0,y,0];c=np.array([s[0],p[1]+y,s[2]]);d=unit(a-c);o+=[('mgrip',frame((0,1,0),(0,0,1)),p),seg('mrod',p-[0,.085,0],a),seg('marm',c,a+d*.02),('mjoint',Rz(90),c),seg('marm',c,np.array([c[0],1.66,c[2]]))]
        return o
    return f
def pecfr(z0,zb):
    def f(m):
        PR.rbox(m,(0,1.70,(z0+zb)/2),(.10,.08,abs(z0-zb)+.1),.007,'frame2');PR.rbox(m,(0,1.66,z0),(.46,.07,.09),.007,'frame2');PR.rbox(m,(0,.87,zb),(.09,1.74,.09),.007,'frame2');PR.rbox(m,(0,.030,zb),(.66,.056,.07),.007,'frame2')
    return lambda:mk2(f)
mesh('fr_pec',pecfr(.03,-.50))
def T_pec(c,t):
    sitb(c)
    for sd in('_r','_l'): reach(c,sd,(.975,-.06,.10),(-.20,-.06,.96),.535,.535,t,(0,-1,0))
add(Move('pecdeck','蝴蝶机夹胸',low=0,free=LEGS+PRESS,w={**HW,'thigh.rotation':.02,'forearm.flexion':.04},fixed={**GRIP,'root.flexion':-8,'spine.flexion':-3,'neck.flexion':5,'scapula.protraction':(-14,8),'scapula.elevation':-6},prior={**LSP,'thigh.abduction':12,'upper_arm.horizontal':(-4,82),'upper_arm.abduction':82,'upper_arm.rotation':0,'forearm.flexion':20,'radius.supination':-85,'hand.flexion':0},root0=(0,-.3,.1),tg=T_pec,props=[('mseat82',I3,(0,0,0)),('fr_pec',I3,(0,0,0)),('mstk',I3,(0,0,-.98)),pecp()],cam=dict(target=(0,.95,-.02),dist=5.0,yaw=26,pitch=10),dy=150,main={'chest':1,'deltoid_anterior':.4}))
# ---- 史密斯
def smith(m):
    for s in(-1,1):
        PR.lathe(m,[(.06,.0165),(2.16,.0165)],'chrome',axis='y',n=20,c=(s*.585,0,0));PR.rbox(m,(s*.585,1.10,-.12),(.07,2.20,.07),.007,'frame2');PR.rbox(m,(s*.585,.030,.0),(.075,.056,1.20),.007,'frame2');PR.rbox(m,(s*.585,2.17,-.05),(.07,.07,.22),.007,'frame2');PR.rbox(m,(s*.585,.075,-.05),(.07,.05,.22),.007,'frame2')
        for i in range(8): PR.lathe(m,[(0,.010),(.055,.010),(.055,0)],'steel',axis='z',n=14,c=(s*.585,.45+i*.2,-.085))
    PR.rbox(m,(0,2.17,-.12),(1.24,.07,.07),.007,'frame2');PR.rbox(m,(0,.075,-.56),(1.24,.06,.06),.007,'frame2')
mesh('smith',lambda:mk2(smith))
def smbar():
    m=PR.barbell(((.225,.052),),1.90)
    for s in(-1,1): PR.rbox(m,(s*.585,0,0),(.060,.10,.058),.008,'frame')
    return m
mesh('smbar',smbar)
def smb(z):
    def f(t,W,T): a,b=palm(W,T,'_r'),palm(W,T,'_l');return 'smbar',I3,np.array([0,(a[1]+b[1])/2,z])
    return f
def T_ssq(c,t):
    stand_feet(c,.16,.13,14);b=c.p(*BARB);c.at(b,(0,None,.004),2);c.eq(hipy(c),lerp(.868,.455,t),2);c.bar(.36,None,None)
    for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,1:],b[:,1:],2)
add(Move('smithsquat','史密斯深蹲',low=1,free=SF+BSA,w=HW,fixed=BSX,prior={**SPR,**BSP,'root.flexion':(0,24),'foot.dorsiflexion':(-4,10)},tg=T_ssq,props=[('smith',I3,(0,0,0)),lambda t,W,T:('smbar',I3,np.array([0,(T[BARB[0]]+qr(W[BARB[0]],BARB[1]))[1],0]))],cam=dict(target=(0,1.0,0),dist=5.1,yaw=42,pitch=8),main={'quads':1,'glutes':1,'adductors':.35}))
SBZ=-.30
def T_sbe(c,t): lie(c,t);c.bar(.375,lerp(CHESTY+.004,1.015,t),SBZ);c.stack(.25*(1-t)+.02)
add(Move('smithbench','史密斯卧推',free=LF,w=HW,fixed=FXL,prior=LPR,root0=r_lie,tg=T_sbe,props=[('smith',I3,(0,0,SBZ)),('bench',I3,(0,0,0)),smb(SBZ)],cam=dict(target=(0,.85,-.2),dist=5.3,yaw=38,pitch=14),main={'chest':1,'triceps':.45,'deltoid_anterior':.5}))
SIZ=-.255
def T_sin(c,t):
    c.at(c.p(*TH),ip(0,-.004,.455),2);c.at(c.p(*BK),ip(0,.0,.075),1.2)
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*.24,0,.55),18,.8)
    s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;y=s[:,1]+lerp(.165,.535,t);c.bar(.36,None,None)
    for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,1],y,2);c.eq(p[:,2],SIZ,2)
add(Move('smithincline','史密斯上斜卧推',free=['root.flexion','neck.flexion']+LEGS+PRESS,w=HW,fixed=fx(LIE,'root.flexion','neck.flexion'),prior={**LPR,'root.flexion':-(90-IA),'thigh.flexion':62,'thigh.abduction':16,'shin.flexion':78,'neck.flexion':8},root0=(0,-.35,-.05),tg=T_sin,props=[('smith',I3,(0,0,SIZ)),('bench32',I3,(0,0,0)),smb(SIZ)],cam=dict(target=(0,.95,0),dist=5.3,yaw=38,pitch=11),main={'chest':1,'deltoid_anterior':.85,'triceps':.45}))
SPZ=.125
def T_spr(c,t):
    for sd in('_r','_l'): c.at(c.a('seat'+sd),(SIDE[sd]*.04,.424,.115),2);c.foot(sd,(SIDE[sd]*.19,0,.50),16,1)
    c.bar(.31,lerp(1.13,1.545,t),SPZ);c.stack(.10)
add(Move('smithpress','史密斯推举',low=0,free=LEGS+PRESS,w=HW,fixed={**GRIP,'root.flexion':-10,'spine.flexion':-5,'neck.flexion':(-4,6),'scapula.protraction':-4,'scapula.elevation':(0,8)},prior={**LSP,'thigh.abduction':14,'thigh.rotation':8,'upper_arm.horizontal':(38,26),'upper_arm.abduction':(50,158),'upper_arm.rotation':(55,40),'forearm.flexion':(125,10),'radius.supination':-150,'hand.flexion':-15},root0=(0,-.3,.1),tg=T_spr,props=[('smith',I3,(0,0,SPZ)),('bench75',I3,(0,0,0)),smb(SPZ)],cam=dict(target=(0,1.0,.05),dist=5.3,yaw=34,pitch=8),main={'deltoid_anterior':1,'deltoid_lateral':.9,'triceps':.55,'traps':.3}))
# ---- 肩
def Ldown(l,k): l.c=arcc(l.p0,l.p1,k);l.c=l.c if l.c[1]<l.p0[1] else arcc(l.p0,l.p1,-k);return l
L3=Ldown(Lev(.315,(1.115,.075),(1.555,.045),.85,.46,x1=.25),.85);mesh('fr_sh',overarm(L3)) 
def rearfr(l):
    c=l.c
    def f(m):
        for s in(-1,1): PR.rbox(m,(s*.50,(c[0]+.06)/2,c[1]),(.065,c[0]+.06,.085),.007,'frame2');PR.rbox(m,(s*.50,.030,c[1]+.28),(.065,.056,.72),.007,'frame2')
        PR.rbox(m,(0,c[0]+.02,c[1]-.02),(.98,.07,.075),.007,'frame2');PR.rbox(m,(0,.030,c[1]),(.98,.056,.07),.007,'frame2')
    return lambda:mk2(f)
mesh('fr_sh2',rearfr(L3))
seated('shoulderpress','推肩机',L3,-9,{'upper_arm.horizontal':(28,20),'upper_arm.abduction':(62,162),'upper_arm.rotation':(65,40),'forearm.flexion':(118,8)},{'deltoid_anterior':1,'deltoid_lateral':.9,'triceps':.55,'traps':.3},CMQ,[('fr_sh2',I3,(0,0,0))],fx2={'scapula.elevation':(0,8),'scapula.protraction':-4},stk=(0,-1.02))
def mfront(zc,yc,h=.47,zs=SZ):
    """面朝垫子坐：胸前一块垫"""
    def f(m):
        PR.pad(m,(0,h-.035,zs-.02),(.38,.07,.36));PR.rbox(m,(0,(h-.08)/2,zs-.02),(.07,h-.08,.07),.006,'frame2');PR.rbox(m,(0,yc,zc+.035),(.26,.38,.07),.022,'vinyl');PR.rbox(m,(0,yc,zc+.085),(.07,.26,.05),.006,'frame2');PR.rbox(m,(0,(yc+.1)/2,zc+.14),(.07,yc+.1,.07),.006,'frame2');PR.rbox(m,(0,.030,zs+.20),(.07,.056,1.10),.006,'frame2')
        for z in(zs-.30,zs+.72): PR.rbox(m,(0,.030,z),(.66,.056,.07),.006,'frame2')
    return lambda:mk2(f)
CHF=Sx('spine_05',0,1.20,.222)
mesh('mfront',mfront(SZ+.18,.94))
mesh('fr_rev',pecfr(SZ+.02,.78))
def sitf(c,h=.47,z=SZ,fx=.24,fz=.36,yaw=20):
    for sd in('_r','_l'): c.at(c.a('seat'+sd),(SIDE[sd]*.04,h-.006,z),2);c.foot(sd,(SIDE[sd]*fx,0,fz),yaw,1)
def T_rev(c,t):
    sitf(c)
    for sd in('_r','_l'): reach(c,sd,(-.16,-.02,.98),(.97,-.02,.10),.545,.545,t,(0,-1,0))
LSW={**LSP,'thigh.abduction':28,'thigh.rotation':0,'shin.flexion':95}
add(Move('reversepec','反向蝴蝶机',low=0,free=LEGS+PRESS,w={**HW,'thigh.rotation':.02,'forearm.flexion':.04},fixed={**GRIP,'root.flexion':2,'spine.flexion':(0,-4),'neck.flexion':0,'scapula.protraction':(16,-15),'scapula.elevation':-4},prior={**LSW,'upper_arm.horizontal':(86,4),'upper_arm.abduction':88,'upper_arm.rotation':5,'forearm.flexion':14,'radius.supination':-85,'hand.flexion':0},root0=(0,-.3,.1),tg=T_rev,props=[('mfront',I3,(0,0,0)),('fr_rev',I3,(0,0,0)),('mstk',Ry(180),(0,0,1.12)),pecp()],cam=dict(target=(0,.95,.20),dist=5.0,yaw=150,pitch=10),dy=170,main={'deltoid_posterior':1,'upper_back':.6,'rotator_cuff':.5,'traps':.4}))
def latlev(t,W,T):
    o=[]
    for sd in('_r','_l'):
        S=SIDE[sd];s=T[J('upper_arm'+sd)];e=T[J('forearm'+sd)];u=unit(e-s);out=unit(np.cross(u,[0,0,1.])*S);out=out if out@np.array([S,.8,0])>0 else -out;p=s+(e-s)*.80+out*.100;piv=s+np.array([0,0,-.23]);b=p+np.array([0,0,-.19]);R=frame((0,0,1),out);o+=[('mrollS',R,p),seg('marm',piv,np.array([b[0],b[1],piv[2]])),seg('mrod',np.array([b[0],b[1],piv[2]]),p+np.array([0,0,-.05])),('mjoint',Ry(90),piv)]
    return o
def T_ltm(c,t): sitb(c)
mesh('fr_lat',posts((-.0,-.50,1.25),top=((0,1.08,-.30),(.42,.07,.07))))
add(Move('latraisem','侧平举机',low=0,free=LEGS+PRESS,w={**AW,'radius.supination':.05,'hand.flexion':.05,'hand.deviation':.05,'forearm.flexion':.1,'thigh.rotation':.02},fixed={**GRIP,'root.flexion':-8,'spine.flexion':-3,'neck.flexion':5,'scapula.elevation':-4},prior={**LSP,'thigh.abduction':12,'upper_arm.horizontal':(12,10),'upper_arm.abduction':(14,86),'upper_arm.rotation':(0,0),'forearm.flexion':90,'radius.supination':-85,'hand.flexion':0},root0=(0,-.3,.1),tg=T_ltm,props=[('mseat82',I3,(0,0,0)),('mstk',I3,(0,0,-.98)),latlev],cam=dict(target=(0,.92,-.05),dist=4.7,yaw=28,pitch=10),dy=150,main={'deltoid_lateral':1,'deltoid_anterior':.3,'traps':.3}))
# ---- 背
L4=up(Lev(.24,(.965,.665),(.80,.235),1.0,.42,ax=(0,-1,0)),1.0)
def frontfr(l,zf):
    c=l.c
    def f(m):
        for s in(-1,1): PR.rbox(m,(s*.47,(c[0]+.06)/2,zf),(.065,c[0]+.06,.075),.007,'frame2');PR.rbox(m,(s*.47,.030,zf-.16),(.065,.056,.60),.007,'frame2');PR.rbox(m,(s*.47,c[0],(c[1]+zf)/2),(.065,.065,abs(zf-c[1])+.06),.007,'frame2')
        PR.rbox(m,(0,c[0],zf),(.98,.07,.075),.007,'frame2');PR.rbox(m,(0,.030,zf),(.98,.056,.07),.007,'frame2')
    return lambda:mk2(f)
mesh('fr_row',frontfr(L4,.90))
seated('machinerow','靠胸划船机',L4,3,{**LSW,'upper_arm.flexion':(76,-36),'upper_arm.abduction':(4,14),'upper_arm.rotation':0,'forearm.flexion':(8,92),'radius.supination':-80,'hand.flexion':0},{'lats':1,'upper_back':1,'traps':.5,'biceps':.4,'deltoid_posterior':.5},dict(target=(0,.95,.25),dist=5.0,yaw=142,pitch=10),[('mfront',I3,(0,0,0)),('fr_row',I3,(0,0,0))],free=CURL,back='mseat0h',fx2={'neck.flexion':-4,'scapula.protraction':(18,-16),'spine.flexion':(0,-6)},stk=(0,1.14),sit=sitf,dy=75) if False else None
def T_mrow(c,t): sitf(c);L4.hands(c,t)
add(Move('machinerow','靠胸划船机',low=0,free=LEGS+CURL,w={**HW,'thigh.rotation':.02},fixed={**GRIP,'root.flexion':3,'spine.flexion':(0,-5),'neck.flexion':-4,'scapula.protraction':(18,-16),'scapula.elevation':-3},prior={**LSW,'upper_arm.flexion':(76,-36),'upper_arm.abduction':(4,14),'upper_arm.rotation':0,'forearm.flexion':(8,92),'radius.supination':-80,'hand.flexion':0},root0=(0,-.3,.1),tg=T_mrow,props=[('mfront',I3,(0,0,0)),('fr_row',I3,(0,0,0)),('mstk',Ry(180),(0,0,1.14)),L4.prop],cam=dict(target=(0,.95,.25),dist=5.0,yaw=142,pitch=10),dy=-60,main={'lats':1,'upper_back':1,'traps':.5,'biceps':.4,'deltoid_posterior':.5}))
def Lfront(l,k): l.c=arcc(l.p0,l.p1,k);l.c=l.c if l.c[1]>l.p0[1] else arcc(l.p0,l.p1,-k);return l
L5=Lfront(Lev(.30,(1.575,.155),(1.085,.215),.78,.43,ax=(1,0,0),x1=.33),.78)
mesh('fr_iso',frontfr(L5,L5.c[1]));mesh('mseatk',lambda:mk2(lambda m:(PR.pad(m,(0,.435,SZ-.02),(.38,.07,.36)),PR.rbox(m,(0,.20,SZ-.02),(.07,.38,.07),.006,'frame2'),PR.rbox(m,(0,.030,.40),(.07,.056,1.05),.006,'frame2'),PR.rbox(m,(0,.030,-.12),(.60,.056,.07),.006,'frame2'),PR.rbox(m,(0,.35,.52),(.06,.64,.06),.006,'frame2'),PR.rbox(m,(0,.655,.46),(.05,.05,.16),.006,'frame2'))))
def T_iso(c,t): sitb(c,fx=.16,fz=.46,yaw=6);L5.hands(c,t)
add(Move('isopulldown','分动下拉',low=0,free=LEGS+PULL,w=HW,fixed={**GRIP,'root.flexion':(-2,-10),'spine.flexion':(-2,-10),'neck.flexion':(-8,-6),'scapula.elevation':(10,-8),'scapula.protraction':(2,-12)},prior={**LSP,'upper_arm.abduction':(150,55),'upper_arm.horizontal':(30,12),'upper_arm.rotation':(20,35),'forearm.flexion':(8,118),'radius.supination':-150,'hand.flexion':0},root0=(0,-.25,.1),tg=T_iso,props=[('mseatk',I3,(0,0,0)),('kpad',I3,(0,.638,.375)),('fr_iso',I3,(0,0,0)),('mstk',Ry(180),(0,0,1.32)),L5.prop],cam=dict(target=(0,1.0,.30),dist=5.4,yaw=145,pitch=8),dy=-60,main={'lats':1,'upper_back':.7,'biceps':.45,'traps':.35}))
def asbase(hb):
    def f(m):
        for s in(-1,1): PR.rbox(m,(s*.50,hb/2+.05,0),(.07,hb+.10,.08),.007,'frame2');PR.rbox(m,(s*.50,.030,-.10),(.07,.056,1.10),.007,'frame2')
        PR.rbox(m,(0,hb+.06,0),(1.07,.07,.07),.007,'frame2') if hb>2 else None
        PR.rbox(m,(0,.030,-.58),(1.07,.056,.07),.007,'frame2');PR.rbox(m,(0,.030,.42),(1.07,.056,.07),.007,'frame2')
        if hb>2: PR.lathe(m,[(-.50,.0165),(.50,.0165)],'knurl',n=28,c=(0,hb,0))
    return lambda:mk2(f)
mesh('asframe',asbase(HB))
def kneepad(z1=.55,x=0):
    def f(t,W,T):
        a=(T[J('shin_r')]+T[J('shin_l')])/2;b=(T[J('foot_r')]+T[J('foot_l')])/2;p=np.array([0,a[1]-.085,(a[2]*.72+b[2]*.28)]);c=np.array([0,max(p[1]-.02,.1),z1]);return [('askp',I3,p),('mpost',I3,np.array([0,p[1]-.03,z1-.0]))]
    return f
def askp():
    m=PR.Mesh();PR.pad(m,(0,-.0,0),(.42,.07,.34));PR.rbox(m,(0,-.065,.16),(.06,.05,.60),.006,'frame2');return m
mesh('askp',askp)
mesh('mpost',lambda:mk2(lambda m:PR.rbox(m,(0,-.035,0),(.14,.16,.10),.008,'frame')))
mesh('asrail',lambda:mk2(lambda m:[PR.lathe(m,[(.05,.0165),(1.75,.0165)],'chrome',axis='y',n=20,c=(s*.045,0,0)) for s in(-1,1)]+[PR.rbox(m,(0,1.77,0),(.20,.05,.08),.006,'frame2'),PR.rbox(m,(0,.04,0),(.20,.06,.10),.006,'frame2')]))
add(Move('assistpull','辅助引体',low=0,free=PULL,w=HW,fixed={**GRIP,**HL,'root.flexion':(0,-12),'spine.flexion':(0,-12),'neck.flexion':(-6,-18),'thigh.flexion':(6,-2),'shin.flexion':(96,100),'foot.dorsiflexion':-35,'scapula.elevation':(8,-8),'scapula.protraction':(0,-12)},prior={'upper_arm.abduction':(155,62),'upper_arm.horizontal':(20,8),'upper_arm.rotation':(20,45),'forearm.flexion':(8,120),'radius.supination':-150,'hand.flexion':0},root0=(0,.36,-.1),tg=T_pull(.34,False,1.575,1.985,-.03,-.17),props=[('asframe',I3,(0,0,0)),('asrail',I3,(0,0,.42)),('mstk',Ry(180),(0,0,.66)),kneepad(.42)],cam=dict(target=(0,1.25,.05),dist=5.4,yaw=150,pitch=5),dy=-70,main={'lats':1,'upper_back':.8,'biceps':.5,'traps':.4}))
def dipfr(m):
    asbase(DP)
    for s in(-1,1): PR.tube(m,[(s*.275,DP,-.30),(s*.275,DP,.34)],.019,'steel',n=20);PR.rbox(m,(s*.275,DP/2,.34),(.055,DP+.03,.06),.007,'frame2');PR.rbox(m,(s*.275,.030,.02),(.06,.056,1.10),.007,'frame2')
    PR.rbox(m,(0,.030,-.50),(.60,.056,.06),.007,'frame2')
mesh('dipfr',lambda:mk2(dipfr))
add(Move('assistdip','辅助双杠臂屈伸',low=1,free=CURL,w=HW,fixed={**MV['dips'].fixed,'shin.flexion':96,'thigh.flexion':(4,10),'foot.dorsiflexion':-35},prior=MV['dips'].prior,root0=getattr(MV['dips'],'root0',(0,.5,0)),tg=T_dip,props=[('dipfr',I3,(0,0,0)),('asrail',I3,(0,0,.44)),('mstk',Ry(180),(0,0,.68)),kneepad(.44)],cam=dict(target=(0,1.0,.05),dist=5.3,yaw=40,pitch=7),dy=90,main={'chest':1,'triceps':1,'deltoid_anterior':.5}))
TP0=np.array([0,.07,-.98])
def tbarp(t,W,T):
    a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;a[0]=0;p=a-[0,.055,0];d=unit(p-TP0);R=frame((1,0,0),np.cross([1,0,0.],-d) if 0 else (0,1,0));x=np.array([1,0,0.]);R=np.stack([x,d,np.cross(x,d)],1);return [seg('marm',TP0,TP0+d*1.42),('tplate',R,TP0+d*1.33),('thand',R,TP0+d*np.linalg.norm(p-TP0))]
def tplate():
    m=PR.Mesh()
    for i in range(2): m.join(PR.plate(.160,.045),R=Rz(90),t=(0,i*.047,0))
    return m
def thand():
    m=PR.Mesh();PR.rbox(m,(0,0,.0),(.055,.07,.055),.006,'frame')
    for s in(-1,1): PR.tube(m,[(0,0,-.02),(s*.085,0,-.055)],.010,'chrome');PR.lathe(m,[(-.062,0),(-.062,.0165),(.062,.0165),(.062,0)],'rubber',axis='y',n=20,c=(s*.095,0,-.055))
    return m
mesh('tplate',tplate);mesh('thand',thand)
def T_tb(c,t):
    stand_feet(c,.20,0,10);b=c.p(*BELLY);e=ss(t);s=(c.jp('upper_arm_r')+c.jp('upper_arm_l'))/2;c.eq(shz(c),.18,.6)
    for sd in('_r','_l'): p=c.a('palm'+sd);c.eq(p[:,0],SIDE[sd]*.095,2);c.eq(p[:,1],(s[:,1]-.555)*(1-e)+(b[:,1]-.025)*e,2);c.eq(p[:,2],lerp(.16,.13,e),2);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,-.1,-1),.10)
mesh('tpiv',lambda:mk2(lambda m:(PR.rbox(m,(0,.030,-.98),(.34,.056,.20),.008,'frame2'),PR.rbox(m,(-.05,.075,-.98),(.02,.09,.08),.004,'frame2'),PR.rbox(m,(.05,.075,-.98),(.02,.09,.08),.004,'frame2'),PR.rbox(m,(0,.012,-.30),(.60,.022,1.30),.004,'rubber'))))
add(Move('tbarrow','T 杠划船',low=0,free=SF+CURL,w={**KN,'forearm.flexion':.002},fixed={**GRIP,'spine.flexion':-5,'neck.flexion':-10,'scapula.protraction':(14,-16)},prior={**ARMS_DOWN,'forearm.flexion':(4,98),'upper_arm.flexion':(55,-48),'upper_arm.abduction':(0,12),'radius.supination':-85,'root.flexion':54,'thigh.flexion':80,'thigh.abduction':8,'thigh.rotation':6,'shin.flexion':30,'foot.dorsiflexion':6},tg=T_tb,props=[('tpiv',I3,(0,-.012,0)),tbarp],cam=dict(target=(0,.72,-.05),dist=4.6,yaw=128,pitch=11),dy=-70,main={'lats':1,'upper_back':1,'traps':.6,'biceps':.4,'lower_back':.35}))
def bex(m):
    R=Rx(45)
    for s in(-1,1): PR.pad(m,np.array([s*.095,.80,.285]),(.16,.07,.34),Rx(45-90)) if 0 else PR.rbox(m,(s*.10,.735,.235),(.17,.34,.075),.022,'vinyl',R)
    PR.tube(m,[(0,.700,.265),(0,.05,.50)],.034,'frame2');PR.rbox(m,(0,.030,-.05),(.075,.056,1.25),.006,'frame2')
    for z in(-.66,.56): PR.rbox(m,(0,.030,z),(.62,.056,.07),.006,'frame2')
    PR.rbox(m,(0,.30,-.18),(.07,.07,1.0),.006,'frame2',Rx(-32));PR.rbox(m,(0,.145,-.575),(.42,.025,.28),.006,'rubber',R);m.join(PR.roller(.40,.05),t=(0,.325,-.545))
mesh('bex',lambda:mk2(bex))
def T_bex(c,t):
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*.09,.175,-.545),4,1.5,pitch=45)
    c.eq(hipy(c),.80,1);b=c.p(*Sx('spine_05',0,1.20,.235))
    for sd in('_r','_l'): S=SIDE[sd];p=c.a('palm'+sd);c.eq(p,c.p(*Sx('spine_05',S*.045,1.21,.262)),1.5);c.dirto(c.d('hand'+sd,BACK[sd]),c.d('spine_05',(0,0,1)).mean(0),.15)
add(Move('backext','山羊挺身',low=0,free=['root.flexion']+LEGS+CURL,w={**HW,'root.flexion':.3,'thigh.rotation':.02},fixed={**grip(.35),'spine.flexion':(10,-2),'neck.flexion':(-4,-2)},prior={'root.flexion':(112,44),'thigh.flexion':(68,0),'thigh.abduction':2,'shin.flexion':3,'foot.dorsiflexion':0,'upper_arm.flexion':30,'upper_arm.abduction':-5,'upper_arm.rotation':-60,'forearm.flexion':120,'radius.supination':-100,'hand.flexion':0},root0=(0,.0,-.1),tg=T_bex,props=[('bex',I3,(0,0,0))],cam=dict(target=(0,.80,.10),dist=4.5,yaw=118,pitch=9),dy=-60,main={'lower_back':1,'glutes':.9,'hamstrings':.7}))
# ---- 手臂
L6=Lev(.27,(.775,.055),(.515,.165),.8,.36,ax=(0,0,-1));L6=Ldown(L6,.70)
mesh('fr_dip',rearfr(L6))
seated('dipmachine','坐姿下压机',L6,-6,{'upper_arm.flexion':(-48,2),'upper_arm.abduction':(8,8),'upper_arm.rotation':0,'forearm.flexion':(98,8),'radius.supination':-85,'hand.flexion':0},{'triceps':1,'chest':.45,'deltoid_anterior':.3},CMQ,[('fr_dip',I3,(0,0,0))],free=CURL,fx2={'scapula.protraction':-4,'scapula.elevation':(6,-8)},stk=(0,-1.05),dy=100)
PA=42
def preach(m):
    PR.pad(m,(0,.435,-.02),(.38,.07,.36));PR.rbox(m,(0,.20,-.02),(.07,.38,.07),.006,'frame2');PR.rbox(m,(0,.030,.25),(.07,.056,1.0),.006,'frame2')
    for z in(-.24,.74): PR.rbox(m,(0,.030,z),(.62,.056,.07),.006,'frame2')
    PR.rbox(m,(0,.44,.44),(.07,.84,.07),.006,'frame2')
mesh('preach',lambda:mk2(preach));mesh('prpad',lambda:mk2(lambda m:PR.pad(m,(0,-.035,0),(.56,.07,.34))))
def T_cm(c,t):
    for sd in('_r','_l'): S=SIDE[sd];c.at(c.a('seat'+sd),(S*.04,.464,-.02),2);c.foot(sd,(S*.24,0,.25),18,1);p=c.a('palm'+sd);e=c.jp('forearm'+sd);c.eq(p[:,0],S*.17,1.5);c.eq(e[:,0],S*.175,1.5)
    c.dirto(c.d('hand_r',ALONG['_r']),(1,0,0),.03);c.dirto(c.d('hand_l',ALONG['_l']),(-1,0,0),.03)
def cmlev(t,W,T):
    a=(palm(W,T,'_r')+palm(W,T,'_l'))/2;e=(T[J('forearm_r')]+T[J('forearm_l')])/2;s=(T[J('upper_arm_r')]+T[J('upper_arm_l')])/2;a[0]=e[0]=s[0]=0;u=unit(e-s);n=np.cross([1,0,0.],u);n=n if n[1]>0 else -n;R=np.stack([[1,0,0.],n,np.cross([1,0,0.],n)],1);o=[('prpad',R,s+(e-s)*.70-n*.050),('cmbar',I3,a)]
    for S in(-1,1): o+=[seg('marm',e+[S*.34,0,0],a+[S*.34,0,0]),('mjoint',I3,e+[S*.34,0,0])]
    return o
mesh('cmbar',lambda:mk2(lambda m:PR.lathe(m,[(-.36,0),(-.36,.0150),(.36,.0150),(.36,0)],'knurl',n=24)))
mesh('fr_curl',lambda:mk2(lambda m:[PR.rbox(m,(s*.395,.44,.36),(.06,.88,.08),.006,'frame2') for s in(-1,1)]+[PR.rbox(m,(0,.030,.36),(.85,.056,.07),.006,'frame2')]))
add(Move('curlmachine','弯举机',low=0,free=LEGS+CURL,w={**HW,'forearm.flexion':.08,'upper_arm.flexion':.15,'radius.supination':.01,'thigh.rotation':.02},fixed={**GRIP,'root.flexion':6,'spine.flexion':4,'neck.flexion':2,'scapula.protraction':8},prior={**LSW,'thigh.abduction':24,'upper_arm.flexion':52,'upper_arm.abduction':2,'upper_arm.rotation':0,'forearm.flexion':(10,126),'radius.supination':-5,'hand.flexion':4},root0=(0,-.3,0),tg=T_cm,props=[('preach',I3,(0,0,0)),('fr_curl',I3,(0,0,0)),('mstk',Ry(180),(0,0,.98)),cmlev],cam=dict(target=(0,.85,.22),dist=4.7,yaw=58,pitch=11),dy=95,main={'biceps':1,'brachialis':.8,'forearm_flexors':.35}))
# ---- 肚子
def rigid(j,o,name,R0=I3):
    """跟着某个关节走的零件；o 是站着时的位置"""
    i,off=Sx(j,*o)
    def f(t,W,T): R=np.stack([qr(W[i],v) for v in np.eye(3)],1);return name,R@R0,T[i]+qr(W[i],off)
    return f
def crpad(m):
    PR.rbox(m,(0,0,.045),(.34,.20,.085),.03,'vinyl');PR.rbox(m,(0,0,.10),(.26,.08,.03),.006,'frame2')
    for s in(-1,1): PR.tube(m,[(s*.10,0,.11),(s*.21,0,.11),(s*.21,.10,.09)],.014,'chrome',fil=.03)
mesh('crpad',lambda:mk2(crpad))
def crlev(t,W,T):
    i,o=Sx('spine_05',0,1.25,.34);R=np.stack([qr(W[i],v) for v in np.eye(3)],1);p=T[i]+qr(W[i],o);h=(T[J('thigh_r')]+T[J('thigh_l')])/2;r=[]
    for S in(-1,1): piv=np.array([S*.31,h[1]+.02,h[2]+.02]);a=p+R@np.array([S*.31,0,0]);r+=[seg('marm',piv,a),('mjoint',I3,piv)]
    return r+[seg('marm',p+R@np.array([-.31,0,0]),p+R@np.array([.31,0,0]))]
def T_crm(c,t):
    sitb(c,fx=.13,fz=.52,yaw=6)
    for sd in('_r','_l'): S=SIDE[sd];c.eq(c.a('palm'+sd),c.p(*Sx('spine_05',S*.21,1.31,.33)),2);c.dirto(c.d('hand'+sd,ALONG[sd]),c.d('spine_05',(0,-1,0)).mean(0),.08)
add(Move('crunchm','卷腹机',low=0,free=LEGS+CURL,w={**HW,'thigh.rotation':.02},fixed={**GRIP,'root.flexion':(-6,8),'spine.flexion':(-6,58),'neck.flexion':(2,14),'scapula.protraction':10},prior={**LSP,'upper_arm.flexion':38,'upper_arm.abduction':12,'upper_arm.rotation':-10,'forearm.flexion':118,'radius.supination':-85,'hand.flexion':0},root0=(0,-.3,.1),tg=T_crm,props=[('mseat82',I3,(0,0,0)),('mstk',I3,(0,0,-.98)),rigid('spine_05',(0,1.25,.228),'crpad'),crlev],cam=dict(target=(0,.85,.05),dist=4.7,yaw=56,pitch=9),dy=-45,main={'abs':1,'obliques':.45}))
def T_rot(c,t):
    sitb(c,fx=.13,fz=.46,yaw=4)
    for sd in('_r','_l'): S=SIDE[sd];c.eq(c.a('palm'+sd),c.p(*Sx('spine_05',S*.21,1.29,.33)),2);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,-1,0),.08)
def roseat(m):
    PR.pad(m,(0,.435,SZ-.02),(.40,.07,.38));PR.rbox(m,(0,.20,SZ-.02),(.09,.38,.09),.006,'frame2');PR.rbox(m,(0,.030,.20),(.07,.056,1.20),.006,'frame2')
    for z in(-.38,.78): PR.rbox(m,(0,.030,z),(.66,.056,.07),.006,'frame2')
    m.join(PR.roller(.24,.05),R=Rx(0),t=(0,.50,.545)) if 0 else None
    PR.rbox(m,(0,.56,.47),(.09,.26,.10),.03,'vinyl');PR.rbox(m,(0,.26,.52),(.06,.48,.06),.006,'frame2')
    PR.rbox(m,(0,.90,.86),(.08,1.80,.09),.007,'frame2');PR.rbox(m,(0,1.76,.48),(.08,.08,.84),.007,'frame2')
mesh('roseat',lambda:mk2(roseat))
def rolev(t,W,T):
    i,o=Sx('spine_05',0,1.25,.345);p=T[i]+qr(W[i],o);top=np.array([T[i][0],1.72,T[i][2]+.02]);q=np.array([p[0],1.62,p[2]]);return [seg('marm',p,q),seg('marm',q,np.array([top[0],1.62,top[2]])),seg('marm',np.array([top[0],1.60,top[2]]),top)]
add(Move('rotarym','坐姿转体机',low=0,free=LEGS+ONE,w={**OW,'thigh.rotation':.02},fixed={**GRIP,'root.flexion':0,'spine.flexion':0,'spine.rotation':(44,-44),'neck.rotation':(10,-10),'neck.flexion':0,'scapula.protraction':8},prior={**LSP,**{a+sd+b:v for sd in('_r','_l') for a,b,v in(('upper_arm','.flexion',38),('upper_arm','.abduction',12),('upper_arm','.rotation',-10),('forearm','.flexion',118),('radius','.supination',-85))}},root0=(0,-.3,.1),tg=T_rot,props=[('roseat',I3,(0,0,0)),('mstk',Ry(180),(0,0,1.10)),rigid('spine_05',(0,1.25,.228),'crpad'),rolev],cam=dict(target=(0,.90,.20),dist=4.9,yaw=32,pitch=11),dy=-65,main={'obliques':1,'abs':.45}))
# ---- 腿臀
HA=32;HR=Rx(-HA);HU=HR@np.array([0,1,0.])
def hhip(t): return np.array([0,.845,-.10])-HU*(.415*t)
def hsled(m):
    """原点在两个大腿根中间，y 顺着背往上，z 朝前"""
    PR.rbox(m,(0,.27,-.147),(.36,.74,.07),.022,'vinyl');PR.rbox(m,(0,.27,-.20),(.30,.70,.03),.006,'frame2')
    for s in(-1,1):
        PR.rbox(m,(s*.135,.612,-.035),(.105,.075,.22),.03,'vinyl');PR.rbox(m,(s*.135,.62,-.17),(.05,.06,.12),.006,'frame2');PR.tube(m,[(s*.155,.64,.05),(s*.235,.60,.10),(s*.235,.50,.14)],.014,'chrome',fil=.03)
        PR.rbox(m,(s*.26,.20,-.215),(.16,.07,.05),.006,'frame2');PR.lathe(m,[(s*.30,.0245),(s*.50,.0245),(s*.50,0)][::s],'chrome',n=24,c=(0,.20,-.215));m.join(PR.plate(.225,.052),t=(s*.345,.20,-.215));PR.rbox(m,(s*.17,.27,-.232),(.07,.34,.05),.006,'frame2')
def hframe(m):
    for s in(-1,1):
        a=hhip(1)+HR@np.array([s*.17,-.30,-.262]);b=hhip(0)+HR@np.array([s*.17,.62,-.262]);PR.tube(m,[a,b],.022,'chrome',n=20);PR.rbox(m,(s*.17,b[1]/2,b[2]-.02),(.065,b[1]+.02,.07),.006,'frame2');PR.rbox(m,(s*.17,.030,(b[2]+.62)/2),(.07,.056,.62-b[2]+.06),.006,'frame2')
    PR.rbox(m,(0,.030,b[2]),(.80,.056,.07),.006,'frame2');PR.rbox(m,(0,.030,.58),(.80,.056,.07),.006,'frame2');PR.rbox(m,(0,.128,.43),(.68,.028,.40),.008,'rubber',Rx(-20));PR.rbox(m,(0,.10,.56),(.08,.18,.06),.006,'frame2')
mesh('hsled',lambda:mk2(hsled));mesh('hframe',lambda:mk2(hframe))
def T_hack(c,t):
    h=hhip(t);p=(c.jp('thigh_r')+c.jp('thigh_l'))/2;c.at(p,(0,h[1],h[2]),2)
    for sd in('_r','_l'): S=SIDE[sd];c.foot(sd,(S*.17,.148,.43),10,1,pitch=-20);c.grip(sd,h+HR@np.array([S*.235,.53,.125]),HR@np.array([0,-1,.35]),1.5,.08)
add(Move('hacksquat','哈克深蹲',low=1,free=LEGS+CURL,w={**HW,'thigh.rotation':.02,'shin.rotation':.02},fixed={**GRIP,'root.flexion':-HA,'spine.flexion':-2,'neck.flexion':12,'scapula.elevation':2},prior={'thigh.flexion':(2,104),'thigh.abduction':10,'thigh.rotation':8,'shin.flexion':(8,118),'foot.dorsiflexion':(0,16),'upper_arm.flexion':30,'upper_arm.abduction':15,'upper_arm.rotation':0,'forearm.flexion':135,'radius.supination':-85},root0=(0,.05,-.1),tg=T_hack,props=[('hframe',I3,(0,0,0)),lambda t,W,T:('hsled',HR,(T[J('thigh_r')]+T[J('thigh_l')])/2*[0,1,1])],cam=dict(target=(0,.78,-.10),dist=5.0,yaw=46,pitch=9),dy=75,main={'quads':1,'glutes':.7,'adductors':.35}))
PH=.62
def prone(m):
    PR.pad(m,(0,PH-.035,.345),(.40,.07,.98));PR.rbox(m,(0,PH-.11,.30),(.07,.07,1.0),.006,'frame2')
    for z in(-.05,.70): PR.rbox(m,(0,(PH-.1)/2,z),(.07,PH-.1,.07),.006,'frame2');PR.rbox(m,(0,.030,z),(.60,.056,.07),.006,'frame2')
    PR.rbox(m,(0,.030,.30),(.07,.056,.80),.006,'frame2')
    for s in(-1,1): PR.tube(m,[(s*.05,PH-.11,.60),(s*.25,PH-.11,.60),(s*.25,PH-.11,.72)],.016,'chrome',fil=.03);PR.lathe(m,[(.66,0),(.66,.018),(.80,.018),(.80,0)],'rubber',axis='z',n=20,c=(s*.25,PH-.11,0));PR.rbox(m,(s*.24,PH-.06,-.17),(.05,.10,.10),.006,'frame2');PR.rbox(m,(s*.24,PH-.11,-.08),(.05,.05,.25),.006,'frame2')
    PR.rbox(m,(0,PH-.11,.02),(.52,.05,.05),.006,'frame2')
mesh('prone',lambda:mk2(prone))
def T_pc(c,t):
    for sd in('_r','_l'): S=SIDE[sd];k=c.jp('shin'+sd);c.at(k,(S*.085,PH+.045,-.19),2);c.grip(sd,(S*.25,PH-.11,.73),(0,0,-1),1.5,.08)
    c.eq(c.p(*Sx('spine_03',0,1.06,.222))[:,1],PH+.006,1.5)
def pclev(t,W,T):
    o=[];k=(T[J('shin_r')]+T[J('shin_l')])/2;a=(T[J('foot_r')]+T[J('foot_l')])/2;d=unit(a-k);n=np.cross([1,0,0.],d);n=n if (n[1] if abs(d[2])>.7 else n[2])*(1 if abs(d[2])>.7 else 1)>0 else -n;up_=np.array([0,-d[2],d[1]]);p=k+d*.345+up_*.085;o=[('mroll',I3,p)]
    for S in(-1,1): piv=np.array([S*.24,k[1],k[2]]);o+=[seg('marm',piv,piv+d*.345),seg('mrod',piv+d*.345,p+[S*.14,0,0]),('mjoint',I3,piv)]
    return o
add(Move('pronecurl','趴着腿弯举',low=0,free=['root.flexion','thigh.flexion','thigh.abduction']+CURL,w={**HW,'root.flexion':.05,'thigh.flexion':.05,'thigh.abduction':.05},fixed={**GRIP,'spine.flexion':-4,'neck.flexion':-10,'shin.flexion':(6,112),'foot.dorsiflexion':(-10,5)},prior={'root.flexion':90,'thigh.flexion':2,'thigh.abduction':2,'upper_arm.flexion':40,'upper_arm.abduction':25,'upper_arm.rotation':0,'forearm.flexion':70,'radius.supination':-85},root0=(0,PH,-.2),tg=T_pc,props=[('prone',I3,(0,0,0)),('mstk',Ry(90),(-.62,0,.15)),pclev],cam=dict(target=(.0,.62,.12),dist=4.9,yaw=118,pitch=17),dy=50,main={'hamstrings':1,'calves':.3}))
def hipm(id,name,ins,a0,a1,main,cam):
    def T(c,t):
        for sd in('_r','_l'): S=SIDE[sd];c.at(c.a('seat'+sd),(S*.04,.464,SZ),2);c.grip(sd,(S*.265,.52,.03),(0,0,-1),1.5,.08)
    def lev(t,W,T):
        o=[]
        for sd in('_r','_l'):
            S=SIDE[sd];h=T[J('thigh'+sd)];k=T[J('shin'+sd)];u=unit(k-h);n=unit(np.cross(u,[0,1.,0]))*1;n=n if n[0]*S>0 else -n;n=-n if ins else n;p=h+(k-h)*.88+n*.115;R=np.stack([np.cross(n,unit(np.cross(np.cross(u,n),[1e-9,1e-9,1]))) if 0 else u,np.cross(-n,u),-n],1);b=p+n*.055 if not ins else p+np.array([0,-.16,0]);piv=np.array([S*.10,.30,.10]);o+=[('mpadK',R@Rz(90) if np.linalg.det(R)>0 else R,p)]
            q=np.array([b[0],.30,b[2]]);o+=[seg('marm',piv,q),seg('marm',q,p+n*.05),('mjoint',Rz(90),piv)]
        return o
    add(Move(id,name,low=0,free=CURL,w=HW,fixed={**GRIP,'root.flexion':-9,'spine.flexion':0,'neck.flexion':6,'thigh.flexion':84,'thigh.abduction':(a0,a1),'thigh.rotation':0,'shin.flexion':82,'foot.dorsiflexion':0},prior={'upper_arm.flexion':-10,'upper_arm.abduction':16,'upper_arm.rotation':5,'forearm.flexion':30,'radius.supination':-80},root0=(0,-.3,.1),tg=T,props=[('mseat82',I3,(0,0,0)),('mseath',I3,(0,0,0)),('mstk',I3,(0,0,-.98)),lev],cam=cam,dy=100,main=main))
mesh('mseath',lambda:mk2(lambda m:[PR.tube(m,[(s*.05,.37,.02),(s*.265,.37,.02),(s*.265,.52,-.05),(s*.265,.52,.10)],.015,'chrome',fil=.03) for s in(-1,1)]+[PR.rbox(m,(0,.30,.10),(.26,.06,.10),.006,'frame2')]))
CH2=dict(target=(0,.78,.05),dist=4.5,yaw=24,pitch=14)
hipm('hipabd','髋外展机',False,3,40,{'hip_abductors':1,'glutes':.7},CH2)
hipm('hipadd','髋内收机',True,40,5,{'adductors':1},CH2)
def htlev(t,W,T):
    j,o=HIPF;p=T[j]+qr(W[j],o);p[0]=0;p=p+[0,.02,0];piv=np.array([0,.36,.06]);o=[('mroll3',I3,p)]
    for S in(-1,1): o+=[seg('marm',piv+[S*.36,0,0],p+[S*.36,0,0]),('mjoint',I3,piv+[S*.36,0,0])]
    return o
mesh('mroll3',lambda:mk2(lambda m:(m.join(PR.roller(.44,.062)),PR.lathe(m,[(-.37,.016),(.37,.016)],'chrome',n=20))))
def htm(m):
    PR.rbox(m,(0,.345,.02),(.52,.11,.20),.03,'vinyl');PR.rbox(m,(0,.15,.0),(.08,.30,.08),.006,'frame2');PR.rbox(m,(0,.030,.45),(.08,.056,1.15),.006,'frame2')
    for s in(-1,1): PR.rbox(m,(s*.40,.20,.06),(.055,.40,.07),.006,'frame2');PR.rbox(m,(s*.40,.030,.30),(.06,.056,.80),.006,'frame2')
    PR.rbox(m,(0,.030,-.06),(.86,.056,.07),.006,'frame2');PR.rbox(m,(0,.018,.88),(.72,.034,.36),.006,'rubber')
mesh('htm',lambda:mk2(htm))
def T_htm(c,t):
    c.at(c.p(*SCP_),(0,.402,.045),2);b=c.p(*HIPF)
    for sd in('_r','_l'): c.foot(sd,(SIDE[sd]*.17,.036,.84),14,1);c.eq(c.a('palm'+sd),b+np.array([SIDE[sd]*.29,.02,0]),2)
add(Move('hipthrustm','臀推机',low=0,free=LEGS+CURL,w=HW,fixed=MV['hipthrust'].fixed,prior=MV['hipthrust'].prior,root0=(0,-.0,-.4),tg=T_htm,props=[('htm',I3,(0,0,0)),('mstk',I3,(0,0,-.72)),htlev],cam=dict(target=(0,.55,.25),dist=4.7,yaw=58,pitch=14),main={'glutes':1,'hamstrings':.5,'quads':.3}))
KB0,KB1=np.array([-.10,.56,-.40]),np.array([-.10,.30,-.84]);KBU=unit(KB1-KB0);KBV=np.array([0,KBU[2],-KBU[1]])
def kbfr(m):
    PR.rbox(m,(0,1.06,.335),(.34,.40,.075),.024,'vinyl',Rx(48));PR.rbox(m,(0,.56,.47),(.08,1.10,.08),.006,'frame2');PR.rbox(m,(0,.030,-.18),(.08,.056,1.45),.006,'frame2')
    for z in(-.88,.52): PR.rbox(m,(0,.030,z),(.68,.056,.07),.006,'frame2')
    for s in(-1,1): PR.tube(m,[(0,1.20,.47),(s*.20,1.20,.50),(s*.20,1.12,.60)],.015,'chrome',fil=.04)
    for s in(-1,1): a=KB0-KBU*.18;b=KB1+KBU*.16;PR.tube(m,[a+[s*.0-.20+.0*s+(.0),0,0],b+[-.20,0,0]],.018,'chrome') if s>0 else None
    a=KB0-KBU*.18;PR.rbox(m,(-.30,(a[1])/2,a[2]),(.05,a[1]+.02,.06),.006,'frame2');b=KB1+KBU*.16;PR.rbox(m,(-.30,b[1]/2,b[2]),(.05,b[1]+.02,.06),.006,'frame2')
    PR.rbox(m,(.10,.016,-.10),(.30,.030,.42),.006,'rubber')
mesh('kbfr',lambda:mk2(kbfr))
mesh('kbplate',lambda:mk2(lambda m:(PR.rbox(m,(0,0,0),(.26,.30,.028),.008,'rubber'),PR.rbox(m,(-.09,0,-.03),(.12,.08,.05),.006,'frame2'))))
def T_kb(c,t):
    c.foot('_l',(.09,.031,-.10),4,1.2);p=lerp(KB0,KB1,t);c.at(c.a('heel_r'),p-KBV*.055-KBU*.004,1.5);c.at(c.a('ball_r'),p+KBV*.070-KBU*.004+[-.02,0,0],1.5);c.at(c.p(*Sx('spine_04',0,1.12,.222)),(0,1.065,.26),1.5)
    for sd in('_r','_l'): c.grip(sd,(SIDE[sd]*.20,1.16,.55),(0,-.65,.75) if 0 else (0,-1,1),1.,.05)
add(Move('kickbackm','后蹬机',low=0,free=['root.flexion']+SFr+SFl+CURL,w={**HW,'root.flexion':.05,'thigh_r.rotation':.03,'thigh_l.rotation':.03,'thigh_r.abduction':.03,'thigh_l.abduction':.03,'shin_r.rotation':.03},fixed={**GRIP,'spine.flexion':-2,'neck.flexion':-10,'scapula.protraction':8},prior={'root.flexion':44,'thigh_l.flexion':56,'shin_l.flexion':26,'foot_l.dorsiflexion':8,'thigh_r.flexion':(112,30),'shin_r.flexion':(110,18),'foot_r.dorsiflexion':0,'upper_arm.flexion':70,'upper_arm.abduction':12,'forearm.flexion':70,'radius.supination':-85},root0=(0,.05,-.2),tg=T_kb,props=[('kbfr',I3,(0,0,0)),('mstk',Ry(180),(0,0,.78)),lambda t,W,T:('kbplate',np.stack([[1,0,0.],-KBV,np.cross([1,0,0.],-KBV)],1),lerp(KB0,KB1,t)+KBU*.018)],cam=dict(target=(0,.80,-.05),dist=4.9,yaw=-118,pitch=9),dy=-50,main={'glutes':1,'hamstrings':.6,'quads':.3}))
CSY=.15
def calfon(c,sd,x,y,z,hl,w=2.):
    S=SIDE[sd];c.at(c.a('ball'+sd),(S*x,y,z),w);toeflat(c,sd,.2);h=c.a('heel'+sd);c.eq(h[:,1],y+hl,1.5)
def scfr(m):
    PR.pad(m,(0,.435,-.02),(.38,.07,.38));PR.rbox(m,(0,.20,-.02),(.07,.38,.07),.006,'frame2');PR.rbox(m,(0,.030,.20),(.07,.056,1.15),.006,'frame2')
    for z in(-.30,.72): PR.rbox(m,(0,.030,z),(.60,.056,.07),.006,'frame2')
    PR.rbox(m,(0,CSY-.022,.56),(.52,.04,.12),.012,'rubber');PR.rbox(m,(0,CSY/2,.58),(.10,CSY-.04,.08),.006,'frame2')
    for s in(-1,1): PR.rbox(m,(s*.30,.36,.72),(.055,.70,.06),.006,'frame2')
    PR.rbox(m,(0,.030,.72),(.68,.056,.07),.006,'frame2')
mesh('scfr',lambda:mk2(scfr))
mesh('sckn',lambda:mk2(lambda m:(PR.rbox(m,(0,.03,0),(.42,.085,.15),.03,'vinyl'),PR.rbox(m,(0,.085,0),(.60,.04,.05),.006,'frame2'),PR.tube(m,[(-.10,.09,0),(-.10,.19,-.03),(.10,.19,-.03),(.10,.09,0)],.014,'chrome',fil=.03))))
def scl(t,W,T):
    k=(T[J('shin_r')]+T[J('shin_l')])/2;k[0]=0;p=k+np.array([0,.060,-.045]);a=p+[0,.085,0];piv=np.array([0,.68,.72]);o=[('sckn',I3,p)]
    for S in(-1,1): d=a-piv;o+=[seg('marm',piv+[S*.30,0,0],a+[S*.30,0,0]),('mjoint',I3,piv+[S*.30,0,0])]
    u=unit(piv-a);o+=[('scwt',I3,a-u*.17)]+[seg('mrod',a+[0,0,0],a-u*.22)];return o
mesh('scwt',lambda:mk2(lambda m:[m.join(PR.plate(.16,.045),t=(s*.05,0,0)) for s in(-1,1)]))
def T_sc(c,t):
    k=(c.jp('shin_r')+c.jp('shin_l'))/2
    for sd in('_r','_l'): S=SIDE[sd];c.at(c.a('seat'+sd),(S*.04,.464,-.02),2);calfon(c,sd,.11,CSY+.004,.535,lerp(-.035,.100,t));c.eq(c.a('palm'+sd),k*[0,1,1]+np.array([S*.06,.25,-.075]),1.5);c.dirto(c.d('hand'+sd,ALONG[sd]),(S,0,0),.08)
add(Move('seatcalf','坐姿提踵机',low=0,free=LEGS+['toes.extension']+CURL,w={**HW,'thigh.rotation':.03,'foot.inversion':.03,'shin.rotation':.03,'toes.extension':.01},fixed={**GRIP,'root.flexion':6,'spine.flexion':4,'neck.flexion':4},prior={**LSP,'thigh.flexion':88,'shin.flexion':88,'foot.dorsiflexion':(14,-32),'toes.extension':(0,32),'upper_arm.flexion':38,'upper_arm.abduction':8,'forearm.flexion':40,'radius.supination':-150},root0=(0,-.3,0),tg=T_sc,props=[('scfr',I3,(0,0,0)),scl],cam=dict(target=(0,.62,.22),dist=4.1,yaw=58,pitch=11),dy=75,main={'calves':1,'peroneals':.4}))
BKY=.11
def stfr(m):
    PR.rbox(m,(0,BKY/2,.13),(.56,BKY-.004,.16),.014,'rubber');PR.rbox(m,(0,.030,.28),(.08,.056,1.05),.006,'frame2')
    for s in(-1,1): PR.rbox(m,(s*.20,.95,.62),(.065,1.90,.08),.007,'frame2')
    for z in(-.20,.74): PR.rbox(m,(0,.030,z),(.70,.056,.07),.006,'frame2')
    PR.rbox(m,(0,1.88,.62),(.47,.07,.08),.007,'frame2')
mesh('stfr',lambda:mk2(stfr))
def shp(m):
    for s in(-1,1): PR.rbox(m,(s*.135,.045,.0),(.105,.075,.22),.03,'vinyl');PR.rbox(m,(s*.135,.09,.10),(.05,.045,.34),.006,'frame2');PR.tube(m,[(s*.135,.08,.20),(s*.235,.06,.22),(s*.235,-.06,.24)],.014,'chrome',fil=.03)
    PR.rbox(m,(0,.09,.27),(.34,.05,.05),.006,'frame2')
mesh('shp',lambda:mk2(shp))
def stl(t,W,T):
    i,o=Sx('spine_05',0,1.372,.05);p=T[i]+qr(W[i],o);p[0]=0;a=p+[0,.09,.27];piv=np.array([0,a[1]*0+1.42,.62]);return [('shp',I3,p),seg('marm',a+[.13,0,0],np.array([.13,a[1],.62])),seg('marm',a+[-.13,0,0],np.array([-.13,a[1],.62])),('stcar',I3,np.array([0,a[1],.62]))]
mesh('stcar',lambda:mk2(lambda m:PR.rbox(m,(0,0,-.0),(.50,.12,.11),.008,'frame')))
def T_st(c,t):
    i,o=Sx('spine_05',0,1.372,.05);p=c.p(i,o)
    for sd in('_r','_l'): S=SIDE[sd];calfon(c,sd,.11,BKY+.004,.085,lerp(-.040,.105,t));c.eq(c.a('palm'+sd),p*[0,1,1]+np.array([S*.235,-.015,.235]),1.5);c.dirto(c.d('hand'+sd,ALONG[sd]),(0,-1,0),.08)
    c.at(c.jp('spine_05'),(0,None,-.085),1)
add(Move('standcalf','站姿提踵机',low=0,free=['root.flexion']+CLF+CURL,w={**HW,'root.flexion':.05},fixed={**GRIP,'spine.flexion':-1,'neck.flexion':0,'shin.flexion':3},prior={'root.flexion':1,'thigh.flexion':4,'foot.dorsiflexion':(14,-35),'toes.extension':(0,35),'upper_arm.flexion':35,'upper_arm.abduction':10,'forearm.flexion':120,'radius.supination':-85},root0=(0,FLOOR+BKY,-.1),tg=T_st,props=[('stfr',I3,(0,0,0)),('mstk',Ry(180),(0,0,.86)),stl],cam=dict(target=(0,1.0,.15),dist=5.1,yaw=128,pitch=7),dy=-70,main={'calves':1,'peroneals':.4}))
MAC='hacksquat smithsquat pronecurl hipabd hipadd hipthrustm kickbackm seatcalf standcalf chestpress inclinepress pecdeck smithbench smithincline assistpull machinerow tbarrow isopulldown backext shoulderpress reversepec latraisem smithpress curlmachine dipmachine assistdip crunchm rotarym'.split()

ORDER=[];_A2=dict(legpress=['hacksquat','smithsquat'],legcurl=['pronecurl'],hipthrust=['hipthrustm','kickbackm','cablekick','pullthrough'],legext=['hipabd','cableabd','hipadd'],calf=['seatcalf','standcalf'],bench=['smithbench','chestpress'],incline=['smithincline','inclinepress'],fly=['pecdeck','cablehigh','cablemid','cablelow'],dips=['assistdip'],
 pullup=['assistpull'],closepull=['isopulldown','straightpull','kneelpull'],cablerow=['machinerow','tbarrow','cablerow1'],superman=['backext'],ohp=['shoulderpress','smithpress'],lateral=['latraisem','cablelat','cablefront'],rearfly=['reversepec','cablerear'],
 bbcurl=['curlmachine','cablecurl'],hammer=['ropehammer'],pushdown=['ropepush','onepush','cableover','dipmachine'],crunch=['crunchm','cablecrunch'],plank=['rotarym','cabletwist','pallof'])
for k in O6: ORDER.append(k);ORDER+=_A2.get(k,[])
NEW=[k for k in ORDER if k not in O6];assert set(NEW)==set(CAB+MAC) and len(NEW)==48,set(CAB+MAC)^set(NEW)
ONEL={'cablerow1':.15,'kneelpull':.15,'cablelat':.08,'onepush':.08,'cablekick':.15,'cableabd':.30,'kickbackm':.20}   # 只练右边的：左边有多红
