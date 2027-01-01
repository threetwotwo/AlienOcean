"""paint.py: the painted skin of the ship's five big forms (26 Dec 2026, Gary: "Ship should match atlas in quality"). Atlas's way (tools/atlas/skin.py), but nothing is measured on a mesh: the forms are written as fields, so light, edges and gaps
are asked of the fields themselves, exact at every dot, and what is let into the plates (hatches, screws, panel lines) is one more field added to them.
  *_n.png  rgb = how the fine skin's direction differs from the light body's own (sign * square root, .8 = full), a = how open the place is to light
  *_m.png  r = paint rubbed through on edges, g = silt, b = how deep the coat's colour stands (shade of seams and of what stands near), a = 1 - dark marks (stencils, how far from the letter's edge)"""
import os,numpy as np
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp
import sys; sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','atlas'))
import chassis as ch, skin as sk
from PIL import Image
soft=sk.soft; FORMS=('cover_top','cover_low','cover_rib','cover_lid','cowl','lampshell','tail_root','chassis'); F_={n:ch.FORMS[n] for n in FORMS}
HALO=False      # while the shade round the seams is asked for (look): a groove then says how near it is, 1 on it, 0 from 4 cm on; screws say nothing
def groove(t,w=.0052,h=.0036): return np.exp(-np.abs(t)/.014) if HALO else h*np.exp(-(t/w)**2)      # a line let into the plate: t = distance from it. 1 Jan 2027: 10 mm wide, it was 6: from where one sees the ship a dot of the screen is 5 to 7 mm, and a finer line breaks up
def screw(d,r=.0085): return np.zeros_like(d) if HALO else np.where(d<r*1.6,.0011*(np.exp(-((d-r)/.0016)**2)*1.6-.35*soft(r,r*.75,d)+1.5*np.exp(-(d/.0028)**2)),0.)      # a flush screw: a ring, a low head, the hole for the key
def rrect(u,v,a,b,r=.03): return np.hypot(np.maximum(np.abs(u)-a+r,0),np.maximum(np.abs(v)-b+r,0))+np.minimum(np.maximum(np.abs(u)-a+r,np.abs(v)-b+r),0)-r
def ends(u,v,a,b,m=.016): return np.hypot(np.abs(u)-a+m,np.abs(v)-b+m)      # distance to the nearest of four corners
def f0(q,z): return np.degrees(np.arctan2(z,np.abs(q)))      # degrees up from level, the same inside and outside
def polar(X,y): return np.arctan2(y,X),np.hypot(X,y)
def row(at,off,step): return np.hypot((at/step-np.round(at/step))*step,off)      # distance to the nearest of a row of screws: along it, away from it
def cut_in(n,X,Y,Z):
    """what is let into form n at these points: metres deep, 0 where nothing is"""
    y=np.abs(Y); d=np.zeros_like(X); u,ra,t=ch.on_arch(X,y,Z)
    if n in ('cover_top','cover_rib'):      # one row of screws each side of the seam between arch and body
        j=ch.joint(X,y,Z); d=np.maximum(d,screw(np.where(ra>1.2,row(Z if n=='cover_rib' else Z,np.abs(j)-.034,.115),1.)))
    if n=='cover_top':
        l=np.where(Z>-.6,ch.lid(X,y),1.); d=np.maximum(d,screw(ends(X-ch.LID[0],y,ch.LID[1]+.035,ch.LID[2]+.035,.055)))      # the lid's frame
        d=np.maximum(d,screw(np.where(Z<-.45,row(X,Z-ch.low(X)-.036,.14),1.)))      # along the belly
        for x in (-.70,): d=np.maximum(d,groove(np.where((l>.05)&(X<-.45),X-x-.20*(y-.9),1.)))
    if n=='cover_low':
        d=np.maximum(d,screw(np.where(Z<-.45,row(X,ch.low(X)-Z-.036,.14),1.)))
        for x in (-.32,-1.28): d=np.maximum(d,groove(X-x-.10*(y-.6),.0052,.0022))      # panel lines across
        a,b=X+.80,Z+.985; h=rrect(a,b,.15,.070); d=np.maximum(d,groove(np.where(y>.9,h,1.))); d=np.maximum(d,screw(np.where(y>.9,ends(a,b,.15,.070,.020),1.),.0070))      # filling hatch
        p=ch.port(X,y,Z); f=np.arctan2(y,(X*-ch.PORT[2]+Z*ch.PORT[0])); d=np.maximum(d,screw(np.where(p<.75,row(f*.600,p-.600,.157),1.)))      # round the way in
    if n=='cover_rib':
        for a in (37.5,52.5): d=np.maximum(d,screw(np.where(ra>1.33,np.hypot((t-a)*np.pi/180*1.40,np.abs(u+.03)-.135),1.),.0085))      # between the windows
        for a in (21.,67.7): l=(t-a)*np.pi/180*1.40; d=np.maximum(d,groove(np.where(ra>1.30,l,1.))); d=np.maximum(d,screw(np.where(ra>1.33,np.hypot(np.abs(l)-.028,np.abs(u+.03)-.135),1.),.0080))      # the arch's cover is three plates: their joints, a screw at each corner
        d=np.maximum(d,groove(np.where(ra>1.33,(t-86-14*(u+.03)*0)*np.pi/180*1.4,1.)))      # where the arch's cover ends and the hub's begins
    if n=='cover_lid': d=np.maximum(d,screw(ends(X-ch.LID[0],y,ch.LID[1],ch.LID[2],.045)))
    if n in ('cowl','lampshell'):
        x,q,z=ch.at_axle(X,Y,Z); f=np.arctan2(z,q); s=np.hypot(q,z)
        if n=='cowl':
            d=np.maximum(d,groove(np.where((s>.29)&(x<-.30)&(np.abs(q+.0)>.05),(f0(q,z)+36.)*np.pi/180*.37,1.)))      # the cowl is two half shells, taken off to get at the motor: where they meet, under the number
            d=np.maximum(d,groove(np.where(s>.29,x+.60,1.))); d=np.maximum(d,screw(np.where(s>.29,row(f*.37,np.abs(x+.60)-.030,.194),1.)))
            a=(f-np.pi/2)*.37; h=rrect(x+.775,a,.095,.120); d=np.maximum(d,groove(np.where(s>.29,h,1.))); d=np.maximum(d,screw(np.where(s>.29,ends(x+.775,a,.095,.120,.020),1.),.0070)); d=np.maximum(d,screw(np.where(s>.24,row(f*.36,x+1.075,.189),1.),.0070))
        else: d=np.maximum(d,screw(np.where(x>.2,row(f*.225,x-.300,.1767),1.),.0070)); d=np.maximum(d,groove(np.where(s<.31,x-.235,1.)))
    if n=='fan': x,q,z=ch.at_tail(X,y,Z); x=x-.02; s=np.hypot(x,z); a=np.degrees(np.arctan2(z,-x)); k=np.clip((s-.30)/.25,0,1); d=np.maximum(d,groove(np.where(s>.30,(a/5.-np.round(a/5.))*np.radians(5.)*s,1.),.0030,.0011)*k)      # the fine rays of a fin, one every five degrees
    if n=='tail_root': x,q,z=ch.at_tail(X,y,Z); d=np.maximum(d,screw(row(z+.0,x+.165,.145)))
    if n=='chassis':      # cast metal: a skin like an orange's, very fine
        P=np.stack([X,y,Z],1); d=d+.00022*(sk.noise(P*210,3)-.5)+.0009*(sk.noise(P*26,5)-.5)
    return d
