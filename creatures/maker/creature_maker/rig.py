"""Stage 8a, RIG (numpy, no Blender): the bones and skin weights the export binds, in record units (SL, x snout -> tail, y up, z left).

Bones
  spine_00               the HEAD: one rigid bone from the snout to the head's end (head_end: the gill cover's rear line, record
                         cover.rear, no further back than the pectoral fin's base). Every vertex ahead of the head's end rides it
                         alone, so the cranium does not bend in a swim or a turn (check RG1)
  spine_01 .. spine_NN   the trunk and tail chain, evenly from the head's end to the caudal base (record body.motion.bones counts the
                         head, at most 10). The first sideways bend starts at the head's end; weights blend linearly between bone centres
  fin_<fin>_root, _tip   paired fins (pectoral, pelvic): a chain along the fin's long axis, weights by the fin's own T (0 root, 1 edge)
  fin_caudal_root, fin_caudal_upper, fin_caudal_lower   the tail fin past the peduncle and its two lobes
                         The fin chains trail the body in the swim clip (swim_clip.fin_lag: secondary motion; checks RG2, RG3)
  jaw                    lower jaw: pivot = openings.jaw_joint, turns about +z (gape opens the mouth downward), parent = spine bone at the joint
  hyoid                  throat bar (floor of the mouth): pivot = the bar's rear end (record skeleton.gills.hyoid, the interhyal),
                         head there, tail at the hypohyal; turns about +z by share x the jaw's angle in the gape (pose.hyoid_share:
                         its front stays tied between the jaw's rami), so the throat drops with the chin instead of riding up
  maxilla / premax       the upper jaw (EXP-HEAD-1, pose_head.py): both pivot at the maxilla's head (record jaw.maxKnob) and turn about
                         -z by pose_head.maxilla_turn(gape) (the maxilla's back end comes down over the mouth's corner); premax also
                         slides by pose_head.premax_slide(gape) (forward and down: the protrusible upper lip). Both follow the jaw:
                         their turn and slide are functions of the jaw's angle, tabled per degree in the bone's 'curve' (export extras
                         head_bones), parent = spine bone at the pivot (not premax -> maxilla: each bone's pose is its own turn about K)
  opercleL / opercleR    gill covers: pivot = openings.opercle_hinge on each side's skin, turn about the vertical axis (flare swings the
                         cover outward), parent = spine bone at the hinge. Named as the swim engine (motion/swim.js) names them, so its
                         breathing drives them with no mapping.

Weights: the jaw and the covers take EXACTLY the weights the gape and flare stress tests use (pose.jaw_weights, pose.cover_weights,
already softened), split left/right by the sign of z for the covers. What they leave goes to the spine by body position. With the spine
at rest, linear blend skinning of the jaw bone turned by g degrees is V + w (R V - V), which is pose.gape: the in-engine mouth is the
pose the stress test passed, to float precision (export check EX1/EX2).
"""
import math
import numpy as np
from .pose import jaw_weights, cover_weights, gape, flare, gape_pose, hyoid_rig, hyoid_frame, hyoid_share
from .pose_head import link_of, uj_move, upper_jaw_rig, cover_fan, flare_fan


HEAD_FRONT = 0.02    # DEFAULT (SL): the head bone starts this far behind the snout tip (the chain's first station since v0.2)
TAIL_BACK = 0.03     # DEFAULT (SL): the chain ends this far ahead of the body's end (as since v0.2: the last joint inside the peduncle)
FIN_CHAIN = 2        # DEFAULT: bones along a paired fin (root, tip). Observed on the reference rigs: pectorals pivot at the base AND
                     # flex along the blade, so at least 2. A third (mid) bone works here (names root, mid, tip) but 10 spine + jaw + 2
                     # covers + 4 fins x 3 + 3 caudal = 28 bones, over the export's P7 budget of 24; 2 a fin lands on 24
PAIRED = ('pectoral', 'pelvic')
LOBE_BLEND = 0.25    # DEFAULT: the two caudal lobes share the fork's middle over this share of the fin's half height (no tear at the fork)


