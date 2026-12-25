# 一张图打成一个小文件：每层的颜色、远近、边，加上镜头的数字。App 里的 Solid.swift 读它
import io,json,struct
from solid import *
def jpg(a,q): b=io.BytesIO();Image.fromarray(a).save(b,'JPEG',quality=q,optimize=True,subsampling=0 if a.ndim==3 and q>88 else 2);return b.getvalue()
def png(a): b=io.BytesIO();Image.fromarray(a).save(b,'PNG',optimize=True);return b.getvalue()
def pack(q,lim=(-18,18),zn=2.2,R=3.2,f=1.45,dust=False,dk=4,qc=86,refl=False):
    h,w=q['im'].shape[:2];Z=Zf(zn,R);F=f*max(w,h*.62);px,py=q['pad'];bl=[];off=0;js=dict(w=w,h=h,a=1/zn-1/(zn*R),b=1/(zn*R),f=F/w,p=pivot(q,Z),lim=list(lim),dust=dust,layers=[])
    def put(b):
        nonlocal off;bl.append(b);o=[off,len(b)];off+=len(b);return o
    def dep(d,k):
        d=np.clip(d,-.05,1.1);s=cv2.resize(d.astype('f4'),(max(8,d.shape[1]//k),max(8,d.shape[0]//k)),interpolation=cv2.INTER_AREA);lo,hi=float(s.min()),float(s.max())+1e-4;return put(png(((s-lo)/(hi-lo)*255).round().astype('u1'))),lo,hi,s.shape[::-1]
    c,lo,hi,g=dep(G(q['db'],1.5),dk*2);js['layers'].append(dict(c=put(jpg(q['back'],qc-4)),d=c,lo=lo,hi=hi,g=list(g),r=[-px/w,-py/h,1+px/w,1+py/h],hard=0))
    for j,(col,d,a) in reversed(list(enumerate(q['layers']))):
        s=col.shape[0]/h;ys,xs=np.where(a>.04)
        if len(ys)<50: continue
        # 碰到照片边的东西（杠铃、架子）往外接一段，转的时候才不会露出断口
        e=[px if (a[:,:3]>.5).any() else 0,px if (a[:,-3:]>.5).any() else 0,py if (a[:3]>.5).any() else 0,py if (a[-3:]>.5).any() else 0];bd=lambda z,k=1:cv2.copyMakeBorder(z,int(e[2]*k),int(e[3]*k),int(e[0]*k),int(e[1]*k),cv2.BORDER_REFLECT_101 if refl else cv2.BORDER_REPLICATE);W0,H0=w,h
        if any(e): col,d,a=bd(col,s),bd(d.astype('f4')),bd(a.astype('f4'));ys,xs=np.where(a>.04)
        hh,ww=a.shape
        m=max(6,h//90);x0,x1,y0,y1=max(0,xs.min()-m),min(ww,xs.max()+m),max(0,ys.min()-m),min(hh,ys.max()+m);sl=lambda z,k=1:z[int(y0*k):int(y1*k),int(x0*k):int(x1*k)]
        cc=sl(col,s).astype('f4');aa=sl(a);M=cv2.resize(cv2.dilate((aa>.02).astype('f4'),el(h/260)),(cc.shape[1],cc.shape[0]));far=G(cc*M[...,None],h/60)/np.maximum(G(M,h/60),1e-2)[...,None];cc=np.where(M[...,None]>.5,cc,np.clip(far,0,255)).astype('u1')
        c,lo,hi,g=dep(sl(d),dk);js['layers'].append(dict(c=put(jpg(cc,qc)),a=put(jpg((np.clip(aa,0,1)*255).round().astype('u1'),88)),d=c,lo=lo,hi=hi,g=list(g),r=[(x0-e[0])/w,(y0-e[2])/h,(x1-e[0])/w,(y1-e[2])/h],hard=1 if q['rigid'][j] else 0))
    t=json.dumps(js,separators=(',',':')).encode();return b'S3D1'+struct.pack('<I',len(t))+t+b''.join(bl)
def unpack(b):
    n=struct.unpack('<I',b[4:8])[0];js=json.loads(b[8:8+n]);o=8+n;g=lambda r:np.asarray(Image.open(io.BytesIO(b[o+r[0]:o+r[0]+r[1]])));return js,[(g(l['c']),g(l['d']).astype('f4')/255*(l['hi']-l['lo'])+l['lo'],g(l['a']).astype('f4')/255 if 'a' in l else None,l) for l in js['layers']]
def look(b,yaw=0,pitch=0,W=360,ss=2,gain=1.):
    """照着手机上的画法画一遍"""
    js,L=unpack(b);w,h=js['w'],js['h'];H=round(W*h/w);sw,sh=W*ss,H*ss;F=js['f']*w;piv=js['p'];y,p=np.radians(yaw),np.radians(pitch);cy,sy,cp,sp=np.cos(y),np.sin(y),np.cos(p),np.sin(p);out=np.zeros((sh,sw,3),'f4');zb=np.full((sh,sw),1e9,'f4');k=F*sw/w
    for c,d,a,l in L:
        gw,gh=min(d.shape[1],200)+1,min(d.shape[0],320)+1;gx,gy=np.meshgrid(np.linspace(0,1,gw),np.linspace(0,1,gh));dd=cv2.remap(d,(gx*d.shape[1]-.5).astype('f4'),(gy*d.shape[0]-.5).astype('f4'),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE);z=1/(dd*js['a']+js['b']);r=l['r'];X=(r[0]+gx*(r[2]-r[0])-.5)*w/F*z;Y=(r[1]+gy*(r[3]-r[1])-.5)*h/F*z;z0=z-piv
        if a is None: X[:,0]*=2.5;X[:,-1]*=2.5;Y[0]*=2.5;Y[-1]*=2.5
        x1=X*cy+z0*sy;z1=-X*sy+z0*cy;y2=Y*cp-z1*sp;z2=Y*sp+z1*cp+piv;V=np.ascontiguousarray(np.stack([x1/z2*k+sw/2,y2/z2*k+sh/2,z2,gx,gy],-1).reshape(-1,5).astype('f4'));i=np.arange(gw*gh).reshape(gh,gw);I=np.ascontiguousarray(np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,3).astype('i4'));t=np.ascontiguousarray(c.astype('f4'));al=None if a is None else np.ascontiguousarray(a)
        L_.tri(P(V),P(I,ip),len(I),P(t),t.shape[1],t.shape[0],P(al) if al is not None else None,0 if al is None else al.shape[1],0 if al is None else al.shape[0],sw,sh,P(out),P(zb),ctypes.c_float(.45),ctypes.c_float(sw/w*w*(r[2]-r[0])/t.shape[1] if l['hard'] else 0))
    return np.clip(out.reshape(H,ss,W,ss,3).mean((1,3))*gain,0,255).round().astype('u1')
