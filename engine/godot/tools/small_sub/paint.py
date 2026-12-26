"""paint.py: the painted skin of the ship's five big forms (26 Dec 2026, Gary: "Ship should match atlas in quality"). Atlas's way (tools/atlas/skin.py), but nothing is measured on a mesh: the forms are written as fields, so light, edges and gaps
are asked of the fields themselves, exact at every dot, and what is let into the plates (hatches, screws, panel lines) is one more field added to them.
  *_n.png  rgb = how the fine skin's direction differs from the light body's own (sign * square root, .8 = full), a = how open the place is to light
  *_m.png  r = paint rubbed through on edges, g = silt, b = (free), a = 1 - dark marks (stencils, how far from the letter's edge)"""
import os,numpy as np
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp
import sys; sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','atlas'))
import chassis as ch, skin as sk
from PIL import Image
soft=sk.soft; FORMS=('cover_top','cover_head','cover_low','cover_rib','chassis'); F_={n:ch.FORMS['cover_top' if n=='cover_head' else n] for n in FORMS}
def groove(t,w=.0032,h=.0024): return h*np.exp(-(t/w)**2)      # a line let into the plate: t = distance from it
def screw(d,r=.0085): return np.where(d<r*1.6,.0011*(np.exp(-((d-r)/.0016)**2)*1.6-.35*soft(r,r*.75,d)+1.5*np.exp(-(d/.0028)**2)),0.)      # a flush screw: a ring, a low head, the hole for the key
def rrect(u,v,a,b,r=.03): return np.hypot(np.maximum(np.abs(u)-a+r,0),np.maximum(np.abs(v)-b+r,0))+np.minimum(np.maximum(np.abs(u)-a+r,np.abs(v)-b+r),0)-r
def ends(u,v,a,b,m=.016): return np.hypot(np.abs(u)-a+m,np.abs(v)-b+m)      # distance to the nearest of four corners
# hatches: middle (x, y), turn (degrees), half length, half width; seen from above, on the upper covers
HATCH=((-.33,1.44,8,.17,.085),(-.98,1.22,38,.13,.10))
def frame(X,y,h): c,s=np.cos(np.radians(h[2])),np.sin(np.radians(h[2])); return (X-h[0])*c+(y-h[1])*s,-(X-h[0])*s+(y-h[1])*c
def polar(X,y): return np.arctan2(y,X),np.hypot(X,y)
def cut_in(n,X,Y,Z):
    """what is let into form n at these points: metres deep, 0 where nothing is"""
    y=np.abs(Y); d=np.zeros_like(X); f,q=polar(X,y); sl=Z-ch.seam(X,Y)
    if n in ('cover_top','cover_head','cover_low'):
        s=1 if n!='cover_low' else -1; k=.034; a=np.round(f/.105)*.105; near=np.hypot((f-a)*q,(sl*s-k)); d=np.maximum(d,screw(np.where((q>1.33)|(X<-1.2),near,1.)))      # one row of screws along the seam
    if n=='cover_top':
        for h in HATCH:
            u,v=frame(X,y,h); t=rrect(u,v,h[3],h[4]); d=np.maximum(d,groove(t)); d=np.maximum(d,np.where(t<0,.0010,0.)); d=np.maximum(d,screw(ends(u,v,h[3],h[4],.022),.0070)+np.where(t<0,.0010,0.))
        u,v=X+1.46,y; t=rrect(u,v,.13,.22); d=np.maximum(d,groove(t)); d=np.maximum(d,screw(ends(u,v,.13,.22,.022),.0070))      # the tail's own hatch, under it the main switch
    if n=='cover_head':      # to change a lamp: a lid over both
        u,v=(f-np.radians(29.5))*1.38,q-1.375; t=np.where(Z>ch.Z_L+.15,rrect(u,v,.20,.052,.025),1.); d=np.maximum(d,groove(t)); d=np.maximum(d,np.where(Z>ch.Z_L+.15,screw(ends(u,v,.20,.052,.018),.0065),0.))
    if n=='cover_low':      # panel lines across
        for g in (X+.86-.12*(y-1.3),np.where(X>.3,(f-np.radians(29.5))*1.4,9.)): d=np.maximum(d,groove(g,.0028,.0018))
        u,v=(f-np.radians(103))*1.62,sl+.17; t=rrect(u,v,.16,.075); d=np.maximum(d,groove(np.where(q>1.4,t,1.))); d=np.maximum(d,screw(np.where(q>1.4,ends(u,v,.16,.075,.022),1.),.0070))      # filling hatch on her side
    if n=='cover_rib':      # screws beside the windows
        p,at,a,o=ch.rib(X,y,Z,.016); L=np.linalg.norm(np.diff(ch.RIB,axis=0),axis=1).sum()
        for t in (.215,.3675,.5025,.6325,.76): d=np.maximum(d,screw(np.hypot((at-t)*L,np.abs(a)-.052*np.interp(t,[.2,.8],[1.35,.85])),.0075))
    if n=='chassis':      # cast metal: a skin like an orange's, very fine
        P=np.stack([X,y,Z],1); d=d+.00022*(sk.noise(P*210,3)-.5)+.0009*(sk.noise(P*26,5)-.5)
    return d