def head_end(rec):
    """x (SL) where the rigid head ends: the rearmost point of the gill cover's rear line (record cover.rear), and no further back
    than the pectoral fin's base (record fins.pectoral.x: the girdle the cover closes on; a rear line traced past it sweeps down the
    belly). Observed on the reference rigs: the first bend starts right behind the gill covers and the pectoral girdle."""
    x = float(np.asarray(rec['cover']['rear'], float)[:, 0].max())
    pec = (rec.get('fins') or {}).get('pectoral')
    if pec and pec.get('x') is not None: x = min(x, float(pec['x']))
    return x


def spine_stations(C):
    """joints of the chain, x in SL: the head bone from HEAD_FRONT to the head's end, the other bones evenly from there to the tail.
    C['rig_fault'] == 'even' is the old rule (every bone the same length from the snout: the skull bends), kept for the planted test."""
    NB = int(C['bones']); x1 = C['xend'] - TAIL_BACK
    if C.get('rig_fault') == 'even': return NB, np.linspace(HEAD_FRONT, x1, NB + 1)
    if 'head_end' not in C: raise KeyError('head_end: the cage carries no head end (rig.head_end(record)); rebuild it')
    he = float(C['head_end'])
    if not HEAD_FRONT < he < x1 or NB < 2: raise ValueError(f'head_end {he} outside the chain ({HEAD_FRONT} .. {x1}) or fewer than 2 bones')
    return NB, np.r_[HEAD_FRONT, np.linspace(he, x1, NB)]


def spine_index(C, x):
    NB, xs = spine_stations(C); return int(np.clip(np.searchsorted(xs, x) - 1, 0, NB - 1))


def spine_weights(C, x):
    """per vertex x: (bone index, weight) pairs. Ahead of the head's end the head bone alone; behind it linear from the head's end to
    the first trunk bone's centre, then between bone centres."""
    NB, xs = spine_stations(C); ctrs = (xs[:-1] + xs[1:]) / 2
    if C.get('rig_fault') != 'even': ctrs[0] = xs[1]
    f = np.interp(x, ctrs, np.arange(NB)); i0 = np.floor(f).astype(int); a = f - i0
    i1 = np.minimum(i0 + 1, NB - 1); return i0, 1 - a, i1, np.where(i0 + 1 < NB, a, 0.0)


def spine_groups(C, x, share=1.0):
    """{spine bone name: weight per x} of spine_weights, times share."""
    x = np.atleast_1d(np.asarray(x, float)); i0, a0, i1, a1 = spine_weights(C, x); g = {}; sh = np.broadcast_to(share, x.shape)
    for i, a in ((i0, a0), (i1, a1)):
        for b in np.unique(i): g.setdefault(f'spine_{b:02d}', np.zeros(len(x)))[i == b] += (a * sh)[i == b]
    return g


def _chain_levels(n): return ['root', 'tip'] if n == 2 else ['root'] + [f'mid{j}' if n > 3 else 'mid' for j in range(1, n - 1)] + ['tip']


RAY_HOLD = 0.12         # DEFAULT, ESTIMATE: a ray is hinged on its bone at the fin's foot: over the first eighth of its length the skin of the fin's base rolls with it,
                        # from there out it is one rod (muscle layer, fin_base_drive/answer.md, 21 Nov: "rigid from the condyle out"). Until 23 Dec a
                        # fin followed its bones by T, none at the foot to all at the tip: every ray bent evenly from end to end, like rubber
RAY_BEND = 0.3          # DEFAULT, ESTIMATE: a soft ray of a back or belly fin bends on top of that: at its foot it follows this much less than at its tip


def ray_hold(T, bend=0.0):
    """how far a point at T (0 the ray's foot, 1 its tip) goes with its ray."""
    x = np.clip(np.asarray(T, float) / RAY_HOLD, 0, 1); return x * x * (3 - 2 * x) * (1 - bend * (1 - np.clip(T, 0, 1)))


