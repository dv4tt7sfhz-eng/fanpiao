# 把片子画出来：3D + 发光的线 + 字
import sys,subprocess,time
from film import *
import cv2
from PIL import Image,ImageDraw,ImageFont
FT='/home/claude/sg/app4/shanggang/Resources/Fonts/ShanggangHei-Black.ttf';FN='/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc';NM='/home/claude/sg/app4/shanggang/Resources/Fonts/BarlowCondensed-SemiBold.ttf'
_f={}
def font(p,s):
    if (p,s) not in _f: _f[(p,s)]=ImageFont.truetype(p,s)
    return _f[(p,s)]
def text(D,xy,t,p,s,fill,anchor='mm',track=0):
    f=font(p,s)
    if not track: D.text(xy,t,font=f,fill=fill,anchor=anchor);return
    w=sum(f.getlength(c) for c in t)+track*(len(t)-1);x=xy[0]-(w/2 if anchor[0]=='m' else 0)
    for c in t: D.text((x,xy[1]),c,font=f,fill=fill,anchor='l'+anchor[1]);x+=f.getlength(c)+track
def lens(D,a,b,w,v):
    """两头尖、中间粗的光"""
    a,b=np.array(a,float),np.array(b,float);d=b-a;L=np.linalg.norm(d)+1e-6;n=np.array([-d[1],d[0]])/L;t=np.linspace(0,1,25);h=w*np.sin(np.pi*t)**.7+.35;q=[tuple(a+d*x+n*y) for x,y in zip(t,h)]+[tuple(a+d*x-n*y) for x,y in zip(t[::-1],h[::-1])];D.polygon(q,fill=v)
