# 2.6：新动作的小图（f 黑底、l 白天、x 大图、锁屏和手表），还有能转的立体版。都从自己的 3D 人画
import sys,os,io,json,struct
sys.path.insert(0,'/home/claude/sg/fig3')
import numpy as np,cv2
from PIL import Image
from bake import *
from lesson import PK,sc,GH
import view as VW
from view import draw,body,ground,cam,L
S_='/home/claude/sg/shanggang/';A=S_+'Resources/Assets.xcassets/'
TT={'hacksquat':.85,'smithsquat':.85,'smithbench':.5,'chestpress':.55,'inclinepress':.55,'smithincline':.5,'pecdeck':.55,'cablehigh':.55,'cablemid':.45,'cablelow':.55,'straightpull':.45,'assistpull':.8,'assistdip':.7,'isopulldown':.75,'kneelpull':.8,'shoulderpress':.6,'smithpress':.6,'cableover':.6,'crunchm':.7,'cablecrunch':.6,'pronecurl':.6,'hipadd':.5,'pullthrough':.35,'ropepush':.75,'cabletwist':.15,'rotarym':.2,'backext':.6}
lift=lambda im:Image.fromarray((((lambda a,k:k+a*(1-k))(np.asarray(im).astype(float)/255,np.array([5,6,7])/255))*255+.5).astype('u1'))
def jpg(a,q): b=io.BytesIO();Image.fromarray(a).save(b,'JPEG',quality=q,optimize=True,subsampling=0 if a.ndim==3 and q>88 else 2);return b.getvalue()
def png(a): b=io.BytesIO();Image.fromarray(a).save(b,'PNG',optimize=True);return b.getvalue()
def deep(parts,target=(0,.9,0),dist=4,yaw=30,pitch=8,W=540,H=960,fov=30,ss=2,**k):
    w,h=W*ss,H*ss;c,(R,U,F)=cam(target,dist,yaw,pitch,w,h,fov);V=np.concatenate([p[0] for p in parts]).astype('f4');o=0;I=[]
    for p in parts: I.append(p[1]+o);o+=len(p[0])
    I=np.concatenate(I).astype('i4');dp=np.zeros((h,w),'f4');L.shade0(np.ascontiguousarray(V),len(V),np.ascontiguousarray(I),len(I),c,w,h,dp);return dp,(H/2/np.tan(np.radians(fov)/2))/W
