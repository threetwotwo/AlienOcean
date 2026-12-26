"""kit.py: rounded machine parts from a few numbers (metres; x forward, y left, z up). Every part is one closed form with its own material."""
import bpy, numpy as np, math
from mathutils import Matrix, Vector
A=np.array
def lin(h): c=A([int(h[i:i+2],16) for i in (1,3,5)])/255; return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
MAT={}
def mat(name,col,rough=.35,coat=.5,metal=0,emit=0,noise=.0,sss=0):
    if name in MAT: return MAT[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; c=(*lin(col),1); b.inputs['Base Color'].default_value=c; b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal; b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.12
    if emit: b.inputs['Emission Color'].default_value=c; b.inputs['Emission Strength'].default_value=emit
    MAT[name]=m; return m
def glass(name='glass',tint='#e4fbff'):
    if name in MAT: return MAT[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; n.nodes.clear(); o=n.nodes.new('ShaderNodeOutputMaterial'); mx=n.nodes.new('ShaderNodeMixShader'); t=n.nodes.new('ShaderNodeBsdfTransparent'); g=n.nodes.new('ShaderNodeBsdfGlossy'); lw=n.nodes.new('ShaderNodeLayerWeight'); r=n.nodes.new('ShaderNodeMapRange')
    t.inputs[0].default_value=(*lin(tint),1); g.inputs['Roughness'].default_value=.03; g.inputs[0].default_value=(1,1,1,1); lw.inputs[0].default_value=.35; r.inputs['To Min'].default_value=.03; r.inputs['To Max'].default_value=.55
    n.links.new(lw.outputs['Facing'],r.inputs['Value']); n.links.new(r.outputs[0],mx.inputs[0]); n.links.new(t.outputs[0],mx.inputs[1]); n.links.new(g.outputs[0],mx.inputs[2]); n.links.new(mx.outputs[0],o.inputs[0]); MAT[name]=m; return m
OUT=[]
def paint(name,top,low,line,z0,k=0.,x0=0.,ky=0.,w=.032,rough=.3,stripes=()):
    """two colours that meet in one drawn line: below z = z0 + k (x-x0)^2 + ky |y| the low colour; stripes = (x from, x to, colour) round the body"""
    if name in MAT: return MAT[name]
    m=mat(name,top,rough); n=m.node_tree; N=n.nodes.new; L=n.links.new; b=n.nodes['Principled BSDF']; tc=N('ShaderNodeTexCoord'); sp=N('ShaderNodeSeparateXYZ'); L(tc.outputs['Object'],sp.inputs[0])
    def M(op,a,b_): q=N('ShaderNodeMath'); q.operation=op; [ (L(v,q.inputs[i]) if hasattr(v,'links') else setattr(q.inputs[i],'default_value',v)) for i,v in enumerate((a,b_))]; return q.outputs[0]
    X,Y,Z=sp.outputs; f=M('SUBTRACT',Z,M('ADD',M('ADD',z0,M('MULTIPLY',k,M('POWER',M('SUBTRACT',X,x0),2.))),M('MULTIPLY',ky,M('ABSOLUTE',Y,0.))))
    def mix(prev,mask,col): q=N('ShaderNodeMix'); q.data_type='RGBA'; L(mask,q.inputs['Factor']); (L(prev,q.inputs[6]) if hasattr(prev,'links') else setattr(q.inputs[6],'default_value',prev)); q.inputs[7].default_value=(*lin(col),1); return q.outputs[2]
    st=lambda v,e=.002: (lambda r:(L(v,r.inputs['Value']),setattr(r.inputs['From Min'],'default_value',-e),setattr(r.inputs['From Max'],'default_value',e),r.outputs[0])[-1])(N('ShaderNodeMapRange'))
    neg=lambda v: M('MULTIPLY',v,-1.); c=(*lin(top),1)
    for a,e,col in stripes:
        c=mix(c,M('MULTIPLY',st(M('SUBTRACT',X,a-w*.8)),st(M('SUBTRACT',e+w*.8,X))),line); c=mix(c,M('MULTIPLY',st(M('SUBTRACT',X,a)),st(M('SUBTRACT',e,X))),col)
    c=mix(c,st(neg(M('SUBTRACT',f,w))),line); c=mix(c,st(neg(f)),low); L(c,b.inputs['Base Color']); return m
def mesh(name,V,F,m,M=None):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V],[],[tuple(int(i) for i in f) for f in F]); me.materials.append(m); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); me.update()
    import bmesh; b=bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-5); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(me); b.free()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); o.matrix_world=M if M is not None else Matrix(); OUT.append(o); return o
