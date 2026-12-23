#!/usr/bin/env python3
"""Look checks that read the rendered image (test audit, 28 Nov 2026). Each check turns a fault Gary caught by eye into a number.

All checks compare renders of the SAME moment (fixed-fps runs are deterministic: reruns differ by at most 2/255).

  ref     approved-look lock (Gary: approved looks change only after a before/after; 28 Nov: "check pixel by pixel").
          Each rendered frame against the approved frame of the same view and moment, 16 px blocks at half size.
          LC1: no block's mean delta E over --de-max (3). A deliberate look change re-approves with --update and says so in
          its PR with the before/after. Catches the 28 Nov waterline ghost (the refraction before #186) by 15-19 delta E.
  contrast  fish camouflage (Gary 28 Nov: the trevally school read as sand/water from above).
          Runs: fish shown / fish hidden (shadows kept) / fish flat magenta (the mask), from tools/school_film.gd scene "above".
          LC2: the fish outline's colour contrast with the water around it, median >= --edge-min (15.4 delta E since 23 Dec,
          see contrast()). Re-calibrated
          29 Nov on that day's coat (16.0, worst frame 15.0) and a coat without its back (11.1, worst 10.4); first set
          28 Nov at 11 (coat 12.4, fault 9.6). A floor, not a target. --fault plants fish 60 % dissolved into the water.
  flash   frame-to-frame flashes (horizon line + flashes, 28 Nov): within one burst of consecutive frames of a still view,
          no 32x32 block may spike in mean luminance by more than --flash-max (0..1) against the mean of the frames either side
          (smooth motion cancels; a one-frame pop does not). --fault plants a 0.3 spike.
          LC3, run on any burst folder.

  coherence  scene coherence rows of plans/look/COHERENCE.md (LC4, 12 Dec 2026, Gary: "10/10 = coherence"). Reads the aligned
          frames of tools/coherence_shots.gd (<view>.png, <view>_mask.png, <view>_depth.png) and a target frame (v7c):
          C1 one light: each body's own shading depth (shadow/lit luminance inside one distance band) within 0.5x-2x of the bodies' median;
             the light tint angle vs the sand is reported for the critic (caustics make it noisy, not gated).
          C2 one palette: share of each class's pixels farther than --pal-de (12 dE) from the target frame's palette <= --pal-max (5 %).
          C3 one value plan: key view L* p2/p50/p98 within --val-tol (5) of the target's; the view's focal class owns the
             strongest outline contrast.
          C4 one detail density: fine detail (|Laplacian| of L*) per solid class (rock, coral, sand, girl, shell) at equal distance: within --det-max (1.5x).
          C5px clean pixels: pixel-scale energy (|L* - 3x3 blur|) per class <= --pix-max (1.5) x the target frame's (at 960x540).
          C7 one medium: contrast to the water falls with distance at the same rate for every class (slope within --med-tol, 0.10
             of e-folding per metre... reported as ratio to the pooled slope, pass 0.5..2.0 until calibrated).
          Planted fault: tools/coherence_shots.gd AO_COH_FAULT=warmrock (rocks unshaded warm, no water) must FAIL.

Usage:
  look_check.py ref     <new_dir> <ref_dir> [--de-max 3] [--save-map DIR] [--update [--only REGEX]]
  look_check.py contrast <shown> <hidden> <mask> [--edge-min 15.4] [--fault]
  look_check.py flash   <burst_dir> [--flash-max 0.15] [--fault]
  look_check.py coherence <shots_dir> <target.png> [--views key,gate,...] [--json out.json]
Prints PASS/FAIL lines and a JSON line; exit 0 = pass.
"""
import argparse, glob, json, os, re, sys
import numpy as np
from PIL import Image


def load(p):
    return np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255.0


def srgb_to_lab(rgb):
    a = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], np.float32)
    xyz = a @ m.T / np.array([0.95047, 1.0, 1.08883], np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16.0 / 116.0)
    L = 116.0 * f[..., 1] - 16.0
    return np.stack([L, 500.0 * (f[..., 0] - f[..., 1]), 200.0 * (f[..., 1] - f[..., 2])], -1)


def delta_e(a, b):
    return np.linalg.norm(srgb_to_lab(a) - srgb_to_lab(b), axis=-1)


