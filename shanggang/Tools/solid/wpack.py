# 手表用的小一号立体照片：从手机的那份缩小
import sys
from pack import *
S='/home/claude/sg/app4/shanggang/Resources/Solid/';D='/home/claude/sg/app4/shanggang/Watch/Solid/'
def small(n,W=480):
    js,L=unpack(open(S+n+'.s3d','rb').read());k=W/js['w'];bl=[];off=0;o=dict(w=js['w'],h=js['h'],a=js['a'],b=js['b'],f=js['f'],p=js['p'],lim=js['lim'],layers=[])
    def put(b):
        nonlocal off;bl.append(b);r=[off,len(b)];off+=len(b);return r
    for c,d,a,l in L:
        w=max(8,round(js['w']*(l['r'][2]-l['r'][0])*k));h=max(8,round(js['h']*(l['r'][3]-l['r'][1])*k));z=lambda x:cv2.resize(x,(w,h),interpolation=cv2.INTER_AREA);gw,gh=min(84,l['g'][0]),min(84,l['g'][1]);s=(d-l['lo'])/(l['hi']-l['lo']);g=cv2.resize(s,(gw,gh),interpolation=cv2.INTER_AREA)
        e=dict(c=put(jpg(z(c),76)),d=put(png((np.clip(g,0,1)*255).round().astype('u1'))),lo=l['lo'],hi=l['hi'],g=[gw,gh],r=l['r'])
        if a is not None: e['a']=put(jpg((np.clip(z(a),0,1)*255).round().astype('u1'),82))
        o['layers'].append(e)
    t=json.dumps(o,separators=(',',':')).encode();b=b'S3D1'+struct.pack('<I',len(t))+t+b''.join(bl);os.makedirs(D,exist_ok=True);open(D+'w-'+n[2:]+'.s3d','wb').write(b);return len(b)
if __name__=='__main__':
    v=[small(os.path.basename(f)[:-4]) for f in sorted(glob.glob(S+'x-*.s3d'))];print(len(v),'张',sum(v)//1024,'KB')
