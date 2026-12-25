# 从自己的 3D 动作里取出手腕怎么动：小臂朝向（3x3，行：沿小臂、横着、手背）和手腕位置
import sys,pickle,numpy as np
sys.path.insert(0,'/home/claude/sg/fig3')
import os;os.chdir('/home/claude/sg/fig3')
from rig import *
mv=pickle.load(open('moves.pkl','rb'));out={}
for k,m in mv.items():
    if k=='stand': continue
    n=len(m['ts']);o=dict(ts=np.asarray(m['ts'],float))
    for sd in('_r','_l'):
        F=[];P=[];E=[]
        for i in range(n):
            W,T=world(m['Q'][i],m['R'][i]);e=T[IDX['forearm'+sd]];h=T[IDX['hand'+sd]];x=(h-e)/np.linalg.norm(h-e);b=qr(W[IDX['radius'+sd]],BACK[sd]);z=b-(b@x)*x;z/=np.linalg.norm(z);y=np.cross(z,x);F.append(np.stack([x,y,z]));P.append(h);E.append(e)
        o[sd]=dict(F=np.array(F),P=np.array(P),E=np.array(E))
    out[k]=o
pickle.dump(out,open('/home/claude/sg/rec/track.pkl','wb'));print(len(out))
for k,o in out.items(): g=o['_r']['F']@np.array([0,1,0.]);d=np.ptp(o['_r']['P'],0);print(f"{k:12s} n{len(o['ts'])} 上在小臂里: 起{np.round(g[0],2)} 止{np.round(g[-1],2)} 手移动{np.round(np.linalg.norm(d),2)}米 起终时刻{o['ts'][0]:.2f} {o['ts'][-1]:.2f}")