def grow(mask, r):
    """Binary dilation by a square of half-size r (separable max filter, numpy only)."""
    m = mask.astype(np.uint8)
    for axis in (0, 1):
        out = m.copy()
        for k in range(1, r + 1):
            out = np.maximum(out, np.roll(m, k, axis))
            out = np.maximum(out, np.roll(m, -k, axis))
        m = out
    return m.astype(bool)


def frames(d):
    """{view: [paths in burst order]} for waterline_shots output (wl_<view>_<k>.png)."""
    v = {}
    for p in sorted(glob.glob(os.path.join(d, "wl_*_*.png"))):
        m = re.match(r"wl_(.+)_(\d+)\.png$", os.path.basename(p))
        if m: v.setdefault(m.group(1), []).append((int(m.group(2)), p))
    return {k: [p for _, p in sorted(x)] for k, x in v.items()}


def ref(a):
    """Approved-look lock: each PNG in new_dir against the same-named approved frame in ref_dir, at half size, in 16 px blocks.
    A block whose mean delta E is over --de-max changed the look. Reruns of the same build differ by < 0.1; the refraction
    before PR #186 (doubled, smeared body under the surface) differs by 15-19 in 23-24 blocks of the low view."""
    import shutil
    names = sorted(os.path.basename(p) for p in glob.glob(os.path.join(a.ref_dir, "*.png")))
    if a.update:
        os.makedirs(a.ref_dir, exist_ok=True)
        for p in sorted(glob.glob(os.path.join(a.new_dir, "*.png"))):
            if not a.only or re.search(a.only, os.path.basename(p)): shutil.copyfile(p, os.path.join(a.ref_dir, os.path.basename(p)))
        print("REFS updated from %s" % a.new_dir); return True, []
    if not names: print("FAIL LC1: no approved frames in %s" % a.ref_dir); return False, []
    ok = True; rows = []
    for n in names:
        q = os.path.join(a.new_dir, n)
        if not os.path.exists(q): print("FAIL LC1 %s: not rendered" % n); ok = False; continue
        def half(p):
            im = Image.open(p).convert("RGB"); return np.asarray(im.resize((im.width // 2, im.height // 2), Image.BILINEAR)).astype(np.float32) / 255.0
        x, r = half(q), half(os.path.join(a.ref_dir, n))
        if x.shape != r.shape: print("FAIL LC1 %s: size %s against approved %s" % (n, x.shape, r.shape)); ok = False; continue
        de = delta_e(x, r); h, w = (de.shape[0] // 16) * 16, (de.shape[1] // 16) * 16
        blk = de[:h, :w].reshape(h // 16, 16, w // 16, 16).mean(axis=(1, 3))
        bad = int((blk > a.de_max).sum()); p = bad == 0; ok = ok and p
        rows.append({"frame": n, "max_block_dE": round(float(blk.max()), 2), "changed_blocks": bad, "blocks": int(blk.size)})
        print("%s LC1 approved look, %s: worst 16 px block delta E %.2f (limit %.1f), %d of %d blocks changed" % ("PASS" if p else "FAIL", n, blk.max(), a.de_max, bad, blk.size))
        if a.save_map and not p:
            heat = np.kron(np.clip(blk / (4 * a.de_max), 0, 1), np.ones((16, 16)))
            vis = 0.5 * x[:h, :w] + 0.5 * np.stack([heat, np.zeros_like(heat), np.zeros_like(heat)], -1)
            Image.fromarray((np.clip(vis, 0, 1) * 255).astype(np.uint8)).save(os.path.join(a.save_map, "changed_" + n))
    return ok, rows


def _box(x, r):
    """Sum over a (2r+1) square window (cumulative sums, numpy only)."""
    pad = ((r + 1, r), (r + 1, r)) + ((0, 0),) * (x.ndim - 2)
    c = np.cumsum(np.cumsum(np.pad(x, pad), 0), 1)
    return c[2 * r + 1:, 2 * r + 1:] - c[:-2 * r - 1, 2 * r + 1:] - c[2 * r + 1:, :-2 * r - 1] + c[:-2 * r - 1, :-2 * r - 1]


FADE = 0.6      # LC2's planted fault: this share of every fish is the water behind it


def contrast(a):
    """LC2 gates on the OUTLINE: camouflage is the fish's edge vanishing into what is around it. At each outline pixel, the mean
    Lab colour of the fish side of a 9 px window against the mean of the water side; median over the outline and frames.
    Calibrated 28 Nov on the school from above with the real lagoon assets: today's coat median 12.4 (worst frame 11.6); the planted
    fault (the maker's one-colour sand coat, before PR #189) 9.6 (worst 9.2); limit 11 between them. (Without the assets: 11.0 vs
    8.8.) Interior delta E (fish vs the same pixel without fish) is reported.
    Re-calibrated 29 Nov (cloud, lagoon assets, main d1652d4): the exported coat now carries its own measured back, specks and mirror
    belly (grown marks #247, fin colours #256, head regions #260), so both runs rose: coat 16.0 (worst frame 15.0), fault 11.1 (worst 10.4, over the old limit 11). Limit 13.5,
    midway. A flat coat in the water model's sand albedo (countershade, silver and texture off) read 14.4, so a one-colour coat is
    not camouflage by itself under this light; the fault stays the coat without the game's painted back.
    22 Dec 2026: the style A coat paints its own back, so SCHOOL_NO_BACK draws the same picture as the game's (24.7 both) and is no fault any
    more. The fault is now the camouflage itself (--fault): every fish FADE of the way dissolved into what is behind it, whatever its coat.
    22 Dec, later (PR 455, the lagoon in the light of the locked garden picture): the sun and the blue water set the fish off far more, 31.3 (worst frame
    28.2), so a fish 60 % dissolved still had 13.8 (worst 13.3) and slipped over the old limit 13.5. Limit 22.5, midway again: stricter, never looser.
    23 Dec (PR 518, things under water drawn where their light reaches an eye in the air): the marker fish were still drawn at their straight place, beside the fish they stand
    for (4.1); tools/school_film.gd now bends them the same way. Seen truly, the school is flatter (water makes things look raised and squeezed) and stands over turquoise sand
    in place of yellow green, nearer to its blue backs: outline 21.8 (worst frame 20.8), interior 30.8; 60 % dissolved 9.0 (worst 8.5). Limit 15.4, midway as each time before."""
    shown, hidden, mask = (sorted(glob.glob(os.path.join(d, "f_*.png"))) for d in (a.shown, a.hidden, a.mask))
    n = min(len(shown), len(hidden), len(mask))
    if n == 0: print("FAIL LC2: no frames"); return False, []
    edges = []; des = []; px = 0
    for k in range(0, n, max(1, n // a.samples)):
        hid = load(hidden[k])
        # the flat magenta fish are seen through the water (tinted, bent by the same deterministic sea as the shown run), so
        # the mask is where the magenta run's Lab a* rises over the fish-hidden run's
        fish = (srgb_to_lab(load(mask[k]))[..., 1] - srgb_to_lab(hid)[..., 1]) > a.mask_da
        if fish.sum() < 20: continue
        img = load(shown[k])
        if a.fault: img = img + FADE * (hid - img)
        lab = srgb_to_lab(img); fi = fish.astype(np.float32); r = 4
        nin, nout = _box(fi, r), _box(1.0 - fi, r)
        sin, sout = _box(lab * fi[..., None], r), _box(lab * (1.0 - fi)[..., None], r)
        e = (nin > 5) & (nout > 5)
        edges.append(float(np.median(np.linalg.norm(sin[e] / nin[e][:, None] - sout[e] / nout[e][:, None], axis=1))))
        des.append(delta_e(img, hid)[fish]); px += int(fish.sum())
    if not edges: print("FAIL LC2: no fish in the mask frames"); return False, []
    edge = float(np.median(edges)); de = np.concatenate(des); med = float(np.median(de))
    ok = edge >= a.edge_min
    print("%s LC2 fish vs background: outline contrast %.1f delta E (min %.1f; worst frame %.1f), interior delta E %.1f, %d px" % (
        "PASS" if ok else "FAIL", edge, a.edge_min, min(edges), med, px))
    return ok, [{"outline_dE": round(edge, 2), "outline_dE_min_frame": round(min(edges), 2), "interior_dE": round(med, 2), "fish_px": px}]


def flash(a):
    """A flash = a block that spikes and comes back: its luminance at frame i against the mean of frames i-1 and i+1.
    Smooth motion (waves, caustics drifting) cancels in that second difference; a one-frame pop does not."""
    v = frames(a.burst_dir); ok = True; rows = []
    for view, ps in sorted(v.items()):
        if len(ps) < 3: continue
        lum = []
        for p in ps:
            im = load(p); y = im @ np.array([0.2126, 0.7152, 0.0722], np.float32)
            h, w = (y.shape[0] // 32) * 32, (y.shape[1] // 32) * 32
            lum.append(y[:h, :w].reshape(h // 32, 32, w // 32, 32).mean(axis=(1, 3)))
        if a.fault:      # planted: one block 0.3 brighter in one middle frame (the detector must see it)
            lum[len(lum) // 2] = lum[len(lum) // 2].copy(); lum[len(lum) // 2][lum[0].shape[0] // 2, lum[0].shape[1] // 2] += 0.3
        spike = max(float(np.abs(lum[i] - 0.5 * (lum[i - 1] + lum[i + 1])).max()) for i in range(1, len(lum) - 1))
        p = spike <= a.flash_max; ok = ok and p
        rows.append({"view": view, "max_block_spike": round(spike, 3)})
        print("%s LC3 no flashes, view %s: largest 32 px block spike %.3f against its neighbouring frames (limit %.2f)" % ("PASS" if p else "FAIL", view, spike, a.flash_max))
    if not rows: print("FAIL LC3: no bursts of 3 or more frames"); ok = False
    return ok, rows



# ---- LC4 coherence (plans/look/COHERENCE.md) ----
COH_CLASSES = {"girl": (0, 255, 255), "fish": (255, 0, 255), "shell": (255, 128, 0), "grass": (255, 255, 0), "rock": (0, 255, 0),
               "coral": (0, 0, 255), "sand": (255, 0, 0), "other": (128, 128, 128)}
CORAL_KINDS = {"staghorn": (0, 60, 255), "brain": (0, 120, 255), "table": (0, 180, 255)}   # coherence_shots 0.4.0 coral kinds: counted as coral, C5px reported per kind
COH_SOLID = ("rock", "coral", "sand", "girl", "shell")   # thin classes (grass blades, school edges) are all outline: no C4 ratio
COH_FOCUS = {"girl": "girl", "key": "coral", "gate": "rock", "wide": "coral", "school": "fish"}
DEPTH_M = 64.0
C5_CLASS_TARGET = {"grass": 2.98}   # class pixel energy in the target frame / its frame mean (see C5 below)


def _kmeans(x, k, it=25, seed=0):
    rng = np.random.default_rng(seed); c = x[rng.choice(len(x), k, replace=False)].copy()
    for _ in range(it):
        lab = ((x[:, None, :] - c[None]) ** 2).sum(-1).argmin(1)
        for j in range(k):
            if (lab == j).any(): c[j] = x[lab == j].mean(0)
    return c


def _erode(m, r):
    return ~grow(~m, r)


def coh_view(d, view, tgt_lab, pal, a):
    img = load(os.path.join(d, view + ".png")); lab = srgb_to_lab(img)
    msk = np.asarray(Image.open(os.path.join(d, view + "_mask.png")).convert("RGB")).astype(int)
    dep = np.asarray(Image.open(os.path.join(d, view + "_depth.png")).convert("L")).astype(np.float32) / 255.0 * DEPTH_M
    masks = {k: (np.abs(msk - np.array(c)).sum(-1) < 30) for k, c in COH_CLASSES.items()}
    kinds = {k: (np.abs(msk - np.array(c)).sum(-1) < 30) for k, c in CORAL_KINDS.items()}
    for km in kinds.values(): masks["coral"] = masks["coral"] | km
    water = np.abs(msk).sum(-1) < 30
    n = msk.shape[0] * msk.shape[1]
    present = {k: m for k, m in masks.items() if m.sum() >= max(150, 0.003 * n)}
    L = lab[..., 0]; res = {"view": view, "area": {k: round(float(m.sum()) / n, 3) for k, m in present.items()}}
    # C1 one light: the light's own tint, read albedo-free as the per-channel ratio shadow side / lit side (linear RGB) of each
    # class; every class under one sun and one water shows the same ratio colour. Angle between ratio chromaticities vs sand's.
    lin = np.where(img <= 0.04045, img / 12.92, ((img + 0.055) / 1.055) ** 2.4)
    def light_ratio(m):
        # read inside one distance band at a time, so the water's veil (which grows with distance) is not taken for shading
        e = _erode(m, 1); e = e if e.sum() > 80 else m
        rs = []; ws = []
        for lo, hi in [(0, 2), (2, 4), (4, 8), (8, 16), (16, 64)]:
            b = e & (dep >= lo) & (dep < hi)
            if b.sum() < 200: continue
            v = lin[b]; l = L[b]
            sh = v[l <= np.percentile(l, 20)].mean(0); lt = v[l >= np.percentile(l, 80)].mean(0)
            rs.append(sh / np.maximum(lt, 1e-4)); ws.append(b.sum())
        if not rs:
            v = lin[e]; l = L[e]
            rs = [v[l <= np.percentile(l, 20)].mean(0) / np.maximum(v[l >= np.percentile(l, 80)].mean(0), 1e-4)]; ws = [1]
        r = np.average(np.array(rs), axis=0, weights=np.array(ws, float))
        return r / max(r.sum(), 1e-6), float(r.mean())
    def ang(u, w):
        g = np.ones(3) / 3.0; a1 = u - g; a2 = w - g
        n1 = np.linalg.norm(a1); n2 = np.linalg.norm(a2)
        if n1 < 0.01 or n2 < 0.01: return 0.0, float(n1)
        return float(np.degrees(np.arccos(np.clip(np.dot(a1, a2) / (n1 * n2), -1, 1)))), float(n1)
    c1 = {}
    refk = "sand" if "sand" in present else (max(present, key=lambda k: present[k].sum()) if present else None)
    if refk:
        rr, _ = light_ratio(present[refk])
        info = {k: light_ratio(m) for k, m in present.items()}
        BODY = ("rock", "coral", "fish", "girl", "shell")
        def wmed(vals):   # area-weighted median of (shade, area) pairs
            if not vals: return None
            vals = sorted(vals); w = np.cumsum([a for _, a in vals]); return float(vals[int(np.searchsorted(w, w[-1] / 2.0))][0])
        for k, (rk, shade) in info.items():
            d_, mag = ang(rk, rr)
            # shade = shadow/lit inside one distance band: how deep this class's own shading goes. Every body under one sun and
            # one water shades alike; an unlit or self-lit part (flat override, emissive stand-in) sits far above the others.
            # Reference = the OTHER bodies' area-weighted median (0.2.0, 12 Dec: with only rock, coral and the girl in frame, a
            # faulty rock moved a plain median itself and coral was named instead; 4.8 test thread found it).
            med = wmed([(info[j][1], float(present[j].sum())) for j in info if j in BODY and j != k])
            ok = True if (med is None or k not in BODY + ("grass",)) else bool(med / 2.0 <= shade <= med * 2.0)
            c1[k] = {"shade": round(shade, 2), "bodies_median": None if med is None else round(med, 2),
                     "tint_angle_vs_sand": round(d_, 1), "pass": ok}
    res["C1"] = c1
    # C2 palette
    c2 = {}
    for k, m in present.items():
        px = lab[m][:: max(1, int(m.sum() // 4000))]
        dmin = np.sqrt(((px[:, None, :] - pal[None]) ** 2).sum(-1)).min(1)
        out = float((dmin > a.pal_de).mean()); c2[k] = {"out": round(out, 3), "pass": bool(out <= a.pal_max)}
    res["C2"] = c2
    # C3 value plan
    p = np.percentile(L, [2, 50, 98]); tp = np.percentile(tgt_lab[..., 0], [2, 50, 98])
    edge = {}
    for k, m in present.items():
        ring = grow(m, 2) & ~m; inner = m & ~_erode(m, 2)
        if ring.sum() > 20 and inner.sum() > 20: edge[k] = round(float(abs(np.median(L[inner]) - np.median(L[ring]))), 1)
    focus = COH_FOCUS.get(view)
    top = max(edge, key=edge.get) if edge else None
    res["C3"] = {"L": [round(float(x)) for x in p], "target": [round(float(x)) for x in tp], "outline_contrast": edge, "focus": focus,
                 "strongest": top, "band_pass": bool(np.all(np.abs(p - tp) <= a.val_tol)) if view == "key" else None,
                 "focus_pass": (top == focus) if focus in edge else None}
    # C4 detail per class per distance bin
    lap = np.zeros_like(L); lap[1:-1, 1:-1] = np.abs(4 * L[1:-1, 1:-1] - L[:-2, 1:-1] - L[2:, 1:-1] - L[1:-1, :-2] - L[1:-1, 2:])
    bins = [(0.5, 2), (2, 4), (4, 8), (8, 16), (16, 40)]; c4 = {}; worst = (1.0, None)
    for lo, hi in bins:
        row = {}
        for k, m in present.items():
            mm = _erode(m, 2) & (dep >= lo) & (dep < hi)
            if mm.sum() >= 150: row[k] = float(lap[mm].mean())
        if len(row) >= 2:
            c4["%g-%gm" % (lo, hi)] = {k: round(v, 2) for k, v in row.items()}
            ks = [k for k in row if k != focus and k in COH_SOLID]
            vals = [row[k] for k in ks]
            if len(vals) >= 2 and min(vals) > 0:
                r = max(vals) / min(vals)
                if r > worst[0]: worst = (r, "%s/%s @%g-%gm" % (max(ks, key=row.get), min(ks, key=row.get), lo, hi))
    res["C4"] = {"bins": c4, "worst_ratio": round(worst[0], 2), "worst": worst[1], "pass": bool(worst[0] <= a.det_max)}
    # C7 medium: contrast to the water colour vs distance, per class
    wcol = np.median(lab[water & (dep >= DEPTH_M - 1)], 0) if (water & (dep >= DEPTH_M - 1)).sum() > 50 else None
    if wcol is None:   # no open water in view: the farthest 5 % of geometry stands in for it
        far = dep >= np.percentile(dep[~water], 95) if (~water).sum() else None
        wcol = np.median(lab[far], 0) if far is not None and far.sum() else lab.reshape(-1, 3).mean(0)
    de = np.linalg.norm(lab - wcol, axis=-1)
    slopes = {}; allx = []; ally = []
    for k, m in present.items():
        xs = []; ys = []
        for lo, hi in [(1, 2), (2, 4), (4, 8), (8, 16), (16, 32)]:
            mm = m & (dep >= lo) & (dep < hi)
            if mm.sum() >= 150: xs.append(float(np.median(dep[mm]))); ys.append(float(np.log(max(np.median(de[mm]), 0.5))))
        if len(xs) >= 2:
            sl = float(np.polyfit(xs, ys, 1)[0]); slopes[k] = sl; allx += xs; ally += ys
    pooled = float(np.polyfit(allx, ally, 1)[0]) if len(allx) >= 3 else None
    c7 = {}
    for k, sl in slopes.items():
        ratio = sl / pooled if pooled and abs(pooled) > 1e-4 else None
        c7[k] = {"slope_per_m": round(sl, 3), "ratio": None if ratio is None else round(ratio, 2),
                 "pass": None if ratio is None else bool(0.5 <= ratio <= 2.0)}
    # C5 clean pixels (Gary 12 Dec: "pixelation"): pixel-scale energy = |L - 3x3 box blur of L| per class; aliasing,
    # sub-pixel grass blades, unfiltered caustics and ripples show here. Pass: each class <= --pix-max x the target frame's.
    box = L.copy(); box[1:-1, 1:-1] = sum(L[1 + dy:L.shape[0] - 1 + dy, 1 + dx:L.shape[1] - 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9.0
    pe = np.abs(L - box)
    # Thin classes are all outline, so their pixel energy is compared with the same material in the target, not the frame mean:
    # v7c's own seagrass measures 2.98x v7c's frame mean (12 Dec 21:50Z, colour-selected grass in the right third), so grass's
    # target is 2.98 x the frame target (x_target is still reported against the frame mean).
    c5 = {}
    for k, m in present.items():
        e = _erode(m, 1)
        if e.sum() >= 150:
            v = float(pe[e].mean()); tk = a._tgt_pix * C5_CLASS_TARGET.get(k, 1.0)
            c5[k] = {"pixel_energy": round(v, 2), "x_target": round(v / a._tgt_pix, 2), "x_class_target": round(v / tk, 2), "pass": bool(v <= a.pix_max * tk)}
    for k, m in kinds.items():   # per coral kind, report only (not in the pass list): same frame target as coral
        e = _erode(m, 1)
        if e.sum() >= 150:
            v = float(pe[e].mean()); c5["coral_" + k] = {"pixel_energy": round(v, 2), "x_target": round(v / a._tgt_pix, 2), "report_only": True, "pass": bool(v <= a.pix_max * a._tgt_pix)}
    wpix = water & (dep < DEPTH_M - 1) | water
    if water.sum() >= 150:
        v = float(pe[_erode(water, 1)].mean()); c5["water"] = {"pixel_energy": round(v, 2), "x_target": round(v / a._tgt_pix, 2), "pass": bool(v <= a.pix_max * a._tgt_pix)}
    res["C5_pixels"] = c5
    res["C7"] = {"pooled_slope_per_m": None if pooled is None else round(pooled, 3), "classes": c7}
    return res


def coherence(a):
    tgt = load(a.target); tgt_lab = srgb_to_lab(tgt)
    small = srgb_to_lab(np.asarray(Image.open(a.target).convert("RGB").resize((160, 90))).astype(np.float32) / 255.0).reshape(-1, 3)
    pal = _kmeans(small, 32)
    tl = srgb_to_lab(np.asarray(Image.open(a.target).convert("RGB").resize((960, 540), Image.LANCZOS)).astype(np.float32) / 255.0)[..., 0]
    tb = tl.copy(); tb[1:-1, 1:-1] = sum(tl[1 + dy:tl.shape[0] - 1 + dy, 1 + dx:tl.shape[1] - 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9.0
    a._tgt_pix = float(np.abs(tl - tb).mean())
    views = a.views.split(",") if a.views else sorted({os.path.basename(p)[:-4] for p in glob.glob(os.path.join(a.shots_dir, "*.png"))
                                                        if not p.endswith(("_mask.png", "_depth.png"))})
    out = []; ok = True
    for v in views:
        r = coh_view(a.shots_dir, v, tgt_lab, pal, a); out.append(r)
        fails = []
        for ck in ("C1", "C2"):
            for k, x in r[ck].items():
                if not x["pass"]: fails.append("%s %s" % (ck, k))
        if r["C3"]["band_pass"] is False: fails.append("C3 value band %s vs %s" % (r["C3"]["L"], r["C3"]["target"]))
        if r["C3"]["focus_pass"] is False: fails.append("C3 focus %s, strongest %s" % (r["C3"]["focus"], r["C3"]["strongest"]))
        for k, x in r.get("C5_pixels", {}).items():
            if not x["pass"] and not x.get("report_only"): fails.append("C5px %s x%s" % (k, x.get("x_class_target", x["x_target"])))
        if not r["C4"]["pass"]: fails.append("C4 %sx %s" % (r["C4"]["worst_ratio"], r["C4"]["worst"]))
        for k, x in r["C7"]["classes"].items():
            if x["pass"] is False: fails.append("C7 %s x%s" % (k, x["ratio"]))
        r["fails"] = fails
        print(("PASS" if not fails else "FAIL") + " LC4 %s: %s" % (v, "; ".join(fails) if fails else "all measured rows in band"))
        ok = ok and not fails
    if a.json:
        with open(a.json, "w") as f: json.dump(out, f, indent=1)
    print(json.dumps({"lc4": [{"view": r["view"], "fails": len(r["fails"])} for r in out]}))
    return ok, out

def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("ref"); g.add_argument("new_dir"); g.add_argument("ref_dir")
    g.add_argument("--de-max", type=float, default=3.0); g.add_argument("--save-map", default="")
    g.add_argument("--update", action="store_true"); g.add_argument("--only", default="")
    c = sp.add_parser("contrast"); [c.add_argument(x) for x in ("shown", "hidden", "mask")]
    c.add_argument("--edge-min", type=float, default=15.4)
    c.add_argument("--samples", type=int, default=12); c.add_argument("--mask-da", type=float, default=12.0); c.add_argument("--fault", action="store_true")
    f = sp.add_parser("flash"); f.add_argument("burst_dir"); f.add_argument("--flash-max", type=float, default=0.15)   # calibrated 28 Nov: sun glints on the water from above spike 0.09
    f.add_argument("--fault", action="store_true")
    h = sp.add_parser("coherence"); h.add_argument("shots_dir"); h.add_argument("target")
    h.add_argument("--views", default=""); h.add_argument("--json", default="")
    h.add_argument("--hue-max", type=float, default=12.0); h.add_argument("--pal-de", type=float, default=12.0)
    h.add_argument("--pal-max", type=float, default=0.05); h.add_argument("--val-tol", type=float, default=5.0)
    h.add_argument("--det-max", type=float, default=1.5); h.add_argument("--pix-max", type=float, default=1.5)
    a = ap.parse_args()
    ok, rows = {"ref": ref, "contrast": contrast, "flash": flash, "coherence": coherence}[a.cmd](a)
    print("LOOK_CHECK " + json.dumps({"check": a.cmd, "ok": ok, "rows": rows}))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
