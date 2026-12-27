"""How a fin rises and folds: every ray on its own hinge.

A ray's head sits on a knob of bone a little under the skin; one muscle in front of it raises the ray, one behind it lays it down (advisor's fin base answer, 21 Nov 2026,
B1: rigid from the hinge out, each point about its own ray's place on the line of hinges, never one hinge for a group of rays: that creased a wrasse's back at 30 deg).
So a folding fin is no stretched sheet: each ray turns down on the one behind it and the web between them slackens.

folds(C, form) -> {fin: dict(hinge (x, y) of each of the card's points, turn (rad): how far it goes with its ray when that lies down, 0 under the skin, way +1 / -1
(which way round, seen from the left with the snout to the left), channel, room)}. The game turns each point by turn x how far the fin is folded, about its hinge
(creature_school.gdshader fold_pose); the near level's finer points and the foot of flesh (fin_foot.py) take their share from the card's (near_fins S, at_points)."""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from . import fin_foot
from .near_fins import _grid

DEEP = 0.35                 # ESTIMATE: the hinge lies this share of the flesh's height under the skin
CLEAR = 0.006               # DEFAULT (SL): a folded ray's tip half stays this far off the back
SOFT = 0.75                 # ESTIMATE from photos of cruising snappers: soft rays go down three quarters of the way, spines the whole
TURN_MAX = np.radians(85)   # NUM: none turns further than this
STACK = 0.12                # DEFAULT: ... and stays this share of the space between their hinges off it
SPREAD = 2.0                # DEFAULT: a folding web is nowhere pulled wider than this x how it stands (it hangs slack between the rays, and the first ones stay up over a rising nape)
TAIL_END = 0.003            # DEFAULT (SL): a tail's middle rays come out of the stalk this far in front of its end
TAIL_IN = 0.55              # ESTIMATE from photos of bursting fish: a closing tail's rays draw in to this share of their spread
TAIL_STIFF = (0.35, 0.70), 0.35      # ESTIMATE from films: a tail gives as its fork is shallow. Middle rays this short against the longest ones make a stiff sickle that hardly closes (a trevally's: the second
                            # number is what is left of the give), this long a soft fan that opens and shuts (a snapper's, a clownfish's)
SEAM = 0.65                 # DEFAULT, ESTIMATE from photos (moon wrasses, bluestripe snappers, sergeant majors at a cruise: one unbroken edge, sinking toward the front): over this share of its base the
                            # spiny part goes over to the soft part's drive. Over the last web alone a wrasse's long even back fin jumped to twice its height at one ray (25 Dec)
CHANNEL = {'dorsal1': 0, 'dorsal': 1, 'dorsal2': 1, 'anal': 2, 'caudal': 3}


def _turned(P, at, a):
    """points P (n, 2) turned by a (rad, counterclockwise with y up) about at."""
    c, s = np.cos(a), np.sin(a); d = P - at; return at + np.stack([c * d[..., 0] - s * d[..., 1], s * d[..., 0] + c * d[..., 1]], -1)


def _median(f, form):
    """a back or belly fin. The room of each ray is measured: it is laid down (tip toward the tail) until its outer half comes CLEAR of the outline."""
    G, _, T = _grid(f); R, M = T.shape; nr = max(int(f['rays']), 2); sp = int(f['median'].get('spines', 0)); b = fin_foot.stand(G, T, nr, sp, form, f['median'].get('foot'))
    if b is None: return None
    at = np.stack([b['x'], b['y']], -1) - b['up'][:, :2] * (DEEP * b['H'])[:, None]; line = fin_foot.line(form, b['top']); sg = b['sg']; q = max((M - 1) / (nr - 1), 1.0); room = np.zeros(M)
    for c in range(M):
        out = T[:, c] > b['t0'][c] + 0.5 * (1 - b['t0'][c]); P = G[out, c, :2]
        for a in np.radians(np.arange(1.0, 86.0)):      # (x runs from the snout to the tail: a dorsal ray's tip goes to larger x, clockwise)
            Q = _turned(P, at[c], -sg * a)
            if (sg * (Q[:, 1] - line(np.minimum(Q[:, 0], form.XEND))) < CLEAR).any(): break
            room[c] = a
    ph = np.arange(M) / q; soft = np.clip(ph - (sp - 1), 0, 1) if sp else np.ones(M); turn = gaussian_filter1d(np.minimum(room, TURN_MAX), q, mode='nearest') * (1 - (1 - SOFT) * soft) * float(1.0 if f['median'].get('fold') is None else f['median']['fold'])      # (fold: a fin that always stands. A moorish idol's banner, laid down and raised like a snapper's back fin, snapped upright in every turn, 25 Dec)
    return dict(hinge=np.repeat(at[None], R, 0).reshape(-1, 2), turn=(turn[None] * held(T, b['t0'][None])).ravel(), full=turn, t0=np.asarray(b['t0'], float), way=-sg, room=[float(np.degrees(turn.min())), float(np.degrees(turn.max()))])


