from m6 import *
import sys
from scipy.spatial.transform import Rotation as Ro
def run(ids):
    for k in ids:
        m=MV[k];m.bake();mn=[];qs=[]
        W=[]
        for i in range(len(m.ts)):
            q,r=m.full(i);P=skin(q,r);j=P[:,1].argmin();mn.append((P[j,1],JT[JI[j,0]]));qs.append(q)
        q=np.array(qs);d=np.abs((q[1:]*q[:-1]).sum(-1)).clip(0,1);a=np.degrees(2*np.arccos(d));f=np.unravel_index(a.argmax(),a.shape);rt=np.linalg.norm(np.diff([p.root for p in m.poses],axis=0),axis=1).max()
        lp=''
        if m.loop: d=np.abs((q[0]*q[-1]).sum(-1)).clip(0,1);lp='首尾差 %.1f°'%np.degrees(2*np.arccos(d)).max()
        lo=min(mn);print(f'{k:11s} 最低 {lo[0]*1000:6.1f} mm {lo[1]:12s} 每格最大转 {a.max():5.1f}° {JT[f[1]]}@{f[0]} 根移 {rt*100:.1f}cm {lp}')
if __name__=='__main__': run(sys.argv[1:] or ORDER)
