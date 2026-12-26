"""Poses of the Lop's moving parts, shared by the pictures, the folding check and the game record. t: 0 = folded away, 1 = ready; then a work pose on top."""
import bpy, math; from mathutils import Matrix, Vector
REST = {}
def names(s): return ["arm_"+s,"fore_"+s,"tele_"+s,"wrist_"+s]+["%s_%s_%d" % (a, s, k) for a in ("finger","tip") for k in range(3)]
def rest():
    if not REST:
        for n in ["blade_l","blade_r"]+names("l")+names("r"): REST[n] = bpy.data.objects[n].matrix_basis.copy()
def put(n, R=Matrix(), T=Vector()): bpy.data.objects[n].matrix_basis = Matrix.Translation(T) @ REST[n] @ R
rot = lambda d, ax: Matrix.Rotation(math.radians(d), 4, ax)
ease = lambda t, a, b: (lambda x: x*x*(3-2*x))(max(0, min(1, (t-a)/(b-a))))
READY = dict(swing=40, fold=136, yaw=4, reach=.030, nod=10, turn=0, open=26); DEEP = 80      # swing: the upper arm below his belly; on the way it goes down to DEEP, so the forearm clears him
# one hand reaches out open, the other holds a find up before his eye
WORK = dict(L=dict(swing=30, fold=136, yaw=2, reach=.045, nod=6, turn=30, open=30), R=dict(swing=48, fold=112, yaw=-14, reach=.030, nod=6, turn=-20, open=8))
def arms(t, L=None, R=None):
    """one swing: down from the rear pin, the forearm unfolds over it, then the arm comes up, the hand slides out and opens"""
    rest()
    for s, q, W in (("l",-1,L),("r",1,R)):
        P = dict(READY); P.update(W or {}); a, b, c, d = ease(t,0,.50), ease(t,.28,.84), ease(t,.52,.94), ease(t,.72,1.)
        put("arm_"+s, rot(-(DEEP*a+(P["swing"]-DEEP)*c), "X")); put("fore_"+s, rot(-P["fold"]*b, "X") @ rot(q*P["yaw"]*d, "Z"))
        put("tele_"+s, T=Vector((0,-P["reach"]*d,0))); put("wrist_"+s, rot(P["nod"]*d, "X") @ rot(P["turn"]*d, "Y"))
        for k in range(3):
            for f, m in (("finger",1),("tip",-.9)): n = "%s_%s_%d" % (f, s, k); ax = Vector(bpy.data.objects[n]["axis"]); put(n, Matrix.Rotation(math.radians(P["open"]*m*d), 4, ax))
    bpy.context.view_layer.update()
def blades(up, back):
    rest()
    for n, q in (("blade_l",-1),("blade_r",1)): put(n, rot(-up*q, "Y") @ rot(-back, "X"))