def behind(P, Q, sg):
    """how far (least) the points P lie in front of the ray Q (a line of points from its root to its tip), those abreast of it; < 0: some have gone past it."""
    a, d = Q[:-1], np.diff(Q, axis=0); n = np.linalg.norm(d, axis=1) + 1e-15; u = ((P[:, None] - a) * d).sum(-1) / n ** 2; w = np.clip(u, 0, 1); f = P[:, None] - a - w[..., None] * d; k = np.argmin((f ** 2).sum(-1), 1); i = np.arange(len(P))
    e, v = d[k] / n[k][:, None], P - a[k]; side = sg * (e[:, 0] * v[:, 1] - e[:, 1] * v[:, 0]); on = ~((k == len(a) - 1) & (u[i, k] > 1)); return float(side[on].min()) if on.any() else 1.0


def _stacked(G, T, at, t0, turn, sg, last=False):
    """a folding fan's rays come to lie one on the other in their order: from the last ray forward none goes past the one behind it (laid down each as far as its own room went, the
    long front rays of a clownfish's belly fin crossed the short ones behind, and the web lay over itself). last: the last ray's turn is given, by the fin that
    stands behind on the same foot."""
    R, M = T.shape; turn = np.array(turn, float); out = [T[:, c] > t0[c] for c in range(M)]; P = [np.vstack([[np.interp(t0[c], T[:, c], G[:, c, k]) for k in (0, 1)], G[out[c], c]]) for c in range(M)]
    gap = STACK * np.r_[np.linalg.norm(np.diff(at, axis=0), axis=1), 0]
    lie = lambda c: _turned(P[c], at[c], -sg * turn[c]); tip = np.array([p[-1] for p in P]); wide = SPREAD * np.linalg.norm(np.diff(tip, axis=0), axis=1)
    for _ in range(6):
        was = turn.copy()
        for c in range(M - 2, -1, -1):
            Q = lie(c + 1)
            while turn[c] > 0 and behind(lie(c)[1:], Q, sg) < gap[c]: turn[c] = max(turn[c] - np.radians(1), 0)
        for c in list(range(1, M - bool(last))) + list(range(M - 2, -1, -1)):      # ... and no web is pulled wider than it stands
            for o in (c - 1, c + 1):
                if 0 <= o < M and turn[c] > turn[o]:
                    while turn[c] > turn[o] and np.linalg.norm(lie(c)[-1] - lie(o)[-1]) > wide[min(c, o)]: turn[c] = max(turn[c] - np.radians(1), turn[o])
        if np.abs(was - turn).max() < 1e-6: break
    return turn


def held(T, t0):
    """how much of its ray's turn a point has: all of it from where the ray leaves the skin (share t0) out, nothing at the ray's buried foot."""
    return fin_foot.ease((np.asarray(T, float) - 0.5 * t0) / np.maximum(0.5 * t0, 1e-3))


def soft(out):
    """how far a tail gives, TAIL_STIFF[1] .. 1, read off its own shape (out: its rays from hinge to tip, from one edge to the other)."""
    n = np.linalg.norm(out, axis=1); q = len(n) // 3; short = float(np.min(n[q:len(n) - q])) / max(float(n.max()), 1e-9); (a, b), least = TAIL_STIFF; return least + (1 - least) * float(fin_foot.ease((short - a) / (b - a)))


