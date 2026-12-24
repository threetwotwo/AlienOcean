"""The big light and dark of a planted place (Gary 25 Dec 2026: "too copy pasted and chaotic. Do depth value ... breaking up the values"): how light each coral's own paint is,
laid out by group and never by noise. Read by calm_garden_level.py; drawn by adapters/godot/scene_place.gd (INSTANCE_CUSTOM.z = 10, .w = light) and look/coral_tones.gdshaderinc.

Three rules, all of them about where a coral stands:
  a group is one mass    every coral of a clump shares its clump's lightness, so the eye sees one shape and not a hundred twigs
  neighbours differ      clumps that touch never share a step (STEPS): the light one stands out against the dark one
  light gathers on top   high on its stone a clump is light, near the sand dark; inside a clump the leader is lightest and the rim sinks"""
import numpy as np

STEPS = (.62, .84, 1.06)        # x the coral's own paint. Above 1.1 pale tips burn out to white in the sun (hero corals v224)
ROLE = (1.06, 1.0, .82)         # leader, middle, small
RIM = .20                       # how much darker a clump's lowest corals are than its highest
TOUCH = 1.6                     # m: clumps with corals this near each other are neighbours
GROW = 1.1                      # m: where the scene names no clumps, corals of one colour this near each other's middle are one


def colour(file):
    """kf_kit_bush_teal_w1_v224.glb, kf_dome_a2_violet_v220.glb -> teal, violet"""
    return next((w for w in reversed(file.split('/')[-1][:-4].split('_')) if len(w) > 3 and w.isalpha()), file)


def clumps_of(p, hue):
    """Clumps for a scene that names none: corals of one colour, gathered round seats at least 2 GROW apart."""
    out = np.full(len(p), -1); n = 0
    for h in sorted(set(hue)):
        k = np.flatnonzero(np.array(hue) == h); left = k[np.argsort(-p[k, 2])]
        while len(left):
            near = np.linalg.norm(p[left] - p[left[0]], axis=1) < 2 * GROW; out[left[near]] = n; n += 1; left = left[~near]
    return out


def light(p, clump, role):
    """p: n x 3 seats (z up), clump: n numbers, role: n of 0 leader, 1 middle, 2 small -> n x lightness"""
    ids = np.unique(clump); mid = np.array([p[clump == i].mean(0) for i in ids]); big = np.argsort([-(clump == i).sum() for i in ids])
    near = np.zeros((len(ids), len(ids)), bool)
    for a in range(len(ids)):
        d = np.linalg.norm(mid - mid[a], axis=1)
        for b in np.flatnonzero(d < 8.0):
            if b > a: q = p[clump == ids[b]]; near[a, b] = near[b, a] = min(np.linalg.norm(q - x, axis=1).min() for x in p[clump == ids[a]]) < TOUCH
    step = np.full(len(ids), -1); over = np.zeros(len(ids))       # over: 0 = the lowest of the clumps round it, 1 = the highest
    for a in range(len(ids)): z = mid[np.linalg.norm(mid[:, :2] - mid[a, :2], axis=1) < 4.0, 2]; over[a] = .5 if np.ptp(z) < .3 else (mid[a, 2] - z.min()) / np.ptp(z)
    for a in big:      # the largest choose first: the step that fits their height, and differs most from the neighbours that have one
        want = over[a] * (len(STEPS) - 1); taken = step[near[a] & (step >= 0)]
        step[a] = min(range(len(STEPS)), key=lambda s: abs(s - want) + 1.2 * np.mean(taken == s) if len(taken) else abs(s - want))
    out = np.zeros(len(p))
    for a, i in enumerate(ids):
        k = clump == i; z = p[k, 2]; up = (z - z.min()) / max(np.ptp(z), .15)
        out[k] = STEPS[step[a]] * np.array(ROLE)[role[k]] * (1 - RIM * (1 - up))
    return np.round(np.clip(out, .42, 1.1), 3)


def lay(reef):
    """Adds "light" (one number a place) to every coral entry of a scene; takes "clump" and "role" where they are given. Shells keep their paint."""
    use = [r for r in reef if not r.get('to')]; p = np.concatenate([np.array(r['at'], float)[:, [3, 7, 11]] for r in use]); n = [len(r['at']) for r in use]
    if any('clump' in r for r in use):      # what the scene puts in no clump (a dome, a plate, a fan) stands for itself: a clump of one, its own leader
        clump, role, free = [], [], 1 + max(max(r['clump']) for r in use if 'clump' in r)
        for r, k in zip(use, n): clump += r['clump'] if 'clump' in r else range(free, free + k); role += r['role'] if 'role' in r else [0] * k; free += 0 if 'clump' in r else k
        clump, role = np.array(clump), np.array(role)
    else:
        size = np.concatenate([np.linalg.norm(np.array(r['at'], float)[:, [0, 4, 8]], axis=1) for r in use])
        clump = clumps_of(p, sum([[colour(r['file'])] * k for r, k in zip(use, n)], [])); role = np.where(size < np.median(size), 2, 1)
    w = light(p, clump, role); i = 0
    for r, k in zip(use, n): r['light'] = w[i:i + k].tolist(); r.pop('clump', None); r.pop('role', None); i += k
    return len(np.unique(clump)), w
