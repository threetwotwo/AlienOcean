# hairplace.py OUT.json : where her head, neck, collar, shoulders and pack stand in the picture's pose, for girl_hair_pose.gd
import sys,json,numpy as np
d=np.load('/tmp/regear_T.npz'); S=np.array([[-1,0,0],[0,0,1],[0,1,0.]]); g=lambda M,t: (S@M@S.T,S@t); H,C,D=g(d['HM'],d['Ht']),g(d['CM'],d['Ct']),g(d['DM'],d['Dt']); at=lambda T,p: T[0]@np.array(p,float)+T[1]
sol=[(at(C,(0,1.225,-.004)),at(H,(0,1.330,0)),.060),(at(C,(0,1.185,0)),at(C,(0,1.232,0)),.078),(at(C,(-.150,1.150,0)),at(C,(.150,1.150,0)),.070),(at(D,(-.070,.930,.165)),at(D,(.070,.930,.165)),.095)]
json.dump(dict(head=np.r_[H[0].T.ravel(),H[1]].tolist(),solids=[[*a,*b,r] for a,b,r in sol],seconds=6),open(sys.argv[1],'w'))