def tri(u,v,h): return np.maximum(-v,(v+np.abs(u)*1.75-h)/2.0)      # an arrow head, h high
def marks(n,X,Y,Z,N):
    """signs in dark paint that read the same on both sides of the ship: how far inside the sign (m), + = in it"""
    y=np.abs(Y); m=np.full_like(X,-9.)
    if n=='cover_top':
        t=np.arctan2(y-ch.LIFT[1],X-ch.LIFT[0]); r=np.hypot(X-ch.LIFT[0],y-ch.LIFT[1]); a=(t/(2*np.pi/40))%1-.5; m=np.where(N[:,2]>.80,-np.maximum(np.abs(r-.345)-.012,(np.abs(a)-.27)*r*2*np.pi/40),-9.)      # dashes round the lift fan: keep hands and feet off
        u,v=frame(X,y,HATCH[1]); m=np.maximum(m,np.where(N[:,2]>.2,-tri(v,u+.05,.075),-9.))      # which way the battery hatch opens
        for x in (-1.62,-1.655): m=np.maximum(m,-np.maximum(np.abs(X-x)-.008,y-.42))      # two stripes before the stern edge
    if n=='cover_low': f,q=polar(X,y); m=np.maximum(m,np.where(q>1.4,-np.maximum(np.abs((f-np.radians(103))*1.62)-.045,np.abs(Z-ch.seam(X,Y)+.17)-.012),-9.)); m=np.maximum(m,np.where(q>1.4,-np.maximum(np.abs((f-np.radians(103))*1.62)-.012,np.abs(Z-ch.seam(X,Y)+.17)-.045),-9.))      # a cross: what she breathes is filled here
    return m
def look(job):
    """for the dots P on form n: their place on the form, its direction with everything let in, how it bends, how near the next form is"""
    n,P,Nl=job; f=F_[n]; g=lambda e: np.stack([f(*(P+a).T)-f(*(P-a).T) for a in np.eye(3)*e],1)/(2*e)
    for _ in range(3): d=f(*P.T); G=g(.0015); P=P-np.clip(d/np.maximum((G*G).sum(1),.3),-.01,.01)[:,None]*G
    d=f(*P.T); G=g(.0022); b=(sum(f(*(P+a*s).T) for a in np.eye(3)*.006 for s in (-1,1))-6*d)/.006**2; e=.0009; D=np.stack([cut_in(n,*(P+a).T)-cut_in(n,*(P-a).T) for a in np.eye(3)*e],1)/(2*e); c=cut_in(n,*P.T)
    L=np.linalg.norm(G,axis=1)[:,None]+1e-9; N=G/L; ok=(N*Nl).sum(1)>.1; N=np.where(ok[:,None],N,Nl); D=D-(D*N).sum(1)[:,None]*N; Nf=N+D; Nf/=np.linalg.norm(Nf,axis=1)[:,None]
    o=[F_[k] for k in ('chassis','cover_top','cover_low','cover_rib') if k!=('cover_top' if n=='cover_head' else n)]; near=np.minimum.reduce([np.abs(k(*P.T)) for k in o]); return P,Nf,b*ok,near,c,marks(n,*P.T,N)
