# 片子用的：灯怎么照、肉有多红
import sys;sys.path.insert(0,'/home/claude/sg/film');sys.path.append('/home/claude/sg/fig3')
from bake import *
import view
from view import draw,body
from lesson import scene,PK,sc,GH,apos,AI
def heatv(k,i,x=1.):
    pk=PK[k];h=np.zeros(len(P0));sg=np.where(P0[:,0]<0,pk['gR'][i],pk['gL'][i])
    for g,v in MV[k].main.items(): h=np.maximum(h,GH[g]*v)
    return h*sg*x
def film(a,b,r,amt=1.,dim=.30,rim=1.,red=1.,floor=.35): return [*a,*b,r,amt,dim,rim,red,floor]
