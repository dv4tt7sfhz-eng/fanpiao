import json,struct,numpy as np,ctypes
D='/home/claude/sg/fig3/';NAME=D+'rel/human-muscle-rig'
M=json.load(open(NAME+'.json'))
def glb(p):
    b=open(p,'rb').read();n=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+n]),b[20+n+8:]
def acc(j,b,i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];T={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    o=v.get('byteOffset',0)+a.get('byteOffset',0);s=v.get('byteStride',0);w=np.dtype(T).itemsize*c
    x=np.frombuffer(b,T,a['count']*c,o).reshape(-1,c) if not s or s==w else np.stack([np.frombuffer(b,T,c,o+k*s) for k in range(a['count'])])
    if a.get('normalized'): x=x/np.iinfo(np.dtype(T)).max
    return x
_j,_b=glb(NAME+'.lite.glb');_p=_j['meshes'][0]['primitives'][0];_a=_p['attributes']
P0=acc(_j,_b,_a['POSITION']).astype('f8');N0=acc(_j,_b,_a['NORMAL']).astype('f8');UV=acc(_j,_b,_a['TEXCOORD_0']);JI=acc(_j,_b,_a['JOINTS_0']).astype(int);JW=acc(_j,_b,_a['WEIGHTS_0']).astype('f8');IX=acc(_j,_b,_p['indices']).reshape(-1,3).astype(int)
JN=[_j['nodes'][k]['name'] for k in _j['skins'][0]['joints']]
JT=[q['name'] for q in M['joints']];assert JN==JT,(JN[:5],JT[:5])
IDX={n:i for i,n in enumerate(JT)};PAR=np.array([IDX.get(q['parent'],-1) if q['parent'] else -1 for q in M['joints']]);POS=np.array([q['position'] for q in M['joints']]);NJ=len(JT)
DOF=[[ (k,np.array(v)) for k,v in q['dof'].items()] for q in M['joints']];LIM=[{k:v['limit'] for k,v in (q.get('limits') or {}).items()} for q in M['joints']]
EASE=[(IDX[q['name']],IDX[q['ease']['of']],q['ease']['share']) for q in M['joints'] if q.get('ease')]
CELL=np.clip((UV[:,0]*512).astype(int),0,511);SHADE=np.clip((UV[:,1]*8-.5)/7,0,1)

# 缝在一起的点（同一个位置被拆成好几个），和邻居表：抹平用
from scipy import sparse
_k=np.round(P0*20000).astype(int);_,_f,WELD=np.unique(_k,axis=0,return_index=True,return_inverse=True);WELD=WELD.ravel();NW=len(_f)
_e=WELD[np.concatenate([IX[:,[0,1]],IX[:,[1,2]],IX[:,[2,0]]])];_e=np.concatenate([_e,_e[:,::-1]]);_A=sparse.csr_matrix((np.ones(len(_e)),(_e[:,0],_e[:,1])),(NW,NW));_A.data[:]=1
_AI=_A+sparse.identity(NW);SM=sparse.diags(1/np.asarray(_AI.sum(1)).ravel())@_AI
_cnt=np.bincount(WELD,minlength=NW)
def smooth(x,n,mode='mean'):
    """x 每个点一个数（或几个），先按缝在一起的点合并，再和邻居平均 n 次"""
    x=np.asarray(x,float);one=x.ndim==1;x=x.reshape(len(x),-1);w=np.zeros((NW,x.shape[1]))
    if mode=='max': np.maximum.at(w,WELD,x)
    else: np.add.at(w,WELD,x);w/=_cnt[:,None]
    for _ in range(n): w=SM@w
    r=w[WELD];return r[:,0] if one else r
GRP={g['id']:g['structures'] for g in M['groups']};SID={q['id']:q for q in M['structures']}
def cells(*names):
    out=set()
    for n in names:
        for q in GRP.get(n,[n]):
            if q in SID: out.add(SID[q]['cell'])
            for pre in ('_r','_l'):
                if q+pre in SID: out.add(SID[q+pre]['cell'])
    # 盖在上面的小块：下面那块被选中，上面这一片也算
    ids={k for k,v in SID.items() if v['cell'] in out}
    for p in M['patches']:
        if any(d in ids for d in p['deep']) and len(p['deep']) and all(d in ids for d in p['deep']): out.add(p['cell'])
        if p['covering'] in ids: out.add(p['cell'])
    return out
# 练过的人：各块肉鼓起来一点（米）
BULK={'chest':.013,'shoulders':.011,'biceps':.009,'triceps':.010,'lats':.010,'traps':.007,'upper_back':.006,'forearm_flexors':.004,'forearm_extensors':.004,'quads':.010,'hamstrings':.008,'glutes':.009,'calves':.008,'adductors':.005,'rotator_cuff':.005,'neck':.003,'lower_back':.004,'serratus':.003,'shins':.003,'peroneals':.003}
b=np.zeros(len(P0))
for n,v in BULK.items(): c=np.isin(CELL,list(cells(n)));b[c]=np.maximum(b[c],v)
b=smooth(b,14);nn=smooth(N0,1);nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9
# 头小一点点，比例更像练过的人
hw=(JW*np.isin(JI,[IDX['head']])).sum(1);hc=np.array([0,1.43,.09])
P0=P0+nn*b[:,None];P0=P0+((P0-hc)*-.055)*hw[:,None]
def renormal(P):
    fn=np.cross(P[IX[:,1]]-P[IX[:,0]],P[IX[:,2]]-P[IX[:,0]]);w=np.zeros((NW,3))
    for k in range(3): np.add.at(w,WELD[IX[:,k]],fn)
    w/=np.linalg.norm(w,axis=1,keepdims=True)+1e-12;return w[WELD]
N0=renormal(P0)
def heat(d,n=5):
    """{'chest':1,'triceps':.5} → 每个点有多红，边上柔"""
    h=np.zeros(len(P0))
    for k,v in d.items():
        m=np.isin(CELL,list(cells(k)));h[m]=np.maximum(h[m],v)
    return smooth(h,n)
if __name__=='__main__':
    print(P0.shape,P0.min(0),P0.max(0),IX.shape,CELL.min(),CELL.max(),SHADE.min(),SHADE.max());print(len(set(CELL)))
