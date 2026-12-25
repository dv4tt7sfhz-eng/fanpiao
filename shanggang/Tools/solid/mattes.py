import sys;from ai import *;from solid import load;import time
for n in sys.argv[1:]:
    if __import__('os').path.exists(f'/home/claude/sg/solid/m/{n}.png'): continue
    im=load(n);t=time.time()
    lit=np.clip((im/255.)**.6*255,0,255).astype('u1');m=matte(lit,'birelite.onnx');Image.fromarray((m*255).astype('u1')).save(f'/home/claude/sg/solid/m/{n}.png');print(n,round(time.time()-t,1),flush=True)