def cr(P,n):      # smooth curve through the stations
    P=A(P,float); k=len(P); t=np.linspace(0,k-1,n); i=np.minimum(t.astype(int),k-2); f=(t-i)[:,None]; g=lambda j: P[np.clip(j,0,k-1)]
    p0=np.where((i-1>=0)[:,None],g(i-1),2*g(i)-g(i+1)); p3=np.where((i+2<k)[:,None],g(i+2),2*g(i+1)-g(i)); p1,p2=g(i),g(i+1); return .5*(2*p1+(p2-p0)*f+(2*p0-5*p1+4*p2-p3)*f**2+(3*p1-p0-3*p2+p3)*f**3)
ERR=0.0      # m: 0 = every point; else the form may leave the fine one by this much
def keep(P,err,gap):      # rows of P (k,n,3) that must stay so that straight lines between them leave the others by less than err
    K=[0,len(P)-1]; todo=[(0,len(P)-1)]
    while todo:
        a,b=todo.pop()
        if b-a<2: continue
        t=np.linspace(0,1,b-a+1)[1:-1,None,None]; w=np.arange(b-a+1)[1:-1]; Q=P[a]+(P[b]-P[a])*t; A_,B_=P[a],P[b]; d=B_-A_; L=np.maximum((d*d).sum(-1),1e-12); u=np.clip(((P[a+1:b]-A_)*d).sum(-1)/L,0,1)[...,None]
        e=np.linalg.norm(P[a+1:b]-(A_+u*d),axis=-1).max(1); far=np.sqrt(L).max()>gap
        if e.max()>err or far: m=a+1+int(np.argmax(e)) if e.max()>err*.5 else (a+b)//2; K.append(m); todo+=[(a,m),(m,b)]
    return np.unique(K)
def thin(R,close=True,gap=.30):
    if ERR<=0: return R
    gap=max(gap,20*ERR); R=A(R,float); R=R[keep(R,ERR,gap)]
    C=np.transpose(np.concatenate([R,R[:,:1]],1) if close else R,(1,0,2)); n=R.shape[1]
    if close:      # even steps round a ring: a ring of 90 points may be drawn with 45, 30, 18 ..
        for m in range(6 if ERR>.04 else 8,n+1):
            i=np.unique(np.round(np.linspace(0,n,m,endpoint=False)).astype(int)); j=np.append(i,n); bad=0
            for a,b in zip(j[:-1],j[1:]):
                if b-a<2: continue
                d=C[b]-C[a]; q=C[a+1:b]-C[a]; L=np.maximum((d*d).sum(-1),1e-12); u=np.clip((q*d).sum(-1)/L,0,1)[...,None]; bad=max(bad,np.linalg.norm(q-u*d,axis=-1).max())
                if bad>ERR: break
            if bad<=ERR: return R[:,i]
        return R
    return R[:,keep(C,ERR,gap)]
def grid(R,close=True):      # rings (k,n,3) to quads
    R=thin(R,close); k,n=R.shape[:2]; i=np.arange(k*n).reshape(k,n); j=np.roll(i,-1,1) if close else None; a=i if close else i[:,:-1]; b=j if close else i[:,1:]; return R.reshape(-1,3),np.stack([a[:-1],a[1:],b[1:],b[:-1]],-1).reshape(-1,4)
def loft(name,S,m,n=96,k=140,M=None,cap=True):
    """S: stations x, y, z, half width, half height above, half height below, squareness (2 round, 3+ boxy)"""
    s=cr(S,k); a=np.linspace(0,2*np.pi,n,endpoint=False); c,q=np.cos(a),np.sin(a); R=[]
    for x,y,z,w,hu,hd,e in s:
        e=max(e,1.6); p=2/e; Y=np.sign(c)*np.abs(c)**p*max(w,1e-4); Z=np.sign(q)*np.abs(q)**p*np.where(q>0,max(hu,1e-4),max(hd,1e-4)); R.append(np.stack([np.full(n,x),y+Y,z+Z],-1))
    R=thin(A(R),True,.16); n=R.shape[1]; k=R.shape[0]; e_=globals()['ERR']; globals()['ERR']=0.; V,F=grid(R); globals()['ERR']=e_; F=list(F)
    if cap: V=np.vstack([V,A(R)[0].mean(0),A(R)[-1].mean(0)]); i0,i1=len(V)-2,len(V)-1; F+= [(i0,j,(j+1)%n) for j in range(n)]+[(i1,(k-1)*n+(j+1)%n,(k-1)*n+j) for j in range(n)]
    return mesh(name,V,F,m,M)
def lathe(name,prof,m,M=None,n=96,k=80,smooth=True):
    """prof: (along x, radius)"""
    p=cr(prof,k) if smooth else A(prof,float); a=np.linspace(0,2*np.pi,n,endpoint=False); R=np.stack([np.repeat(p[:,:1],n,1),np.maximum(p[:,1:],1e-5)*np.cos(a),np.maximum(p[:,1:],1e-5)*np.sin(a)],-1); V,F=grid(R); return mesh(name,V,F,m,M)