def tri(u,v,h): return np.maximum(-v,(v+np.abs(u)*1.75-h)/2.0)      # an arrow head, h high
def marks(n,X,Y,Z,N):
    """signs in dark paint that read the same on both sides of the ship: how far inside the sign (m), + = in it"""
    y=np.abs(Y); m=np.full_like(X,-9.)
    if n=='cover_low': a,b=X+.80,Z+.985; m=np.maximum(m,np.where(y>.9,-np.maximum(np.abs(a)-.045,np.abs(b)-.012),-9.)); m=np.maximum(m,np.where(y>.9,-np.maximum(np.abs(a)-.012,np.abs(b)-.045),-9.))      # a cross: what she breathes is filled here
    if n=='cover_lid': m=np.maximum(m,np.where(N[:,2]>.2,-tri(y,-(X-ch.LID[0])-.02,.085),-9.))      # it opens forward
    if n=='cowl':      # two stripes before the jet: it blows here
        x,q,z=ch.at_axle(X,Y,Z)
        for a in (1.035,1.110): m=np.maximum(m,np.where(np.hypot(q,z)>.27,-(np.abs(x+a)-.007),-9.))
    return m
def look(job):
    """for the dots P on form n: their place on the form, its direction with everything let in, how it bends, how near the next form is"""
    n,P,Nl=job; f=F_[n]; g=lambda e: np.stack([f(*(P+a).T)-f(*(P-a).T) for a in np.eye(3)*e],1)/(2*e)
    for _ in range(3): d=f(*P.T); G=g(.0015); P=P-np.clip(d/np.maximum((G*G).sum(1),.3),-.01,.01)[:,None]*G
    d=f(*P.T); G=g(.0022); b=(sum(f(*(P+a*s).T) for a in np.eye(3)*.006 for s in (-1,1))-6*d)/.006**2; e=.0009; D=np.stack([cut_in(n,*(P+a).T)-cut_in(n,*(P-a).T) for a in np.eye(3)*e],1)/(2*e); c=cut_in(n,*P.T)
    L=np.linalg.norm(G,axis=1)[:,None]+1e-9; N=G/L; ok=(N*Nl).sum(1)>.1; N=np.where(ok[:,None],N,Nl); D=D-(D*N).sum(1)[:,None]*N; Nf=N+D; Nf/=np.linalg.norm(Nf,axis=1)[:,None]
    o=[F_[k] for k in ('chassis','cover_top','cover_low','cover_rib','cover_lid') if k!=n]; near=np.minimum.reduce([np.abs(k(*P.T)) for k in o]); return P,Nf,b*ok,near,c,marks(n,*P.T,N)
