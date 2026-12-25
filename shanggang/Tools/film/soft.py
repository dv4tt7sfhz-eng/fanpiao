# 肌肉表面抹平一点：一个地方朝哪边、多暗，和旁边一厘米的平均一下，缝就不会一格一格的
import numpy as np,os
from fig import *
from scipy.spatial import cKDTree
def make(r=.013):
    t=cKDTree(P0);Ns=np.zeros_like(N0);Ss=np.zeros(len(P0))
    for a in range(0,len(P0),4000):
        d,i=t.query(P0[a:a+4000],k=48,distance_upper_bound=r*2.2);ok=np.isfinite(d);i=np.where(ok,i,0);n=N0[i];c=np.einsum('ijk,ik->ij',n,N0[a:a+4000]);w=np.exp(-.5*(np.where(ok,d,9)/r)**2)*ok*np.clip(c+.25,0,1);Ns[a:a+4000]=(w[...,None]*n).sum(1);Ss[a:a+4000]=(w*SHADE[i]).sum(1)/w.sum(1)
    return Ns/np.linalg.norm(Ns,axis=1,keepdims=True).clip(1e-9),Ss
f='/home/claude/sg/film/soft.npz'
if not os.path.exists(f): a,b=make();np.savez(f,N=a,S=b)
_z=np.load(f);NS,SS=_z['N'],_z['S']
