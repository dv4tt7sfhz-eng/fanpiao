# 白天用的动作小图：和 thumbs.py 一样的姿势和镜头，换成白天的灯
import sys;sys.path.insert(0,'/home/claude/sg/look')
from lt import *
import re,json
src=open('/home/claude/sg/fig3/thumbs.py').read();TT=eval(re.search(r'TT=(\{.*?\})',src).group(1));low=('plank','pushup','narrowpush','sideplank','climber','superman','crunch','bridge','liftleg','pronepull','pronet','pike')
A='/home/claude/sg/app4/shanggang/Resources/Assets.xcassets/';S=[]
for k in film.MV:
    if not os.path.isdir(A+'f-'+k+'.imageset'): continue
    c=dict(film.MV[k].cam);im=go(k,TT.get(k,.6),366,300,2,plate=None,dist=c['dist']*(.80 if k in low else .92),high=.5)
    d=A+'l-'+k+'.imageset';os.makedirs(d,exist_ok=True);im.save(d+'/l-'+k+'.jpg',quality=96,subsampling=0);json.dump({"images":[{"filename":'l-'+k+'.jpg',"idiom":"universal"}],"info":{"author":"xcode","version":1}},open(d+'/Contents.json','w'));S.append(im)
Z=Image.new('RGB',(8*372,((len(S)+7)//8)*306))
for i,x in enumerate(S): Z.paste(x,(i%8*372,i//8*306))
print(len(S));Z.resize((Z.width//2,Z.height//2)).save('/home/claude/sg/look/lth.png')