def spun(name,prof,m,M=None,n=40,err=.0014,smooth=True):
    """a turned part with exactly n sides, for what must read as a true circle; the profile keeps the points it needs. Farther models: fewer sides"""
    global ERR
    p=cr(prof,60) if smooth else A(prof,float); o=ERR; e=max(err,o*.6); p=p[keep(p[:,None,:],e,9.)]; n=n if o<=.005 else max(10,int(n*.6)) if o<.03 else max(8,int(n*.35)); a=np.linspace(0,2*np.pi,n,endpoint=False); R=np.stack([np.repeat(p[:,:1],n,1),np.maximum(p[:,1:],1e-5)*np.cos(a),np.maximum(p[:,1:],1e-5)*np.sin(a)],-1); V,F=grid(R); return mesh(name,V,F,m,M)
def tube(name,P,r,m,M=None,n=20,k=80,closed=False,flat=1.):
    p=cr(list(P)+([P[0]] if closed else []),k); T=np.gradient(p,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True); u=A([0,0,1.]) if abs(T[0,2])<.9 else A([0,1.,0]); a=np.linspace(0,2*np.pi,n,endpoint=False); R=[]
    rr=np.interp(np.linspace(0,1,k),np.linspace(0,1,len(r)),r) if hasattr(r,'__len__') else np.full(k,r)
    for i in range(k): s=np.cross(T[i],u); s/=np.linalg.norm(s); u=np.cross(s,T[i]); R.append(p[i]+rr[i]*(np.cos(a)[:,None]*s+flat*np.sin(a)[:,None]*u))
    if not closed:      # round ends
        for e,sg in ((0,-1),(k-1,1)):
            c=p[e]; q=[c+(R[e if sg<0 else -1]-c)*math.cos(t)+sg*T[e]*rr[e]*math.sin(t) for t in np.linspace(.3,1.55,6)]
            R=q[::-1]+R if sg<0 else R+q
    V,F=grid(A(R)); return mesh(name,V,F,m,M)
def torus(name,R0,r,m,M=None,n=160,k=28,sx=1.,arc=(0,2*np.pi),flat=1.):
    """ring round the x axis; flat = its thickness along x over its thickness outward"""
    full=abs(arc[1]-arc[0])>6.28; a=np.linspace(*arc,n,endpoint=not full); P=[(0,R0*math.cos(t),R0*math.sin(t)*sx) for t in a]; b=np.linspace(0,2*np.pi,k,endpoint=False); R=A([[ (r*flat*math.cos(q),(R0+r*math.sin(q))*math.cos(t),(R0+r*math.sin(q))*math.sin(t)*sx) for q in b] for t in a])
    if full: R=np.concatenate([R,R[:1]])
    V,F=grid(R); return mesh(name,V,F,m,M)
def ball(name,s,m,M=None,e=2.,n=72): a,b,c=s if hasattr(s,'__len__') else (s,s,s); t=np.linspace(0,np.pi,n//2); p=2/e; X=np.sign(np.cos(t))*np.abs(np.cos(t))**p*a; r=np.abs(np.sin(t))**p; f=np.linspace(0,2*np.pi,n,endpoint=False); g=lambda v:np.sign(v)*np.abs(v)**p; R=np.stack([np.repeat(X[:,None],n,1),r[:,None]*g(np.cos(f))*b,r[:,None]*g(np.sin(f))*c],-1); V,F=grid(R); return mesh(name,V,F,m,M)
def cut(o,c,op='DIFFERENCE',keep=False):
    d=o.modifiers.new('cut','BOOLEAN'); d.operation=op; d.object=c; d.solver='EXACT'; bpy.context.view_layer.update(); g=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(g)); o.modifiers.clear(); o.data=me; me.shade_smooth()
    if not keep: OUT.remove(c); bpy.data.objects.remove(c)
    return o
def round_edges(o,w=.012,ang=35):
    b=o.modifiers.new('b','BEVEL'); b.width=w; b.segments=3; b.limit_method='ANGLE'; b.angle_limit=math.radians(ang); o.modifiers.new('n','WEIGHTED_NORMAL'); return o
T=lambda x=0,y=0,z=0: Matrix.Translation((x,y,z))
def Rt(ax,deg): return Matrix.Rotation(math.radians(deg),4,ax)
def join(name):      # everything made so far hangs on one empty
    e=bpy.data.objects.new(name,None); bpy.context.collection.objects.link(e)
    for o in OUT: 
        if o.parent is None: o.parent=e
    OUT.clear(); return e
