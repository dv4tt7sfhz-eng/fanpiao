# 把一张照片变成立体的：一层一层剥。人和手里的东西 → 架子这些 → 墙和地，拿走以后补好，每层各有各的远近
import numpy as np,cv2,os,sys,ctypes,glob,json
from PIL import Image
from ai import depth,matte
import lama
A='/home/claude/sg/app4/shanggang/Resources/Assets.xcassets/'
HI=1148
def load(n): f=[x for x in glob.glob(A+n+'.imageset/*') if not x.endswith('json')][0];return np.asarray(Image.open(f).convert('RGB'))
def up(d,h,w): return cv2.resize(d.astype('f4'),(w,h),interpolation=cv2.INTER_CUBIC)
def el(r): r=max(1,int(r));return cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1))
def gf(I,p,r,e): return cv2.ximgproc.guidedFilter(I.astype('f4')/255,p.astype('f4'),int(r),e)
def G(a,s): return cv2.GaussianBlur(a.astype('f4'),(0,0),s)
def opened(d,r): R=int(r)|1;return G(cv2.morphologyEx(cv2.copyMakeBorder(d.astype('f4'),R,R,R,R,cv2.BORDER_REPLICATE),cv2.MORPH_OPEN,el(R//2))[R:-R,R:-R],R/6)
def fine(im,box,s=2,k=.65):
    """脸那一块放大并补细节，还带一点皮肤的颗粒"""
    from sr import x4
    x0,y0,x1,y1=box;c=im[y0:y1,x0:x1];y=x4(c).astype('f4');b=cv2.resize(c,None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC).astype('f4');rng=np.random.default_rng(1);g=G(rng.normal(0,1,y.shape[:2]).astype('f4'),1.1);g=g/g.std()*(y.mean(2)*.018+.4);m=y*k+b*(1-k)+g[...,None]
    m=m+cv2.GaussianBlur(b-m,(0,0),26)
    m=cv2.resize(m,((x1-x0)*s,(y1-y0)*s),interpolation=cv2.INTER_AREA);B=cv2.resize(im,None,fx=s,fy=s,interpolation=cv2.INTER_CUBIC).astype('f4');w=np.zeros(m.shape[:2],'f4');e=14*s;w[e:-e,e:-e]=1;w=G(w,e*.45)[...,None];B[y0*s:y1*s,x0*s:x1*s]=B[y0*s:y1*s,x0*s:x1*s]*(1-w)+m*w;return np.clip(B,0,255).astype('u1')
def tame(d,a,c):
    """人身上的高低压一压，脸才不会歪"""
    s=a>.6;o=float(np.median(d[s])) if s.any() else 0;return (o+(d-o)*c).astype('f4')
def heads(im,d,a,box,o):
    """脸和头换成真人的形状。box：脸在哪一块、放大几倍找；None 就在主角最上面找"""
    import face as fc
    if box is False: return d
    h,w=d.shape
    if box is None: return d
    x0,y0,x1,y1,k=box;fs=fc.faces(im,(x0,y0,x1,y1),k)
    for p,_ in fs:
        r=fc.head((h,w),p,np.clip(cv2.dilate(a,el(h/200)),0,1),*o.get('face',(.5,.5)));Z=Zf(o['zn'],o['R']);zf=o['zn']*o['R'];s=(r['w']>.6)&(a>.6);z0=float(np.median(Z(d[s])))
        zc=z0+float(-np.median(r['z'][s]))*z0/o['F'];z=zc+r['z']*z0/o['F'];nd=(1/z-1/zf)/(1/o['zn']-1/zf);d=d*(1-r['w'])+nd*r['w'];o['heads'].append(dict(yaw=r['yaw'],k=r['k'],c=[float(r['c'][0]),float(-r['c'][1])]))
    return d.astype('f4')
def crisp(im,m,h): a=np.clip(gf(im,m,max(3,h/260),2e-4),0,1);return np.clip((a-.15)/.7,0,1)
def near(D,a,h,rigid=False):
    """这一层的远近：边上往近的那边靠，再顺着面抹平，最后往外多抹一圈，边才不会掉到后面去"""
    A1=(a>.3);A2=cv2.erode((a>.6).astype('u1'),el(h/260))>0
    if not rigid: # 厚的地方（头、身子）边上多让一点，头发丝才不会往后面甩
        t=cv2.morphologyEx((a>.6).astype('u1'),cv2.MORPH_OPEN,el(h/38));A2=(cv2.erode(t,el(h/85))>0)|(A2&(cv2.dilate(t,el(h/60))<1))
    x=np.where(A2,D,0).astype('f4');w=A2.astype('f4')
    if not rigid: # 细的东西腐蚀完就没了，拿原来最近的补
        thin=A1&(cv2.dilate(w,el(h/55))<.5);mx=G(cv2.dilate(np.where(A1,D,0).astype('f4'),el(h/70)),h/400);x=np.where(thin,mx,x);w=np.where(thin,1,w).astype('f4')
    else: x=cv2.dilate(np.where(A1,D,0).astype('f4'),el(h/200));x=np.where(A1,x,0);w=A1.astype('f4')
    cur=x
    for s in (h/500,h/300,h/140,h/60,h/30): g=G(cur*w,s);gw=G(w,s);new=(w<.5)&(gw>.03);cur=np.where(new,g/np.maximum(gw,1e-4),cur);w=np.where(new,1,w).astype('f4')
    fb=D if rigid else np.where(cv2.dilate(A1.astype('u1'),el(h/200))>0,G(cv2.dilate(np.where(A1,D,0).astype('f4'),el(h/40)),h/300),D);f=np.where(w>.5,cur,fb).astype('f4')
    if rigid: k=(w>.5).astype('f4');f=np.where(w>.5,G(f*k,h/90)/np.maximum(G(k,h/90),1e-3),f)
    else: f=cv2.bilateralFilter(f,0,.018,h/330)
    return f.astype('f4')
def planes(d,a,h,tau=.018,big=.0006):
    """架子、横杆这些硬的东西：一根一根按平面算远近（平面在照片里，远近的倒数是直的），不会弯来弯去"""
    H,W=d.shape;k=4;hh,ww=H//k,W//k;ds=cv2.resize(d,(ww,hh),interpolation=cv2.INTER_AREA);A0=cv2.resize(a.astype('f4'),(ww,hh),interpolation=cv2.INTER_AREA);m=A0>.6;g=cv2.morphologyEx(ds,cv2.MORPH_GRADIENT,np.ones((3,3)));c=(m&(g<tau)).astype('u1');n,lb,st,_=cv2.connectedComponentsWithStats(c,connectivity=4)
    yy,xx=np.mgrid[0:hh,0:ww].astype('f4');ps=[]
    def ft(q):
        y,x,z=yy[q]/H*k,xx[q]/H*k,ds[q];A=np.stack([x,y,np.ones_like(x)],1);o=np.ones(len(z),bool)
        for _ in range(5): p=np.linalg.lstsq(A[o],z[o],rcond=None)[0];e=np.abs(A@p-z);o=e<max(.006,1.5*np.median(e))
        return p,float(np.median(e)),float(z.min()),float(z.max())
    ids=[i for i in range(1,n) if st[i,4]>=max(50,hh*ww*big)];ids.sort(key=lambda i:-st[i,4]);cost=[];val=[]
    for i in ids[:24]:
        q=lb==i;p,e,lo,hi=ft(q);v=np.clip(p[0]*xx/H*k+p[1]*yy/H*k+p[2],lo-.02,hi+.02);ds_=cv2.distanceTransform((~q).astype('u1'),cv2.DIST_L2,3);cost.append(np.abs(v-ds)*1.0+ds_/hh*.9);val.append(v)
    if not val: return d
    cost=np.stack(cost);cost=np.stack([G(x,1.5) for x in cost]);j=cost.argmin(0);out=np.take_along_axis(np.stack(val),j[None],0)[0];return cv2.resize(out.astype('f4'),(W,H),interpolation=cv2.INTER_NEAREST)
def fit(db,D,v,h):
    """后面一层量出来的远近，和原图对上"""
    x,y=db[v][::37],D[v][::37];k=np.polyfit(x,y,1);db=db*k[0]+k[1];e=np.where(v,D-db,0);w=G(v,h/60);e=G(e,h/60)/np.maximum(w,1e-3)*np.clip(w*2,0,1);return db+e
def make(n,im=None,pad=(.34,.1),tau=.05,r=.16,main=None,mid=True,which='isnet.onnx',boost=0,flat=.6,big=.0006,face=None,fk=(.4,.15),zn=2.2,R=3.2,f=1.45,front=None,fillr=None):
    """main(D,sal,im)->0..1 可以自己指定主角"""
    info=dict(face=fk,zn=zn,R=R,F=f*max(im.shape[1],im.shape[0]*.62) if im is not None else 0,heads=[]);im=load(n) if im is None else im;h,w=im.shape[:2];info["F"]=f*max(w,h*.62);d=depth(im,HI);lo,hi=np.percentile(d,.5),np.percentile(d,99.7);D=up(np.clip((d-lo)/(hi-lo),0,1),h,w);L=[]
    lit=im if not boost else np.clip((im/255.)**(1/(1+boost))*255,0,255).astype('u1');mf=f'/home/claude/sg/solid/m/{n}.png';s=np.asarray(Image.open(mf)).astype('f4')/255 if os.path.exists(mf) else matte(lit,which)
    m1=np.clip(main(D,s,im) if main else s,0,1);cur,cd=im,D;rg=[]
    def peel(cur,cd,m,grow=.010,rigid=False):
        a=crisp(cur,m,h);dn=near(cd,a,h,rigid);rg.append(rigid);L.append((cur,planes(dn,a,h,big=big) if rigid else heads(im,tame(dn,a,flat),a,face,info),a));M=cv2.dilate((a>.05).astype('u1'),el(h*grow))>0;b=lama.fill(cur,M);db=up((depth(b,HI)-lo)/(hi-lo),h,w);return b,fit(db,cd,~M,h),M
    if fillr: y=int(h*fillr);b=np.maximum.accumulate((m1[y:]>.5).astype('f4'),1);m1[y:]=np.maximum(m1[y:],G(b,1.5)*(b>0))      # 人占满右边的照片：洞都算人
    if front: # 伸在身子前面的手和哑铃，单独一层
        t,rr=front;z=np.where(m1>.5,cd,0).astype('f4');o=opened(np.where(m1>.5,cd,np.minimum(cd,1)),max(h,w)*rr);m0=np.clip((cd-np.minimum(o,cd)-t*.5)/t,0,1)*(m1>.3)
        k,lb,st,_=cv2.connectedComponentsWithStats((m0>.5).astype('u1'));keep=np.isin(lb,[i for i in range(1,k) if st[i,4]>h*w*.004]);m0=m0*cv2.dilate(keep.astype('u1'),el(h/150))
        if (m0>.5).mean()>.004: cur,cd,M=peel(cur,cd,m0);m1=np.where(M,np.maximum(m1,G(cv2.morphologyEx((m1>.5).astype('u1'),cv2.MORPH_CLOSE,el(h/60)),2)),m1)
    if m1.max()>.5 and (m1>.5).mean()>.002: cur,cd,_=peel(cur,cd,m1)
    if mid:
        o=opened(cd,max(h,w)*r);m2=np.clip((cd-np.minimum(o,cd)-tau*.5)/tau,0,1)
        if (m2>.5).mean()>.004: cur,cd,_=peel(cur,cd,m2,rigid=True)
    # 后面的东西一定要在前面的东西后面，不然会从人身上透出来
    lim_=np.full((h,w),9,'f4')
    for j,(c_,d_,a_) in enumerate(L):
        if j: L[j]=(c_,np.where(a_>.3,np.minimum(d_,lim_),d_).astype('f4'),a_)
        lim_=np.where(a_>.3,np.minimum(lim_,L[j][1]-.03),lim_)
    k_=np.minimum(cd,lim_);cd=np.where(lim_<8,np.minimum(G(k_,h/90),lim_),cd).astype('f4')
    px,py=int(w*pad[0]),int(h*pad[1]);big=cv2.copyMakeBorder(cur,py,py,px,px,cv2.BORDER_REFLECT_101);mm=np.ones(big.shape[:2],bool);mm[py:-py,px:-px]=False;big=lama.fill(big,mm)
    bd=cv2.copyMakeBorder(cd.astype('f4'),py,py,px,px,cv2.BORDER_REPLICATE);v=~mm;bd=np.where(v,bd,G(bd,h/50));return dict(n=n,im=im,layers=L,back=big,db=np.clip(bd,-.05,1.05),pad=(px,py),D=D,heads=info['heads'],rigid=rg)
L_=ctypes.CDLL('/home/claude/sg/solid/libtex.so');fp=ctypes.POINTER(ctypes.c_float);ip=ctypes.POINTER(ctypes.c_int)
def P(a,t=fp): return a.ctypes.data_as(t)
def Zf(zn,R): zf=zn*R;return lambda d:1/(np.clip(d,0,1.1)*(1/zn-1/zf)+1/zf)
def pivot(q,Z):
    if q['layers']: _,d,a=q['layers'][0];s=a>.6;return float(np.median(Z(d[s])))
    return float(np.median(Z(q['db'])))
def view(q,yaw=0,pitch=0,W=432,zn=2.2,R=3.2,f=1.45,ss=2,zoom=1.04,piv=None,grid=5,cut=.45,gain=1,only=None):
    h,w=q['im'].shape[:2];H=round(W*h/w);sw,sh=W*ss,H*ss;F=f*max(w,h*.62);Z=Zf(zn,R);piv=piv or pivot(q,Z)
    y,p=np.radians(yaw),np.radians(pitch);cy,sy,cp,sp=np.cos(y),np.sin(y),np.cos(p),np.sin(p);out=np.zeros((sh,sw,3),'f4');zb=np.full((sh,sw),1e9,'f4');k=F*zoom*sw/w
    def lay(col,dm,al,ox,oy,nom=0):
        H1,W1=dm.shape;gx,gy=np.meshgrid(np.linspace(0,1,W1//grid+1),np.linspace(0,1,H1//grid+1));gw,gh=gx.shape[1],gx.shape[0]
        dd=cv2.remap(dm.astype('f4') if nom else G(dm,1.),(gx*W1-.5).astype('f4'),(gy*H1-.5).astype('f4'),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE);z=Z(dd);X=(gx*W1-ox-w/2)/F*z;Y=(gy*H1-oy-h/2)/F*z;z0=z-piv
        if al is None: X[:,0]*=2.5;X[:,-1]*=2.5;Y[0]*=2.5;Y[-1]*=2.5
        x1=X*cy+z0*sy;z1=-X*sy+z0*cy;y2=Y*cp-z1*sp;z2=Y*sp+z1*cp+piv;V=np.stack([x1/z2*k+sw/2,y2/z2*k+sh/2,z2,gx,gy],-1).reshape(-1,5).astype('f4')
        i=np.arange(gw*gh).reshape(gh,gw);I=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,3).astype('i4');t=np.ascontiguousarray(col.astype('f4'));al=None if al is None else np.ascontiguousarray(al.astype('f4'))
        L_.tri(P(np.ascontiguousarray(V)),P(np.ascontiguousarray(I),ip),len(I),P(t),t.shape[1],t.shape[0],P(al) if al is not None else None,0 if al is None else al.shape[1],0 if al is None else al.shape[0],sw,sh,P(out),P(zb),ctypes.c_float(cut),ctypes.c_float(nom))
    lay(q['back'],q['db'],None,*q['pad'])
    for j,(c,d,a) in reversed(list(enumerate(q['layers']))):
        if only is None or j in only: lay(c,d,a,0,0,sw/w*zoom if q['rigid'][j] else 0)
    o=out.reshape(H,ss,W,ss,3).mean((1,3));return np.clip(o*gain,0,255).round().astype('u1')
def sheet(q,ys=(-20,-10,0,10,20),W=300,**k): return np.hstack([view(q,y,W=W,**k) for y in ys])
def debug(q,H=420):
    z=lambda x:cv2.resize(x,(round(x.shape[1]*H/x.shape[0]),H));g=lambda x:np.repeat((np.clip(x,0,1)*255).astype('u1')[...,None],3,2);r=[z(q['im']),z(g(q['D']))]
    for c,d,a in q['layers']: r+=[z(g(a)),z(g(d))]
    return np.hstack(r+[z(q['back']),z(g(q['db']))])
def show(n,q,**k): Image.fromarray(debug(q)).save(f'/tmp/s-{n}-d.jpg',quality=88);Image.fromarray(sheet(q,**{'gain':1.2,**k})).save(f'/tmp/s-{n}.jpg',quality=88)
if __name__=='__main__':
    import time
    for n in sys.argv[1:]: t=time.time();q=make(n);print(n,len(q['layers']),round(time.time()-t,1));show(n,q)
