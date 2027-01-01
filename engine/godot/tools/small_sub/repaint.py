"""repaint.py: new paint for a finished model, without building it again (27 Dec 2026, taken up again 1 Jan 2027). Reads small_sub_{0,1}.glb, asks the forms of chassis.py at every dot of the sheet, as paint.py does in the build, and writes
small_sub_{0,1}_n.png and _m.png anew (seams, screws, shade where forms meet; wear, silt, depth of the coat, marks). The model stays as it is, so nothing that is not painted may change in paint.py's sheets: charts and sizes come from the model.
Usage: [CORES=4] [KEEP=folder] python repaint.py IN_DIR OUT_DIR [0 1]      KEEP: what the forms answered stays there; a new try of the paint alone then takes ten seconds"""
import sys,os,json,struct,time,numpy as np
import paint; from paint import sk,FORMS,F_
from PIL import Image
def read(f):
    b=open(f,'rb').read(); L=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+L]); B=b[28+L:]; ty={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}; w={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
    def get(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n=w[a['type']]; return np.frombuffer(B,ty[a['componentType']],a['count']*n,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
    at={}
    def walk(i,o): q=j['nodes'][i]; at[i]=o+np.array(q.get('translation',[0,0,0.])); [walk(c,at[i]) for c in q.get('children',[])]
    for i in j['scenes'][0]['nodes']: walk(i,np.zeros(3))
    O=[[],[],[],[],[]]; k=0
    for i,o in at.items():
        q=j['nodes'][i]
        for p in (j['meshes'][q['mesh']]['primitives'] if 'mesh' in q else []):
            a=p['attributes']
            if 'TEXCOORD_1' not in a: continue
            v,u,f=get(a['POSITION'])+o,get(a['TEXCOORD_1']),get(p['indices']).reshape(-1,3).astype(int); keep=(u[f].min((1,2))>=0)&(v[f][:,:,0].mean(1)<0)      # one half; the other wears it mirrored
            for L,x in zip(O,(v,get(a['NORMAL']),f[keep]+k,u,get(a['COLOR_0'])[:,3]/255.)): L.append(x)
            k+=len(v)
    return [np.vstack(L) for L in O[:4]]+[np.concatenate(O[4])]
G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float)      # the builder's axes in the game's
def paint_over(src,dst,lod):
    t0=time.time(); size=2048>>lod; V,N,F,U,op=read(f'{src}/small_sub_{lod}.glb'); V,N=V@G,N@G; T,W=sk.raster(U[F],size); yy,xx=np.nonzero(T>=0); t=T[yy,xx]; w=W[yy,xx].astype(float); mix=lambda A: np.einsum('ij,ij...->i...',w,A[F[t]]); P,Nl,o=mix(V),mix(N),mix(op); Nl/=np.linalg.norm(Nl,axis=1)[:,None]+1e-9
    M=V[F].mean(1); d=np.stack([np.abs(F_[n](*M.T)) for n in FORMS],1); form=d.argmin(1)[t]; print(f'half of y>0: {100*(M[:,1]>0).mean():.0f} %, farthest from its form: {1000*np.percentile(d.min(1),99):.1f} mm')
    k=os.environ.get('KEEP'); A,wear,silt=paint.sheet(P,Nl,o,form,size,yy,xx,T<0,k and f'{k}/look_{lod}.npz'); k=T>=0
    for a,e in ((A[...,:4],'n'),(A[...,4:],'m')): B=np.asarray(Image.open(f'{src}/small_sub_{lod}_{e}.png').convert('RGBA')).astype(int); print(e,'differs from the sheet that stood there by',np.abs(B[k]-a[k].astype(int)).mean(0).round(1)); Image.fromarray(a,'RGBA').save(f'{dst}/small_sub_{lod}_{e}.png')
    print(f'lod {lod}: {len(P)} dots, rubbed {100*wear.mean():.1f} %, silt {100*silt.mean():.1f} %, {time.time()-t0:.0f} s')
if __name__=='__main__':
    os.makedirs(sys.argv[2],exist_ok=True)
    for q in (sys.argv[3:] or ['0','1']): paint_over(sys.argv[1],sys.argv[2],int(q))
