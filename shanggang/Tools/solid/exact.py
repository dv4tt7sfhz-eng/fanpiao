# 3D 人的小图：远近是画的时候就知道的，直接拿来，不用猜
import sys;sys.path.insert(0,'/home/claude/sg/fig3');sys.path.insert(1,'/home/claude/sg/solid')
import os;os.chdir('/home/claude/sg/fig3')
import numpy as np,cv2,json
import view as VW
from view import *
OUT='/home/claude/sg/app4/shanggang/Resources/Solid/'
def deep(parts,target=(0,.9,0),dist=4,yaw=30,pitch=8,W=540,H=960,fov=30,ss=2,**k):
    """画一遍只要远近：每个点离镜头多远（顺着看过去的方向）"""
    w,h=W*ss,H*ss;c,(R,U,F)=cam(target,dist,yaw,pitch,w,h,fov);V=np.concatenate([p[0] for p in parts]).astype('f4');o=0;I=[]
    for p in parts: I.append(p[1]+o);o+=len(p[0])
    I=np.concatenate(I).astype('i4');out=np.zeros((h,w,3),'f4');dp=np.zeros((h,w),'f4');q=V[:,:3];box=np.r_[(q.min(0)+q.max(0))/2,np.linalg.norm(q.max(0)-q.min(0))/2*1.02];lt=np.r_[0,1,0,1,0,0,1,0,0,1,.4,1,.6,0,1,1,0].astype('f4');L.render(np.ascontiguousarray(V),len(V),np.ascontiguousarray(I),len(I),c,lt,np.asarray(box,'f4'),w,h,64,out,dp);return dp,(H/2/np.tan(np.radians(fov)/2))/W