DIRS=np.vstack([np.eye(3),-np.eye(3)])
def charts(V,F,part):
    """pieces of skin that can be laid flat: triangles that look the same way belong together, ragged borders are smoothed, crumbs go to the neighbour they share most border with (Blender's smart project gave thousands of crumbs)"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    _,w=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_inverse=True); G=w.reshape(-1)[F]; n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); ar=np.linalg.norm(n,axis=1)/2; n/=2*ar[:,None]+1e-15; m=len(F)
    E=np.sort(np.vstack([G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]]),1); L=np.concatenate([np.linalg.norm(V[F[:,a]]-V[F[:,b]],axis=1) for a,b in ((0,1),(1,2),(2,0))]); t=np.tile(np.arange(m),3); o=np.lexsort((E[:,1],E[:,0])); E,L,t=E[o],L[o],t[o]; same=(E[1:]==E[:-1]).all(1); a,b,l=t[:-1][same],t[1:][same],L[:-1][same]; k=part[a]==part[b]; k&=(n[a]*n[b]).sum(1)>-.2; a,b,l=a[k],b[k],l[k]
    see=n@DIRS.T; lab=see.argmax(1); R=np.sqrt(ar)[:,None]
    for _ in range(12):
        q=see*R*1.6
        for x,y in ((a,b),(b,a)): np.add.at(q,(x,lab[y]),l)
        q[see<.12]=-9; lab=q.argmax(1)
    for rnd in range(40):
        c=connected_components(coo_matrix((np.ones((lab[a]==lab[b]).sum()),(a[lab[a]==lab[b]],b[lab[a]==lab[b]])),(m,m)),directed=False)[1] if rnd==0 else c
        size=np.bincount(c,ar); num=np.bincount(c); small=(size<.012)|(num<6); x=np.r_[a,b]; y=np.r_[b,a]; k=small[c[x]]&(c[x]!=c[y]); 
        if not k.any(): break
        p,inv=np.unique(np.c_[c[x[k]],c[y[k]]],axis=0,return_inverse=True); ll=np.bincount(inv.reshape(-1),np.r_[l,l][k]); to=np.arange(len(size)); best={}
        for (u,v),h in zip(p,ll):
            if h>best.get(u,(0,0))[0] and (size[v],v)>(size[u],u): best[u]=(h,v)
        if not best: break
        for u,(h,v) in best.items(): to[u]=v
        for _ in range(20): to=to[to]
        c=np.unique(to[c],return_inverse=True)[1]
    return c,G,ar
def unwrap(V,F,part,size,share):
    """each chart laid flat (angle based), in true size times share[part], packed on one sheet"""
    import bpy
    c,G,ar=charts(V,F,part); key=np.unique(np.c_[c.repeat(3),G.ravel()],axis=0,return_index=True,return_inverse=True); X=V[F.ravel()[key[1]]]; T_=key[2].reshape(-1,3); me=bpy.data.meshes.new('sheet'); me.from_pydata(X.tolist(),[],T_.tolist()); o=bpy.data.objects.new('sheet',me); bpy.context.collection.objects.link(o); me.uv_layers.new()
    for q in bpy.context.selected_objects: q.select_set(False)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.unwrap(method='ANGLE_BASED',fill_holes=True,margin=0.); bpy.ops.object.mode_set(mode='OBJECT')
    def get(): uv=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',uv); return uv.reshape(-1,3,2)
    cr=lambda u: (u[:,1,0]-u[:,0,0])*(u[:,2,1]-u[:,0,1])-(u[:,1,1]-u[:,0,1])*(u[:,2,0]-u[:,0,0])
    uv=get(); s=cr(uv); flip=np.bincount(c,(s<0)*ar)/np.bincount(c,ar); k=np.sqrt(np.bincount(c,ar)/np.maximum(np.bincount(c,np.abs(s)/2),1e-12))*np.asarray(share)[part[np.unique(c,return_index=True)[1]]]; uv=uv*k[c][:,None,None]*.05; me.uv_layers.active.data.foreach_set('uv',uv.ravel())
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True,scale=True,margin=4./size,margin_method='FRACTION',shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT'); uv=get(); bpy.data.objects.remove(o); print(f"charts: {c.max()+1}, turned over {(flip>.02).sum()}, sheet covered {np.abs(cr(uv)).sum()/2*100:.0f} %"); return uv
def bake(V,N,F,op,part,path,size=2048,share=(1.,1.,.85,1.,.55)):
    """V points, N the light body's directions, F triangles, op openness at the points, part = number of the form (FORMS) of each triangle; one half of the ship, the other wears it mirrored. Returns points anew with their place on the sheet: V index, F, UV2"""
    uv=unwrap(V,F,part,size,share); T,W=sk.raster(uv,size); yy,xx=np.nonzero(T>=0); t=T[yy,xx]; w=W[yy,xx].astype(float); f=F[t]; mix=lambda A: np.einsum('ij,ij...->i...',w,A[f]); P,Nl,o=mix(V),mix(N),mix(op); Nl/=np.linalg.norm(Nl,axis=1)[:,None]+1e-9
    jobs=[]; where=[]
    for k,n in enumerate(FORMS):
        s=np.nonzero(part[t]==k)[0]
        for q in np.array_split(s,max(1,len(s)//60000)): 
            if len(q): jobs.append((n,P[q],Nl[q])); where.append(q)
    Nf=Nl.copy(); bend,near,cut,ink=(np.zeros(len(P)) for _ in range(4)); P2=P.copy()
    with ProcessPoolExecutor(int(os.environ.get('CORES','3')),mp_context=mp.get_context('fork')) as ex:
        for q,r in zip(where,ex.map(look,jobs)): P2[q],Nf[q],bend[q],near[q],cut[q],ink[q]=r
    n1,n2,n3=sk.fbm(P2*70),sk.fbm(P2*7,7),sk.fbm(P2*np.array([26.,26.,3.2]),11); edge=soft(22,75,bend); isf=np.array([n=='chassis' for n in FORMS])[part[t]]
    wear=soft(.55,.80,edge*.62+(n1-.5)*.75+(n2-.5)*.85)*soft(.05,.35,edge)*np.where(isf,.45,.62)      # rubbed through on edges, here and there, never all along
    gap=soft(.020,.004,near); inside=soft(12,60,-bend); under=soft(.1,-.7,Nf[:,2])
    silt=np.clip(gap*.75+inside*.45+soft(.0006,.0018,cut)*.55*(~isf)+.30*soft(.50,.85,n3)*under+.16*soft(.45,.8,n2)*soft(.2,.9,Nf[:,2]),0,1)*(.45+.75*n2)*(1-wear)
    light=o*(1-.40*soft(.016,.003,near))*(1-.35*soft(.0008,.0022,cut)*(~isf)); G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float); D=(Nf-Nl)@G.T/.8; D=np.sign(D)*np.sqrt(np.clip(np.abs(D),0,1))
    A=np.zeros((size,size,8),'f4'); A[yy,xx]=np.c_[D*.5+.5,light,wear,silt,np.zeros(len(P)),1-np.clip(.5+ink/.010,0,1)]; i=sk.distance_transform_edt(T<0,return_distances=False,return_indices=True); A=A[i[0],i[1]]; A=(np.clip(A,0,1)*255+.5).astype('u1'); A[...,[3,7]]=np.maximum(A[...,[3,7]],21)
    for a,e in ((A[...,:4],'n'),(A[...,4:],'m')): Image.fromarray(a,'RGBA').save(f'{path}_{e}.png')
    sz=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)/2; print(f"skin: {len(P)} dots of {size*size} ({100*len(P)/size**2:.0f} %), {1000*np.median(np.sqrt(sz/np.maximum(np.bincount(t,minlength=len(F)),1))[part!=4]):.2f} mm a dot on the covers, rubbed {100*wear.mean():.1f} %, silt {100*silt.mean():.1f} %, light body turned by {np.degrees(np.arccos(np.clip((Nf*Nl).sum(1),-1,1))).mean():.1f} degrees")
    key=np.c_[F.ravel(),np.round(uv.reshape(-1,2)*size*8)]; _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); return F.ravel()[first],inv.reshape(-1,3),uv.reshape(-1,2)[first]