def fin_bones(C):
    """bones of the fins that move on their own: per paired fin a chain of FIN_CHAIN bones from the root row's middle to the free
    edge's middle; for the caudal fin a root bone over the inner half and one bone per lobe. Each: name, head, tail (record units),
    parent, connect, fin, level (0 at the root), levels. Bone names end in _root/_mid/_tip/_upper/_lower: the fin's mesh node is
    fin_<fin> (or <fin> on a blockout) and Godot renames a bone that shares a node's name."""
    out = []
    for k, f in C['fins'].items():
        V = np.asarray(f['V'], float); T = np.asarray(f['T'], float); root = V[T <= T.min() + 1e-6].mean(0); edge = V[T >= T.max() - 1e-6]
        par = f'spine_{spine_index(C, root[0]):02d}'
        if k.startswith(PAIRED) and f.get('fan'):
            # a ray fan (fins.fan_grid, critic loop round 5): its two bones are the fan's two end rays, each from its head to its tip
            # (root the first ray, tip the last); a ray's share between them is its place in the fan (fan_place), so turning them
            # apart about their heads opens the fan and together about the row of heads lifts it: the fin folds by its rays turning
            # about their heads (a hinge per ray would be 2 x rays bones; the budget, checks.BONES_MAX, has 1-3 left). Each end ray
            # turns about its own head, so it keeps its length (a pivot off the head would stretch the ray as it turns)
            G = V[:fan_card(f)].reshape(-1, int(f['fan']['cols']), 3)
            for j, (lv, hp, tp) in enumerate((('root', G[0, 0], G[-1, 0]), ('tip', G[0, -1], G[-1, -1]))):
                out.append(dict(name=f'fin_{k}_{lv}', head=hp.tolist(), tail=tp.tolist(), parent=par if j == 0 else out[-1]['name'],
                                connect=False, fin=k, level=j, levels=2, fan=True))
        elif k.startswith(PAIRED):
            n = FIN_CHAIN; tip = edge.mean(0); P = [root + (tip - root) * j / n for j in range(n + 1)]
            for j, lv in enumerate(_chain_levels(n)):
                out.append(dict(name=f'fin_{k}_{lv}', head=P[j].tolist(), tail=P[j + 1].tolist(), parent=par if j == 0 else out[-1]['name'],
                                connect=False, fin=k, level=j, levels=n))
        elif k == 'caudal':
            up, lo = edge[edge[:, 1] >= root[1]], edge[edge[:, 1] < root[1]]
            if not len(up) or not len(lo): up = lo = edge
            mid = root + 0.5 * (edge.mean(0) - root)
            out.append(dict(name='fin_caudal_root', head=root.tolist(), tail=mid.tolist(), parent=par, connect=False, fin=k, level=0, levels=2))
            for nm, e in (('upper', up), ('lower', lo)):
                t = e.mean(0); out.append(dict(name=f'fin_caudal_{nm}', head=(root + 0.5 * (t - root)).tolist(), tail=t.tolist(), parent='fin_caudal_root',
                                               connect=False, fin=k, level=1, levels=2))
        elif f.get('median'): out += median_bones(C, k)
    return out


MEDIAN_RAMP = 2.0       # DEFAULT (rays): a median fin's flex grows from none on its last spine, or on a ray it shares with the fin in front or
                        # behind, to whole this many rays on (the first soft rays are the stiffest)