def write(n,im,z,f,back=None,bz=None,lim=(-17,17),ss=2):
    """im：画好的图；z：每个点多远（0 是背景）；back、bz：把人拿走以后的底和它的远近"""
    import pack as PK_
    H,W=im.shape[:2];a=cv2.resize((z>0).astype('f4'),(W,H),interpolation=cv2.INTER_AREA);w=(z>0).astype('f4');k=np.ones((5,5));zn,zf=float(z[z>0].min())*.97,float(z.max())*1.03
    if bz is not None: zf=max(zf,float(np.percentile(bz[bz>0],97)) if (bz>0).any() else zf);zf=min(zf,zn*4)
    cur=np.where(w>0,z,0).astype('f4')
    for s_ in (1.5,4,12,40): g=cv2.GaussianBlur(cur,(0,0),s_);gw=cv2.GaussianBlur(w,(0,0),s_);nw=(w<.5)&(gw>.02);cur=np.where(nw,g/np.maximum(gw,1e-4),cur).astype('f4');w=np.where(nw,1,w).astype('f4')
    A,B=1/zn-1/zf,1/zf;d=lambda q:np.clip((1/np.maximum(q,1e-3)-B)/A,-.02,1.02).astype('f4');D=cv2.resize(d(np.where(w>.5,cur,zf)),(W,H),interpolation=cv2.INTER_AREA)
    bl=[];off=0;js=dict(w=W,h=H,a=A,b=B,f=float(f),p=float(np.median(z[z>0])),lim=list(lim),dust=False,layers=[])
    def put(b):
        nonlocal off;bl.append(b);o=[off,len(b)];off+=len(b);return o
    def dep(x,k):
        s_=cv2.resize(x.astype('f4'),(max(8,W//k),max(8,H//k)),interpolation=cv2.INTER_AREA);lo,hi=float(s_.min()),float(s_.max())+1e-4;return put(PK_.png(((s_-lo)/(hi-lo)*255).round().astype('u1'))),lo,hi,s_.shape[::-1]
    if back is None: back=np.zeros_like(im)+np.array([5,6,7],'u1')
    BD=np.zeros((H,W),'f4') if bz is None else cv2.resize(d(np.where(bz>0,bz,zf)),(W,H),interpolation=cv2.INTER_AREA)
    c,lo,hi,g=dep(BD,4);js['layers'].append(dict(c=put(PK_.jpg(back,84)),d=c,lo=lo,hi=hi,g=list(g),r=[0,0,1,1],hard=0))
    c,lo,hi,g=dep(D,2);js['layers'].append(dict(c=put(PK_.jpg(im,90)),a=put(PK_.jpg((np.clip(a*1.15-.05,0,1)*255).round().astype('u1'),92)),d=c,lo=lo,hi=hi,g=list(g),r=[0,0,1,1],hard=0))
    t=json.dumps(js,separators=(',',':')).encode();b=b'S3D1'+PK_.struct.pack('<I',len(t))+t+b''.join(bl);open(OUT+n+'.s3d','wb').write(b);return b
if __name__=='__main__':
    from bake import *
    from lesson import scene,PK,sc,GH
    import lama,pack as PK_
    exec(open('/home/claude/sg/fig3/thumbs.py').read().split("S=[]")[0].split("TT=",1)[0]);TT=eval('{'+open('/home/claude/sg/fig3/thumbs.py').read().split("TT={",1)[1].split('}\n')[0]+'}')
    os.makedirs('/tmp/v',exist_ok=True);only=sys.argv[1:]
    for k in ORDER:
        if only and k not in only: continue
        ts=PK[k]['ts'];i=int(np.abs(ts-TT.get(k,.6)).argmin());P,N,W_,T,pr=sc(k,i);h=np.zeros(len(P0));g0=np.where(P0[:,0]<0,PK[k]['gR'][i],PK[k]['gL'][i]).clip(.75 if k not in('dbrow','bulgarian','lunge','bwlunge','onecalf') else 0,1)
        for g,x in MV[k].main.items(): h=np.maximum(h,GH[g]*x)
        c=MV[k].cam;tg=np.array(c['target'],float)
        if getattr(MV[k],'stride',0): tg[2]+=MV[k].stride*ts[i]-.12
        q=dict(target=tg,dist=c['dist']*(.80 if k in('plank','pushup','narrowpush','sideplank','climber','superman','crunch','bridge','liftleg','pronepull','pronet','pike') else .92),yaw=c['yaw'],pitch=c['pitch'],W=366,H=300)
        parts=[body(P,N,h*g0)]+pr;im=np.asarray(lift(draw(parts,**q)));z,f=deep(parts,**q);bz,_=deep([ground(tg,r=7)],**q);m=cv2.dilate((cv2.resize(z,(366,300),interpolation=cv2.INTER_AREA)>0).astype('u1'),np.ones((7,7)))>0;bk=lama.fill(im,m,side=368);b=write('f-'+k,im,z,f,bk,bz,lim=(-13,13))
        if k in('squat','bench','row','plank'): Image.fromarray(np.hstack([PK_.look(b,y,p) for y,p in ((-17,0),(0,0),(17,0),(6,8))])).save(f'/tmp/v/f-{k}.jpg',quality=90)
        print(k,len(b)//1024,flush=True)
    if not only or 'bm' in only:
        P,N,_,T,pr=sc('stand',0)
        for n,y in (('bm-f',18),('bm-b',198)):
            q=dict(target=(0,.885,.02),dist=3.62,yaw=y,pitch=3,W=159,H=300);im=np.asarray(draw([body(P,N)],floor=False,bg=False,ss=3,**q));z,f=deep([body(P,N)],**q);b=write(n,im,z,f,np.zeros_like(im),None,lim=(-32,32));Image.fromarray(np.hstack([PK_.look(b,y_,0,W=159) for y_ in (-32,-16,0,16,32)])).save(f'/tmp/v/{n}.jpg',quality=90)
        for n,gs,yaw,p,tgt,d in(('leg',{'quads':1,'adductors':.6},20,6,(.0,.62,.05),1.75),('chest',{'chest':1},18,8,(0,1.28,.08),1.05),('back',{'lats':1,'upper_back':.8,'traps':.6},195,8,(0,1.24,.0),1.25),('shoulder',{'deltoid_anterior':1,'deltoid_lateral':1,'deltoid_posterior':1},38,8,(.10,1.35,.08),.95),('arm',{'biceps':1,'brachialis':.8,'triceps':1},46,6,(.22,1.18,.09),.95),('core',{'abs':1,'obliques':.55},14,4,(0,1.08,.10),1.1)):
            h=np.zeros(len(P0))
            for g,x in gs.items(): h=np.maximum(h,GH[g]*x)
            q=dict(target=tgt,dist=d,yaw=yaw,pitch=p,W=132,H=132);im=np.asarray(lift(draw([body(P,N,h)],floor=False,**q)));z,f=deep([body(P,N,h)],**q);write('part-'+n,im,z,f)
        for n,ps,tgt,d,yaw,p in(('barbell',[part('barbell',I3,(0,.6,0))],(.62,.6,0),1.6,48,12),('dumbbell',[part('db',I3,(0,.6,0))],(0,.6,0),.55,40,20),('machine',[part('tower',TW,(0,0,0)),part('kpad',I3,(0,.638,.27)),part('latbar',I3,(0,1.62,.04))],(0,1.15,.2),5.0,150,8),('body',[body(P,N)],(0,.9,.05),3.9,25,5)):
            q=dict(target=tgt,dist=d,yaw=yaw,pitch=p,W=132,H=132);im=np.asarray(lift(draw(ps,floor=False,**q)));z,f=deep(ps,**q);write('kit-'+n,im,z,f)
        print('小图好了')
