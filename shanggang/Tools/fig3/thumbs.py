import os,json,pickle
from bake import *
from lesson import scene,PK,sc
from PIL import Image,ImageFilter
A='/home/claude/sg/app4/shanggang/Resources/Assets.xcassets/'
def put(name,im,q=88):
    d=A+name+'.imageset';os.makedirs(d,exist_ok=True);im.save(d+'/'+name+'.jpg',quality=q);json.dump({"images":[{"filename":name+'.jpg',"idiom":"universal"}],"info":{"author":"xcode","version":1}},open(d+'/Contents.json','w'))
def lift(im): # 和页面的底色一样
    a=np.asarray(im).astype(float)/255;k=np.array([5,6,7])/255;return Image.fromarray(((k+a*(1-k))*255+.5).astype('u1'))
TT={'squat':.85,'frontsquat':.85,'airsquat':.85,'rdl':.8,'deadlift':.12,'bench':.55,'pushup':.7,'narrowpush':.7,'pullup':.8,'chinup':.8,'pulldown':.75,'closepull':.75,'lunge':.27,'bwlunge':.25,'climber':.25,'burpee':.34,'plank':0,'sideplank':0,'overhead':.55,'calf':1,'bridge':1,'hipthrust':1,'legraise':1,'crunch':1,'superman':1,'liftleg':.75,'sumo':.8,'bulgarian':.85,'fly':.35,'lateral':1,'rearfly':1,'row':1,'dbrow':1,'invrow':1,'pronepull':.8,'pronet':1,'dbcalf':1,'onecalf':1,'dbrdl':.8,'dips':.75,'cablerow':.85,'incline':.5,'facepull':.9,'pike':.7,'legpress':.35}
S=[]
for k in ORDER:
    ts=PK[k]['ts'];i=int(np.abs(ts-TT.get(k,.6)).argmin());P,N,W,T,pr=sc(k,i);h=np.zeros(len(P0));g0=np.where(P0[:,0]<0,PK[k]['gR'][i],PK[k]['gL'][i]).clip(.75 if k not in('dbrow','bulgarian','lunge','bwlunge','onecalf',*ONEL) else 0,1)
    from lesson import GH
    for g,x in MV[k].main.items(): h=np.maximum(h,GH[g]*x)
    c=MV[k].cam;tg=np.array(c['target'],float)
    if getattr(MV[k],'stride',0): tg[2]+=MV[k].stride*ts[i]-.12
    im=lift(draw([body(P,N,h*g0)]+pr,target=tg,dist=c['dist']*(.80 if k in('plank','pushup','narrowpush','sideplank','climber','superman','crunch','bridge','liftleg','pronepull','pronet','pike') else .92),yaw=c['yaw'],pitch=c['pitch'],W=366,H=300));put('f-'+k,im);S.append(im)
W=8;Z=Image.new('RGB',(W*372,((len(S)+W-1)//W)*306))
for i,x in enumerate(S): Z.paste(x,(i%W*372,i//W*306))
Z.save('/tmp/thumbs.png')
# 部位和器材的小圆图
P,N,W_,T,pr=sc('stand',0);Q=[]
for n,gs,yaw,p,tgt,d in(('leg',{'quads':1,'adductors':.6},20,6,(.0,.62,.05),1.75),('chest',{'chest':1},18,8,(0,1.28,.08),1.05),('back',{'lats':1,'upper_back':.8,'traps':.6},195,8,(0,1.24,.0),1.25),('shoulder',{'deltoid_anterior':1,'deltoid_lateral':1,'deltoid_posterior':1},38,8,(.10,1.35,.08),.95),('arm',{'biceps':1,'brachialis':.8,'triceps':1},46,6,(.22,1.18,.09),.95),('core',{'abs':1,'obliques':.55},14,4,(0,1.08,.10),1.1)):
    h=np.zeros(len(P0))
    for g,x in gs.items(): h=np.maximum(h,GH[g]*x)
    im=lift(draw([body(P,N,h)],target=(tgt[0],tgt[1]+.0,tgt[2]),dist=d,yaw=yaw,pitch=p,W=132,H=132,floor=False));put('part-'+n,im,90);Q.append(im)
for n,ps,tgt,d,yaw,p in(('barbell',[part('barbell',I3,(0,.6,0))],(.62,.6,0),1.6,48,12),('dumbbell',[part('db',I3,(0,.6,0))],(0,.6,0),.55,40,20),('machine',[part('tower',TW,(0,0,0)),part('kpad',I3,(0,.638,.27)),part('latbar',I3,(0,1.62,.04))],(0,1.15,.2),5.0,150,8),('body',[body(P,N)],(0,.9,.05),3.9,25,5)):
    im=lift(draw(ps,target=tgt,dist=d,yaw=yaw,pitch=p,W=132,H=132,floor=False));put('kit-'+n,im,90);Q.append(im)
Z=Image.new('RGB',(136*10,132))
for i,x in enumerate(Q): Z.paste(x,(i*136,0))
Z.save('/tmp/parts.png')