def median_place(C, k):
    """how far each vertex of a back or belly fin (fins.<k>.median: its card's columns and rows, rays, spines) follows its ray bones,
    0 .. 1: ray_hold from root to free edge, times its ray's softness: none on the spines (solid bone, they hold still: Standen & Lauder
    2005, bluegill), whole MEDIAN_RAMP rays past the last one; none on a ray two fins share (one membrane, no tear)."""
    f = C['fins'][k]; md = f['median']; nc, n0 = int(md['cols']), int(md['cols']) * int(md['rows']); V = np.asarray(f['V'], float); T = np.clip(np.asarray(f['T'], float), 0, 1)
    ray = np.linspace(0, max(int(md['rays']) - 1, 1), nc); sp = int(md['spines']); soft = np.ones(nc)
    ramp = lambda x: np.clip(x / MEDIAN_RAMP, 0, 1) ** 2 * (3 - 2 * np.clip(x / MEDIAN_RAMP, 0, 1))
    if sp: soft = ramp(ray - (sp - 1))
    G = V[:n0].reshape(-1, nc, 3); shut = lambda a, b: float(np.linalg.norm(a - b)) < 1e-6
    for q, g in C['fins'].items():
        if q == k or not g.get('median'): continue
        H = np.asarray(g['V'], float)[:int(g['median']['cols']) * int(g['median']['rows'])].reshape(-1, int(g['median']['cols']), 3)
        if shut(G[-1, 0], H[-1, -1]): soft = np.minimum(soft, ramp(ray))
        if shut(G[-1, -1], H[-1, 0]): soft = np.minimum(soft, ramp(ray[-1] - ray))
    w = np.zeros(len(V)); w[:n0] = np.tile(soft, len(G))
    if len(V) > n0: w[n0:] = w[:n0][np.argmin(((V[n0:, None] - V[None, :n0]) ** 2).sum(-1), axis=1)]     # a ray tube takes its card's
    return w * ray_hold(T, RAY_BEND)


def median_root(C, k):
    """x of the root of each vertex's own ray: a ray is held at its root and moved from there, however far back it lies."""
    f = C['fins'][k]; md = f['median']; nc, n0 = int(md['cols']), int(md['cols']) * int(md['rows']); V = np.asarray(f['V'], float); x = np.zeros(len(V))
    x[:n0] = np.tile(V[:nc, 0], int(md['rows']))
    if len(V) > n0: x[n0:] = x[:n0][np.argmin(((V[n0:, None] - V[None, :n0]) ** 2).sum(-1), axis=1)]
    return x


def back_reach(C):
    """what COLOR_0 blue counts to, body lengths: 1, or more where a thread streams further than that behind its root (a moorish idol's banner)."""
    far = max((float((np.asarray(f['V'], float)[:, 0] - median_root(C, k)).max()) for k, f in C['fins'].items() if f.get('median')), default=0.0) / C['xend']; return 1.0 if far <= 1 else float(np.ceil(4 * far) / 4)


