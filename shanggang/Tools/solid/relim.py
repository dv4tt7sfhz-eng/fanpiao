# 只改最多转几度，别的不动：python3 relim.py 11 x-*
import sys,glob,os
from film import split,join,OUT
m=float(sys.argv[1])
for p in sys.argv[2:]:
    for f in glob.glob(OUT+p+'.s3d'):
        b=open(f,'rb').read();js,body=split(b);l=js['lim'];js['lim']=[max(-m,l[0]),min(m,l[1])]
        if js['lim']!=l: open(f,'wb').write(join(js,body))
