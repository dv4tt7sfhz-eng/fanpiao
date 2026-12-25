# 会动的那几张：量出视频里每一格往哪边挪了多少，立体的人就跟着视频动；开场、练完、破纪录动得大，直接量每一格的远近
import sys,zlib
from pack import *
V='/home/claude/sg/app4/shanggang/Resources/Video/';OUT='/home/claude/sg/app4/shanggang/Resources/Solid/'
def raw(a): c=zlib.compressobj(9,zlib.DEFLATED,-15);return c.compress(a.tobytes())+c.flush()
def frames(k):
    c=cv2.VideoCapture(V+f'clip0{k}.mp4');r=[]
    while True:
        ok,f=c.read()
        if not ok: return r
        r.append(cv2.cvtColor(f,cv2.COLOR_BGR2RGB))
def split(b): n=struct.unpack('<I',b[4:8])[0];return json.loads(b[8:8+n]),b[8+n:]
def join(js,body): t=json.dumps(js,separators=(',',':')).encode();return b'S3D1'+struct.pack('<I',len(t))+t+body
def film(n,k,deep=False,gw=30,gh=54):
    b=open(OUT+n+'.s3d','rb').read();js,body=split(b);js.pop('flow',None);[l.pop('s',None) for l in js['layers']];_,L=unpack(b);F=frames(k);w,h=js['w'],js['h'];end=len(body)
    def put(x): nonlocal body,end;o=[end,len(x)];body+=x;end+=len(x);return o
    if deep:
        D=np.stack([cv2.resize(depth(f,518),(gw*2,gh*2),interpolation=cv2.INTER_AREA) for f in F]);a=np.percentile(D,1,axis=(1,2));c=np.percentile(D,99.3,axis=(1,2));s=lambda x:cv2.GaussianBlur(x[None].astype('f4'),(0,0),6,borderType=cv2.BORDER_REPLICATE)[0];a,c=s(a),s(c);D=(D-a[:,None,None])/(c-a)[:,None,None];T=D.reshape(len(D),-1).astype('f4');T=cv2.GaussianBlur(T,(1,0) if False else (0,0),sigmaX=.01,sigmaY=1.3,borderType=cv2.BORDER_REPLICATE).reshape(D.shape);T=np.clip(T,0,1)
        js['flow']=dict(b=put(raw((T*255).round().astype('u1'))),w=gw*2,h=gh*2,n=len(F),k=1.,depth=True)
    else:
        im=load(n);r=cv2.cvtColor(cv2.resize(im,(360,640),interpolation=cv2.INTER_AREA),cv2.COLOR_RGB2GRAY);cl=cv2.createCLAHE(3,(8,8));r=cl.apply(r);dis=cv2.DISOpticalFlow_create(2);X=[]
        for f in F: g=cl.apply(cv2.cvtColor(cv2.resize(f,(360,640),interpolation=cv2.INTER_AREA),cv2.COLOR_RGB2GRAY));o=dis.calc(r,g,None);o=cv2.resize(cv2.GaussianBlur(o,(0,0),6),(gw,gh),interpolation=cv2.INTER_AREA)/np.array([360,640],'f4');X.append(o)
        X=np.stack(X);m=len(X);z=np.exp(-.5*(np.arange(-4,5)/1.5)**2);z/=z.sum();X=sum(np.roll(X,i-4,0)*z[i] for i in range(9));k_=float(np.abs(X).max())+1e-5
        js['flow']=dict(b=put(raw((X/k_*127).round().astype('i1'))),w=gw,h=gh,n=m,k=k_,depth=False)
        # 每一层上面压着的东西：这些地方视频里看不见，用补好的
        full=[]
        for c_,d,a,l in L:
            if a is None: full.append(None);continue
            R=l['r'];M=np.float32([[a.shape[1]/(R[2]-R[0])/360,0,-R[0]*a.shape[1]/(R[2]-R[0])],[0,a.shape[0]/(R[3]-R[1])/640,-R[1]*a.shape[0]/(R[3]-R[1])]]);full.append(cv2.warpAffine(a,M,(360,640),flags=cv2.INTER_LINEAR|cv2.WARP_INVERSE_MAP))
        for i in range(len(L)-1):
            u=np.max([x for x in full[i+1:]],0);u=cv2.GaussianBlur(cv2.dilate(u,el(7)),(0,0),2.5);js['layers'][i]['s']=put(jpg((np.clip(u,0,1)*255).round().astype('u1'),85))
        print('最多挪',round(k_*360,1))
    open(OUT+n+'.s3d','wb').write(join(js,body));print(n,len(F),js['flow']['k'],js['flow']['b'][1]//1024,'KB',flush=True)
if __name__=='__main__':
    for a in sys.argv[1:]: n,k,*d=a.split(':');film(n,int(k),bool(d))
