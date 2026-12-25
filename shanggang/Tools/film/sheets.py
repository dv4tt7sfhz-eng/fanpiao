import sys,pickle,traceback,time
from show2 import *
NM={'squat':'深蹲'}
def one(k,name=''):
    r=build(k);t=0;L=[]
    for q in r['shots']:
        fr=((.24,.86) if q is r['shots'][0] else (.6,) if q['cut'] and q['ch'] in('动作准备','找发力') else (.55,) if q.get('rep') else (.86,))
        for f in fr: L.append(frame(r,t+q['dur']*f,name or k,216,384,2))
        t+=q['dur']
    Z=Image.new('RGB',(len(L)*220,388),(70,70,70))
    for i,x in enumerate(L): Z.paste(x,(i*220,0))
    return r,Z
if __name__=='__main__':
    from m6 import ORDER
    ks=sys.argv[1:] or ORDER;out={}
    for k in ks:
        t=time.time()
        try: r,Z=one(k);Z.save(f'/tmp/fs-{k}.png');json.dump(r,open(f'/tmp/film-{k}.json','w'),ensure_ascii=False);print(k,r['dur'],round(time.time()-t,1),flush=True)
        except Exception: print('不行',k,traceback.format_exc()[-400:],flush=True)
