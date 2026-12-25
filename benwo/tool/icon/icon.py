# 图标：光球和围着它的四块钛板。三种灯的照片按首页那套光加起来，取中间一块
import cv2,numpy as np,os,sys
P=os.path.dirname(os.path.abspath(__file__))+'/../../assets/lamp/'; rd=lambda n:cv2.imread(P+n+'.webp',0).astype(np.float32)/255
li=lambda x:np.clip(x,0,None)**2.2
def show(c):
    c=np.where(c<.55,c,.55+.45*(1-np.exp(-(c-.55)/.45))); g=np.clip(c,0,None)**.4545; k=np.clip(g/.6,0,1); k=(k*k*(3-2*k))[...,None]
    return np.clip(g[...,None]*(np.float32([1.05,.985,.945])*(1-k)+k),0,1)
a,b,c=rd('left'),rd('right'),rd('lamp'); CX,CY,R=511.,766.,329.
def render(N,S,ext=False):   # N 像素见方，照片上取 S 见方；ext：四边往外多画一圈（安卓会裁）
    y,x=np.mgrid[0:N*2,0:N*2].astype(np.float32); u=(x+.5)/(2*N)*S-S/2; v=(y+.5)/(2*N)*S-S/2; d=np.hypot(u,v)/R
    soft=lambda t,m,z:np.sign(t)*np.where(np.abs(t)<m,np.abs(t),m+(z-m)*(1-np.exp(-(np.abs(t)-m)/(z-m))))
    if ext: u,v=soft(u,400,462),soft(v,560,690)
    f=lambda p:cv2.remap(p,CX+u,CY+v,cv2.INTER_CUBIC); A,B,C=li(f(a)),li(f(b)),li(f(c))
    ball=np.clip((1-d)*R/S*2*N/2+.5,0,1); plate=.30*A+.30*B+.62*C; z=np.sqrt(np.clip(1-d*d,0,1))
    orb=.34*A+.34*B+.74*C**1.9*(.70+.32*z); o=plate*(1-ball)+orb*ball
    vg=1-.30*np.clip((np.hypot(u,v)/(S/2)-.75)/.7,0,1); o=o*vg
    o=show(o); g=cv2.GaussianBlur(np.clip(o-.72,0,1),(0,0),N*.03); o=np.clip(o+g*.22,0,1)
    return (cv2.resize(o,(N,N),interpolation=cv2.INTER_AREA)*255+.5).astype(np.uint8)
if __name__=='__main__':
    i=render(1024,892); cv2.imwrite('/tmp/icon1024.png',i); e=render(1024,1400,True); cv2.imwrite('/tmp/icon_and.png',e)
    r=lambda im,n,rad:(lambda q,m:(q*m[...,None]+np.uint8([200,190,180])*(1-m[...,None])).astype(np.uint8))(cv2.resize(im,(n,n),interpolation=cv2.INTER_AREA),(lambda m:cv2.resize(m,(n,n),interpolation=cv2.INTER_AREA).astype(np.float32)/255)(cv2.rectangle(np.zeros((n*4,n*4),np.uint8),(0,0),(0,0),0) if False else (lambda z:[cv2.rectangle(z,(int(rad*n*4),0),(int(n*4-rad*n*4),n*4),255,-1),cv2.rectangle(z,(0,int(rad*n*4)),(n*4,int(n*4-rad*n*4)),255,-1)]+[cv2.circle(z,(cx,cy),int(rad*n*4),255,-1) for cx in(int(rad*n*4),int(n*4-rad*n*4)) for cy in(int(rad*n*4),int(n*4-rad*n*4))] and z)(np.zeros((n*4,n*4),np.uint8))))
    W=np.full((560,1500,3),(200,190,180),np.uint8); x=20
    for n in(512,180,96,48,32): W[20:20+n,x:x+n]=r(i,n,.225); x+=n+20
    s=int(1024/6); ec=e[s:-s,s:-s]; x=560
    for n in(300,120): W[230:230+n,x:x+n]=r(ec,n,.499); x+=n+20
    cv2.imwrite('/tmp/icons.png',W)
