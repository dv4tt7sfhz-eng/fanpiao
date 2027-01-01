# 2.6：把 48 条新片子加进 films.json（老的 55 条不动），按动作库的顺序排
import sys
sys.path.append('/home/claude/sg/fig3')
from fexport import *
from m8 import NEW,ORDER
if __name__=='__main__':
    j=json.load(open(R+'films.json'));D={f['id']:f for f in j['films']}
    assert [dict(j=int(a),p=[round(float(x),4) for x in p]) for a,p in AN2[96:]]==j['extra']
    with Pool(int(__import__("os").environ.get("NP","1"))) as p:
        for f in p.imap_unordered(go,NEW): D[f['id']]=f;print(f['id'],len(D),flush=True)
    j['films']=[D[k] for k in ORDER];open(R+'films.json','w').write(json.dumps(j,ensure_ascii=False,separators=(',',':')))