def write(out,im,z,f,back,bz,lim):
    H,W=im.shape[:2];a=cv2.resize((z>0).astype('f4'),(W,H),interpolation=cv2.INTER_AREA);w=(z>0).astype('f4');zn,zf=float(z[z>0].min())*.97,float(z.max())*1.03
    if bz is not None: zf=max(zf,float(np.percentile(bz[bz>0],97)) if (bz>0).any() else zf);zf=min(zf,zn*4)
    cur=np.where(w>0,z,0).astype('f4')
    for s_ in(1.5,4,12,40): g=cv2.GaussianBlur(cur,(0,0),s_);gw=cv2.GaussianBlur(w,(0,0),s_);nw=(w<.5)&(gw>.02);cur=np.where(nw,g/np.maximum(gw,1e-4),cur).astype('f4');w=np.where(nw,1,w).astype('f4')
    AA,B=1/zn-1/zf,1/zf;d=lambda q:np.clip((1/np.maximum(q,1e-3)-B)/AA,-.02,1.02).astype('f4');D=cv2.resize(d(np.where(w>.5,cur,zf)),(W,H),interpolation=cv2.INTER_AREA)
    bl=[];off=[0];js=dict(w=W,h=H,a=AA,b=B,f=float(f),p=float(np.median(z[z>0])),lim=list(lim),dust=False,layers=[])
    def put(b): bl.append(b);o=[off[0],len(b)];off[0]+=len(b);return o
    def dep(x,k): s_=cv2.resize(x.astype('f4'),(max(8,W//k),max(8,H//k)),interpolation=cv2.INTER_AREA);lo,hi=float(s_.min()),float(s_.max())+1e-4;return put(png(((s_-lo)/(hi-lo)*255).round().astype('u1'))),lo,hi,s_.shape[::-1]
    if back is None: back=np.zeros_like(im)+np.array([5,6,7],'u1')
    BD=np.zeros((H,W),'f4') if bz is None else cv2.resize(d(np.where(bz>0,bz,zf)),(W,H),interpolation=cv2.INTER_AREA);k2=max(1,W//366)
    c,lo,hi,g=dep(BD,4*k2);js['layers'].append(dict(c=put(jpg(back,84)),d=c,lo=lo,hi=hi,g=list(g),r=[0,0,1,1],hard=0))
    c,lo,hi,g=dep(D,2*k2);js['layers'].append(dict(c=put(jpg(im,90)),a=put(jpg((np.clip(a*1.15-.05,0,1)*255).round().astype('u1'),92)),d=c,lo=lo,hi=hi,g=list(g),r=[0,0,1,1],hard=0))
    t=json.dumps(js,separators=(',',':')).encode();open(out,'wb').write(b'S3D1'+struct.pack('<I',len(t))+t+b''.join(bl))
def put(root,name,im,q=88,scale=None):
    d=root+name+'.imageset';os.makedirs(d,exist_ok=True);im.save(d+'/'+name+'.jpg',quality=q);e={"filename":name+'.jpg',"idiom":"universal"}
    if scale: e["scale"]=scale
    json.dump({"images":[e],"info":{"author":"xcode","version":1}},open(d+'/Contents.json','w'))
def still(k):
    ts=PK[k]['ts'];i=int(np.abs(ts-TT.get(k,.95)).argmin());P,N,W,T,pr=sc(k,i);h=np.zeros(len(P0));g0=np.where(P0[:,0]<0,PK[k]['gR'][i],PK[k]['gL'][i]).clip(.75 if k not in ONEL else 0,1)
    for g,x in MV[k].main.items(): h=np.maximum(h,GH[g]*x)
    c=MV[k].cam;return [body(P,N,h*g0)]+pr,dict(target=np.array(c['target'],float),dist=c['dist']*.92,yaw=c['yaw'],pitch=c['pitch'])
def one(k):
    parts,q=still(k);tiny=(parts[0][0][:3]*0+np.array([0,-50]+[0]*18,'f4'),np.array([[0,1,2]],'i4'))
    for n,W,H in(('f',366,300),('x',1050,700)):
        d=dict(q,W=W,H=H);im=lift(draw(parts,**d));put(A,n+'-'+k,im);pp=np.concatenate([p[0][:,:3] for p in parts]);bx=np.r_[(pp.min(0)+pp.max(0))/2,np.linalg.norm(pp.max(0)-pp.min(0))/2*1.02]
        bk=np.asarray(lift(draw([tiny],box=bx,**d)));ss=2 if n=='f' else 1;z,f=deep(parts,ss=ss,**d);bz,_=deep([ground(d['target'],r=7)],ss=ss,**d);write(S_+f'Resources/Solid/{n}-{k}.s3d',np.asarray(im),z,f,bk,bz,(-13,13) if n=='f' else (-12,12))
        if n=='x':
            put(S_+'Watch/Moves.xcassets/','m-'+k,im.resize((540,360),Image.LANCZOS),82,'1x');put(S_+'Widget/Lock.xcassets/','x-'+k,im.crop((175,0,875,700)).resize((240,240),Image.LANCZOS),80)
            s=im.resize((480,320),Image.LANCZOS);r=lambda y:cv2.resize(y,(480,320),interpolation=cv2.INTER_AREA);write(S_+f'Watch/Solid/w-{k}.s3d',np.asarray(s),cv2.resize(z,(480,320),interpolation=cv2.INTER_NEAREST),f,r(bk),cv2.resize(bz,(480,320),interpolation=cv2.INTER_NEAREST),(-12,12))
    return im
if __name__=='__main__':
    from PIL import Image as I
    ks=sys.argv[1:] or NEW;out=[]
    for k in ks: out.append(one(k).resize((315,210)));print(k,flush=True)
    import m7
    ps=[part(n,R,o) for n,R,o in m7.col(0,1.62,0,0)+[('dhand',I3,(0,1.28,.02)),seg('cable',(0,1.43,.02),(0,1.62,0))]];d=dict(target=(0,1.50,-.10),dist=2.3,yaw=36,pitch=8,W=132,H=132);im=lift(draw(ps,floor=False,**d));put(A,'kit-cable',im,90);z,f=deep(ps,**d);write(S_+'Resources/Solid/kit-cable.s3d',np.asarray(im),z,f,None,None,(-17,17));out.append(im)
    Z=I.new('RGB',(7*319,((len(out)+6)//7)*214))
    for i,x in enumerate(out): Z.paste(x,(i%7*319,i//7*214))
    Z.save('/tmp/pics.png')
