"""Poses of the Lop's moving parts, shared by the pictures, the folding check and the game record. t: 0 = folded away, 1 = ready; then a work pose on top."""
import bpy, math; from mathutils import Matrix, Vector
REST = {}
def names(s): return ["arm_"+s,"ram_"+s,"rod_"+s,"fore_"+s,"tele_"+s,"wrist_"+s]+["%s_%s_%d" % (a, s, k) for a in ("finger","tip") for k in range(3)]
def rest():
    if not REST:
        for n in ["blade_l","blade_r","ear_l","ear_r","lid_u","lid_l","eye"]+names("l")+names("r"): REST[n] = bpy.data.objects[n].matrix_basis.copy()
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
        E, A, B0 = (REST[n+s].translation for n in ("fore_","ram_","rod_")); B = E+(rot(-P["fold"]*b, "X") @ (B0-E)); g = math.degrees(math.atan2(B.z-A.z, B.y-A.y)-math.atan2(B0.z-A.z, B0.y-A.y)); put("ram_"+s, rot(g, "X")); put("rod_"+s, rot(g, "X"), B-B0)      # the push rod follows its eye on the knuckle
        put("tele_"+s, T=Vector((0,-P["reach"]*d,0))); put("wrist_"+s, rot(P["nod"]*d, "X") @ rot(P["turn"]*d, "Y"))
        for k in range(3):
            for f, m in (("finger",1),("tip",-.9)): n = "%s_%s_%d" % (f, s, k); ax = Vector(bpy.data.objects[n]["axis"]); put(n, Matrix.Rotation(math.radians(P["open"]*m*d), 4, ax))
    bpy.context.view_layer.update()
TUCK, TUCK_BEND = (-.847, -.904, -.214), -8.8      # docked on a ship: left wing, axis times angle in radians; the right one is its mirror. Same as TUCK in atlas_rig.gd (there y is up)
def blade(s, up, back, bend=0., laid=0.):
    """one wing: up and back at his shoulder, bend at its second joint (+ = the tip swings outward); laid: 1 = tucked in along his flank"""
    rest(); q = -1 if s == "l" else 1; b = rot(-up*q, "Y") @ rot(-back, "X"); bend += (TUCK_BEND-bend)*laid; n = "ear_"+s
    if laid > 0: a = Vector((TUCK[0], -q*TUCK[1], -q*TUCK[2])); b = b.to_quaternion().slerp(Matrix.Rotation(a.length, 4, a.normalized()).to_quaternion(), laid).to_matrix().to_4x4()
    put("blade_"+s, b)
    put(n, Matrix.Rotation(math.radians(bend), 4, Vector(bpy.data.objects[n]["axis"])))
def blades(up, back, bend=0.): blade("l", up, back, bend); blade("r", up, back, bend)
# moods: eyelids (up, low, roll), left wing, right wing (up, back, bend), where the eye looks (left, up)
MOODS = dict(ease=((8,4,0),(0,0,0),(0,0,0)), curious=((12,4,0),(10,0,0),(70,-8,8)), happy=((22,26,0),(52,4,-30),(52,4,-30)), sad=((36,4,0),(12,-12,-20),(12,-12,-20),(0,-9)), alarmed=((0,0,0),(72,-8,24),(72,-8,24)), sleepy=((66,4,0),(0,14,0),(0,44,0),(0,-6)))
def look(turn, up): rest(); put("eye", rot(turn, "Z") @ rot(up, "X"))
def mood(m): l, a, b = MOODS[m][:3]; lids(*l); blade("l", *a); blade("r", *b); look(*(MOODS[m][3] if len(MOODS[m]) > 3 else (0, 0)))
def lids(up, low=0., roll=0.):
    """up: the upper eyelid comes down (0 open, 62 half way, 80 shut with the lower one at 20); low: the lower one lifts; roll: both lean"""
    rest(); put("lid_u", rot(roll, "Y") @ rot(-up, "X")); put("lid_l", rot(roll, "Y") @ rot(low, "X"))