def _tail(f, form):
    """the tail: its rays draw in toward the middle, each about the place where it comes out of the stalk (their heads clasp the stalk's last bones there: turned about their
    buried ends, 0.04 further in, they slid through the stalk's rounded corners and tore them open)."""
    G, _, T = _grid(f); R, M = T.shape; t = np.linspace(0, 1, 400); at, t0, out = np.empty((M, 2)), np.empty(M), np.empty((M, 2))
    for c in range(M):
        P = np.stack([np.interp(t, T[:, c], G[:, c, k]) for k in (0, 1)], -1); x = np.minimum(P[:, 0], form.XEND); inside = (P[:, 0] < form.XEND - TAIL_END) & (P[:, 1] < form.TOP(x)) & (P[:, 1] > form.BOT(x))
        i = np.flatnonzero(inside)[-1] if inside.any() else 0; at[c], t0[c], out[c] = P[i], t[i], P[-1] - P[i]
    a = np.arctan2(out[:, 1], np.maximum(out[:, 0], 1e-3)); o = np.argsort(a); turn = -(1 - TAIL_IN) * soft(out) * a      # (a: from straight back)
    return dict(hinge=np.repeat(at[None], R, 0).reshape(-1, 2), turn=(turn[None] * held(T, t0[None])).ravel(), full=turn, t0=t0, way=1.0, middle=float(np.interp(0, a[o], at[o, 1])), room=[float(np.degrees((1 - TAIL_IN) * v)) for v in (a.min(), a.max())])


def at_points(d, S, T):
    """hinge and turn of finer points that ride on a card's (S: their shares of its points, T: how far out on their ray they lie): each has its own hold on the ray, where shares alone
    would blur it over the card's wide rows."""
    M = len(d['full']); W = S @ np.tile(np.eye(M), (S.shape[1] // M, 1)); return W @ d['hinge'][:M], (W @ d['full']) * held(T, W @ d['t0'])


def folds(C, form):
    """every fin that folds. A spiny and a soft back fin on one line share the ray they meet at: there both turn alike (`seam`: x of its hinge and how far ahead of it
    the spiny part goes over to the soft part's drive)."""
    out = {}; F = C['fins']; grid = lambda k: _grid(F[k])
    for k, f in F.items():
        d = _tail(f, form) if k == 'caudal' else _median(f, form) if k in CHANNEL and f.get('median') else None
        if d: out[k] = dict(d, channel=CHANNEL[k])
    def stack(k, last=False):
        d = out[k]; G, _, T = grid(k); d['full'] = _stacked(G[..., :2], T, d['hinge'][:T.shape[1]], d['t0'], d['full'], -d['way'], last); d['turn'] = (d['full'][None] * held(T, d['t0'][None])).ravel()
    for k in ('dorsal', 'dorsal2', 'anal'):
        if k in out: stack(k)
    a, b = out.get('dorsal1'), out.get('dorsal2')
    if a:
        A, joined = a['hinge'][:len(a['full'])], False
        if b and abs(A[-1, 0] - b['hinge'][0, 0]) < fin_foot.JOIN:
            joined = True; nr = F['dorsal1']['rays']; gap = max(A[-1, 0] - np.interp(nr - 2, np.linspace(0, nr - 1, len(A)), A[:, 0]), SEAM * (A[-1, 0] - A[0, 0])); w = fin_foot.ease(1 - (A[-1, 0] - A[:, 0]) / gap)
            a['full'] = a['full'] * (1 - w) + b['full'][0] * w; a['hinge'] = np.tile(A + w[:, None] * (b['hinge'][0] - A[-1]), (grid('dorsal1')[2].shape[0], 1)); a['seam'] = [float(b['hinge'][0, 0]), float(gap)]
        stack('dorsal1', joined)
    return out


def laid(V, hinge, turn, way, amount):
    """points V (n, 3) with the fin folded by amount (0 as it stands .. 1 lying down): what the game's shader does."""
    P = np.array(V, float); a = way * amount * np.asarray(turn); c, s = np.cos(a), np.sin(a); d = P[:, :2] - hinge
    P[:, 0] = hinge[:, 0] + c * d[:, 0] - s * d[:, 1]; P[:, 1] = hinge[:, 1] + s * d[:, 0] + c * d[:, 1]; return P