def solid(P):
    """the whole ship with its ball, as one field: what may stand near a dot and take its light"""
    X,Y,Z=P.T; y=np.abs(Y); return np.minimum.reduce([ch.whole(X,y,Z),ch.tank(X,y,Z),F_['cowl'](X,Y,Z),F_['lampshell'](X,Y,Z),F_['tail_root'](X,Y,Z),ch.hub(X,y,Z)-.0,ch.hypot3(X,y,Z)-ch.R])
def contact(job):
    """how much stands close before the dots P (0..1): asked at four heights over the skin. Forty rays from the model's points are too coarse for the shade where two forms meet: pods, arch and skids seemed to hover beside the hull"""
    global HALO
    n,P,N=job; c=np.zeros(len(P)); top=0.
    for h,w in ((.030,1.),(.065,.9),(.130,.7),(.240,.5)): c+=w*np.clip((h-solid(P+N*h))/h,0,1); top+=w
    HALO=True; a=cut_in(n,*P.T); HALO=False
    if n[:5]=='cover': a=np.maximum(a,np.exp(-np.minimum.reduce([np.abs(F_[k](*P.T)) for k in ('cover_top','cover_low','cover_rib','cover_lid') if k!=n])/.016))      # the real gap between two plates has the same soft shade beside it
    return c/top,a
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
def doubled(uv,c,size):
    """pairs of triangles of one chart that lie on each other: the sheet is drawn in both orders, where the two differ there are two"""
    (A,p),(B,r)=(sk.raster(u,size) for u in (uv,uv[::-1])); B=np.where(B>=0,len(uv)-1-B,-1); k=(A!=B)&(A>=0)&(B>=0)&(np.minimum(p.min(2),r.min(2))>=0); q,h=np.unique(np.sort(np.stack([A[k],B[k]],1),1),axis=0,return_counts=True); q=q[h>=3]; return q[c[q[:,0]]==c[q[:,1]]]
