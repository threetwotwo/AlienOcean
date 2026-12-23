"""How a fin rises and folds: every ray on its own hinge.

A ray's head sits on a knob of bone a little under the skin; one muscle in front of it raises the ray, one behind it lays it down (advisor's fin base answer, 21 Nov 2026,
B1: rigid from the hinge out, each point about its own ray's place on the line of hinges, never one hinge for a group of rays: that creased a wrasse's back at 30 deg).
So a folding fin is no stretched sheet: each ray turns down on the one behind it and the web between them slackens.

folds(C, form) -> {fin: dict(hinge (x, y) of each of the card's points, turn (rad): how far it goes with its ray when that lies down, 0 under the skin, way +1 / -1
(which way round, seen from the left with the snout to the left), channel, room)}. The game turns each point by turn x how far the fin is folded, about its hinge
(creature_school.gdshader fold_pose); the near level's finer points and the foot of flesh (fin_foot.py) take their share from the card's (near_fins S)."""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from . import fin_foot
from .near_fins import _grid

DEEP = 0.35                 # ESTIMATE: the hinge lies this share of the flesh's height under the skin
CLEAR = 0.006               # DEFAULT (SL): a folded ray's tip half stays this far off the back
SOFT = 0.75                 # ESTIMATE from photos of cruising snappers: soft rays go down three quarters of the way, spines the whole
TURN_MAX = np.radians(85)   # NUM: none turns further than this
TAIL_IN = 0.55              # ESTIMATE from photos of bursting fish: a closing tail's rays draw in to this share of their spread
CHANNEL = {'dorsal1': 0, 'dorsal': 1, 'dorsal2': 1, 'anal': 2, 'caudal': 3}


def _turned(P, at, a):
    """points P (n, 2) turned by a (rad, counterclockwise with y up) about at."""
    c, s = np.cos(a), np.sin(a); d = P - at; return at + np.stack([c * d[..., 0] - s * d[..., 1], s * d[..., 0] + c * d[..., 1]], -1)


def _median(f, form):
    """a back or belly fin. The room of each ray is measured: it is laid down (tip toward the tail) until its outer half comes CLEAR of the outline."""
    G, _, T = _grid(f); R, M = T.shape; nr = max(int(f['rays']), 2); sp = int(f['median'].get('spines', 0)); b = fin_foot.stand(G, T, nr, sp, form)
    if b is None: return None
    at = np.stack([b['x'], b['y']], -1) - b['up'][:, :2] * (DEEP * b['H'])[:, None]; line = fin_foot.line(form, b['top']); sg = b['sg']; q = max((M - 1) / (nr - 1), 1.0); room = np.zeros(M)
    for c in range(M):
        out = T[:, c] > b['t0'][c] + 0.5 * (1 - b['t0'][c]); P = G[out, c, :2]
        for a in np.radians(np.arange(1.0, 86.0)):      # (x runs from the snout to the tail: a dorsal ray's tip goes to larger x, clockwise)
            Q = _turned(P, at[c], -sg * a)
            if (sg * (Q[:, 1] - line(np.minimum(Q[:, 0], form.XEND))) < CLEAR).any(): break
            room[c] = a
    ph = np.arange(M) / q; soft = np.clip(ph - (sp - 1), 0, 1) if sp else np.ones(M); turn = gaussian_filter1d(np.minimum(room, TURN_MAX), q, mode='nearest') * (1 - (1 - SOFT) * soft)
    hold = fin_foot.ease((T - 0.5 * b['t0'][None]) / np.maximum(0.5 * b['t0'][None], 1e-3))      # rigid from the skin out, nothing at the ray's buried foot
    return dict(hinge=np.repeat(at[None], R, 0).reshape(-1, 2), turn=(turn[None] * hold).ravel(), way=-sg, room=[float(np.degrees(turn.min())), float(np.degrees(turn.max()))])


def _tail(f, form):
    """the tail: its rays draw in toward the middle, each about its head in the end of the stalk."""
    G, _, T = _grid(f); R, M = T.shape; at = G[0, :, :2]; out = G[-1, :, :2] - at; a = np.arctan2(out[:, 1], np.maximum(out[:, 0], 1e-3)); o = np.argsort(a)      # (from straight back)
    return dict(hinge=np.repeat(at[None], R, 0).reshape(-1, 2), turn=np.repeat(-(1 - TAIL_IN) * a[None], R, 0).ravel(), way=1.0, middle=float(np.interp(0, a[o], at[o, 1])), room=[float(np.degrees((1 - TAIL_IN) * v)) for v in (a.min(), a.max())])


def folds(C, form):
    """every fin that folds. A spiny and a soft back fin on one line share the ray they meet at: there both turn alike (`seam`: x of its hinge and how far ahead of it
    the spiny part's web goes over to the soft part's drive)."""
    out = {}
    for k, f in C['fins'].items():
        d = _tail(f, form) if k == 'caudal' else _median(f, form) if k in CHANNEL and f.get('median') else None
        if d: out[k] = dict(d, channel=CHANNEL[k])
    a, b = out.get('dorsal1'), out.get('dorsal2')
    if a and b:
        (Ga, _, Ta), (Gb, _, Tb) = _grid(C['fins']['dorsal1']), _grid(C['fins']['dorsal2']); A, B = (d['hinge'].reshape(T.shape + (2,)) for d, T in ((a, Ta), (b, Tb)))
        if abs(A[0, -1, 0] - B[0, 0, 0]) < fin_foot.JOIN:
            gap = A[0, -1, 0] - np.interp(C['fins']['dorsal1']['rays'] - 2, np.linspace(0, C['fins']['dorsal1']['rays'] - 1, Ta.shape[1]), A[0, :, 0]); w = fin_foot.ease(1 - (A[0, -1, 0] - A[0, :, 0]) / gap); ta = a['turn'].reshape(Ta.shape); full = b['turn'].reshape(Tb.shape)[-1, 0]
            hold = ta / np.maximum(ta.max(0), 1e-9); a['turn'] = (hold * (ta.max(0) * (1 - w) + full * w)).ravel(); a['hinge'] = (A + w[None, :, None] * (B[0, 0] - A[0, -1])).reshape(-1, 2); a['seam'] = [float(B[0, 0, 0]), float(gap)]
    return out


def laid(V, hinge, turn, way, amount):
    """points V (n, 3) with the fin folded by amount (0 as it stands .. 1 lying down): what the game's shader does."""
    P = np.array(V, float); a = way * amount * np.asarray(turn); c, s = np.cos(a), np.sin(a); d = P[:, :2] - hinge
    P[:, 0] = hinge[:, 0] + c * d[:, 0] - s * d[:, 1]; P[:, 1] = hinge[:, 1] + s * d[:, 0] + c * d[:, 1]; return P
