import sys,struct
from rnet import *
def fold(conv,bn):
    w=conv.weight.detach().numpy();g=bn.weight.detach().numpy()/np.sqrt(bn.running_var.numpy()+bn.eps);b=bn.bias.detach().numpy()-bn.running_mean.numpy()*g;return (w*g[:,None,None]).transpose(2,1,0).ravel(),b      # 次序：第几格、进、出
def main(p,out):
    n=Net();n.load_state_dict(torch.load(p));n.eval();real=set(REAL.values());b=bytearray(b'SGM1');b+=struct.pack('<I',len(IDS))
    for k in IDS: b+=(('*' if k in real else '')+k).encode().ljust(16,b'\0')
    L=[*fold(n.a,n.ab),*fold(n.b,n.bb),*fold(n.m,n.mb)]
    for c,q in zip(n.B,n.BN): L+=fold(c,q)
    L+=[n.o.weight.detach().numpy().T.ravel(),n.o.bias.detach().numpy()]
    b+=np.concatenate(L).astype('<f4').tobytes();open(out,'wb').write(b);print(len(b)/1024,'KB')
    rng=np.random.default_rng(5);X=np.stack([make(k,rng,W) for k in('bench','dbcurl','row')]+[q[3][20:20+W] for q in SETS[:5]]).astype('<f4')
    with torch.no_grad(): lp=F.log_softmax(n(torch.from_numpy(X.transpose(0,2,1).copy())),1).numpy().astype('<f4')
    open(out+'.chk','wb').write(struct.pack('<2I',len(X),lp.shape[1])+X.tobytes()+lp.tobytes())
if __name__=='__main__': main(sys.argv[1],sys.argv[2])
