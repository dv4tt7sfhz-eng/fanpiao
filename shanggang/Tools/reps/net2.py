import net as N0
from net import *
g=(1+5**.5)/2;V=np.array([(0,s1,s2*g) for s1 in(1,-1) for s2 in(1,-1)]+[(s1,s2*g,0) for s1 in(1,-1) for s2 in(1,-1)]+[(s2*g,0,s1) for s1 in(1,-1) for s2 in(1,-1)],'f4');V/=np.linalg.norm(V[0])
class Net2(nn.Module):
    # 从 12 个方向看同一只手，每个方向用同一双眼睛，再把看到的合起来
    def __init__(s,e=16,c=32,d1=(1,2,4),d2=(8,12,8,4,1)):
        super().__init__();s.register_buffer('V',torch.from_numpy(V));s.i=nn.Conv1d(4,e,5,padding=2,bias=False);s.ib=nn.BatchNorm1d(e);s.A=nn.ModuleList([Block(e,d) for d in d1]);s.m=nn.Conv1d(2*e,c,1,bias=False);s.mb=nn.BatchNorm1d(c);s.B=nn.ModuleList([Block(c,d) for d in d2]);s.o=nn.Conv1d(c,2,1)
        with torch.no_grad(): s.o.bias[0]=-3.
    def forward(s,x):
        n,_,T=x.shape;a=torch.einsum('kd,ndt->nkt',s.V,x[:,:3]);w=torch.einsum('kd,ndt->nkt',s.V,x[:,3:]);k=len(s.V)
        na=x[:,:3].norm(dim=1,keepdim=True).expand(n,k,T);nw=x[:,3:].norm(dim=1,keepdim=True).expand(n,k,T)
        h=torch.stack([a,w*.4,na,nw*.4],2).reshape(n*k,4,T);h=F.relu(s.ib(s.i(h)))
        for b in s.A: h=b(h)
        h=h.reshape(n,k,-1,T);h=torch.cat([h.mean(1),h.amax(1)],1);h=F.relu(s.mb(s.m(h)))
        for b in s.B: h=b(h)
        o=s.o(h);return F.softplus(o[:,0]),o[:,1]
if __name__=='__main__':
    half=int(sys.argv[1]);steps=int(sys.argv[2]);out=sys.argv[3];N0.Net=lambda c=32:Net2()
    tr=[o for o in SES if o['i']%2!=half] if half<2 else SES
    net=N0.train(tr,steps);torch.save(net.state_dict(),out);print(sum(p.numel() for p in net.parameters()),'个数')
    if half<2:
        from seg import score
        P=[(o,*run(net,o)) for o in SES if o['i']%2==half];pickle.dump(P,open(f'Q{half}.pkl','wb'))
        for off in(.5,.7):
            r=score(P,dict(on=.7,off=off,pad=.3,rest=4.0));print(off,'全对%.3f 差1内%.3f 差2内%.3f 找到%.3f 断%.3f 误报%.2f 平均差%.2f'%r[:7])
        E=np.array([round(float(d[a:b].sum()))-r for o,d,e in P for a,b,r,n,m in o['sets'] if m]);print('标签头尾',(E==0).mean(),(abs(E)<=1).mean())
