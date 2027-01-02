"""One linked mouth (mouth_system.py): python -m unittest tests.test_mouth_system   (about a minute). The parts come one after another as measured, nothing passes through anything, a few shapes hold the whole range."""
import glob, os, unittest

import numpy as np

from creature_maker import ao_style, mouth_system as M, pose as po, shape as SH
from creature_maker.cage import build_cage, openings_of
from creature_maker.chart import Chart
from creature_maker.form import Form
from creature_maker.mesh import SKIN_TAGS as M_SKIN
from creature_maker.record import adapt

HERE = os.path.join(os.path.dirname(__file__), '..', 'records')
LIPS_CROSS = 19      # MEASURED 29 Dec 2026, the clownfish's folds over its corner; five of six fish have 0 to 4. Before the lips rested on each other: up to 246
AT_CORNER = dict(platax_teira=28)      # MEASURED 2 Jan 2027: a batfish's short deep mouth folds over its corner in a few more places (26, all behind the corner); its lip through the skin above it was 110
DEEP_CROSS = 16      # ... folds at the gullet, out of sight
FISH = tuple(os.environ['MOUTH_FISH'].split(',')) if os.environ.get('MOUTH_FISH') else ('lutjanus_kasmira', 'caranx_melampygus', 'abudefduf_vaigiensis', 'thalassoma_lunare', 'amphiprion_ocellaris', 'acanthurus_triostegus', 'platax_teira', 'rhinecanthus_aculeatus')


def mouth(name):
    p = os.path.join(HERE, name + '.json'); lk = ao_style.profile('nemo'); rec = adapt(p, ao_style.record_style(lk, None, SH.of(p))); ao_style.apply_record(rec, lk); form = Form(rec); B = build_cage(form, Chart(form), rec)
    C = dict(faces=[list(map(int, f)) for f in B.mesh.faces], ftag=B.mesh.ftag, rolls=B.rolls(), junctions=B.junctions(), commissures=B.commissures, openings=openings_of(B, rec, form), plate_rows=B.plates.rows, bones=rec['bones'], xend=form.XEND)
    return M.Mouth(C, np.array(B.V), rec)


def bite(dt=.01, end=4.0, a=1.0):
    t = np.arange(0, end, dt); g, _ = M.gains(); X = M.run(a * M.jaw_cmd(t), dt); return t, {k: np.clip(v * g[k], 0, 1.05) for k, v in X.items()}


class Chain(unittest.TestCase):
    def test_the_parts_come_as_filmed(self):
        t, X = bite()
        for k, want in M.PEAK.items(): self.assertAlmostEqual(t[X[k].argmax()], want, delta=.06, msg=k)
        i = np.where((t > 1) & (X['jaw'] < .2))[0][0]; self.assertGreater(X['lips'][i], .7)      # (the lips are still out when the mouth is all but shut)


