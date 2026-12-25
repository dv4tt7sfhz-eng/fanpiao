# 露脸的视频：整段放大到 1080，脸那一块补细节
import sys;sys.path.insert(0,'/home/claude/sg/solid/t26')
import torch,torch.nn as nn,torch.nn.functional as F,numpy as np,cv2,subprocess,time
torch.set_num_threads(2)
class N(nn.Module):
    def __init__(s,f=64,n=32):
        super().__init__();b=[nn.Conv2d(3,f,3,1,1),nn.PReLU(f)]
        for _ in range(n): b+=[nn.Conv2d(f,f,3,1,1),nn.PReLU(f)]
        s.body=nn.ModuleList(b+[nn.Conv2d(f,48,3,1,1)]);s.up=nn.PixelShuffle(4)
    def forward(s,x):
        o=x
        for l in s.body: o=l(o)
        return s.up(o)+F.interpolate(x,scale_factor=4,mode='nearest')
def run(src,dst,box,k=.6):
    m=N();m.load_state_dict(torch.load('models/realesr-general-x4v3.pth',map_location='cpu')['params']);m.eval();c=cv2.VideoCapture(src);x0,y0,x1,y1=box;s=1.5;W,H=1080,1920
    p=subprocess.Popen(['ffmpeg','-y','-v','error','-f','rawvideo','-pix_fmt','bgr24','-s',f'{W}x{H}','-r','24','-i','-','-i',src,'-map','0:v','-map','1:a?','-c:a','copy','-c:v','libx264','-preset','slow','-crf','20','-pix_fmt','yuv420p','-movflags','+faststart',dst],stdin=subprocess.PIPE)
    X0,Y0,X1,Y1=[round(v*s) for v in box];w=np.zeros((Y1-Y0,X1-X0),'f4');e=22;w[e:-e,e:-e]=1;w=cv2.GaussianBlur(w,(0,0),9)[...,None];rng=np.random.default_rng(3);t=time.time();i=0;prev=None
    while True:
        ok,f=c.read()
        if not ok: break
        B=cv2.resize(f,(W,H),interpolation=cv2.INTER_LANCZOS4).astype('f4');q=f[y0:y1,x0:x1]
        with torch.inference_mode(): y=m(torch.from_numpy(q[...,::-1].copy().astype('f4')/255).permute(2,0,1)[None])[0].permute(1,2,0).numpy()[...,::-1]*255
        b=cv2.resize(q,(y.shape[1],y.shape[0]),interpolation=cv2.INTER_CUBIC).astype('f4');z=y*k+b*(1-k);z=z+cv2.GaussianBlur(b-z,(0,0),24);z=cv2.resize(z,(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA);g=cv2.GaussianBlur(rng.normal(0,1,z.shape[:2]).astype('f4'),(0,0),.8);z=z+(g/g.std()*(z.mean(2)*.014+.3))[...,None];B[Y0:Y1,X0:X1]=B[Y0:Y1,X0:X1]*(1-w)+z*w;p.stdin.write(np.clip(B,0,255).astype('u1').tobytes());i+=1
    p.stdin.close();p.wait();print(i,time.time()-t)
if __name__=='__main__': run(sys.argv[1],sys.argv[2],[int(v) for v in sys.argv[3].split(',')])
