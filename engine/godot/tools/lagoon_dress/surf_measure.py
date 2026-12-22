"""surf_measure.py: lagoon rock/coral surface pass checks at the key camera (shot 09, 960x540) against key frame v7c.
Regions are fixed boxes inside each piece in BOTH frames (Godot dress placement matches v7c within 5 px, Fable r12).
Per region: mean L*, chroma C*, hue (a*, b*), form band (DoG sigma 2-8 px on L*, ~4-15 cm at the arch), fine band (DoG 0.7-2 px).
Usage (lagoon surfaces thread, 11 Dec): python3 tools/lagoon_dress/surf_measure.py <frame.png> [--ref v7c.png] [--before before.png] [--json out.json]
  --selftest: planted faults on <frame> (per-pixel noise +-20 in the regions = R10 noise; x0.8 value = a material that moves the grade)
  must both FAIL against <frame> itself as before/ref; exit 0 when both are caught."""
import sys, json, argparse
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

REGIONS = {   # name: (x0, y0, x1, y1, kind). arch_right stops at y 180: below it the seagrass blades alias (fine band) in every frame (11 Dec)
    "arch_left":  (150, 80, 520, 230, "rock"),
    "arch_right": (740, 110, 840, 180, "rock"),
    "patch_rock": (250, 315, 325, 345, "rock"),
    "brain":      (15, 325, 115, 385, "coral"),
    "boulder":    (315, 222, 395, 262, "coral"),
    "table":      (350, 285, 500, 312, "coral"),
}

def lab(path, a=None):
    if a is None: a = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0
    lin = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = lin @ M.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)

def measure(path):
    L = lab(path) if isinstance(path, str) else path; l = L[..., 0]
    form = gaussian_filter(l, 2) - gaussian_filter(l, 8)
    fine = gaussian_filter(l, 0.7) - gaussian_filter(l, 2)
    gy, gx = np.gradient(form)
    out = {}
    for n, (x0, y0, x1, y1, k) in REGIONS.items():
        s = np.s_[y0:y1, x0:x1]
        a, b = L[s][..., 1].mean(), L[s][..., 2].mean()
        out[n] = dict(kind=k, L=round(l[s].mean(), 2), C=round(float(np.hypot(a, b)), 2), a=round(a, 2), b=round(b, 2),
                      form=round(float(form[s].std()), 3), fine=round(float(fine[s].std()), 3),
                      aniso=round(float(((gx[s]**2).sum() - (gy[s]**2).sum()) / ((gx[s]**2).sum() + (gy[s]**2).sum() + 1e-9)), 3))
    return out

def verdict(m, r, b):
    ok = True
    for n in m:
        if r and not (0.7 <= m[n]["form"] / max(r[n]["form"], 1e-6) <= 1.4 and m[n]["fine"] / max(r[n]["fine"], 1e-6) <= 1.3): ok = False
        if b and abs(m[n]["L"] - b[n]["L"]) > 5.0: ok = False
    return ok

def selftest(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0
    base = measure(lab(None, a)); rng = np.random.default_rng(1); caught = 0
    noisy = a.copy()
    for (x0, y0, x1, y1, k) in REGIONS.values():
        noisy[y0:y1, x0:x1] = np.clip(noisy[y0:y1, x0:x1] + rng.uniform(-20, 20, noisy[y0:y1, x0:x1].shape[:2])[..., None] / 255.0, 0, 1)
    for name, img in (("noise", noisy), ("value x0.8", a * 0.8)):
        hit = not verdict(measure(lab(None, img)), base, base); caught += hit
        print("SELFTEST planted %s %s" % (name, "caught" if hit else "NOT CAUGHT"))
    print("SELFTEST", "PASS" if caught == 2 else "FAIL"); return caught == 2

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("frame"); ap.add_argument("--ref"); ap.add_argument("--before"); ap.add_argument("--json")
    ap.add_argument("--selftest", action="store_true")
    o = ap.parse_args()
    if o.selftest: sys.exit(0 if selftest(o.frame) else 1)
    m = measure(o.frame); r = measure(o.ref) if o.ref else None; b = measure(o.before) if o.before else None
    res = {"frame": m, "ref": r, "before": b, "checks": {}}
    print("%-11s %6s %6s %6s %7s %7s | %s" % ("region", "L", "C", "dLbef", "form/v7", "fine/v7", "pass"))
    allp = True
    for n in m:
        f = m[n]; c = {}
        if r: c["form"] = f["form"] / max(r[n]["form"], 1e-6); c["fine"] = f["fine"] / max(r[n]["fine"], 1e-6)
        if b: c["dL"] = f["L"] - b[n]["L"]
        ok = (not r or (0.7 <= c["form"] <= 1.4 and c["fine"] <= 1.3)) and (not b or abs(c["dL"]) <= 5.0)
        allp &= ok; res["checks"][n] = dict(c, ok=bool(ok))
        print("%-11s %6.1f %6.1f %6s %7s %7s | %s" % (n, f["L"], f["C"], "%.1f" % c["dL"] if b else "-",
              "%.2f" % c["form"] if r else "-", "%.2f" % c["fine"] if r else "-", "PASS" if ok else "FAIL"))
    print("ALL", "PASS" if allp else "FAIL")
    if o.json: json.dump(res, open(o.json, "w"), indent=1)
    sys.exit(0 if allp else 1)