class Heads(unittest.TestCase):
    def test_every_fish(self):
        for f in FISH:
            with self.subTest(f):
                m = mouth(f); s = M.shapes(m); tri = po.triangles(m.C['faces']); rest = po.self_intersections(m.V, tri)[0]; Z = M.takes(12, 77)
                go = np.tensordot(M.terms(Z) @ s['table'], s['D'], 1); e = np.linalg.norm(go - np.array([m.pose(dict(zip(M.PARTS, z))) - m.V for z in Z]), axis=2) / m.head
                self.assertLess(np.percentile(e, 99), .006); self.assertLess(e.max(), .02)      # shares of the head's length
                t, X = bite(); wide = {}
                for u in (.4, .7, 1.0, 1.3, 1.6, 2.0, 2.6):
                    z = [[X[p][int(u / .01)] for p in M.PARTS]]; P = m.V + np.tensordot((M.terms(z) @ s['table'])[0], s['D'], 1); wide[u] = P
                    n, pr = po.self_intersections(P, tri); front = sum(m.V[tri[a]].mean(0)[0] < .13 for a, b in pr)
                    self.assertLessEqual(front, AT_CORNER.get(f, LIPS_CROSS), f'{f} at {u}: lips and jaw'); self.assertLessEqual(n - front, max(rest, DEEP_CROSS), f'{f} at {u}: the throat')
                K = np.array(sorted({tuple(sorted(p)) for f_, t_ in zip(m.C['faces'], m.C['ftag']) if t_ in ('body', 'cap', 'mouth') for p in zip(f_, (*f_[1:], f_[0])) if m.V[list(p), 0].mean() < m.J[0]})); long = lambda Q: np.linalg.norm(Q[K[:, 0]] - Q[K[:, 1]], axis=1); ok = long(m.V) > .0004
                self.assertLess((long(wide[2.0])[ok] / long(m.V)[ok]).max(), 3.8, f'{f}: no strip of skin is drawn out while the mouth shuts')      # (snapper 7.9, trevally 5.8 before 30 Dec: a pale patch under the mouth's corner; now 3.2 and 2.8)
                r = m.row; q = wide[1.0][r]; self.assertLess(2 * np.abs(q[m.jr, 2]) / np.linalg.norm(q[m.n // 2, :2] - q[0, :2]), 3.4)      # a funnel, no letter box (a clownfish's is the widest)
                self.assertGreater(np.abs(wide[1.6][:, 2] * m.ws).max(), np.abs(m.V[:, 2] * m.ws).max() * 1.02)      # the cheeks widen
                e = m.rec['eye']; rr = e.get('r', .03); skin = np.unique([v for f_, t_ in zip(m.C['faces'], m.C['ftag']) if t_ in ('body', 'cap', 'mouth', 'eye') for v in f_])
                a = skin[(np.linalg.norm(m.V[skin, :2] - [e['x'], e['y']], axis=1) < 2 * rr) & (np.abs(m.V[skin, 2]) > .01) & (m.V[skin, 1] < e['y'])]; ml = np.array(m.L['ML']); a = a[m.V[a, 1] - np.interp(m.V[a, 0], ml[:, 0], ml[:, 1]) > (M.BONE[0] + M.BONE[1]) * m.ml]      # (what lies nearer the jaw bone than that is its own skin and the strip that gives: the moon wrasse's small eye sits right over it)
                if len(a) <= 20:      # (a big eye right over a steep jaw, a sweeper's: there is no such skin between them; then the eye's lower rim must lie in the strip that gives)
                    self.assertLess(e['y'] - rr - np.interp(e['x'] - .5 * rr, ml[:, 0], ml[:, 1]), 2 * (M.BONE[0] + M.BONE[1]) * m.ml, f'{f}: no skin found under the eye')
                else:
                    S = set(a.tolist()); E = np.array(sorted({tuple(sorted(p)) for f_ in m.C['faces'] for p in zip(f_, (*f_[1:], f_[0])) if p[0] in S and p[1] in S})); was, now = (np.linalg.norm(Q[E[:, 0], :2] - Q[E[:, 1], :2], axis=1) for Q in (m.V, wide[1.0])); ok = was > .002
                    self.assertLess(np.percentile(now[ok] / was[ok], 95), 1.16, f'{f}: the skin over the bone under the eye hardly stretches')      # (left free: snapper 1.24, trevally 1.33, moon wrasse 1.38, and the snapper's stripe grew twice as wide; held: 1.08, 1.11, 1.13. How far it goes says nothing: that grows with the jaw's own way)
                self.assertEqual(float(np.abs(M.terms(np.zeros(6)) @ s['table']).max()), 0.0)      # shut = as built


class Lead(unittest.TestCase):
    """a lower jaw longer than the upper one (record mouth.lead; 2 Jan 2027, the bigeye trevally): drawn out from its joint, and only it"""
    def test_the_lower_jaw_alone_stands_ahead(self):
        m = mouth('caranx_melampygus'); m.rec['mouth'].pop('lead', None); O = m.C['openings']; r, jr = np.array(O['mouth_rows'][0]), O['jr']; self.assertEqual(float(np.abs(po.jaw_lead(m.C, m.V, m.rec)).max()), 0.0)      # (nobody asked: nothing moves)
        m.rec['mouth']['lead'] = .007; D = po.jaw_lead(m.C, m.V, m.rec); d = D[:, 0]; self.assertGreaterEqual(d.min(), -.0071); self.assertLess(d.min(), -.005); self.assertLessEqual(d.max(), 0); self.assertGreaterEqual(D[:, 1].min(), 0); self.assertEqual(float(np.abs(D[:, 2]).max()), 0.0)
        rim = d[r[m.n // 2]] if m.V[r[m.n // 2], 1] < m.V[r[0], 1] else d[r[0]]; self.assertLess(rim, -.001); self.assertGreater(rim, -.004)      # (the lip's own edge stays behind what lies under it: all of the lead there stood out as a sharp shelf)
        up = (m.V[:, 1] > m.V[r, 1].max() + .002) & (m.V[:, 0] < m.V[r[jr], 0]); self.assertEqual(float(np.abs(d[up]).max()), 0.0)
        self.assertEqual(float(np.abs(d[m.V[:, 0] > m.J[0]]).max()), 0.0)
        F = [f for f, t in zip(m.C['faces'], m.C['ftag']) if t in M_SKIN and np.abs(D[f]).max() > 1e-5]; way = lambda V: np.array([np.cross(V[f[2]] - V[f[0]], V[f[-1]] - V[f[1]]) if len(f) > 3 else np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]]) for f in F])
        turn = lambda Q: ((way(m.V) * way(m.V + Q)).sum(1) / np.linalg.norm(way(m.V), axis=1) / np.linalg.norm(way(m.V + Q), axis=1)).min(); self.assertGreater(len(F), 150); self.assertGreater(turn(D), .8); self.assertLess(turn(3 * D), .5, 'planted: three times as far')      # no skin turns over, the lips' own among it (asked of each face: the skin in front of x .1 was looked for, and on a fish whose lips reach further back there was none of it, 2 Jan)
        ml = np.array(sorted(m.rec['mouth']['line'])); lo = r[(d[r] < -.0003) & (m.V[r, 0] > ml[0, 0] + .1 * (ml[-1, 0] - ml[0, 0]))]; off = lambda P: P[:, 1] - np.interp(P[:, 0], ml[:, 0], ml[:, 1]); a, b = (np.abs(off((m.V + q)[lo]) - off(m.V[lo])).max() for q in (D, D * [1, 0, 0])); self.assertLess(a, .0003); self.assertGreater(b, 2 * a, 'planted: pushed level it opens')      # the lower lip slides along the upper one's edge, no slit opens


class Twins(unittest.TestCase):
    """two lips that lie on each other: every point of the file goes with its own (29 Dec: some went with the other lip, slits and loose sheets beside a biting mouth)"""
    def test_a_point_goes_with_the_skin_it_hangs_on(self):
        g = np.stack(np.meshgrid(np.linspace(0, .08, 33), np.linspace(0, .04, 17), indexing='ij'), -1).reshape(-1, 2); f = np.array([(a, a + 1, a + 17) for a in range(32 * 17) if a % 17 < 16] + [(a + 1, a + 18, a + 17) for a in range(32 * 17) if a % 17 < 16])
        up, lo = np.c_[g, np.full(len(g), .0003)], np.c_[g, np.zeros(len(g))]; P0 = np.r_[up, lo]; probe = np.r_[np.tile([0, .01, 0], (len(g), 1)), np.tile([0, -.05, 0], (len(g), 1))]; rng = np.random.default_rng(3)
        v = np.r_[up, lo] + np.where(rng.random((len(P0), 1)) < .41, rng.normal(0, .0006, P0.shape), 0); F = np.r_[f, f + len(g)]      # (as in a finished snapper: 41 % of the points lie a little beside the maker's)
        k, w = M._twins(v, F, np.zeros(len(v)), P0, probe); self.assertLess(np.abs((probe[k] * w[:, :, None]).sum(1) - probe).max(), .002)
        from scipy.spatial import cKDTree
        self.assertGreater((np.abs(probe[cKDTree(P0).query(v)[1]] - probe).max(1) > .02).sum(), 30, 'planted: by nearness alone many go with the wrong lip')


class Under(unittest.TestCase):
    def test_what_lies_under_a_gill_cover_goes_with_the_cover_over_it(self):
        """a torn grey patch at the lower edge of the snapper's gill cover: cover and body each took their own share of the throat's drop (29 Dec)"""
        nx, xs = 11, np.linspace(0, .2, 11); V, F, T, rows, flaps, wc = [], [], [], [], [], []
        def sheet(ys, z, tag, share, own=None):      # a grid of points at x, y; `own`: a first row that is there already
            r = [own] if own is not None else []; 
            for y in ys: r.append(list(range(len(V), len(V) + nx))); V.extend((x, y, z) for x in xs); wc.extend([share] * nx)
            for a, b in zip(r, r[1:]):
                for j in range(nx - 1): F.append([a[j], a[j + 1], b[j + 1], b[j]]); T.append(tag)
            return r
        for side in (1, -1):
            cov = sheet(np.linspace(0, .1, 11), .05 * side, 'body', 1.); bod = sheet(np.linspace(.006, -.12, 15), .0495 * side, 'body', 0.); edge = [cov[0][nx - 1]] + cov[0][nx - 2:0:-1] + [bod[0][0]] + bod[0][1:nx - 1]
            wall = sheet([.02], .0498 * side, 'x', 0.)[0]; inner = sheet([.02], .0496 * side, 'x', 0.)[0]; deep = [wall[nx - 1]] + wall[nx - 2:0:-1] + [inner[0]] + inner[1:nx - 1]; n = len(edge)
            for j in range(n): F.append([edge[j], edge[(j + 1) % n], deep[(j + 1) % n], deep[j]]); T.append('gill')
            rows.append([edge, deep]); flaps.append(cov[0][1:nx - 1])
        V = np.array(V, float); wc = np.array(wc); m = type('Mouth', (), dict(C=dict(openings=dict(gill_rows=rows, gill_flaps=flaps)), V=V, wc=wc))(); go = M.under(m, dict(V=V, S=np.eye(len(V)), faces=F, tags=T))
        held = np.zeros((1,) + V.shape); held[0, :, 1] = np.where(wc > .5, -.03, -.01); D = held.copy(); D[0, wc > .5, 2] += .01 * np.sign(V[wc > .5, 2]); E = go(D, held)[0]
        mid = np.abs(V[:, 0] - .13) < .055; end = (V[:, 0] < .015) & (V[:, 1] > -.001) & (V[:, 1] < .007) & (wc < .5) & (np.abs(np.abs(V[:, 2]) - .0495) < 1e-6); lip = mid & (wc < .5) & (np.abs(np.abs(V[:, 2]) - .0495) < 1e-6) & (V[:, 1] > -.001); far = (wc < .5) & (V[:, 1] < -.06); wall = mid & (np.abs(np.abs(V[:, 2]) - .0498) < 1e-6)
        self.assertGreater(lip.sum(), 5); self.assertTrue(np.allclose(E[lip], [0, -.03, 0], atol=1e-3), E[lip][:3]); self.assertTrue(np.allclose(E[far], [0, -.01, 0]))      # ... the body's lip drops with the cover, but does not swing out with it
        z_ = E[wall, 2] * np.sign(V[wall, 2]); self.assertTrue((z_ > .003).all() and (z_ < .0099).all() and np.allclose(E[wall, 1], -.03, atol=2e-3), z_)                                                               # ... the pocket's outer wall does, a little less far (M.SLACK), so that it never comes out through the cover
        body = [f for f, t in zip(F, T) if t == 'body' and wc[f].max() < .5 and mid[f].all()]; self.assertLess(max(np.ptp(E[f, 1]) for f in body), .009)                                    # ... and it runs out evenly over the skin beside the slit
        self.assertTrue(end.any() and (np.abs(E[end, 1] + .01) < .004).all(), E[end])      # ... and at the slit's upper end each skin keeps its own step, so it runs out to a point (all it left there else was a blunt notch)
        self.assertTrue(np.array_equal(D[0, wc < .5][:, 2], np.zeros((wc < .5).sum())))      # (what it is given stays as it was)


if __name__ == '__main__': unittest.main()
