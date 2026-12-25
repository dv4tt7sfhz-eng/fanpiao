# 给 Tests/main.swift 对答案：同一秒，镜头、姿势、亮的地方要和这里一样
from film import *
o={}
for k in('dbbench','squat','lunge','burpee','pulldown'):
    r=build(k);L=[]
    for t in(1.,3.3,7.2,11.,14.5,18.,22.,26.4):
        s=at(r,t);f=s['foc'];L.append(dict(t=t,i=s['i'],x=round(float(s['x']),5),cam=[round(float(v),4) for v in s['cam']],a=[round(float(v),4) for v in f[0]],b=[round(float(v),4) for v in f[1]],r=[round(float(f[2]),4),round(float(f[3]),4),round(float(s['heat']),4),round(float(s['dim']),4)]))
    o[k]=L
json.dump(o,open('/home/claude/sg/app4/shanggang/Tests/film-check.json','w'),separators=(',',':'));print({k:len(v) for k,v in o.items()})
