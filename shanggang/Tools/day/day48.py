# 2.6：新动作的白天小图
import sys,os,json;sys.path.insert(0,'/home/claude/sg/day');sys.path.append('/home/claude/sg/fig3')
from lt import *
from m8 import NEW
import re
TT=eval(re.search(r"^TT=(\{.*?\})",open('/home/claude/sg/fig3/pics48.py').read(),re.M).group(1));A='/home/claude/sg/shanggang/Resources/Assets.xcassets/';S=[]
for k in NEW:
    im=go(k,TT.get(k,.95),366,300,2,plate=None,dist=film.MV[k].cam['dist']*.92,high=.5);d=A+'l-'+k+'.imageset';os.makedirs(d,exist_ok=True);im.save(d+'/l-'+k+'.jpg',quality=96,subsampling=0);json.dump({"images":[{"filename":'l-'+k+'.jpg',"idiom":"universal"}],"info":{"author":"xcode","version":1}},open(d+'/Contents.json','w'));S.append(im)
Z=Image.new('RGB',(8*186,6*153))
for i,x in enumerate(S): Z.paste(x.resize((183,150)),(i%8*186,i//8*153))
Z.save('/tmp/day.png')
