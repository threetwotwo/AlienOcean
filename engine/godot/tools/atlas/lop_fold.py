"""python3.13 lop_fold.py atlas.blend : do the arms cut through anything while they come out? Pairs of parts that cross, step by step (joints that belong together are left out)."""
import bpy,sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from mathutils.bvhtree import BVHTree; import lop_pose as LP
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); LP.rest(); G={}
def top(o):
    p=o.parent
    while p:
        n=p.name.split(".")[0]
        if n in LP.REST: return n
        p=p.parent
    return "body"
for o in bpy.data.objects:
    if o.type=="MESH": G.setdefault(top(o),[]).append(o)
KIN={("fore","rod"),("arm","rod"),("ram","rod"),("arm","ram"),("body","lid"),("lid","lid"),("blade","ear"),("arm","fore"),("fore","tele"),("tele","wrist"),("wrist","finger"),("finger","tip"),("body","arm"),("fore","wrist"),("body","blade")}
def ok(a,b): x,y=a.split("_")[0],b.split("_")[0]; return ((x,y) in KIN or (y,x) in KIN) and (a[-1]==b[-1] or "_" not in a or "_" not in b or a.split("_")[1]==b.split("_")[1])
def tree(n):
    V=[];F=[]
    for o in G[n]: k=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[tuple(i+k for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(V,F)
S={}; stat={n:None for n in G}; bad=0
LP.blades(0,0); fixed={n:tree(n) for n in G if n=="body" or n.split("_")[0] in ("blade","ear","lid")}
for i in list(range(21))+['w%d'%k for k in range(1,6)]:
    if isinstance(i,str):      # from ready to work, in five steps
        k=int(i[1])/5; LP.arms(1,*[{n:LP.READY.get(n,0)*(1-k)+v*k for n,v in LP.WORK[s].items()} for s in 'LR'])
    else: LP.arms(i/20)
    T=dict(fixed); T.update({n:tree(n) for n in G if n not in fixed}); N=list(T); hits=[]
    for a in range(len(N)):
        for b in range(a+1,len(N)):
            if N[a] in fixed and N[b] in fixed or ok(N[a],N[b]): continue
            h=len(T[N[a]].overlap(T[N[b]]))
            if h: hits.append((N[a],N[b],h))
    if hits: bad+=1; print("t",i if isinstance(i,str) else i/20,hits[:8])
print("FOLD steps with a crossing: %d of 26"%bad)
