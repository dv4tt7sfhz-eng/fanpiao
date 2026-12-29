import sys,os;os.chdir('/home/claude/sg/film');sys.path.insert(0,'.')
import numpy as np,film,view,ctypes
from view import *
L2=ctypes.CDLL('/home/claude/sg/film/libras_l.so');L2.render.argtypes=view.L.render.argtypes
PAP=np.array([0xE4,0xE6,0xE7])/255
PLT={'squat':(.012,.10,.42)}
def go(k,x,W=402,H=470,ss=2,plate=(.012,.10,.42),dy=0,dist=None,high=.52):
    m=film.MV[k];c0=m.cam;h=film.heatx(k,x,1.);ps=film.basex(k,x,h)[0]
    for v,_ in ps[2:]:
        r=(v[:,6]<.021)&(np.round(v[:,11])==2)
        if plate is not None: v[r,6:9]=plate
    w,hh=W*ss,H*ss;t=np.array(c0['target']);c,(R,U,F)=cam(t,dist or c0['dist'],c0['yaw']+dy,c0['pitch'],w,hh,30,(0,high-.5));c[12]=min(w*2.69,hh*1.866)
    parts=ps+[ground(t)];V=np.concatenate([p[0] for p in parts]).astype('f4');o=0;I=[]
    for p in parts:I.append(p[1]+o);o+=len(p[0])
    I=np.concatenate(I).astype('i4');B=-F;up=np.array([0,1.,0]);kd=R*-.75+up*1.0+B*.45;d1=R*.75+up*.35-B*.75;d2=-R*.95+up*.15-B*.55
    lt=np.r_[kd,d1,d2,1.95,.42,1.25,.6,-1.,1,1,0].astype('f4');q=np.concatenate([p[0][:,:3] for p in ps]);a,b=q.min(0),q.max(0);box=np.r_[(a+b)/2,np.linalg.norm(b-a)/2*1.02].astype('f4')
    out=np.full((hh,w,3),-1,'f4');dp=np.zeros((hh,w),'f4');L2.render(np.ascontiguousarray(V),len(V),np.ascontiguousarray(I),len(I),c,lt,box,w,hh,2048,out,dp,None)
    x_=np.maximum(out,0);z=(x_*(2.51*x_+.03))/(x_*(2.43*x_+.59)+.14);z=np.clip(z,0,1);z=np.where(z<=.0031308,z*12.92,1.055*z**(1/2.4)-.055)
    z=np.where(out<0,-out*PAP,z);z=z.reshape(H,ss,W,ss,3).mean((1,3));return Image.fromarray((z*255+.5).astype('u1'))
if __name__=='__main__':
    print(film.MV['squat'].cam);row([go('squat',.5),go('squat',.5,dy=30),go('bench',.4),go('rdl',.5)]).save('/home/claude/sg/look/lt.png')
