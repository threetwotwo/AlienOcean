import numpy as np
def fit(a,b,scale=True):
    """the similarity that carries a to b: (s*R, t), and how far off it is, mm"""
    a,b=np.asarray(a,float),np.asarray(b,float); ca,cb=a.mean(0),b.mean(0); H=(a-ca).T@(b-cb); U,S,Vt=np.linalg.svd(H); d=np.sign(np.linalg.det(Vt.T@U.T)); D=np.diag([1,1,d]); R=Vt.T@D@U.T; s=(S*[1,1,d]).sum()/((a-ca)**2).sum() if scale else 1.; M=s*R; t=cb-M@ca; e=np.linalg.norm(a@M.T+t-b,axis=1)*1e3; return M,t,(round(s,4),round(e.mean(),2),round(e.max(),2))
