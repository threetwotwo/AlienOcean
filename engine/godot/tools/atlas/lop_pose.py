"""Poses of the Lop's moving parts, shared by the pictures, the folding check and the game record. t: 0 = folded away, 1 = ready; then a work pose on top."""
import bpy, math; from mathutils import Matrix, Vector
REST = {}
def names(s): return ["arm_"+s,"fore_"+s,"tele_"+s,"wrist_"+s]+["%s_%s_%d" % (a, s, k) for a in ("finger","tip") for k in range(3)]
def rest():
    if not REST:
        for n in ["cradle","blade_l","blade_r"]+names("l")+names("r"): REST[n] = bpy.data.objects[n].matrix_basis.copy()
def put(n, R=Matrix(), T=Vector()): bpy.data.objects[n].matrix_basis = Matrix.Translation(T) @ REST[n] @ R
rot = lambda d, ax: Matrix.Rotation(math.radians(d), 4, ax)
ease = lambda t, a, b: (lambda x: x*x*(3-2*x))(max(0, min(1, (t-a)/(b-a))))
DROP = .078
READY = dict(swing=12, dip=-3, fold=160, reach=.040, nod=-22, turn=0, open=26, lift=-6)      # dip and lift below 0 = up, into his own view
# one hand reaches out open, the other holds a find up before his eye
WORK=dict(L=dict(swing=16,dip=-4,fold=172,reach=.070,nod=-20,turn=30,open=30,lift=-8),R=dict(swing=10,dip=-3,fold=192,reach=.030,nod=-34,turn=-20,open=8,lift=-8))
def arms(t, L=None, R=None):
    """first the cradle sinks, then the elbows open outward, then the arms spread, then the hands slide out and open"""
    rest(); put("cradle", T=Vector((0,0,-DROP*ease(t,0,.35))))
    for s, q, W in (("l",-1,L),("r",1,R)):
        P = dict(READY); P.update(W or {}); a, b, c = ease(t,.35,.80), ease(t,.55,.95), ease(t,.75,1.)
        put("arm_"+s, rot(-q*P["swing"]*b, "Z") @ rot(-P["dip"]*b, "X")); put("fore_"+s, rot(q*P["fold"]*a, "Z") @ rot(P.get("lift",0)*b, "X"))
        put("tele_"+s, T=Vector((0,-P["reach"]*c,0))); put("wrist_"+s, rot(P["nod"]*c, "X") @ rot(P.get("yaw",0)*c, "Z") @ rot(P["turn"]*c, "Y"))
        for k in range(3):
            for f, m in (("finger",1),("tip",-.9)): n = "%s_%s_%d" % (f, s, k); ax = Vector(bpy.data.objects[n]["axis"]); put(n, Matrix.Rotation(math.radians(P["open"]*m*c), 4, ax))
    bpy.context.view_layer.update()
def blades(up, back):
    rest()
    for n, q in (("blade_l",-1),("blade_r",1)): put(n, rot(-up*q, "Y") @ rot(-back, "X"))
