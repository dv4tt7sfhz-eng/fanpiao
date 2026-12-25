import sys,subprocess,time
from multiprocessing import Pool
from show2 import *
def job(a):
    r,name,t=a;return np.asarray(frame(r,t,name,720,1280,2)).tobytes()
if __name__=='__main__':
    k,name,out=sys.argv[1:4];r=build(k);n=int(r['dur']*24);t0=time.time()
    p=subprocess.Popen(['ffmpeg','-y','-v','error','-f','rawvideo','-pix_fmt','rgb24','-s','720x1280','-r','24','-i','-','-vf','scale=out_color_matrix=bt709','-c:v','libx264','-crf','18','-pix_fmt','yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-movflags','+faststart',out],stdin=subprocess.PIPE)
    with Pool(2) as q:
        for i,b in enumerate(q.imap(job,[(r,name,i/24) for i in range(n)],chunksize=6)): p.stdin.write(b)
    p.stdin.close();p.wait();print(n,time.time()-t0)
