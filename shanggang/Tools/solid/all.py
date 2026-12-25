# 每一张图的特别交代
import sys,time
from pack import *
FACES=json.load(open('faces.json')) if os.path.exists('faces.json') else {}
SP={'push':dict(face=(300,200,620,560,3),fine=(320,215,590,485)),'legs':dict(big=.006),'ai':dict(fine=(395,215,745,565)),'morning':dict(tau=.03),'body':dict(lim=(-14,14)),'food':dict(mid=False,lim=(-11,11)),'memo':dict(mid=False),'me':dict(mid=False),'opening':dict(front=(.05,.12),fillr=.3,lim=(-10,10)),'night':dict(lim=(-14,14),pack=dict(refl=True)),'pulse':dict(mid=False,flat=.2,lim=(-7,7)),'countlit':dict(mid=False,flat=.3,lim=(-9,9)),'buds':dict(lim=(-8,8)),'scale':dict(lim=(-10,10)),'ava':dict(lim=(-9,9)),**{'gear-'+k:dict(flat=.22,lim=(-11,11)) for k in ('bench','hip','lat','legext','pull','rack')},'gear-push':dict(lim=(-11,11)),'gear-db':dict(lim=(-14,14)),'gear-bar':dict(lim=(-14,14)),'stairs':dict(lim=(-13,13),pack=dict(refl=True)),'longroad':dict(pack=dict(refl=True)),'arm':dict(lim=(-11,11))}
OUT='/home/claude/sg/app4/shanggang/Resources/Solid/'
DUST={'legs','push','pull','rest','between','ai','arm','barbell','bike','body','done','gym','record','rope','shoulder','stretch','pushup','plates','wall','x'}
def one(n):
    if n[:2]=='x-': SP[n]={'flat':.45,**SP.get(n,{})}
    if n[:2]=='x-' or n[:4]=='gear': import solid,lama;solid.HI=840;lama.SIDE=600      # 小图，不用算那么细
    sp=dict(SP.get(n,{}));fb=sp.pop('fine',None);lim=sp.pop('lim',None);k=sp.pop('pack',{})
    if 'face' not in sp and n in FACES: f=FACES[n];b=f[1];sp['face']=(*b,640/(b[2]-b[0]))
    q=make(n,**sp)
    if fb and q['layers']: c,d,a=q['layers'][0];q['layers'][0]=(fine(c,fb,s=2) if True else c,d,a)
    lim=lim or ((-11,11) if n[:2]=='x-' else (-12,12) if q['heads'] else (-17,17));b=pack(q,lim=lim,dust=n in DUST,dk=4 if max(q['im'].shape)>1100 else 3,**k);os.makedirs(OUT,exist_ok=True);open(OUT+n+'.s3d','wb').write(b);return q,b,lim
if __name__=='__main__':
    for n in sys.argv[1:]:
        t=time.time()
        try: q,b,lim=one(n)
        except Exception as e: print('不行',n,repr(e)[:200],flush=True);continue
        im=np.hstack([look(b,y,p,W=300 if q['im'].shape[0]>q['im'].shape[1] else 460,gain=1.25) for y,p in ((lim[0],0),(0,0),(lim[1],0),(5,6))]);Image.fromarray(im).save(f'/tmp/v/{n}.jpg',quality=88);print(n,len(q['layers']),len(q['heads']),len(b)//1024,'KB',round(time.time()-t),flush=True)
