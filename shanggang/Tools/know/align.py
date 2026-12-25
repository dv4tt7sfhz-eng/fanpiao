import pickle,numpy as np,collections
S=pickle.load(open('../rep/ses.pkl','rb'));T=pickle.load(open('track.pkl','rb'))
C={'Two-arm Dumbbell Curl (both arms, not alternating)':'dbcurl','Bicep Curl':'dbcurl','Shoulder Press (dumbbell)':'dbpress','Pushup (knee or foot variation)':'pushup','Pushups':'pushup','Overhead Triceps Extension':'overhead','Seated Back Fly':'rearfly','Lateral Raise':'lateral','Squat Rack Shoulder Press':'ohp','Dumbbell Squat (hands at side)':'dbsquat','Chest Press (rack)':'bench','Dumbbell Row (knee on bench) (right arm)':'dbrow','Lawnmower (right arm)':'dbrow','Walking lunge':'lunge','Lunge (alternating both legs, weight optional)':'lunge','Squat (hands behind head)':'squat','Crunch':'crunch','Burpee':'burpee','Plank':'plank','Squat (arms in front of body, parallel to ground)':'airsquat'}
def main():
    up=np.array([0,1,0.]);G=collections.defaultdict(list)
    for o in S:
        for a,b,k,r,n,m in o['L']:
            if k and n in C and b-a>60: x=o['x'][a+12:b-12];G[n].append((x[:,:3].mean(0),x[:,:3],x[:,3:]))
    rows=[]
    for n,v in G.items():
        M=np.array([q[0] for q in v]);u=M/np.linalg.norm(M,axis=1,keepdims=True);me=u.mean(0);R=np.linalg.norm(me)
        k=C[n]
        s=None if k=='dbsquat' else (T[k]['_r']['F']@up).mean(0)
        if k=='dbsquat': s=(T['bulgarian']['_r']['F']@up).mean(0)
        rows.append((n,k,len(v),me/R,R,s/np.linalg.norm(s)))
    W=[r for r in rows if r[1] not in('crunch','airsquat','squat')]
    A=np.array([r[3] for r in W]);B=np.array([r[5] for r in W])
    def kab(A,B):
        U,_,Vt=np.linalg.svd(A.T@B);return U,Vt
    if 1:
     for refl in(1,-1):
      for sg in(1,-1):
        U,Vt=kab(A*sg,B);D=np.diag([1,1,refl*np.sign(np.linalg.det(U@Vt))]);M=(U@D@Vt).T   # B≈M A
        e=np.degrees(np.arccos(np.clip(((A*sg)@M.T*B).sum(1),-1,1)));print('翻',refl,'正负',sg,'平均差',e.mean().round(1),np.round(e).astype(int))
        if refl==1 and (sg==1): M1=M
        if refl==1 and sg==-1: M2=M
    import sys
    for n,k,c,m,R,s in rows: print(f"{c:3d} 一致{R:.2f} 真{np.round(m,2)} 我的{np.round(s,2)} {k} {n[:40]}")
    print(np.round(M1,2));print(np.round(M2,2))
    
if __name__=='__main__': main()
