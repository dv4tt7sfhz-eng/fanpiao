# 只换几条：python3 fpatch.py burpee deadlift
import sys;from fexport import *
j=json.load(open(R+'films.json'));I={f['id']:i for i,f in enumerate(j['films'])}
for k in sys.argv[1:]: j['films'][I[k]]=go(k);print(k)
open(R+'films.json','w').write(json.dumps(j,ensure_ascii=False,separators=(',',':')))