def apart(V,F,G,ar,c,q):
    """what turns away from the skin round it (the wall of a slot, a plate's edge) and lies on it on the sheet becomes a chart of its own. WHY (29 Dec 2026): it was laid over the outside, and a piece of the dark inside stood beside each gill slot like a crack"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    m=len(F); n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); l=np.linalg.norm(n,axis=1)[:,None]; E=np.sort(np.vstack([G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]]),1); t=np.tile(np.arange(m),3); o=np.lexsort((E[:,1],E[:,0])); E,t=E[o],t[o]; k=(E[1:]==E[:-1]).all(1); a,b=t[:-1][k],t[1:][k]; k=c[a]==c[b]; a,b=a[k],b[k]; g=n.copy()
    for _ in range(10): h=g.copy(); np.add.at(h,a,g[b]); np.add.at(h,b,g[a]); g=h/np.maximum(np.bincount(np.r_[a,b],minlength=m)+1,1)[:,None]      # which way the skin looks here, on the whole
    d=(n*g).sum(1)/np.maximum(l[:,0]*np.linalg.norm(g,axis=1),1e-15); out=np.zeros(m,bool); out[np.where(d[q[:,0]]<d[q[:,1]],q[:,0],q[:,1])]=True; wall=out|(d<.6)
    w=connected_components(coo_matrix((np.ones((wall[a]==wall[b]).sum()),(a[wall[a]==wall[b]],b[wall[a]==wall[b]])),(m,m)),directed=False)[1]; go=wall&np.isin(w,np.unique(w[out])); return np.unique(np.c_[c,np.where(go,w+1,0)],axis=0,return_inverse=True)[1].reshape(-1)
def unwrap(V,F,part,size,share):
    """each chart laid flat (angle based), in true size times share[part], packed on one sheet; nothing lies on anything else"""
    c,G,ar=charts(V,F,part)
    for turn in range(9):
        uv=flat(V,F,part,size,share,c,G,ar); q=doubled(uv,c,size); print(f'sheet, round {turn}: {len(q)} pairs lie on each other')
        if not len(q): break
        c=apart(V,F,G,ar,c,q)
    return uv
def flat(V,F,part,size,share,c,G,ar):
    import bpy
    key=np.unique(np.c_[c.repeat(3),G.ravel()],axis=0,return_index=True,return_inverse=True); X=V[F.ravel()[key[1]]]; T_=key[2].reshape(-1,3); me=bpy.data.meshes.new('sheet'); me.from_pydata(X.tolist(),[],T_.tolist()); o=bpy.data.objects.new('sheet',me); bpy.context.collection.objects.link(o); me.uv_layers.new()
    for q in bpy.context.selected_objects: q.select_set(False)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.unwrap(method='ANGLE_BASED',fill_holes=True,margin=0.); bpy.ops.object.mode_set(mode='OBJECT')
    def get(): uv=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',uv); return uv.reshape(-1,3,2)
    cr=lambda u: (u[:,1,0]-u[:,0,0])*(u[:,2,1]-u[:,0,1])-(u[:,1,1]-u[:,0,1])*(u[:,2,0]-u[:,0,0])
    uv=get(); s=cr(uv); flip=np.bincount(c,(s<0)*ar)/np.bincount(c,ar); k=np.sqrt(np.bincount(c,ar)/np.maximum(np.bincount(c,np.abs(s)/2),1e-12))*np.asarray(share)[part[np.unique(c,return_index=True)[1]]]; uv=uv*k[c][:,None,None]*.05; me.uv_layers.active.data.foreach_set('uv',uv.ravel())
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True,scale=True,margin=4./size,margin_method='FRACTION',shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT'); uv=get(); bpy.data.objects.remove(o); print(f"charts: {c.max()+1}, turned over {(flip>.02).sum()}, sheet covered {np.abs(cr(uv)).sum()/2*100:.0f} %"); return uv
def sheet(P,Nl,o,form,size,yy,xx,empty,keep=None):
    """the two pictures for the dots P (form = number of each one's form, Nl = the light body's direction there, o = how open the model's points say it is), which lie at yy, xx of the sheet. keep: a file; what the forms answered is kept there, and a new try of the paint alone takes ten seconds"""
    if keep and os.path.exists(keep): q=np.load(keep); P2,Nf,bend,near,cut,ink,shut,halo=(q[k] for k in ('P2','Nf','bend','near','cut','ink','shut','halo'))
    else:
        jobs,where=[],[]
        for k,n in enumerate(FORMS):
            s=np.nonzero(form==k)[0]
            for q in np.array_split(s,max(1,len(s)//60000)):
                if len(q): jobs.append((n,P[q],Nl[q])); where.append(q)
        Nf=Nl.copy(); bend,near,cut,ink,shut,halo=(np.zeros(len(P)) for _ in range(6)); P2=P.copy()
        with ProcessPoolExecutor(int(os.environ.get('CORES','3')),mp_context=mp.get_context('fork')) as ex:
            for q,r in zip(where,ex.map(look,jobs)): P2[q],Nf[q],bend[q],near[q],cut[q],ink[q]=r
            for q,r in zip(where,ex.map(contact,[(n,P2[q],Nl[q]) for (n,_,_),q in zip(jobs,where)])): shut[q],halo[q]=r
        if keep: np.savez(keep,P2=P2.astype('f4'),Nf=Nf.astype('f4'),bend=bend,near=near,cut=cut,ink=ink,shut=shut,halo=halo)
    n1,n2,n3=sk.fbm(P2*70),sk.fbm(P2*7,7),sk.fbm(P2*np.array([26.,26.,3.2]),11); edge=soft(22,75,bend); isf=form==FORMS.index('chassis')
    wear=soft(.47,.74,edge*.62+(n1-.5)*.75+(n2-.5)*.85)*soft(.05,.35,edge)*np.where(isf,.45,.62)      # rubbed through on edges, here and there, never all along
    gap=soft(.020,.004,near); inside=soft(12,60,-bend); under=soft(.1,-.7,Nf[:,2])
    silt=np.clip(gap*.75+inside*.45+soft(.0006,.0018,cut)*.55*(~isf)+.30*soft(.50,.85,n3)*under+.16*soft(.45,.8,n2)*soft(.2,.9,Nf[:,2]),0,1)*(.45+.75*n2)*(1-wear)
    shut=soft(.02,.75,shut); light=o*(1-.40*soft(.016,.003,near))*(1-.45*soft(.0008,.0030,cut)*(~isf))*(1-.28*halo*(~isf))*(1-.55*shut)
    deep=np.where(isf,0,np.clip(.50*soft(.12,.9,shut)+.32*halo+.22*soft(-.10,-.90,Nf[:,2]),0,.75))      # the coat stands deeper where little light pales it: toward the seams, where two forms meet, under the bellies. Slowly, never in spots
    G=np.array([[0,-1,0],[0,0,1],[-1,0,0]],float); D=(Nf-Nl)@G.T/.8; D=np.sign(D)*np.sqrt(np.clip(np.abs(D),0,1))
    A=np.zeros((size,size,8),'f4'); A[yy,xx]=np.c_[D*.5+.5,light,wear,silt,deep,1-np.clip(.5+ink/.010,0,1)]; i=sk.distance_transform_edt(empty,return_distances=False,return_indices=True); A=A[i[0],i[1]]; A=(np.clip(A,0,1)*255+.5).astype('u1'); A[...,[3,7]]=np.maximum(A[...,[3,7]],21)
    return A,wear,silt
def bake(V,N,F,op,part,path,size=2048,share=(1.,.85,1.,1.,.95,1.,.9,.5)):
    """V points, N the light body's directions, F triangles, op openness at the points, part = number of the form (FORMS) of each triangle; one half of the ship, the other wears it mirrored. Returns points anew with their place on the sheet: V index, F, UV2"""
    k=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)>2e-8; F,part=F[k],part[k]      # a splinter under a hundredth of a square millimetre lies flat as a line, and Blender then packs the sheet for ever
    uv=unwrap(V,F,part,size,share); T,W=sk.raster(uv,size); yy,xx=np.nonzero(T>=0); t=T[yy,xx]; w=W[yy,xx].astype(float); f=F[t]; mix=lambda A: np.einsum('ij,ij...->i...',w,A[f]); P,Nl,o=mix(V),mix(N),mix(op); Nl/=np.linalg.norm(Nl,axis=1)[:,None]+1e-9
    A,wear,silt=sheet(P,Nl,o,part[t],size,yy,xx,T<0)
    for a,e in ((A[...,:4],'n'),(A[...,4:],'m')): Image.fromarray(a,'RGBA').save(f'{path}_{e}.png')
    sz=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)/2; print(f"skin: {len(P)} dots of {size*size} ({100*len(P)/size**2:.0f} %), {1000*np.median(np.sqrt(sz/np.maximum(np.bincount(t,minlength=len(F)),1))[part!=7]):.2f} mm a dot on the covers, rubbed {100*wear.mean():.1f} %, silt {100*silt.mean():.1f} %")
    key=np.c_[F.ravel(),np.round(uv.reshape(-1,2)*size*8)]; _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); return F.ravel()[first],inv.reshape(-1,3),uv.reshape(-1,2)[first]
