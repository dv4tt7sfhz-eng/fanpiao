# 小身体图：正面、背面各站一个人，一张灰的，加上 16 块肉各一张透明的红。App 里按练到的叠上去
import os,json
from bake import *
from lesson import scene,PK,sc,GH
from view import *
from PIL import Image
A='/home/claude/sg/app4/shanggang/Resources/Assets.xcassets/'
FLESH=[('trap',['traps']),('shoulder',['deltoid_anterior','deltoid_lateral','deltoid_posterior']),('chest',['chest']),('lat',['lats']),('upback',['upper_back','rotator_cuff']),('lowback',['lower_back']),('abs',['abs']),('side',['obliques','serratus']),('biceps',['biceps','brachialis']),('triceps',['triceps']),('forearm',['brachioradialis','forearm_flexors','forearm_extensors']),('glute',['glutes','hip_abductors']),('quad',['quads']),('ham',['hamstrings']),('inner',['adductors']),('calf',['calves','peroneals'])]
P,N,_,T,pr=sc('stand',0);W,H=159,300
def pair(h=None):
    s=Image.new('RGB',(W*2,H))
    for i,y in enumerate((18,198)): s.paste(draw([body(P,N,h,deep=(.62,.012,.010))],target=(0,.885,.02),dist=3.62,yaw=y,pitch=3,W=W,H=H,floor=False,bg=False,ss=3),(i*W,0))
    return s
def put(name,im,ext,**k):
    d=A+name+'.imageset';os.makedirs(d,exist_ok=True);im.save(d+'/'+name+'.'+ext,**k);json.dump({"images":[{"filename":name+'.'+ext,"idiom":"universal"}],"info":{"author":"xcode","version":1}},open(d+'/Contents.json','w'))
B=pair();b=np.asarray(B).astype(float);S=[B];tot=0
al=np.clip(b.max(2)/26,0,1);put('bm-base',Image.fromarray(np.dstack([b,al*255]).round().astype('u1'),'RGBA'),'png')
for n,gs in FLESH:
    h=np.zeros(len(P0))
    for g in gs: h=np.maximum(h,GH[g])
    r=np.asarray(pair(h)).astype(float);a=np.clip((np.abs(r-b).max(2)-3)/22,0,1);o=np.dstack([r*(a>0)[...,None],a*255]).round().astype('u1')
    put('bm-'+n,Image.fromarray(o,'RGBA'),'png');tot+=os.path.getsize(A+f'bm-{n}.imageset/bm-{n}.png');S.append(Image.fromarray((b*(1-a[...,None])+r*a[...,None]).round().astype('u1')))
Z=Image.new('RGB',(6*(2*W+8),3*(H+8)))
for i,x in enumerate(S): Z.paste(x,(i%6*(2*W+8),i//6*(H+8)))
Z.save('/tmp/bm.png');print(tot,Z.size)
