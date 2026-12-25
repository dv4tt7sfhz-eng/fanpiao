# 给手机用：films.json（55 条片子的镜头、灯、字）和 film.bin（抹平的肌肉、鞋袜、光脚要藏起来的地方）
import struct
from multiprocessing import Pool
from film import *
R='/home/claude/sg/app4/shanggang/Resources/'
def conv(r):
    f=lambda v:[round(float(x),3) if i else round(float(x),2) for i,x in enumerate(v)]
    S=[]
    for q in r['shots']:
        M=[]
        for m in q['marks']:
            L=[]
            for l in m['mk']:
                if l[0]=='sole': L.append(dict(k='sole',a=l[1],b=l[2]))
                elif l[0]=='trail': L.append(dict(k='trail',a=l[1],b=l[1],o=l[2],e=l[3],g=[round(x,2) for x in m['go']]))
                else: L.append(dict(k=l[0],a=l[1],b=l[2],s=l[3],t=l[4],o=round(l[5],3)))
            d=dict(u=[round(x,2) for x in m['u']],l=L)
            if m['tag']: d['tag']=dict(a=m['tag'][0],s=m['tag'][1],d=[round(x,3) for x in m['d']],**({'b':m['tag'][2]} if len(m['tag'])>2 else {}))
            M.append(d)
        S.append(dict(ch=q['ch'],title=q['title'],sub=q['sub'],dur=round(q['dur'],2),cut=q['cut'],**({'rep':1} if q.get('rep') else {}),x=[f(v) for v in q['x']],cam=[f(v) for v in q['cam']],foc=[[round(v[0],2),v[1],v[2],round(v[3],3),v[4]] for v in q['foc']],heat=[f(v) for v in q['heat']],marks=M))
    return dict(id=r['id'],shots=S)
def go(k): return conv(build(k))
def binary():
    b=bytearray();A=lambda x:b.extend(np.ascontiguousarray(x).tobytes())
    b.extend(b'SGS1');b.extend(struct.pack('<4I',len(P0),BARE.size,len(SHOE['P']),SHOE['F'].size))
    z=np.zeros((len(P0),4),'i1');z[:,:3]=np.round(NS*127);z[:,3]=np.round(SS.clip(0,1)*127);A(z)
    s=SHOE;v=np.zeros(len(s['P']),np.dtype([('p','<i2',4),('n','i1',4),('j','u1',4),('w','u1',4),('f','u1',4)]));v['p'][:,:3]=np.round(s['P']*16384);v['p'][:,3]=np.round(s['A']*32767);v['n'][:,:3]=np.round(s['N']*127);v['n'][:,3]=3;v['j']=s['J'];w=np.floor(s['W']*255+.5).astype(int);w[np.arange(len(w)),w.argmax(1)]+=255-w.sum(1);v['w']=w;v['f'][:,:3]=np.round(np.clip(s['C']*2,0,1)*255);A(v)
    A(BARE.astype('<u2'));A(s['F'].astype('<u2'))
    open(R+'film.bin','wb').write(b);print('film.bin',len(b)//1024,'KB')
if __name__=='__main__':
    from m6 import ORDER
    binary()
    with Pool(2) as p: fs=p.map(go,ORDER,chunksize=3)
    ex=[dict(j=int(j),p=[round(float(x),4) for x in p]) for j,p in AN2[96:]]
    t=json.dumps(dict(extra=ex,films=fs),ensure_ascii=False,separators=(',',':'));open(R+'films.json','w').write(t);print(len(fs),'条',len(t.encode())//1024,'KB',len(ex))
