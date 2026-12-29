"""How a head MOVES (numpy, no Blender): the feeding strike and the other things a fish says with its mouth, as timed tracks of four
drives, and the head bones' poses for them. One table of tracks for every species; how far each drive goes comes from the record.

Drives (each 0 .. 1 of the species' own reach, `reach`)
  jaw     the lower jaw's turn (record jaw.linkage.gape). The upper jaw follows it by its linkage (pose_head) and the throat bar by its
          share (pose.hyoid_share), as in the gape pose
  throat  the throat bar's own turn down on top of what the jaw gives it (its share of the jaw's turn): the bar hangs between the jaw's halves,
          so its front never drops more than THROAT_LOOSE below them. (Up to 22 Dec the drive went to the bar's whole suction turn whatever
          the jaw did: as the mouth shut, the throat hung under it like a pelican's pouch)
  cover   the gill covers' swing outward (record jaw.linkage.cover, unsaid pose.FLARE_REAL)
  skull   the head lifts on the neck (record jaw.linkage.skull)

A fish feeds by a wave of opening that runs from front to back: jaw and skull first, the upper lip pushed out with them, the throat's
floor after the mouth is widest, the gill covers last, while the mouth is already closing; so water goes in at the front and out at the
back and never the other way (Bishop et al. 2008, PMC2607438: throat 4-17 %, covers 12-26 % of the strike behind the mouth in bluegill;
a surfperch's throat muscle peaks 15 ms after its gape, PMC7671119). All opened together it is a puppet's mouth.
A bluegill's strike is 30 ms, two frames on screen: TEMPO slows it to be read, and keeps its order.
"""
import numpy as np
from .pose import HYOID_GIRDLE, flare_of, hyoid_share
from .rig import rot, gape_moves

SKULL = 10.0         # DEFAULT (deg): head lift of a record without jaw.linkage.skull (angelfish 11.2: Konow & Bellwood 2005)
THROAT = 30.0        # DEFAULT (deg): the throat bar's whole turn, of a record without jaw.linkage.hyoid (records that have one: 25-40)
THROAT_LOOSE = (3.0, 7.0)   # ESTIMATE (deg): least and most the bar turns past the jaw's lead; between them the record's suction turn less the jaw's share at full gape
NECK = (1.0, 0.5)    # DEFAULT: the lift is shared: the head bone turns by the whole, the first trunk bone by half (one joint creased the nape)

CHEEK_SWELL = 0.012  # DEFAULT, ESTIMATE (SL): how far the jaw muscle stands out at a hard bite. It keeps its volume: a fifth shorter is a quarter thicker, and it lies about 0.03 SL deep under
                     # a perch-like fish's cheek: 0.0075. Drawn half as much again (style A): at 0.007 nothing of it was seen in the game, filmed at arm's length

# tracks: drive -> [(start, whole from, whole to, back at rest, how far)], times in units of the time the mouth takes to open;
# tempo: that time in seconds, for a fish of REF_SL; loop: seconds, or None for a clip played once
CLIPS = dict(
    feed=dict(tempo=0.11, jaw=[(0.0, 1.0, 1.15, 2.2, 1.0)], skull=[(0.0, 1.2, 1.4, 3.6, 1.0)], throat=[(0.3, 1.4, 1.55, 3.2, 1.0)], cover=[(0.8, 2.2, 2.4, 5.0, 1.0)]),
    yawn=dict(tempo=0.9, jaw=[(0.0, 1.0, 1.5, 2.5, 1.0)], skull=[(0.1, 1.15, 1.5, 2.7, 0.8)], throat=[(0.3, 1.3, 1.7, 2.9, 0.8)], cover=[(0.5, 1.4, 1.8, 3.0, 0.7)]),
    startle=dict(tempo=0.07, jaw=[(0.0, 1.0, 5.0, 13.0, 0.3)], cover=[(0.5, 2.0, 5.0, 14.0, 0.35)]),
    threat=dict(tempo=0.25, jaw=[(0.0, 1.0, 5.0, 7.0, 0.55)], throat=[(0.3, 1.6, 5.2, 7.4, 0.9)], cover=[(0.4, 1.8, 5.4, 7.8, 1.0)]),
    curious=dict(tempo=0.16, jaw=[(0.0, 1.0, 1.1, 2.2, 0.22), (3.2, 4.2, 4.3, 5.4, 0.3)], cover=[(1.0, 2.2, 2.3, 3.8, 0.25), (4.2, 5.4, 5.5, 7.0, 0.3)]),
)
DRIVES = ('jaw', 'throat', 'cover', 'skull')


