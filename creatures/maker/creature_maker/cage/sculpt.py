"""The finisher's hand on the close fish: strokes that pull the skin where the measured form has no word for it (a moorish idol's horns, a wrasse's hump).

record.sculpt = [{at: [x, y], r, pull: [fore-aft, up, out], sharp}, ...], all in shares of the body's length, x from the mouth to the tail's root, y up, as the living outline is read.
A stroke takes hold of the skin at `at`, on both sides of the fish, and draws everything within r of it along `pull`, whole in the middle and nothing at r. sharp 1 is a soft mound, 3 a horn.
Strokes go on last, on the close fish alone, after its form, its maps and its weights: the coat, the bones and every clip hold on the skin they pull, and a rebuild lays them on again."""
import numpy as np

KEYS = {'at', 'r', 'pull', 'sharp', 'name'}
FAR = 0.06      # a stroke is a detail of a body, not a new body: it pulls no further than this and reaches no wider than twice this (shares of the length)


def grip(V, at, side, r=np.inf):
    """the skin point a stroke takes hold of: among the points nearest its place in the side view, the outermost on that side"""
    V = np.asarray(V, float); d = np.hypot(V[:, 0] - at[0], V[:, 1] - at[1]); d = np.where(side * V[:, 2] >= -1e-6, d, np.inf); near = d <= d.min() + 0.004
    if d.min() > r: raise ValueError(f'a stroke at {at} holds no skin')
    k = np.where(near)[0]
    return V[k[np.argmax(side * V[k, 2])]]


def press(V, strokes, skin=None):
    """V with every stroke on it; skin: the points a stroke may take hold of (all, if not given)"""
    V = np.array(V, float); S = V if skin is None else V[skin]
    for s in strokes or ():
        if set(s) - KEYS: raise ValueError(f'unknown words {sorted(set(s) - KEYS)} in record.sculpt; known: {sorted(KEYS)}')
        r, pull = float(s['r']), np.asarray(s['pull'], float)
        if np.linalg.norm(pull) > FAR or not 0 < r <= 2 * FAR: raise ValueError(f"stroke {s.get('name', s['at'])}: pull {np.linalg.norm(pull):.3f}, r {r:.3f}; at most {FAR} and {2 * FAR}")
        move = np.zeros_like(V)
        for side in (1, -1):
            t = np.linalg.norm(V - grip(S, s['at'], side, 0.5 * r), axis=1) / r; w = np.clip(1 - t * t, 0, 1) ** (2 * float(s.get('sharp', 1)))
            q = w[:, None] * (pull * [1, 1, side]); far = np.linalg.norm(q, axis=1) > np.linalg.norm(move, axis=1); move[far] = q[far]      # (where both sides' strokes meet on the midline the stronger one has it)
        V += move
    return V
