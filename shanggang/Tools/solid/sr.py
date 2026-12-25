import sys;sys.path.insert(0,'/home/claude/sg/solid/t26')
import torch,torch.nn as nn,torch.nn.functional as F,numpy as np
torch.set_num_threads(2);D='/home/claude/sg/solid/models/'
class RDB(nn.Module):
    def __init__(s,n=64,g=32):
        super().__init__();s.conv1=nn.Conv2d(n,g,3,1,1);s.conv2=nn.Conv2d(n+g,g,3,1,1);s.conv3=nn.Conv2d(n+2*g,g,3,1,1);s.conv4=nn.Conv2d(n+3*g,g,3,1,1);s.conv5=nn.Conv2d(n+4*g,n,3,1,1);s.l=nn.LeakyReLU(.2,True)
    def forward(s,x): a=s.l(s.conv1(x));b=s.l(s.conv2(torch.cat((x,a),1)));c=s.l(s.conv3(torch.cat((x,a,b),1)));d=s.l(s.conv4(torch.cat((x,a,b,c),1)));return s.conv5(torch.cat((x,a,b,c,d),1))*.2+x
class RRDB(nn.Module):
    def __init__(s,n=64): super().__init__();s.rdb1=RDB(n);s.rdb2=RDB(n);s.rdb3=RDB(n)
    def forward(s,x): return s.rdb3(s.rdb2(s.rdb1(x)))*.2+x
class Net(nn.Module):
    def __init__(s,n=64,b=23): super().__init__();s.conv_first=nn.Conv2d(3,n,3,1,1);s.body=nn.Sequential(*[RRDB(n) for _ in range(b)]);s.conv_body=nn.Conv2d(n,n,3,1,1);s.conv_up1=nn.Conv2d(n,n,3,1,1);s.conv_up2=nn.Conv2d(n,n,3,1,1);s.conv_hr=nn.Conv2d(n,n,3,1,1);s.conv_last=nn.Conv2d(n,3,3,1,1);s.l=nn.LeakyReLU(.2,True)
    def forward(s,x): f=s.conv_first(x);f=f+s.conv_body(s.body(f));f=s.l(s.conv_up1(F.interpolate(f,scale_factor=2)));f=s.l(s.conv_up2(F.interpolate(f,scale_factor=2)));return s.conv_last(s.l(s.conv_hr(f)))
_n=None
def x4(im):
    global _n
    if _n is None: _n=Net();_n.load_state_dict(torch.load(D+'RealESRGAN_x4plus.pth',map_location='cpu')['params_ema']);_n.eval()
    with torch.inference_mode(): y=_n(torch.from_numpy(im.astype('f4')/255).permute(2,0,1)[None])[0].permute(1,2,0).numpy()
    return np.clip(y*255,0,255).round().astype('u1')
