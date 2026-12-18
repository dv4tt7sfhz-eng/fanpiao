import sys, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
RAW='/mnt/project-files/benwo/raw/'
OUT=sys.argv[1]
import os
DARK=int(os.environ.get('DARK','64'))
SHEETS={
 'sheet_real_badges2.png':[['badge_habit_7','badge_habit_21'],[None,None]],
 'sheet_real_icons1.png':[['icon_book','icon_brain','icon_bubbles'],['icon_calendar','icon_chip','icon_clock'],
    [('icon_cups',2),'icon_focus','icon_habit'],['icon_hourglass','icon_idea','icon_lock']],
 'sheet_real_icons2.png':[['icon_moon','icon_pulse','icon_review'],['icon_share','icon_shield','icon_star'],
    ['icon_stones','icon_target','icon_wave'],['icon_apps',None,None]],
 'sheet_real_badges.png':[['badge_blank','badge_brave','badge_change'],['badge_deep_work','badge_first_step','badge_focus_10'],
    ['badge_habit_66','badge_know_self','badge_levelup'],['badge_meet','badge_reader','badge_review']],
}
def runs(v,th,minw=20,gap=8):
    r=[];on=False
    for i,x in enumerate(v):
        if x>th and not on: s=i;on=True
        if x<=th and on: r.append([s,i]);on=False
    if on:r.append([s,len(v)])
    m=[]
    for a in r:
        if m and a[0]-m[-1][1]<gap: m[-1][1]=a[1]
        else: m.append(a)
    return [x for x in m if x[1]-x[0]>minw]
GLOW={'badge_brave','badge_focus_10','icon_focus','icon_moon','icon_idea'}
def piece(img,mx,x0,x1,y0,y1,pad=14,glow=False):
    X0,X1=max(0,x0-pad),min(img.shape[1],x1+pad); Y0,Y1=max(0,y0-pad),min(img.shape[0],y1+pad)
    c=img[Y0:Y1,X0:X1]; cm=mx[Y0:Y1,X0:X1]
    dark=cm<DARK
    lab,_=nd.label(dark)
    border=set(np.unique(np.r_[lab[0],lab[-1],lab[:,0],lab[:,-1]]))-{0}
    bg=np.isin(lab,list(border)); hole=np.zeros_like(bg)
    # enclosed holes that are near pure black and not tiny (e.g. inside a headphone band or padlock shackle)
    for j in range(1,lab.max()+1):
        if j in border: continue
        comp=lab==j
        ys_,xs_=np.where(comp)
        h_,w_=np.ptp(ys_)+1,np.ptp(xs_)+1
        if comp.sum()>900 and min(h_,w_)>24 and comp.sum()>0.3*h_*w_ and cm[comp].mean()<16: bg|=comp; hole|=comp
    # soft alpha in bg region from brightness (keeps glows), solid inside
    mn=c.min(2); sat=(cm-mn)/np.maximum(cm,1)
    warm=glow&(c[...,0]>=c[...,1])&(c[...,1]>=c[...,2]*0.9)&(sat>0.38)
    soft=np.where(warm,np.clip((cm-6)/(DARK+30.0),0,1),np.clip((cm-8)/26.0,0,1))
    soft=np.where(hole,np.clip((cm-14)/20.0,0,1),soft)
    a=np.where(bg,soft,1.0)
    a=nd.gaussian_filter(a,0.7)
    a=np.where(bg,np.minimum(a,soft+0.15),a)
    # keep largest stuff only: drop specks
    solid=a>0.5
    lab2,nl=nd.label(solid)
    if nl>1:
        sz=nd.sum(solid,lab2,range(1,nl+1))
        keep=np.isin(lab2,[j+1 for j,s in enumerate(sz) if s>sz.max()*0.04])
        keep=nd.binary_dilation(keep,iterations=6)
        a=a*keep
    ys,xs=np.where(a>0.03)
    c=c[ys.min():ys.max()+1,xs.min():xs.max()+1]; a=a[ys.min():ys.max()+1,xs.min():xs.max()+1]
    # brighten colour of semi transparent glow pixels (unpremultiply-ish)
    rgb=c/np.maximum(a[...,None],0.08)
    rgb=np.clip(rgb,0,255)
    rgba=np.dstack([rgb,a*255]).astype(np.uint8)
    return Image.fromarray(rgba,'RGBA')

def save(im,n):
    S=256; inner=232
    sc=inner/max(im.size)
    im=im.resize((max(1,round(im.width*sc)),max(1,round(im.height*sc))),Image.LANCZOS)
    can=Image.new('RGBA',(S,S),(0,0,0,0))
    can.paste(im,((S-im.width)//2,(S-im.height)//2),im)
    can.save(f'{OUT}/{n}.webp',quality=86,alpha_quality=90,method=6)

done=[]
for f,layout in sorted(SHEETS.items(),key=lambda x:x[0]=='sheet_real_badges2.png'):
    img=np.asarray(Image.open(RAW+f).convert('RGB')).astype(np.float32)
    mx=img.max(2)
    obj=mx>28
    rows=runs(obj.sum(1),3)
    assert len(rows)==len(layout),(f,rows)
    for (y0,y1),names in zip(rows,layout):
        cols=runs(obj[y0:y1].sum(0),2)
        exp=sum(n[1] if isinstance(n,tuple) else 1 for n in names)
        assert len(cols)==exp,(f,y0,cols,names)
        i=0
        for n in names:
            if n is None: i+=1; continue
            k=1
            if isinstance(n,tuple): n,k=n
            x0=cols[i][0]; x1=cols[i+k-1][1]; i+=k
            if k>1:
                pieces=[piece(img,mx,cols[j][0],cols[j][1],y0,y1) for j in range(i-k,i)]
                h=max(p.height for p in pieces); ov=0.22
                w=pieces[0].width+sum(int(p.width*(1-ov)) for p in pieces[1:])
                im=Image.new('RGBA',(w,h),(0,0,0,0)); xs=[0]
                for p in pieces[1:]: xs.append(xs[-1]+int(pieces[len(xs)-1].width*(1-ov)))
                for p,x in reversed(list(zip(pieces,xs))): im.alpha_composite(p,(x,h-p.height))
                save(im,n); done.append(n); continue
            im=piece(img,mx,x0,x1,y0,y1,glow=n in GLOW); save(im,n); done.append(n); continue
print(len(done),sorted(done))
