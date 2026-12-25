import numpy as np,cv2,onnxruntime as ort,os
from PIL import Image
D='/home/claude/sg/solid/models/';_s={}
def sess(f):
    if f not in _s:
        o=ort.SessionOptions();o.intra_op_num_threads=2;o.enable_cpu_mem_arena=False;o.enable_mem_pattern=False;_s[f]=ort.InferenceSession(D+f,o,providers=['CPUExecutionProvider'])
    return _s[f]
MU=np.array([.485,.456,.406],'f4');SD=np.array([.229,.224,.225],'f4')
def depth(im,side=742):
    """im: RGB uint8。近的大、远的小（视差），归一到 0..1"""
    h,w=im.shape[:2];k=side/max(h,w);H,W=max(14,round(h*k/14)*14),max(14,round(w*k/14)*14)
    x=cv2.resize(im,(W,H),interpolation=cv2.INTER_AREA if k<1 else cv2.INTER_CUBIC).astype('f4')/255;x=((x-MU)/SD).transpose(2,0,1)[None].astype('f4')
    d=sess('da2s.onnx').run(None,{'image':x})[0][0];return d
def matte(im,which='birefnet.onnx'):
    x=cv2.resize(im,(1024,1024),interpolation=cv2.INTER_LINEAR).astype('f4')/255
    if which=='isnet.onnx': x=((x-.5)/1.0).transpose(2,0,1)[None].astype('f4');s=sess(which);y=s.run([s.get_outputs()[0].name],{s.get_inputs()[0].name:x})[0][0,0];y=(y-y.min())/(y.max()-y.min()+1e-6)
    else: x=((x-MU)/SD).transpose(2,0,1)[None].astype('f4');s=sess(which);y=s.run(None,{s.get_inputs()[0].name:x})[-1][0,0];y=1/(1+np.exp(-y))
    return cv2.resize(y,(im.shape[1],im.shape[0]),interpolation=cv2.INTER_LINEAR)