def median_stand(C, k):
    """how far each vertex of a back or belly fin stands off its base line, up or down (the base runs on straight past its ends, under
    rays laid back over the stalk), and the fin's side: 1 back, -1 belly (the side its area lies on, not where its rays end: a
    belly fin laid back along a rising belly ends higher than it starts)."""
    f = C['fins'][k]; V = np.asarray(f['V'], float); nc = int(f['median']['cols']); b = V[:nc]; j = max(1, nc // 6); x = V[:, 0]
    y = np.interp(x, b[:, 0], b[:, 1]); s0, s1 = ((b[q, 1] - b[p, 1]) / (b[q, 0] - b[p, 0]) for p, q in ((0, j), (-1 - j, -1)))
    d = V[:, 1] - y - np.minimum(x - b[0, 0], 0) * s0 - np.maximum(x - b[-1, 0], 0) * s1; up = 1.0 if d.sum() > 0 else -1.0
    return up * d, up


def median_sway(C, k, gain):
    """the same lean for a shader without bones: each vertex's share of its station's delayed sideways sway (COLOR_0 G = 1 - share):
    gain x its hold on the ray bones x its height over the base line, in the fin's own height."""
    B = median_bones(C, k)
    if not B: return np.zeros(len(C['fins'][k]['V']))
    return gain * median_place(C, k) * np.clip(median_stand(C, k)[0] / B[0]['height'], 0, 1 / gain)


def median_bones(C, k):
    """a back or belly fin's ray bones: one per spine bone its soft rays are rooted on, a child of that spine bone, hinged on the fin's
    base line there and reaching to the fin's edge. The fin bends with the trunk and leans on top of it, and its base never leaves
    the skin. A fin of spines alone has none. height: how far its
    soft rays stand off the base line at most (the lean is one angle per station over that height)."""
    f = C['fins'][k]; md = f['median']; nc, n0 = int(md['cols']), int(md['cols']) * int(md['rows']); V = np.asarray(f['V'], float)[:n0]
    w = median_place(C, k)[:n0]; on = w > 0.02
    if not on.any(): return []
    G = V.reshape(-1, nc, 3); base = G[0]; NB, xs = spine_stations(C); g = spine_groups(C, median_root(C, k)[:n0], w); out = []
    d, up = median_stand(C, k); full = w.reshape(-1, nc)[-1] > 0.9; full = full if full.any() else w.reshape(-1, nc)[-1] >= w.max() - 1e-9
    h = float((d[:n0].reshape(-1, nc) * w.reshape(-1, nc))[:, full].max())      # stood off the base line, not along the ray (a fin laid back is low), of the wholly soft rays (an idol's streamer runs on a spine)
    for i in range(NB):
        if g.get(f'spine_{i:02d}') is None or g[f'spine_{i:02d}'].max() < 0.02: continue
        x = float(np.clip((xs[i] + xs[i + 1]) / 2, base[:, 0].min(), base[:, 0].max())); y = float(np.interp(x, base[:, 0], base[:, 1]))
        dx = 0.25 * float(np.ptp(base[:, 0])); xa, xb = max(x - dx, base[:, 0].min()), min(x + dx, base[:, 0].max())
        ax = np.array([xb - xa, float(np.interp(xb, base[:, 0], base[:, 1]) - np.interp(xa, base[:, 0], base[:, 1])), 0.0]); ax /= np.linalg.norm(ax)
        out.append(dict(name=f'fin_{k}_ray{i:02d}', head=[x, y, 0.0], tail=[x - up * h * ax[1], y + up * h * ax[0], 0.0], parent=f'spine_{i:02d}', connect=False,
                        fin=k, level=0, levels=1, median=True, axis=ax.tolist(), height=h))
    return out


def fan_card(f):
    """vertices of a ray fan's card (the first of its V; its ray tubes, when merged in, come after)."""
    return int(f['fan']['cols']) * int(f['fan']['rows'])


def fan_place(f):
    """each vertex's place in a ray fan, 0 on the first ray to 1 on the last: its card column's share; a tube vertex takes its
    nearest card vertex's."""
    V = np.asarray(f['V'], float); nc = int(f['fan']['cols']); n0 = fan_card(f); w = np.zeros(len(V))
    w[:n0] = (np.arange(n0) % nc) / max(nc - 1, 1)
    if len(V) > n0: w[n0:] = w[:n0][np.argmin(((V[n0:, None] - V[None, :n0]) ** 2).sum(-1), axis=1)]
    return w


def fin_groups(C, k, fault=None):
    """skin weights of fin k's vertices: {bone name: array}. Every fin vertex follows the spine at its own x (a median fin's soft
    rays also lean on their ray bones: median_bones); a fin with bones hands over to them from root (T = 0) to edge (T = 1), and along the chain by T, linear
    between the bones' middles. The caudal fin's outer half is split between its lobes by height, shared over LOBE_BLEND at the fork.
    fault 'rigid': all of the fin's share on its root bone (the old one-bone fin)."""
    f = C['fins'][k]; V = np.asarray(f['V'], float); T = np.clip(np.asarray(f['T'], float), 0, 1)
    paired = k.startswith(PAIRED); n = FIN_CHAIN if paired else 2 if k == 'caudal' else 0
    if not n:
        if not f.get('median') or fault == 'rigid': return spine_groups(C, V[:, 0])
        w = median_place(C, k); have = {b['name'] for b in median_bones(C, k)}; g = spine_groups(C, V[:, 0], 1 - w)
        for nm, a in spine_groups(C, median_root(C, k), w).items():
            rb = f'fin_{k}_ray{nm[-2:]}'; to = rb if rb in have else nm; g[to] = g.get(to, 0) + a
        return g
    if paired and f.get('fan'): T = ray_hold(T)      # (each ray turns about its own head)
    g = spine_groups(C, V[:, 0], 1 - T)
    u = np.interp(T, (np.arange(n) + 0.5) / n, np.arange(n))          # place along the chain, in bones
    if fault == 'rigid': u = np.zeros(len(T))
    if paired and f.get('fan'):
        w = fan_place(f) if fault != 'rigid' else np.zeros(len(T))
        g[f'fin_{k}_root'] = T * (1 - w); g[f'fin_{k}_tip'] = T * w
    elif paired:
        for j, lv in enumerate(_chain_levels(n)): g[f'fin_{k}_{lv}'] = T * np.clip(1 - np.abs(u - j), 0, 1)
    else:
        y0 = float(V[T <= T.min() + 1e-6][:, 1].mean()); h = max(float(np.abs(V[:, 1] - y0).max()), 1e-9)
        a = np.clip(0.5 + (V[:, 1] - y0) / (2 * LOBE_BLEND * h), 0, 1)
        g['fin_caudal_root'] = T * (1 - u); g['fin_caudal_upper'] = T * u * a; g['fin_caudal_lower'] = T * u * (1 - a)
    return g


def hinge_z(C, V):
    """skin z at the opercle hinge (as pose.posers finds it)."""
    hx, hy = C['openings']['opercle_hinge']
    near = np.argsort(np.hypot(V[:, 0] - hx, V[:, 1] - hy) + 10 * (V[:, 2] < 0))[:3]
    return float(np.abs(V[near, 2]).mean())


def bones(C, V, rec):
    """bone list: name, head, tail (record units), parent, and for the posable head bones the pivot and axis."""
    NB, xs = spine_stations(C); out = []
    for i in range(NB):
        out.append(dict(name=f'spine_{i:02d}', head=[xs[i], 0, 0], tail=[xs[i + 1], 0, 0], parent=f'spine_{i - 1:02d}' if i else None, connect=bool(i)))
    xj, yj = C['openings']['jaw_joint']
    ml = np.array(rec['mouth']['line']); tip = ml[np.argmin(ml[:, 0])]                 # front of the mouth line: the jaw's tip
    out.append(dict(name='jaw', head=[xj, yj, 0], tail=[float(tip[0]), float(tip[1]), 0], parent=f'spine_{spine_index(C, xj):02d}',
                    connect=False, pivot=[xj, yj, 0], axis=[0, 0, 1], pose='gape'))
    if rec.get('hyoid'):
        pv, fr = hyoid_frame(rec)
        out.append(dict(name='hyoid', head=[float(pv[0]), float(pv[1]), 0], tail=[float(fr[0]), float(fr[1]), 0], parent=f'spine_{spine_index(C, pv[0]):02d}',
                        connect=False, pivot=[float(pv[0]), float(pv[1]), 0], axis=[0, 0, 1], pose='gape', share=float(hyoid_share(C, rec))))
    L = link_of(C, rec, V)
    if L is not None:
        K = [float(L['K'][0]), float(L['K'][1]), 0.0]; par = f'spine_{spine_index(C, K[0]):02d}'
        for nm, line in (('maxilla', L['ML']), ('premax', L['PL'])):
            if line is None: continue
            h = K if nm == 'maxilla' else [float(line[0, 0]), float(line[0, 1]), 0.0]
            out.append(dict(name=nm, head=h, tail=[float(line[-1, 0]), float(line[-1, 1]), 0.0], parent=par, connect=False, pivot=K,
                            axis=[0, 0, -1], pose='gape', follows='jaw', curve=link_curve(L, nm)))
        # the lip membrane at the corner: it goes where the maxilla's end takes the corner, turning with the jaw (pose_head.corner_move)
        out.append(dict(name='rictus', head=[float(L['xr']), float(L['seam'][-1, 1]), 0.0], tail=[float(L['xr']) + 0.02, float(L['seam'][-1, 1]), 0.0], parent=par, connect=False,
                        pivot=K, axis=[0, 0, -1], pose='gape', follows='jaw', curve=link_curve(L, 'rictus')))
    hx, hy = C['openings']['opercle_hinge']; zh = hinge_z(C, V)
    rear = np.array(rec['cover']['rear']); xr = float(rear[:, 0].max())
    for nm, sg in (('opercleL', 1), ('opercleR', -1)):
        # flare(): the +z cover turns about +y by -deg, the -z cover by +deg (pose.flare), so each cover's opening axis is -sg * y
        out.append(dict(name=nm, head=[hx, hy, sg * zh], tail=[xr, hy, sg * zh], parent=f'spine_{spine_index(C, hx):02d}', connect=False,
                        pivot=[hx, hy, sg * zh], axis=[0, -sg, 0], pose='flare'))
    F = cover_fan(C, V, rec)
    for nm, sg in (('opercleL_fan', 1), ('opercleR_fan', -1)):
        if F is None: break
        # the cover's lower part (pose_head.cover_fan): the same angle as its cover, about the line from the hinge down to the gill V's
        # apex (pose_head.flare_fan turns by -sg x deg about u, so the bone's axis is -sg u)
        H = F[sg]['H']; u = F[sg]['u']
        out.append(dict(name=nm, head=H.tolist(), tail=(H - 0.5 * F[sg]['len'] * u).tolist(), parent=f'spine_{spine_index(C, hx):02d}',
                        connect=False, pivot=H.tolist(), axis=(-sg * u).tolist(), pose='flare', follows=nm[:-4]))
    return out


def stiff_horns(C, W):
    """a horn is bone: every point of it goes with the middle of the skin it stands on, as one piece."""
    for h in C.get('horns') or []:
        if h['laid']:
            for w in W.values(): w[[v for r in h['rows'] for v in r] + [h['tip']]] = w[h['foot']].mean()


def weights(C, V, rec, jaw_w=None):
    """skin weights of the body cage: {bone name: array over V}. Rows sum to 1."""
    wj = jaw_weights(C, V, rec) if jaw_w is None else jaw_w; wc = cover_weights(C, V, rec); F = cover_fan(C, V, rec, wc)
    if F is None: wL = np.where(V[:, 2] > 0, wc, 0.0); wR = np.where(V[:, 2] <= 0, wc, 0.0)
    else: wL, wR = F[1]['up'] + F[1]['fan'], F[-1]['up'] + F[-1]['fan']        # split into up and fan below
    head = wj + wL + wR; over = head > 1; sc = np.where(over, 1 / np.maximum(head, 1e-12), 1.0)
    if over.any():                                   # jaw and cover never share a vertex on the board so far; if they do, scale them down
        wj = np.where(over, wj / head, wj); wL = np.where(over, wL / head, wL); wR = np.where(over, wR / head, wR); head = np.minimum(head, 1)
    rest = 1 - head; NB, _ = spine_stations(C)
    W = {f'spine_{i:02d}': np.zeros(len(V)) for i in range(NB)}
    i0, a0, i1, a1 = spine_weights(C, V[:, 0])
    for k in range(len(V)):
        W[f'spine_{i0[k]:02d}'][k] += rest[k] * a0[k]; W[f'spine_{i1[k]:02d}'][k] += rest[k] * a1[k]
    W['jaw'] = wj; W['opercleL'] = wL; W['opercleR'] = wR
    if F is not None:
        for nm, sg in (('L', 1), ('R', -1)): W['opercle' + nm] = F[sg]['up'] * sc; W['opercle' + nm + '_fan'] = F[sg]['fan'] * sc
    if rec.get('hyoid'):          # the throat bar takes what jaw and covers leave (pose.hyoid_weights), out of the spine's share
        wh = hyoid_rig(C, V, rec, wj, wL + wR)[0]; W['hyoid'] = wh; frac = np.where(rest > 1e-12, 1 - wh / np.maximum(rest, 1e-12), 0.0)
        for i in range(NB): W[f'spine_{i:02d}'] *= frac
    uj = upper_jaw_rig(C, V, rec, wj)
    if uj is not None:            # the upper jaw and the lip membrane take what the covers leave; jaw, throat bar and body keep their share of the rest (as pose.gape)
        wm, wp, L = uj
        for n in W:
            if not n.startswith('opercle'): W[n] = W[n] * L['keep']
        W['maxilla'] = wm; W['rictus'] = L['corner']
        if L['PL'] is not None: W['premax'] = wp
    stiff_horns(C, W); return W, dict(jaw_cover_overlap=int(over.sum()))


def rot(axis, deg):
    a = np.asarray(axis, float); a /= np.linalg.norm(a); t = math.radians(deg); c, s = math.cos(t), math.sin(t)
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]]); return np.eye(3) + s * K + (1 - c) * K @ K


