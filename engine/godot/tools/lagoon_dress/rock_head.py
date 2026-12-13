"""rock_head.py 0.4.0 (lagoon surfaces thread, 13 Dec 2026; v8 ceiling key frames, plans/look/v8/V8_BRIEF.md + WORLD_RULES.md rule 3).

Grows a NEW lagoon head (v8: N1, H1, H2 microatoll, skyline heads, the three-tier bommie, pinnacles) by the same causes as
rock_bommie.py (World Maker tools/worldmaker/lib/rock_wall.js, PR #313), ported, not rebuilt:
  1. start mass = coral heads stacked on heads (rock_wall R4b spur bodies: "a buttress is a body ... coral heads stacked on heads"):
     a plan radius that narrows with height, swells per stacked head, lobed by fbm; buried `--sink` below the floor;
  2. rock_wall stage 3a, the sea rose in steps: at each stillstand (`--ledges`, heights above the floor) waves and borers cut a level
     notch (roof above, bench below), the cemented band under each notch is hard, the rest of the face retreats by exposure
     (islets loop: every exposed voxel loses rock by openness x weakness) -> the hard benches stand as LEDGES (rule 3: 2-3 ledges
     0.5-0.7 m apart);
  3. rock_wall stage 4 accretion (rock_bommie): up and out, convex first, light falls with depth, patchy recruitment;
     `--cap` = low water: nothing grows past it (a microatoll's flat dead top, brief "heads within 0.15 m of low water");
  4. one smoothing, the 0.5 iso surface, decimated to `--tris`.
Writes <out>.obj (Z up, floor z 0, centred on x y) and <out>.json (record: args, ledge heights measured, bounds, watertight).

Run: bpyenv python3 rock_head.py <out_stem> --height 1.8 --base 1.4 --top 0.7 --ledges 0.6,1.2 [--cap 2.4] [--seed 3]
"""
import sys, os, json, math, argparse, time
import numpy as np
import trimesh
from scipy import ndimage
from skimage import measure
import fast_simplification
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rock_bommie import fbm3, sm, openness

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('out')
    ap.add_argument('--height', type=float, required=True); ap.add_argument('--base', type=float, default=1.4)
    ap.add_argument('--top', type=float, default=0.7); ap.add_argument('--elong', type=float, default=1.0, help='plan x/y stretch')
    ap.add_argument('--heads', type=int, default=3, help='stacked heads (swells) up the column')
    ap.add_argument('--lobe', type=float, default=0.28); ap.add_argument('--cluster', type=int, default=1); ap.add_argument('--swell', type=float, default=0.0); ap.add_argument('--lobef', type=float, default=1.3)
    ap.add_argument('--undercut', type=float, default=0.0, help='r4: borers work the shaded underside of each bench -> overhanging rim')
    ap.add_argument('--waist', default='', help='r4: extra stillstand notch heights with no bench (a waist on a tier)')
    ap.add_argument('--terrace', default='', help='r4: "z,w" one wide shelf at height z (target frame), about w m across'); ap.add_argument('--joints', type=int, default=0, help='r4: vertical joint planes dissolved through the head (arch-scale breakup)'); ap.add_argument('--sink', type=float, default=0.3)
    ap.add_argument('--tilt', type=float, default=0.0, help='r6: each stillstand bench tilted up to this slope (m/m), own direction (block tilt after the notch was cut)')
    ap.add_argument('--bandvar', type=float, default=0.0, help='r6: bench thickness varies round the head by +-this fraction (no even pancakes)')
    ap.add_argument('--ledges', default='', help='stillstand heights above the floor, comma list')
    ap.add_argument('--notch', type=float, default=1.0); ap.add_argument('--notchW', type=float, default=0.12)
    ap.add_argument('--band', type=float, default=0.34); ap.add_argument('--hard', type=float, default=0.2)
    ap.add_argument('--retreat', type=float, default=1.5); ap.add_argument('--dsteps', type=int, default=40); ap.add_argument('--drate', type=float, default=0.15)
    ap.add_argument('--steps', type=int, default=10); ap.add_argument('--rate', type=float, default=0.45)
    ap.add_argument('--water', type=float, default=2.4); ap.add_argument('--cap', type=float, default=0.0, help='low water: growth stops here (0 = off)')
    ap.add_argument('--cell', type=float, default=0.06); ap.add_argument('--smooth', type=float, default=1.6)
    ap.add_argument('--tris', type=int, default=30000); ap.add_argument('--seed', type=int, default=3)
    ap.add_argument('--over', type=float, default=1.22, help='seed height / target: the top weathers down, the mesh is then scaled to --height')
    a = ap.parse_args(); t0 = time.time(); cs = a.cell; H = a.height * a.over
    ext = a.base * max(1, a.elong) * (1 + a.lobe) * (1.5 if a.cluster else 1) + 0.6
    lo = np.array([-ext, -ext, -a.sink - 0.1]); hi = np.array([ext, ext, H + 0.5])
    n = np.ceil((hi - lo) / cs).astype(int)
    X, Y, Z = np.meshgrid(*[lo[d] + (np.arange(n[d]) + 0.5) * cs for d in range(3)], indexing='ij')
    # 1. heads stacked on heads: radius narrows base -> top, swells once per stacked head, angular lobes from fbm on the unit circle;
    #    the stack leans (centre drifts with height: each head grew where the last one's rim caught light) and `--cluster` side heads
    #    stand against the main one (a head is a colony of colonies, never a turned cake)
    def column(cx0, cy0, Hc, b0, t0_, sd):
        dx = 0.22 * b0 * fbm3(Z * 0 + sd, Z * 0, Z, 0.9, a.seed + sd + 1, 2); dy = 0.22 * b0 * fbm3(Z * 0, Z * 0 + sd, Z, 0.9, a.seed + sd + 2, 2)
        Xc, Yc = X - cx0 - dx * np.clip(Z / Hc, 0, 1), Y - cy0 - dy * np.clip(Z / Hc, 0, 1)
        t = np.clip(Z / Hc, 0, 1)
        r = b0 + (t0_ - b0) * t ** 0.85
        r = r * (1 + a.swell * np.cos(2 * math.pi * a.heads * t + 0.6 * fbm3(X * 0, Y * 0, Z, 0.8, a.seed + sd + 5, 1)))
        th = np.arctan2(Yc, Xc); ux, uy = np.cos(th), np.sin(th)
        r = r * (1 + a.lobe * fbm3(ux * a.lobef + 7, uy * a.lobef + 3, Z * 0.9, 1.0, a.seed + sd + 9, 3))
        dome = np.sqrt(np.clip(1 - ((Z - (Hc - 0.45)) / 0.55).clip(0, None) ** 2, 0, 1))   # the top head rounds over the last ~0.5 m
        return sm((r * dome - np.hypot(Xc / a.elong, Yc)) / (2 * cs) + 0.5) * (Z < Hc + 0.05)
    R = column(0.0, 0.0, H, a.base, a.top, 0)
    if a.terrace:   # r4 (reef life v041 rule 4: big colonies need seats): a satellite head planed at an older, lower stillstand (as the
        # microatoll tops are planed at today's low water) fused to one side of the stack -> one wide flat shelf at zt
        zt_, w_ = [float(v) for v in a.terrace.split(',')]; zt_ *= a.over; az_ = np.random.default_rng(a.seed + 400).uniform(0, 2 * math.pi)
        tcx, tcy = (a.base * 0.75 + 0.25 * w_) * math.cos(az_), (a.base * 0.75 + 0.25 * w_) * math.sin(az_)
        main_up = R > 0.5
        sat = column(tcx, tcy, zt_ + 0.5, 0.5 * w_ + 0.1, 0.42 * w_, 17) * (Z < zt_ + 0.02)   # a lobed, leaning head of its own (r4 first try: a plain disc read as a drum)
        tmask = (np.hypot(X - tcx, Y - tcy) < 0.5 * w_ + 0.25)[:, :, 0]
    rng = np.random.default_rng(a.seed)
    for k in range(a.cluster):
        ang = rng.uniform(0, 2 * math.pi); hk = rng.uniform(0.45, 0.75); bk_ = a.base * rng.uniform(0.45, 0.6)
        Lz = [float(v) for v in a.ledges.split(',') if v.strip()]
        if Lz:   # r2 (level tool R3: stray 4th shelves were side-head tops): a side head tops out into a bench, not a shelf of its own
            hk = min(Lz, key=lambda z: abs(z * a.over - H * hk)) * a.over / H - 0.03
        R = np.maximum(R, column(0.75 * a.base * a.elong * math.cos(ang), 0.75 * a.base * math.sin(ang), H * hk, bk_, bk_ * 0.55, 100 + 10 * k))
    cx, cy = np.cos(np.arctan2(Y, X)), np.sin(np.arctan2(Y, X))
    R = R * (Z > lo[2] + cs)   # floor of the grid open (the buried part is cut flat below the sink)
    R = R.astype(np.float32)
    if a.terrace: R = np.maximum(R, sat.astype(np.float32))   # the satellite weathers with the rest (r4 first try added it after the retreat: smooth drum walls)
    # 2. stillstand notches + hard benches + face retreat (rock_wall 3a, scaled: notchW m, band m under each notch)
    L = [float(v) * a.over for v in a.ledges.split(',') if v.strip()]   # first guess in the seed frame; refined below
    if L:
        notch = np.zeros_like(R); hard = np.ones_like(R)
        for k, zn in enumerate(L):
            # r6 (Fable v8 r7c "stacked pancakes"): the head block tilted after each notch was cut (subsidence / toppling of the
            # framework), so each bench is a plane of its own slope and direction, and its cemented band thickens and thins round the head
            rk = np.random.default_rng(a.seed + 500 + k); tk = a.tilt * rk.uniform(0.45, 1.0); phk = rk.uniform(0, 2 * math.pi)
            Zk = Z - tk * (X * math.cos(phk) + Y * math.sin(phk))
            br = np.clip(a.notch * (0.55 + 0.9 * fbm3(cx * 2 + k, cy * 2, Z * 0, 1.0, a.seed + 61 + k, 2)), 0, 1.3 * a.notch)   # notch breaks round the head
            notch += br * np.exp(-((Zk - zn) / a.notchW) ** 2)
            bk = sm(0.5 + 1.5 * fbm3(cx * 1.5, cy * 1.5, Z * 0 + k, 1.0, a.seed + 71 + k, 2))   # bench patchy round the head: runs and stops
            bd = a.band * (0.65 + 0.7 * np.random.default_rng(a.seed + 200 + k).random())   # r4: unequal tier thickness
            if a.bandvar > 0: bd = bd * np.clip(1 + a.bandvar * 2.0 * fbm3(cx * 1.2 + 5, cy * 1.2, Z * 0 + k + 9, 1.0, a.seed + 81 + k, 2), 0.35, 1.0 + a.bandvar)
            inb = (Zk < zn - a.notchW) & (Zk > zn - a.notchW - bd)
            hard = np.where(inb, np.minimum(hard, 1 - (1 - a.hard) * bk), hard)
            if a.undercut > 0:   # r4: the bench's shaded underside is bored back -> the rim overhangs with a dark soffit
                zu = zn - a.notchW - bd - 0.7 * a.notchW
                prof = np.where(Zk > zu, np.exp(-((Zk - zu) / (0.8 * a.notchW)) ** 2), np.exp(-(zu - Zk) / 0.35))   # sharp soffit, long sloping wall below (no floor = no extra shelf)
                notch += a.undercut * br / a.notch * prof * (Zk < zn - a.notchW - bd)
        for k, zw in enumerate([float(v) * a.over for v in a.waist.split(',') if v.strip()]):   # r4: a waist (notch with no bench)
            bw = sm(0.3 + 1.2 * fbm3(cx * 1.2 + 9, cy * 1.2, Z * 0 + k, 1.0, a.seed + 91 + k, 2))
            notch += 2.2 * a.notch * bw * np.exp(-((Z - zw) / (1.4 * a.notchW)) ** 2)
        rj = np.random.default_rng(a.seed + 300)
        for k in range(a.joints):   # r4: vertical joints (rock_wall alcove joint): dissolution along a wobbly plane, foot to top
            az = rj.uniform(0, math.pi); off = rj.uniform(-0.35, 0.35) * a.base
            dj = np.abs(X * math.cos(az) + Y * math.sin(az) - off + 0.12 * fbm3(X, Y, Z, 0.8, a.seed + 310 + k, 2))
            notch += 1.4 * a.notch * np.exp(-(dj / 0.09) ** 2) * sm((Z - 0.2) / 0.3) * sm(0.2 + 1.2 * fbm3(X * 0, Y * 0 + k, Z, 0.7, a.seed + 320 + k, 1))
        Wk = (a.retreat + notch) * hard * (0.4 + 0.6 * sm(Z / 0.25))   # the buried foot retreats less (no flared pool at the floor)
        if a.terrace:   # the planed platform is cemented hardground: its walls retreat at a third of the rate (r4 try 2: it stood as a thin mushroom cap)
            Wk = Wk * np.where((sat > 0.05) & ~main_up, 0.33, 1.0)
        for st in range(a.dsteps):
            op = openness(R); R = np.maximum(0, R - a.drate * op * Wk).astype(np.float32)
    # 3. accretion (rock_bommie stage 3) with the low-water cap
    W = {(0,0,-1): 1.0, (0,0,1): 0.1, (1,0,0): 0.3, (-1,0,0): 0.3, (0,1,0): 0.3, (0,-1,0): 0.3}
    light = np.exp(-(a.water - np.clip(Z, 0, a.water)) / 6.0) * sm(Z / 0.4)
    recruit = sm(0.5 + 1.2 * fbm3(X, Y, Z, 0.9, a.seed + 81, 2))
    capf = (1 - sm((Z - (a.cap * a.over - 0.08)) / 0.12)) if a.cap > 0 else 1.0
    O = R > 0.5; keep = (~O) & np.flip(np.maximum.accumulate(np.flip(O, 2), 2), 2)   # notches/overhangs stay open (rock above)
    for st in range(a.steps):
        op = openness(R); P = np.pad(R, 1); Po = np.pad(op, 1); g = np.zeros_like(R)
        for (dx, dy, dz), w in W.items():
            sl = (slice(1 - dx, P.shape[0] - 1 - dx), slice(1 - dy, P.shape[1] - 1 - dy), slice(1 - dz, P.shape[2] - 1 - dz))
            g += np.where(P[sl] > 0.5, w * Po[sl], 0.0)
        gain = np.where((R < 1) & ~keep, light * recruit * np.minimum(1, g / 0.45) ** 1.5, 0.0)
        R = (np.minimum(1.0, R + a.rate * gain) * capf).astype(np.float32)
    if a.cap > 0: R = R * capf   # the dead top: planed at low water
    if a.terrace:   # plane the shelf: nothing stands above zt over the satellite except the stack itself
        keep_main = np.repeat(main_up.any(axis=2, keepdims=False)[:, :, None], R.shape[2], 2) if False else main_up
        R = np.where(tmask[:, :, None] & (Z > zt_) & ~ndimage.binary_dilation(main_up, iterations=1), np.minimum(R, 1 - sm((Z - zt_) / 0.05)), R).astype(np.float32)
    # 4. smoothing + iso + decimate
    R = ndimage.gaussian_filter(R, a.smooth); R[:, :, 0] = 0
    v, f, _, _ = measure.marching_cubes(R, 0.5, spacing=(cs, cs, cs)); v = v + lo + 0.5 * cs
    ratio = max(0.0, 1 - a.tris / max(1, len(f)))
    v2, f2 = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), ratio)
    m = trimesh.Trimesh(v2, f2, process=True)
    if not m.is_watertight:   # decimation can leave a pinched pair at the planed top: drop degenerate faces, fill
        m.update_faces(m.nondegenerate_faces()); m.merge_vertices(); trimesh.repair.fill_holes(m)
    trimesh.repair.fix_normals(m)
    m.vertices[:, :2] -= m.bounds.mean(0)[:2]
    top = float(m.bounds[1, 2]); k = a.height / top; V = m.vertices.copy(); V[:, 2] = np.where(V[:, 2] > 0, V[:, 2] * k, V[:, 2]); m.vertices = V
    m.export(a.out + '.obj')
    # measured ledges: up-facing area (normal z > 0.8) per 5 cm of height above 0.15 m; a ledge = a peak >= 2x the median band
    fn = m.face_normals; fc = m.triangles_center; ar = m.area_faces; up = (fn[:, 2] > 0.8) & (fc[:, 2] > 0.15) & (fc[:, 2] < m.bounds[1, 2] - 0.2)
    hb = np.arange(0.15, m.bounds[1, 2], 0.05); hist, _ = np.histogram(fc[up, 2], bins=hb, weights=ar[up])
    pk = [round(float(hb[i] + 0.025), 2) for i in range(1, len(hist) - 1) if hist[i] >= hist[i - 1] and hist[i] >= hist[i + 1] and hist[i] > max(0.05, 2 * np.median(hist))]
    # level tool R3 (WORLD_RULES v0.2): a shelf = a run of up-facing 5 cm bands, area >= 0.25 m2 and >= 20 % of the biggest; 2-3 shelves,
    # every gap 0.4-0.85 m (the top itself is not a shelf)
    runs, cur = [], []
    for i, h in enumerate(hist):
        if h > 0.03: cur.append(i)
        elif cur: runs.append(cur); cur = []
    if cur: runs.append(cur)
    sh = [(float(np.average(hb[r_] + 0.025, weights=hist[r_])), float(hist[r_].sum())) for r_ in runs]
    big = max([x[1] for x in sh], default=0); sh = [x for x in sh if x[1] >= 0.25 and x[1] >= 0.2 * big]
    gaps = [round(sh[i + 1][0] - sh[i][0], 2) for i in range(len(sh) - 1)]
    r3 = (2 <= len(sh) <= 3) and all(0.4 <= g <= 0.85 for g in gaps)
    rec = {'tool': 'rock_head.py 0.4.0', 'args': vars(a), 'tris': len(m.faces), 'watertight': bool(m.is_watertight),
           'bounds': m.bounds.round(2).tolist(), 'top_z': round(float(m.bounds[1, 2]), 2), 'ledge_tops_z': pk,
           'ledge_area_m2': [round(float(hist[int(round((z - 0.175) / 0.05))]), 2) for z in pk], 'shelves_z': [round(x[0], 2) for x in sh], 'shelves_m2': [round(x[1], 2) for x in sh], 'shelf_gaps': gaps, 'r3_pass_local': bool(r3), 'z_scale': round(k, 3), 's': round(time.time() - t0, 1)}
    json.dump(rec, open(a.out + '.json', 'w'), indent=1); print(json.dumps({k: rec[k] for k in rec if k != 'args'}))

if __name__ == '__main__':
    main()
