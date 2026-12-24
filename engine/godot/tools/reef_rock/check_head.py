"""check_head.py 0.1.0: the pass numbers of a grown rock head (plans/rock/PLAN.md), measured on the finished GLB. Exit 1 if one fails.
Run: python3 check_head.py <piece.glb> <record.json> [--max-tris 30000]
  high points   >= 3 tops at least 0.5 m apart, each >= 0.10 m above the saddle to any higher one (2 on a rock under 1.4 m and on a tall narrow one)
  top edge      seen from 12 sides, no straight run (within 12 mm) in the upper half of the outline longer than 0.5 m where it lies level (under 30 degrees), 0.75 m on a steep flank (times the head's size over 1.4 m, up to 1.3)
  undercut      one >= 0.35 m deep; every other below 0.7 of it
  seats         at each of today's coral seats: rock from above within +-0.15 m of the old height, up-facing (n.z >= 0.75)
  footprint     nowhere more than 5 cm outside the old outline above the sand; foot >= 0.35 m under the sand
  mesh          watertight, one body, tris within budget, collision skin within 2 cm of the drawn rock at 98 % of points
"""
import argparse, json, math, sys
import numpy as np, trimesh
from grow_head import closed


def load(path):
    s = trimesh.load(path, process=False); body = None; hulls = []
    for n, g in s.geometry.items():
        v = np.asarray(g.vertices); m = trimesh.Trimesh(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1), g.faces, process=False)
        if n.endswith('_TRI'): hulls.append(m)
        else: body = m
    w = trimesh.Trimesh(np.round(body.vertices, 5), body.faces, process=True); w.merge_vertices(merge_tex=True, merge_norm=True); return w, hulls


def height(m, x, y):
    o = np.c_[x, y, np.full(len(x), 9.0)]; p, r, f = m.ray.intersects_location(o, np.tile([0, 0, -1.0], (len(o), 1)), multiple_hits=False); z = np.full(len(x), -9.0); n = np.zeros(len(x)); z[r] = p[:, 2]; n[r] = m.face_normals[f][:, 2]; return z, n


