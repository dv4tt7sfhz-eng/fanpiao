# 留几种动作的真数据不给看，只给 3D 动作：看「从来没见过真人做」的动作认得出几成
from rnet import *
steps=int(sys.argv[1]);folds=[['bench','lateral','dbrow'],['dbcurl','ohp','lunge'],['pushup','overhead','rearfly'],['dbpress','airsquat','sumo'],['crunch','burpee']]
if len(sys.argv)>2: folds=[folds[int(i)] for i in sys.argv[2].split(',')]
AL=[k for k in IDS if k not in STILL];rng=np.random.default_rng(0);allp=[]
for h in folds:
    tr=[q for q in SETS if q[0]%2==1 and q[2] not in h];te=[q for q in SETS if q[2] in h];b=Bank(tr,AL,[q[1] for q in IDLE if q[0]%2==1],p=.5)
    net=train(b,steps,log=False);LP=[(q[2],setlp(net,q[3])) for q in te];torch.save(net.state_dict(),'loeo_'+h[0]+'.pt');pickle.dump(LP,open('loeo_'+h[0]+'.lp','wb'))
    print('没给看真人的：',h,'在全部里挑 %.2f'%report(LP,AL),'一天6个里挑 %.2f'%plans(LP,rng,ids=h),{k:round(float(plans([x for x in LP if x[0]==k],rng,ids=[k])),2) for k in h},flush=True);allp+=LP
print('合起来 6个里挑 %.3f'%plans(allp,rng))
