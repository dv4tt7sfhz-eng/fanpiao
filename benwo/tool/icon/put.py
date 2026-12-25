import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from icon import render
import cv2,numpy as np,glob,json,os
from PIL import Image
A=os.path.dirname(os.path.abspath(__file__))+'/../../'
i=render(1024,892); s=render(1024,820); e=render(1024,1400,True)
ar=lambda im,n:cv2.resize(im,(n,n),interpolation=cv2.INTER_AREA)
def rounded(im,n,rad=.225,pad=0.):
    k=8; m=np.zeros((n*k,n*k),np.uint8); p=int(pad*n*k); L=n*k-2*p; r=int(rad*L); q=p+L-1
    cv2.rectangle(m,(p+r,p),(q-r,q),255,-1); cv2.rectangle(m,(p,p+r),(q,q-r),255,-1)
    for cx in(p+r,q-r):
        for cy in(p+r,q-r): cv2.circle(m,(cx,cy),r,255,-1)
    c=np.zeros((n,n,3),np.uint8); w=n-2*int(round(pad*n)); o=(n-w)//2; c[:]=(30,28,27); c[o:o+w,o:o+w]=ar(im,w); return np.dstack([c,ar(m,n)])
for d,f in(('mdpi',1),('hdpi',1.5),('xhdpi',2),('xxhdpi',3),('xxxhdpi',4)):
    p=A+f'android/app/src/main/res/mipmap-{d}/'; cv2.imwrite(p+'ic_launcher.png',rounded(i,int(48*f),.225,.04)); cv2.imwrite(p+'ic_launcher_foreground.png',ar(e,int(108*f)))
    n=int(108*f); k=8; y,x=np.mgrid[0:n*k,0:n*k].astype(np.float32); u=(x+.5)/(n*k)-.5; v=(y+.5)/(n*k)-.5; q=np.hypot(u,v); R=.165
    on=(q<R)|((q>R*1.22)&(q<R*1.52)&(np.abs(u)>.017)&(np.abs(v)>.017)); m=ar((on*255).astype(np.uint8),n); cv2.imwrite(p+'ic_launcher_monochrome.png',np.dstack([np.full((n,n,3),255,np.uint8),m]))
for f in glob.glob(A+'ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png'):
    n=cv2.imread(f).shape[0]; cv2.imwrite(f,ar(i if n>60 else s,n))
sz=[16,20,24,32,40,48,64,96,128,256]; im=[Image.fromarray(cv2.cvtColor(rounded(s if n<=48 else i,n,.225,0 if n<=32 else .03),cv2.COLOR_BGRA2RGBA)) for n in sz]
im[-1].save(A+'windows/runner/resources/app_icon.ico',sizes=[(n,n) for n in sz],append_images=im[:-1])
W=np.full((300,1100,3),(200,190,180),np.uint8); x=10
for n in sz[:-1]:
    a=cv2.cvtColor(np.array(im[sz.index(n)]),cv2.COLOR_RGBA2BGRA); t=a[...,3:]/255; W[10:10+n,x:x+n]=(a[...,:3]*t+W[10:10+n,x:x+n]*(1-t)); x+=n+10
m=cv2.imread(A+'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_monochrome.png',-1); m=m[54:-54,54:-54]; W[60:60+216,850:850+216]=(m[...,3:]/255*255*np.ones(3)).astype(np.uint8)
z=cv2.resize(W[10:42,10:120],None,fx=5,fy=5,interpolation=cv2.INTER_NEAREST); W[130:130+160,10:10+550]=z[:160,:550]; cv2.imwrite('/tmp/ico.png',W)
