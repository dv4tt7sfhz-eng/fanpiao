from net2 import *
n=Net2();n.load_state_dict(torch.load(sys.argv[1])) if sys.argv[1]!='-' else None;n.eval();o=[]
def fold(c,b):
    g=(b.weight/torch.sqrt(b.running_var+b.eps)).detach();w=(c.weight.detach()*g[:,None,None]).permute(2,1,0).contiguous().numpy();q=(b.bias-b.running_mean*g).detach().numpy();return [w.ravel(),q]
o+=fold(n.i,n.ib)
for b in n.A: o+=fold(b.a,b.b)
o+=fold(n.m,n.mb)
for b in n.B: o+=fold(b.a,b.b)
o+=[n.o.weight.detach().numpy()[0].ravel(),n.o.weight.detach().numpy()[1].ravel(),n.o.bias.detach().numpy()]
a=np.concatenate(o).astype('<f4');a.tofile(sys.argv[2]);print(len(a),'个数',a.nbytes//1024,'KB')
s=SES[3];d,e=run(n,dict(x=s['x'][:900]));s['x'][:900].astype('<f4').tofile('chk_x.bin');np.stack([d,e],1).astype('<f4').tofile('chk_y.bin')
