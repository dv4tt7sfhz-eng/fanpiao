from m6 import *
import sys
from PIL import Image
o=[];
for a in sys.argv[1:]:
    k,n=a.split(':');m=MV[k];m.bake();ii=np.linspace(0,len(m.ts)-1,int(n)).astype(int)
    r=[]
    for i in ii:
        c=dict(m.cam);tg=np.array(c['target'],float)
        if getattr(m,'stride',0): tg[2]+=m.poses[i].root[2]
        r.append(m.look(i,W=230,H=300,target=tuple(tg)))
    o+= [row(r[j:j+12]) for j in range(0,len(r),12)]
S=Image.new('RGB',(max(r.width for r in o),sum(r.height+6 for r in o)));y=0
for r in o: S.paste(r,(0,y));y+=r.height+6
S.save('/tmp/s.png')
