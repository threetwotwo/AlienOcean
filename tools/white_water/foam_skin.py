"""Foam's skin 0.1.0 (29 Dec 2026). Gary on film 3: "See if you can make the foam layer more foamy/add more thickness".
White water is a heap of air: puffs with smaller puffs growing on them, as a cauliflower's head is built, and it reads as
thick because its creases see less sky than its tops. So the skin is grown that way: from puffs of 80 cm down to beads of
1.5 cm, each sits on what lies there already. Then every spot is asked how much sky it sees (24 directions).
One tile, L metres, repeats without a seam.  R height (0..1 of TOP m), G sky seen, B A slope along x, y (-2..2).
Use: python foam_skin.py out.png [preview.png]"""
import sys, numpy as np
from PIL import Image
N, L, TOP = 512, 5.0, 0.62
rng = np.random.default_rng(11); H = np.zeros((N, N)); m = L / N
r = 0.80
while r > 0.014:
    share = 1.15 if r > 0.1 else 0.8
    n = int(share * L * L / (np.pi * r * r)); k = int(np.ceil(r / m)) + 1; o = np.arange(-k, k + 1)
    for q in range(n):
        x, y = rng.random(2) * N; ix, iy = int(x), int(y); rr = r * rng.uniform(0.75, 1.3)
        X, Y = np.meshgrid((o + ix - x) * m, (o + iy - y) * m); d2 = X * X + Y * Y; s = np.ix_((o + iy) % N, (o + ix) % N)
        flat = 0.62 if r > 0.2 else 0.8      # great puffs are flatter than balls
        cap = np.where(d2 < rr * rr, H[iy, ix] - 0.45 * flat * rr + flat * np.sqrt(np.maximum(rr * rr - d2, 0)), -1.0)
        H[s] = np.maximum(H[s], cap)
    r *= 0.62
lo, hi = np.percentile(H, [0.5, 99.8]); print("height m", lo, hi, "mean", H.mean()); H = np.clip((H - lo) / (hi - lo), 0, 1) * TOP
sky = np.zeros_like(H); D = 24
for a in range(D):
    t = np.zeros_like(H); c, s = np.cos(a * 2 * np.pi / D), np.sin(a * 2 * np.pi / D)
    for j in range(12):
        w = 0.035 * 1.42 ** j      # (closer than 3.5 cm nothing shades: thin dark cracks made it crumpled paper)
        if w > 1.2: break
        t = np.maximum(t, (np.roll(H, (-int(round(s * w / m)), -int(round(c * w / m))), (0, 1)) - H) / w)
    sky += 1.0 / (1.0 + t * t) / D      # cosine weighted: 1 - sin2 of the horizon
def soft(a, s):
    f = np.exp(-2 * (np.pi * s) ** 2 * (np.fft.fftfreq(N)[:, None] ** 2 + np.fft.fftfreq(N)[None] ** 2)); return np.fft.ifft2(np.fft.fft2(a) * f).real
S = 0.35 * H + 0.65 * soft(H, 2.5)      # light sees the puffs' round backs, not each bead's edge
gx = (np.roll(S, -1, 1) - np.roll(S, 1, 1)) / (2 * m); gy = (np.roll(S, -1, 0) - np.roll(S, 1, 0)) / (2 * m)
im = np.stack([H / TOP, sky, np.clip(gx, -2, 2) / 4 + 0.5, np.clip(gy, -2, 2) / 4 + 0.5], -1); print("mean height", (H / TOP).mean(), "sky", sky.mean(), sky.min(), "slope", np.sqrt((gx**2 + gy**2).mean()))
Image.fromarray((im * 255 + 0.5).astype(np.uint8), "RGBA").save(sys.argv[1])
if len(sys.argv) > 2:
    n = 1 / np.sqrt(1 + gx**2 + gy**2); v = sky * (0.6 + 0.4 * n * (1 + 0.5 * (-gx * 0.6 - gy * 0.5))); Image.fromarray((np.clip(np.tile(v, (1, 2)), 0, 1) * 255).astype(np.uint8)).save(sys.argv[2])