def overlay(r,s,im,name,total,t,ui=True):
    W,H=im.size;k=r['id'];Z=2;A=np.asarray(im).astype('f4')*s['dim'];gl=Image.new('L',(W*Z,H*Z),0);G=ImageDraw.Draw(gl);tx=Image.new('L',(W*Z,H*Z),0);X=ImageDraw.Draw(tx);wd,T=s['W'],s['T'];pj=lambda p:proj(s['cam'],p,W*Z,H*Z);S=W*Z/540;u=s['u']
    for m in s['q']['marks']:
        u0,u1=m['u'];a=float(ss_((u-u0)/.35)*ss_((u1-u)/.3))*s['dim']
        if a<=0: continue
        g=float(ease((u-u0)/.55));v=int(255*a)
        for l in m['mk']:
            if l[0]=='sole':
                p,q=pj(apos(wd,T,l[1])),pj(apos(wd,T,l[2]));c=(p+q)/2;lens(G,c+(p-c)*g,c+(q-c)*g,3.1*S,v)
            elif l[0] in('line','body'):
                p,q=pj(apos(wd,T,l[1])),pj(apos(wd,T,l[2]));d=q-p;n=np.array([-d[1],d[0]])/(np.linalg.norm(d)+1e-6)*l[5]*W*Z;e=.04;p2,q2=p+n+d*e,q+n-d*e;lens(G,p2,p2+(q2-p2)*g,2.6*S,v);o=d/(np.linalg.norm(d)+1e-6)*17*S
                X_a=int(255*a*ss_((u-u0-.1)/.3));X_b=int(255*a*ss_((u-u0-.4)/.3));hv=abs(d[0])>abs(d[1])*1.2;nn=n/(np.linalg.norm(n)+1e-6)*19*S;o2=(-nn,nn) if hv else (o*1.05,o*1.05);text(X,tuple(p2+(nn if hv else -o*1.05)+(d*.07 if hv else 0)),l[3],FN,round(19*S),X_a);text(X,tuple(q2+(nn if hv else o*1.05)-(d*.07 if hv else 0)),l[4],FN,round(19*S),X_b)
            elif l[0]=='trail':
                g0,g1=m['go'];f=float(ease((u-g0)/(g1-g0)));N=max(2,int(26*f));pts=[pj(apos(*scf(k,l[2]+(l[3]-l[2])*z)[2:4],l[1])) for z in np.linspace(0,f,N)]
                for j in range(N-1): z=(j+1)/N;w=(.5+2.2*z**2)*S;G.line([tuple(pts[j]),tuple(pts[j+1])],fill=int(v*(.12+.88*z**1.6)),width=max(1,round(w)))
        if m['tag']:
            p=pj(apos(wd,T,m['tag'][0]))
            if len(m['tag'])>2: p=(p+pj(apos(wd,T,m['tag'][2])))/2
            q=p+np.array(m['d'])*[W*Z,H*Z];e=p+(q-p)*g;G.line([tuple(p),tuple(e)],fill=v,width=max(1,round(1.5*S)));rr=3.6*S*min(1,g*2);G.ellipse([p[0]-rr,p[1]-rr,p[0]+rr,p[1]+rr],fill=v)
            f=font(FN,round(20*S));w=f.getlength(m['tag'][1]);c=q+np.array([(w/2 if m['d'][0]>0 else -w/2)*.55,(16*S if m['d'][1]>0 else -15*S)]);X.text(tuple(c),m['tag'][1],font=f,fill=int(255*a*ss_((u-u0-.25)/.3)),anchor='mm')
    g=np.asarray(gl).astype('f4');sz=(W,H);core=cv2.resize(g,sz,interpolation=cv2.INTER_AREA);b1=cv2.resize(cv2.GaussianBlur(cv2.resize(g,sz,interpolation=cv2.INTER_AREA),(0,0),3.2*W/540),sz);b2=cv2.GaussianBlur(core,(0,0),11*W/540)
    ti=s['ti'];up=(1-ss_(u/.55))*7*S;y0=H*Z*.742;text(X,(W*Z/2,y0+up),s['q']['title'],FT,round(43*S),int(250*ti),track=2.6*S);text(X,(W*Z/2,y0+44*S+up*.6),s['q']['sub'],FN,round(21*S),int(205*ss_((u-.18)/.5)*ss_((s['q']['dur']-u)/.28)))
    if ui:
        text(X,(28*S,42*S),s['q']['ch'] or name,FN,round(19*S),235,'lm');text(X,(W*Z-28*S,42*S),f'0:{int(t):02d} / 0:{int(total):02d}',FN,round(17*S),200,'rm');X.rectangle([28*S,62*S,W*Z-28*S,63.4*S],fill=52);X.rectangle([28*S,62*S,28*S+(W*Z-56*S)*t/total,63.4*S],fill=235)
        cx,cy=W*Z/2,H*Z-62*S;X.ellipse([cx-26*S,cy-26*S,cx+26*S,cy+26*S],fill=34);q=8*S;X.line([(cx-q,cy-q),(cx+q,cy+q)],fill=235,width=round(2.4*S));X.line([(cx-q,cy+q),(cx+q,cy-q)],fill=235,width=round(2.4*S))
    t_=cv2.resize(np.asarray(tx).astype('f4'),sz,interpolation=cv2.INTER_AREA)
    # 字下面压暗一点
    yy=np.linspace(0,1,H)[:,None];sh=1-.72*np.clip((yy-.62)/.13,0,1)*np.clip((1.02-yy)/.1,0,1)-.55*np.clip((.10-yy)/.10,0,1);A*=sh[...,None]
    c1=(core*1.0+b1*.95)[...,None]*np.array([1,1,1]);c2=(b2*1.0)[...,None]*np.array([.75,.9,1.]);A=A+c1+c2;A=A*(1-t_[...,None]/255)+t_[...,None]*np.array([.955,.955,.94]) if True else A
    return Image.fromarray(np.clip(A,0,255).astype('u1'))
def frame(r,t,name,W=540,H=960,ss=2,ui=True): s=at(r,t);return overlay(r,s,image(r,s,W,H,ss),name,r['dur'],t,ui)
if __name__=='__main__':
    k,name=sys.argv[1:3];r=build(k)
    if len(sys.argv)>3 and sys.argv[3]=='sheet':
        t=0;L=[]
        for q in r['shots']:
            for f in((.25,.83) if not q.get('rep') and q['cut'] else (.45,.8)): L.append(frame(r,t+q['dur']*f,name,360,640,2))
            t+=q['dur']
        Z=Image.new('RGB',(6*366,2*646),(70,70,70))
        for i,x in enumerate(L): Z.paste(x,(i%6*366,i//6*646))
        Z.save('/tmp/t.jpg',quality=90)
