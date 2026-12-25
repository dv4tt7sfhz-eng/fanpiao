import numpy as np,cv2,mediapipe as mp
from mediapipe.tasks.python import vision,BaseOptions
_f=None
def faces(im,box=None,scale=None):
    """找脸：返回每张脸 478 个点（像素 x、y，和同样单位的 z，越小越近）"""
    global _f
    if _f is None: _f=vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(base_options=BaseOptions(model_asset_path='/home/claude/sg/solid/models/face.task'),num_faces=2,min_face_detection_confidence=.3,min_face_presence_confidence=.3,output_facial_transformation_matrixes=True))
    x0,y0,x1,y1=box or (0,0,im.shape[1],im.shape[0]);c=im[y0:y1,x0:x1];k=scale or 1;c=cv2.resize(c,None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC);c=np.clip((c/255.)**.6*255,0,255).astype('u1')
    r=_f.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=np.ascontiguousarray(c)));out=[]
    for i,L in enumerate(r.face_landmarks): out.append((np.array([[p.x*c.shape[1]/k+x0,p.y*c.shape[0]/k+y0,p.z*c.shape[1]/k] for p in L],'f4'),np.array(r.facial_transformation_matrixes[i])))
    return out

CAN=np.array([[float(x) for x in l.split()[1:4]] for l in open('/home/claude/sg/solid/models/canon.obj') if l.startswith('v ')],'f4')
TRI=np.array([[int(x.split('/')[0])-1 for x in l.split()[1:4]] for l in open('/home/claude/sg/solid/models/canon.obj') if l.startswith('f ')])
def _sim(c,p):
    """标准脸 → 照片里的脸：缩放、转向、位置"""
    a,b=c.mean(0),p.mean(0);x,y=c-a,p-b;U,S,V=np.linalg.svd(y.T@x);D=np.diag([1,1,np.sign(np.linalg.det(U@V))]);R=U@D@V;k=(S*np.diag(D)).sum()/(x**2).sum();return k,R,b-k*R@a
def head(shape,p,mask,amp=.5,fine=.5):
    """整个头：脸按五官的真实高低，头发和后脑勺是圆的。返回 z（像素，越小越近，相对头中心）和权重"""
    h,w=shape;q=p[:468]*np.array([1,-1,-1]);k,R,t=_sim(CAN,q)            # y 朝上、z 朝我们
    if np.abs(R[:,0]@np.array([1,0,0]))<-1: return None
    yy,xx=np.mgrid[0:h,0:w].astype('f4');C=k*R@np.array([0,3.0,-3.2])+t;ax=np.array([8.9,12.2,10.6])*k;M=R@np.diag(1/ax**2)@R.T
    X,Y=xx-C[0],-yy-C[1];A=M[2,2];B=2*(M[0,2]*X+M[1,2]*Y);D=M[0,0]*X*X+M[1,1]*Y*Y+2*M[0,1]*X*Y-1;e=1+D-B*B/(4*A)      # e<1 在椭球里
    dis=np.maximum(B*B-4*A*D,0);z=(-B+np.sqrt(dis))/(2*A);zz=C[2]+np.where(dis>0,z,-B/(2*A))
    # 脸：按脸上的三角形画，挡在前面的才算（侧着的脸，另一边的脸颊在鼻子后面）
    P=np.concatenate([p[:468,:2],q[:,2:3]],1).astype('f8');f=np.full((h,w),-1e9,'f8')
    for t3 in TRI:
        a_,b_,c_=P[t3];x0,y0=np.floor(np.minimum(np.minimum(a_,b_),c_)[:2]).astype(int);x1,y1=np.ceil(np.maximum(np.maximum(a_,b_),c_)[:2]).astype(int)+1;x0,y0=max(x0,0),max(y0,0);x1,y1=min(x1,w),min(y1,h)
        ar=(b_[0]-a_[0])*(c_[1]-a_[1])-(c_[0]-a_[0])*(b_[1]-a_[1])
        if abs(ar)<1e-6 or x1<=x0 or y1<=y0: continue
        gx,gy=np.meshgrid(np.arange(x0,x1),np.arange(y0,y1));u=((b_[0]-gx)*(c_[1]-gy)-(c_[0]-gx)*(b_[1]-gy))/ar;v=((c_[0]-gx)*(a_[1]-gy)-(a_[0]-gx)*(c_[1]-gy))/ar;o=1-u-v;i=(u>-.02)&(v>-.02)&(o>-.02);zt=u*a_[2]+v*b_[2]+o*c_[2];r=f[y0:y1,x0:x1];r[i]=np.maximum(r[i],zt[i])
    fm=(f>-1e8).astype('u1');f=np.where(fm>0,f,0).astype('f4')
    # 遮住的边上：脸外面一圈用最近的脸的高低接着，别一下子掉下去
    fs=cv2.GaussianBlur(f*fm,(0,0),k*.35)/np.maximum(cv2.GaussianBlur(fm.astype('f4'),(0,0),k*.35),1e-3);f=np.where(fm>0,f,fs)
    fw=float(p[:,0].max()-p[:,0].min());d=cv2.distanceTransform(fm,cv2.DIST_L2,5);a=np.clip(d/(k*2.2),0,1);a=a*a*(3-2*a);f=cv2.GaussianBlur(f,(0,0),max(.6,k*.12)) if False else f
    zz=zz+(f-zz)*a*fine;zz=C[2]+(cv2.GaussianBlur(zz.astype('f4'),(0,0),k*.5)-C[2])*amp;W=np.clip((1.28-np.sqrt(np.maximum(e,0)))/.22,0,1)
    # 下巴下面是脖子，不归头管
    up=R[:,1];low=((xx-C[0])*up[0]+(-yy-C[1])*up[1])/k;W=W*np.clip((low+13.5)/3.,0,1);W=np.maximum(W,cv2.GaussianBlur(fm.astype('f4'),(0,0),k*.5)*fm)
    return dict(z=-(zz-C[2]).astype('f4'),w=(W*mask).astype('f4'),k=k,R=R,c=C,yaw=float(np.degrees(np.arctan2(R[0,2],R[2,2]))))