def ease(t):
    """0 -> 1 with no jump in speed or in force at either end."""
    t = np.clip(t, 0, 1); return t ** 3 * (10 - 15 * t + 6 * t * t)


def length(name):
    c = CLIPS[name]; return c['tempo'] * max(k[3] for d in DRIVES for k in c.get(d, []))


def drive(name, t):
    """{drive: 0 .. 1} of clip `name` at t seconds."""
    c = CLIPS[name]; u = np.asarray(t, float) / c['tempo']; out = {}
    for d in DRIVES:
        v = np.zeros_like(u)
        for a, b, e, f, k in c.get(d, []): v = np.maximum(v, k * ease((u - a) / (b - a)) * (1 - ease((u - e) / (f - e))))
        out[d] = v
    return out


def reach(C, rec):
    """how far (deg) this species' drives go."""
    g = float(rec.get('gape_deg', 30.0)); H = rec.get('hyoid')
    # the record's turn is about the bar's own rear joint; about the floor's (pose.hyoid_frame) it is what drops the bar's front as far
    turn = float(np.degrees(np.arcsin(np.sin(np.radians(float(H.get('suction_deg', THROAT)))) / (1 + HYOID_GIRDLE)))) if H else 0.0
    return dict(jaw=g, throat=float(np.clip(turn - hyoid_share(C, rec) * g, *THROAT_LOOSE)) if H else 0.0, cover=flare_of(rec), skull=float(rec.get('skull_deg', SKULL)))


def neck(rec, bl):
    """the two joints the head lifts about: the first trunk bone's ends, at half the body's depth (the backbone's line)."""
    b = next(b for b in bl if b['name'] == 'spine_01'); T = np.array(rec['outline']['top']); L = np.array(rec['outline']['bot'])
    return [[float(x), float(0.5 * (np.interp(x, T[:, 0], T[:, 1]) + np.interp(x, L[:, 0], L[:, 1]))), 0.0] for x in (b['head'][0], b['tail'][0])]


def extras(rec, bl, far, S, C=None, V=None):
    """what an engine needs to move the head itself (GLB extras alien_ocean.swim.head_motion): the tracks, how far each drive goes
    (`far`: reach, held to what the stress test found clean), the neck (glTF metres; S = metres a record unit), the cheek's muscle, and, with
    the cage, where the water goes in and out (water_ways)."""
    B = {b['name']: b for b in bl}; p = neck(rec, bl); mid = lambda n: 0.5 * (B[n]['head'][0] + B[n]['tail'][0]) * S
    from .face import cheek_of
    c, r = cheek_of(rec); m = lambda q: [round(float(v) * S, 7) for v in q]
    more = {} if C is None else dict(water=water_ways(C, V, rec, bl, far, S))
    return dict(version=3, **more, cheek=dict(at_m=m(c), radii_m=m(r), swell_m=round(CHEEK_SWELL * S, 7), rule='out along the skin by swell x pull x exp(-1.3 q^2), q = the distance from the middle in radii; pull 1 = shut hard, below 0 = drawn thin over an open mouth'), throat_rule='the bar turns by its share of the jaw plus this drive', drives=list(DRIVES), reach_deg={k: round(float(v), 4) for k, v in far.items()}, clips=CLIPS,
                ease='t^3 (10 - 15 t + 6 t^2)', track='[start, whole from, whole to, back at rest, share of the reach], in units of tempo (s)',
                neck=dict(pivots_m=[[round(c * S, 7) for c in q] for q in p], share=list(NECK), blend_x_m=[round(B['spine_01']['head'][0] * S, 7), round(mid('spine_01'), 7), round(mid('spine_02'), 7)],
                          rule='x (m) under blend_x[0]: the head, turned by share[0]; to blend_x[1]: over to the first trunk bone, share[1]; to blend_x[2]: over to rest'))


