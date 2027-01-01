# 只重算几个动作的教程镜头：python3 relesson.py 动作 动作 ...
from lesson import *
from PIL import Image
P='/home/claude/sg/shanggang/Resources/lessons.json';L=json.load(open(P));I=[];ids=[x['id'] for x in L['lessons']]
for k in sys.argv[1:]:
    l=build(k);L['lessons'][ids.index(k)]=json.loads(json.dumps(l));I.append(preview(k,l,W=220,H=320))
json.dump(L,open(P,'w'),ensure_ascii=False,separators=(',',':'))
S=Image.new('RGB',(max(x.width for x in I),len(I)*326))
for i,x in enumerate(I): S.paste(x,(0,i*326))
S.save('/tmp/re4.png')
