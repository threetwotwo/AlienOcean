#!/usr/bin/env python3
"""Look checks that read the rendered image (test audit, 28 Nov 2026). Each check turns a fault Gary caught by eye into a number.

All checks compare renders of the SAME moment (fixed-fps runs are deterministic: reruns differ by at most 2/255).

  ref     approved-look lock (Gary: approved looks change only after a before/after; 28 Nov: "check pixel by pixel").
          Each rendered frame against the approved frame of the same view and moment, 16 px blocks at half size.
          LC1: no block's mean delta E over --de-max (3). A deliberate look change re-approves with --update and says so in
          its PR with the before/after. Catches the 28 Nov waterline ghost (the refraction before #186) by 15-19 delta E.
  contrast  fish camouflage (Gary 28 Nov: the trevally school read as sand/water from above).
          Runs: fish shown / fish hidden (shadows kept) / fish flat magenta (the mask), from tools/school_film.gd scene "above".
          LC2: the fish outline's colour contrast with the water around it, median >= --edge-min (13.5 delta E). Re-calibrated
          29 Nov on today's coat (16.0, worst frame 15.0) and the planted fault SCHOOL_NO_BACK=1 (11.1, worst 10.4); first set
          28 Nov at 11 (coat 12.4, fault 9.6). A floor, not a target.
  flash   frame-to-frame flashes (horizon line + flashes, 28 Nov): within one burst of consecutive frames of a still view,
          no 32x32 block may spike in mean luminance by more than --flash-max (0..1) against the mean of the frames either side
          (smooth motion cancels; a one-frame pop does not). --fault plants a 0.3 spike.
          LC3, run on any burst folder.

Usage:
  look_check.py ref     <new_dir> <ref_dir> [--de-max 3] [--save-map DIR] [--update [--only REGEX]]
  look_check.py contrast <shown> <hidden> <mask> [--edge-min 13.5]
  look_check.py flash   <burst_dir> [--flash-max 0.15] [--fault]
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


def contrast(a):
    """LC2 gates on the OUTLINE: camouflage is the fish's edge vanishing into what is around it. At each outline pixel, the mean
    Lab colour of the fish side of a 9 px window against the mean of the water side; median over the outline and frames.
    Calibrated 28 Nov on the school from above with the real lagoon assets: today's coat median 12.4 (worst frame 11.6); the planted
    fault (the maker's one-colour sand coat, before PR #189) 9.6 (worst 9.2); limit 11 between them. (Without the assets: 11.0 vs
    8.8.) Interior delta E (fish vs the same pixel without fish) is reported.
    Re-calibrated 29 Nov (cloud, lagoon assets, main d1652d4): the exported coat now carries its own measured back, specks and mirror
    belly (grown marks #247, fin colours #256, head regions #260), so both runs rose: coat 16.0 (worst frame 15.0), fault 11.1 (worst 10.4, over the old limit 11). Limit 13.5,
    midway. A flat coat in the water model's sand albedo (countershade, silver and texture off) read 14.4, so a one-colour coat is
    not camouflage by itself under this light; the fault stays the coat without the game's painted back. STAND-IN NOTE: that painted
    back (creature_school_mesh.gd countershade 0.9) stands in for a one-colour export (#189); once the exported coat's own back
    replaces it (removal: retire the shader countershade, re-approve LC1), shown = no-back and this fault needs a new form."""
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
        lab = srgb_to_lab(load(shown[k])); fi = fish.astype(np.float32); r = 4
        nin, nout = _box(fi, r), _box(1.0 - fi, r)
        sin, sout = _box(lab * fi[..., None], r), _box(lab * (1.0 - fi)[..., None], r)
        e = (nin > 5) & (nout > 5)
        edges.append(float(np.median(np.linalg.norm(sin[e] / nin[e][:, None] - sout[e] / nout[e][:, None], axis=1))))
        des.append(delta_e(load(shown[k]), hid)[fish]); px += int(fish.sum())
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


def main():
    ap = argparse.ArgumentParser()
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("ref"); g.add_argument("new_dir"); g.add_argument("ref_dir")
    g.add_argument("--de-max", type=float, default=3.0); g.add_argument("--save-map", default="")
    g.add_argument("--update", action="store_true"); g.add_argument("--only", default="")
    c = sp.add_parser("contrast"); [c.add_argument(x) for x in ("shown", "hidden", "mask")]
    c.add_argument("--edge-min", type=float, default=13.5)
    c.add_argument("--samples", type=int, default=12); c.add_argument("--mask-da", type=float, default=12.0)
    f = sp.add_parser("flash"); f.add_argument("burst_dir"); f.add_argument("--flash-max", type=float, default=0.15)   # calibrated 28 Nov: sun glints on the water from above spike 0.09
    f.add_argument("--fault", action="store_true")
    a = ap.parse_args()
    ok, rows = {"ref": ref, "contrast": contrast, "flash": flash}[a.cmd](a)
    print("LOOK_CHECK " + json.dumps({"check": a.cmd, "ok": ok, "rows": rows}))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
