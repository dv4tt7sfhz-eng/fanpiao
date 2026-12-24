import sys,importlib,time,numpy as np
from PIL import Image
from view import row
def sheet(MV,ids,out='/tmp/m.png',W=400,H=560,cols=8,ts=(0,.5,1.)):
    o=[]
    for k in ids:
        m=MV[k];m.solve(np.array(m.show) if hasattr(m,'show') else np.array(ts));n=len(m.ts);o+=[m.look(i,W=W,H=H) for i in range(min(3,n))];o.append(m.look(n-1 if m.id not in getattr(m,'v0',()) else 0,W=W,H=H,yaw=m.cam['yaw']+getattr(m,'dy',-125)))
    rows=[row(o[i:i+cols]) for i in range(0,len(o),cols)];S=Image.new('RGB',(max(r.width for r in rows),sum(r.height+8 for r in rows)));y=0
    for r in rows: S.paste(r,(0,y));y+=r.height+8
    S.save(out)
if __name__=='__main__':
    m=importlib.import_module(sys.argv[1]);sheet(m.MV,sys.argv[2:])