def tops(H, cell, saddle=0.10, apart=0.5):
    """Peaks of a height map with their prominence (union by falling height)."""
    H = np.where(H > 0.35 * H.max(), H, -1); idx = np.argsort(-H.ravel()); par = {}; peak = {}; out = []; n = H.shape[1]
    def find(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for i in idx:
        if H.flat[i] < 0: break
        r, c = divmod(int(i), n); nb = {find(j) for a in (-1, 0, 1) for b in (-1, 0, 1) for j in [(r + a) * n + c + b] if j in par and 0 <= c + b < n}
        par[int(i)] = int(i); peak[int(i)] = int(i)
        if nb:
            best = max(nb, key=lambda q: H.flat[peak[q]])
            for q in nb - {best}: out.append((peak[q], H.flat[peak[q]] - H.flat[i])); par[q] = best
            par[int(i)] = best
    out.append((int(idx[0]), 9.0)); P = [(H.flat[i], divmod(i, n)) for i, pr in out if pr >= saddle]; P.sort(reverse=True); keep = []
    for z, rc in P:
        if all(math.dist(rc, k[1]) * cell >= apart for k in keep): keep.append((z, rc))
    return keep


def straight(m, sides=12, tol=0.012):
    """Longest straight run (m, side) in the upper half of the outline over the sides: level ones (under 30 degrees: a ruled table top) and steep ones (the
    flank of a summit, where a joint face is wanted). The outline is the top height per 2 cm column across."""
    P = trimesh.sample.sample_surface(m, 400000, seed=1)[0]; P = P[P[:, 2] > 0]; worst = [(0, 0), (0, 0)]
    for a in np.arange(sides) * 2 * math.pi / sides:
        u = P[:, 0] * math.cos(a) + P[:, 1] * math.sin(a); q = np.floor((u - u.min()) / 0.02).astype(int); top = np.full(q.max() + 1, -1.0); np.maximum.at(top, q, P[:, 2]); x = np.arange(len(top)) * 0.02; hi = top > 0.5 * top.max(); hi[1:] &= np.abs(np.diff(top)) < 0.06; i = 0   # a wall is not a top edge
        while i < len(top):
            j = i + 2
            while j < len(top) and hi[i:j + 1].all():
                k = np.polyfit(x[i:j + 1], top[i:j + 1], 1); e = np.abs(np.polyval(k, x[i:j + 1]) - top[i:j + 1]).max()
                if e > tol: break
                j += 1
            if j - i > 2 and hi[i:j].all():
                g = np.polyfit(x[i:j], top[i:j], 1)[0]; l = (j - 1 - i) * 0.02 * math.hypot(1, g); s = int(abs(g) > 0.577)
                if l > worst[s][0]: worst[s] = (l, math.degrees(a))
            i += 1
    return worst


def undercuts(m, sides=36):
    """Deepest overhang per side: how far the rock at height z lies behind the outermost rock above it."""
    o = []
    for a in np.arange(sides) * 2 * math.pi / sides:
        z = np.arange(0.1, m.bounds[1, 2], 0.04); d = np.array([math.cos(a), math.sin(a), 0]); org = np.stack([d[0] * 6 + 0 * z, d[1] * 6 + 0 * z, z], 1); p, r, f = m.ray.intersects_location(org, np.tile(-d, (len(z), 1)), multiple_hits=False); R = np.zeros(len(z)); R[r] = p @ d; best = 0
        for i in range(len(z)):
            up = R[i:i + int(0.75 / 0.04)]; best = max(best, up.max() - R[i]) if R[i] > 0.05 else best
        o.append(best)
    o = np.array(o); return np.minimum(o, np.minimum(np.roll(o, 1), np.roll(o, -1)))   # an undercut is at least 30 degrees wide; a gap between two rocks is not one


def check(m, hulls, rec, max_tris=30000, log=print):   # lengths are for a head of 1.4 m radius; another is held to the same shape, not the same metres
    """Every number on one mesh; names of those that fail. hulls None = a quick try without its collision skin."""
    bad = []
    def say(n, ok, t): log('%-10s %s  %s' % (n, 'PASS' if ok else 'FAIL', t)); bad.append(n) if not ok else None
    if 'outline' not in rec: return body(m, hulls, max_tris, say, bad, log)   # a stone (stone_in.py) has no place it was asked to fill: only its skin and its collision are held to numbers
    b = m.bounds; c = 0.04 if np.mean(rec['outline']) > 0.8 else 0.02; X, Y = np.meshgrid(np.arange(b[0, 0], b[1, 0], c), np.arange(b[0, 1], b[1, 1], c)); H, _ = height(m, X.ravel(), Y.ravel()); k = min(1.0, float(np.mean(rec['outline'])) / 1.4); T = tops(H.reshape(X.shape), c, 0.10 * max(k, 0.4), 0.5 * k)
    kk = min(1.3, max(1.0, float(np.mean(rec['outline'])) / 1.4)); calm = rec.get('form') in ('boulder', 'slab', 'ridge', 'stump'); kk = max(kk, 1.35 * float(np.mean(rec['outline']))) if calm else kk   # a quiet rock has one broad top: asking it for three high points is what set knobs on every rock (22 Dec)
    say('tops', len(T) >= (1 if calm else 3 if rec['top'] >= 1.4 and rec['top'] < 1.45 * np.mean(rec['outline']) else 2), '%d: %s' % (len(T), ', '.join('%.2f' % t[0] for t in T))); s = straight(m); say('top edge', s[0][0] <= 0.505 * kk and s[1][0] <= 0.755 * kk, 'longest straight run: level %.2f m (from %d deg), steep %.2f m (from %d deg)' % (s[0] + s[1]))
    u = undercuts(m); i = int(u.argmax()); far = np.array([min(abs(j - i), 36 - abs(j - i)) > 6 for j in range(36)]); say('undercut', u[i] >= (0.2 if calm else 0.35) * k and u[far].max() <= (0.8 if calm else 0.7) * u[i], 'deepest %.2f m at %d deg, best elsewhere %.2f' % (u[i], i * 10, u[far].max()))
    S = rec['seats']; ok = True; t = []
    for q in S:
        a0 = math.atan2(q['at'][1], q['at'][0]) % (2 * math.pi); r = max(0.05, min(q.get('r', 0.2), 0.15, np.interp(a0, np.radians(np.arange(0, 370, 10)), np.r_[rec['outline'], rec['outline'][0]]) - math.hypot(*q['at']) - 0.05)); th = np.arange(8) * math.pi / 4; x = q['at'][0] + np.r_[0, r * np.cos(th)]; y = q['at'][1] + np.r_[0, r * np.sin(th)]; z, n = height(m, x, y); dz = np.median(z) - q['z']; good = abs(dz) <= 0.15 and np.median(n) >= 0.75; ok &= good; t.append('%s %+.2f/%.2f%s' % (q.get('p', q.get('name', '?')), dz, np.median(n), '' if good else '!'))
    say('seats', ok, '; '.join(t)); v = m.vertices[m.vertices[:, 2] > 0.02]; ph = np.arctan2(v[:, 1], v[:, 0]) % (2 * math.pi); e = np.interp(ph, np.radians(np.arange(0, 370, 10)), np.r_[rec['outline'], rec['outline'][0]]); o = np.hypot(v[:, 0], v[:, 1]) - e
    if rec.get('bay'): t = np.clip(((v[:, 2] - rec.get('sand', 0)) * (rec.get('grown_at') or 1) - 0.20) / 0.45, 0, 1); t = t * t * (3 - 2 * t); o = o - t * (np.interp(ph, np.radians(np.arange(0, 370, 10)), np.r_[closed(rec['outline']), closed(rec['outline'])[0]]) - e)   # higher up the rock may close over a narrow bay (grow_head.py), in the metres it was grown at
    say('footprint', o.max() <= 0.05 and b[0, 2] <= -0.35, 'most outside %+.2f m at %d deg, foot at %.2f' % (o.max(), math.degrees(ph[o.argmax()]), b[0, 2]))
    return body(m, hulls, max_tris, say, bad, log)


def body(m, hulls, max_tris, say, bad, log):
    """The skin closed, one body, within its triangles; the collision skin on it."""
    say('mesh', m.is_watertight and m.body_count == 1 and len(m.faces) <= max_tris, '%d tris, watertight %s, %d body' % (len(m.faces), m.is_watertight, m.body_count))
    if hulls:
        P = trimesh.sample.sample_surface(m, 4000, seed=2)[0]; d = trimesh.proximity.closest_point(hulls[0], P)[1]; say('collision', (d < 0.02).mean() >= 0.98, '%d tris, off by %.1f cm at 98 %%' % (len(hulls[0].faces), 100 * np.quantile(d, 0.98)))
    elif hulls is not None: say('collision', False, 'none')
    log('ALL PASS' if not bad else 'FAILED: ' + ', '.join(bad)); return bad


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('glb'); ap.add_argument('rec'); ap.add_argument('--max-tris', type=int, default=30000); a = ap.parse_args()
    sys.exit(1 if check(*load(a.glb), json.load(open(a.rec)), a.max_tris) else 0)


if __name__ == '__main__': main()
