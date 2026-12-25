import sys;sys.path.insert(0,'/home/claude/sg/solid/t26')
import torch,numpy as np,cv2
torch.set_num_threads(2);_m=None;SIDE=768
def fill(im,mask,side=None):
    """im uint8 RGB，mask bool：True 的地方补上"""
    global _m;side=side or SIDE
    if _m is None: _m=torch.jit.load('/home/claude/sg/solid/models/lama.pt',map_location='cpu').eval()
    h,w=im.shape[:2];k=min(1,side/max(h,w));H,W=round(h*k/8)*8,round(w*k/8)*8
    a=cv2.resize(im,(W,H),interpolation=cv2.INTER_AREA);m=cv2.resize(mask.astype('u1')*255,(W,H),interpolation=cv2.INTER_LINEAR)>20
    with torch.inference_mode(): y=_m(torch.from_numpy(a.astype('f4')/255).permute(2,0,1)[None],torch.from_numpy(m.astype('f4'))[None,None])[0].permute(1,2,0).numpy()
    y=np.clip(y*255,0,255).astype('u1');y=cv2.resize(y,(w,h),interpolation=cv2.INTER_CUBIC);s=cv2.GaussianBlur(mask.astype('f4'),(0,0),max(1.5,h/500))[...,None];s=np.maximum(s,mask[...,None]);return (im*(1-s)+y*s).round().astype('u1')