def skin(V, W, bl, deg):
    """linear blend skinning of the head bones only (spine at rest): {bone name: degrees, or (degrees, move (x, y, z))} -> posed V.
    A move is a translation after the turn (the premaxilla's slide). The export check compares this with pose.gape / pose.flare;
    Blender's evaluated mesh is compared with this."""
    P = V.copy(); B = {b['name']: b for b in bl}
    for n, d in deg.items():
        mv = 0.0
        if isinstance(d, tuple): d, mv = d[0], np.asarray(d[1], float)
        b = B[n]; p = np.array(b['pivot']); R = rot(b['axis'], d); P += W[n][:, None] * ((V - p) @ R.T + p + mv - V)
    return P


LINK_TABLE = 60      # DEFAULT (deg): the upper jaw's curve is tabled per degree of gape up to this (pose.GAPE_MAX is below it)


def link_curve(L, name):
    """an upper jaw bone's turn, and the premaxilla's and the lip membrane's move, per degree of the jaw's angle, 0 .. LINK_TABLE: export extras."""
    g = list(range(LINK_TABLE + 1)); mv = [uj_move(L, name, d) for d in g]
    c = dict(gape_deg=g, turn_deg=[round(float(t), 6) for t, _ in mv])
    if name != 'maxilla': c['slide_SL'] = [[round(float(s[0]), 7), round(float(s[1]), 7)] for _, s in mv]
    return c