def water_ways(C, V, rec, bl, far, S):
    """the mouth's opening at five gapes, 0 .. the species' own reach (x, y of its middle, its height; glTF metres), and the slit under each gill cover where the
    water leaves (the middle of the cover's rear edge, on the +z side of the record). Read off the posed cage, so the suction starts where the lips are."""
    O = C['openings']; NT = len(O['mouth_rows'][0]); front = O['mouth_rows'][0]; up, lo = front[0], front[NT // 2]
    if V[up, 1] < V[lo, 1]: up, lo = lo, up
    from .rig import weights
    W, _ = weights(C, V, rec); out = []; r = np.array(rec['cover']['rear'], float); g = r[np.argmin(np.abs(r[:, 1] - (0.35 * r[:, 1].max() + 0.65 * r[:, 1].min())))]
    for s in np.linspace(0, 1, 5):
        P = pose(V[[up, lo]], {n: w[[up, lo]] for n, w in W.items()}, matrices(C, V, rec, bl, dict(jaw=s * far['jaw']))); m = P.mean(0); out.append([round(float(v) * S, 7) for v in (m[0], m[1], np.linalg.norm(P[0] - P[1]))])
    hw = np.array(rec['outline']['hw'], float); return dict(mouth_m=out, gill_m=[round(float(v) * S, 7) for v in (g[0], g[1], np.interp(g[0], hw[:, 0], hw[:, 1]))])


def _m(R, p, mv=0.0): p = np.asarray(p, float); A = np.eye(4); A[:3, :3] = R; A[:3, 3] = p - R @ p + mv; return A


def matrices(C, V, rec, bl, deg):
    """{bone: 4 x 4, rest -> posed, in record units} at drives `deg` (degrees, by drive): the head bones, and the neck they ride on."""
    B = {b['name']: b for b in bl}; g = float(deg.get('jaw', 0)); M = {}
    for n, d in gape_moves(C, V, rec, bl, g).items():
        d, mv = d if isinstance(d, tuple) else (d, 0.0)
        if n == 'hyoid': d = d + float(deg.get('throat', 0))
        M[n] = _m(rot(B[n]['axis'], d), B[n]['pivot'], np.asarray(mv, float))
    for n in B:
        if n.startswith('opercle'): M[n] = _m(rot(B[n]['axis'], float(deg.get('cover', 0))), B[n]['pivot'])
    up = float(deg.get('skull', 0))
    if up:
        p1, p2 = neck(rec, bl); M1 = _m(rot([0, 0, -1], NECK[1] * up), p2); M0 = M1 @ _m(rot([0, 0, -1], (NECK[0] - NECK[1]) * up), p1)     # -z lifts what lies in front
        M = {n: M0 @ A if B[n]['parent'] == 'spine_00' else M1 @ A if B[n]['parent'] == 'spine_01' else A for n, A in M.items()}
        M['spine_00'], M['spine_01'] = M0, M1
    return M


def cheek_move(rec, V, pull):
    """V (at rest) with the jaw muscle pulling by `pull` (extras.cheek.rule), as the game's vertex shader does it; out is taken straight to the side."""
    from .face import cheek_of
    c, r = cheek_of(rec)
    hw = np.array(rec['outline']['hw'], float); side = np.clip(np.abs(V[:, 2]) / np.maximum(np.interp(V[:, 0], hw[:, 0], hw[:, 1]), 1e-4), 0, 1)
    P = V.copy(); P[:, 2] += np.sign(V[:, 2]) * CHEEK_SWELL * pull * side * np.exp(-1.3 * (((V[:, :2] - c) / r) ** 2).sum(1)); return P


def pose(V, W, M):
    """linear blend skinning of V under W by those matrices (bones not named stay)."""
    P = V.copy(); H = np.c_[V, np.ones(len(V))]
    for n, A in M.items():
        if n in W: P += W[n][:, None] * (H @ A[:3].T - V)
    return P