_LINK = {}


def _link(C, rec, V):
    """the linkage of the fish in hand, kept while it is the same one: its table of the maxilla's turns takes a tenth of a second to make, and the export asks some 900 times (every frame of every
    head clip): 100 s of an export up to 25 Dec."""
    if _LINK.get('C') is not C or _LINK.get('rec') is not rec or _LINK['fault'] != C.get('rig_fault'): _LINK.update(C=C, rec=rec, fault=C.get('rig_fault'), L=link_of(C, rec, V))
    return _LINK['L']


def gape_moves(C, V, rec, bl, g):
    """{bone: degrees or (degrees, move)} for rig.skin at a jaw angle of g: the jaw, the throat bar (share x g), and the upper jaw's
    maxilla turn and premaxilla turn + slide (pose_head.moves, exact, not the table)."""
    names = {b['name']: b for b in bl}; out = {'jaw': g}
    if 'hyoid' in names: out['hyoid'] = names['hyoid']['share'] * g
    L = _link(C, rec, V) if ('maxilla' in names or 'premax' in names) else None
    if L is not None:
        for n in ('maxilla', 'premax', 'rictus'):
            if n in names: out[n] = uj_move(L, n, g)
    return out


def stress_pose(C, V, rec, name, deg):
    """the stress test's own pose, for comparison."""
    O = C['openings']
    if name == 'gape': return gape_pose(C, V, rec, deg)
    F = cover_fan(C, V, rec)
    if F is not None: return flare_fan(V, F, deg)
    return flare(V, cover_weights(C, V, rec), O['opercle_hinge'], deg, hinge_z(C, V))


def flare_moves(bl, deg):
    """{bone: degrees} for rig.skin at a flare of deg: both covers and, with a gill V, their fans (the same angle)."""
    return {b['name']: deg for b in bl if b['name'].startswith('opercle')}
