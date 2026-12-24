#!/usr/bin/env python3
"""Wave ripples 0.1.0 (lagoon floor thread, 23 Dec 2026): low, rounded sand ripples as real height, for ground the eye sees from 1 to 8 m.

Why height and not a normal map (plans/sand/r2d/FABLE_METHOD.md): under water the sun stands high, so a painted relief changes the light by 2 to 3 %
and fades out within 3 m; what still reads at a low angle is a crest that hides the trough behind it, and that needs geometry.

Grown, not drawn: sand under a swell gathers into crests across the swell, every crest takes sand from its neighbours until they stand one wave
length apart, and where two trains meet a crest forks or ends. That is an anisotropic Swift-Hohenberg field: noise, one preferred length, one weakly
preferred direction, and saturation. Forks and ends come out of the growth; rows of sines have none and read as stripes.

  grow(seed, wave, cells, per_wave, turn)  -> periodic tile, -1..1, crests rounded and narrower than the troughs (as wave ripples are; crisp: how much narrower)
  Ripples(seed, wave, height, swell)(x, y) -> metres, with the swell's slow turns, calm patches where the ripples are washed out, and the mean kept at 0
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

VERSION = '0.1.0'


def grow(seed=1, waves=24, per_wave=12, aniso=0.18, steps=350, dt=0.25, r=0.35, crisp=0.75):
    """tile of waves x waves wave lengths; the crests stand across +x"""
    n = waves * per_wave; rng = np.random.default_rng(seed)
    k = np.fft.fftfreq(n, 1.0 / per_wave); kx, ky = np.meshgrid(k, k)      # in units of the preferred wave number
    k2 = kx ** 2 + ky ** 2
    lin = r - (1.0 - k2) ** 2 - aniso * ky ** 2                          # growth rate: one length, and across the swell first
    den = 1.0 / (1.0 - dt * np.minimum(lin, 0.35)); u = rng.normal(0, 0.05, (n, n))
    keep = (k2 < (0.4 * per_wave) ** 2)
    for _ in range(steps):
        u = np.real(np.fft.ifft2((np.fft.fft2(u - dt * (u ** 3)) * keep) * den))
    u /= np.percentile(np.abs(u), 98); u = np.clip(u, -1.15, 1.15)
    v = np.exp(crisp * u); v = gaussian_filter(v, 0.05 * per_wave * min(1., .75 / crisp), mode='wrap')   # narrower crests, wide troughs, no edge on top
    lo, hi = np.percentile(v, [1, 99]); return 2.0 * (v - lo) / (hi - lo) - 1.0


def _noise(seed, n=128, blur=4.0):
    f = gaussian_filter(np.random.default_rng(seed).normal(size=(n, n)), blur, mode='wrap'); return f / f.std()


class Ripples:
    def __init__(self, seed=1, wave=0.46, height=0.036, swell=(0.5, 0.86), bend=0.35, calm=0.65, waves=24, aniso=0.18, crisp=0.75):
        self.t = grow(seed, waves, aniso=aniso, crisp=crisp); self.pw = self.t.shape[0] / waves; self.w = wave; self.h = height
        d = np.asarray(swell, float); self.d = d / np.linalg.norm(d); self.bend = bend; self.calm = calm
        self.nx, self.ny, self.na = _noise(seed + 11), _noise(seed + 12), _noise(seed + 13)
        self.mean = float(self.t.mean())

    def _n(self, f, x, y, m):      # slow field, one blob about m metres
        s = 8.0 / m; return map_coordinates(f, [y * s, x * s], order=3, mode='grid-wrap')

    def __call__(self, x, y):
        x, y = np.asarray(x, float), np.asarray(y, float)
        bx = x + self.bend * self._n(self.nx, x, y, 3.0); by = y + self.bend * self._n(self.ny, x, y, 3.0)
        u = bx * self.d[0] + by * self.d[1]; v = -bx * self.d[1] + by * self.d[0]
        s = self.pw / self.w; t = map_coordinates(self.t, [v * s, u * s], order=3, mode='grid-wrap') - self.mean
        a = self._n(self.na, x, y, 2.2); a = 1.0 - self.calm * 0.5 * (1.0 + np.tanh(1.3 * a))
        return 0.5 * self.h * a * t


def shell_share(rip, x, y, h, facing, most, loose=.16):
    """Share of the ground that coarse broken shell covers: the swell rolls it off the crests and it stays in the hollows, a little more on the side the swell
    comes from, and nothing where the water is too still to ripple. h: the ripples as laid, a grid (its cells matter only for the smoothing); facing: the
    ground's normal along the swell; loose: the least share anywhere (single pieces on plain sand: up close they read as litter)."""
    t = np.clip(h / (.5 * rip.h), -1, 1); s = np.sqrt(gaussian_filter((h / rip.h) ** 2, 6)); rough = np.clip(s / .3, 0, 1)
    low = np.clip((.35 - t) / .9 - 1.2 * facing, 0, 1); low = low * low * (3 - 2 * low)
    patch = .5 + .5 * np.tanh(1.1 * (rip._n(rip.na, x + 3, y, .9) + .5 * rip._n(rip.nx, x, y, .28)))
    return np.maximum(most * low * rough * (.55 + .45 * patch), loose * (1 + .375 * patch))


SHELL = np.array([.85, .75, .59]) ** 2.2      # broken shell, stained: linear, dry


if __name__ == '__main__':
    import sys
    from PIL import Image
    R = Ripples(); g = np.arange(0, 8, 0.02); X, Y = np.meshgrid(g, g); H = R(X, -Y)
    gy, gx = np.gradient(H, 0.02); sl = np.hypot(gx, gy)
    print('height p1..p99 %.3f m, slope p50 %.0f p95 %.0f p99 %.0f deg' % (np.subtract(*np.percentile(H, [99, 1])), *np.degrees(np.arctan(np.percentile(sl, [50, 95, 99])))))
    f = np.abs(np.fft.fft2(H - H.mean())) ** 2; ac = np.real(np.fft.ifft2(f)); ac /= ac[0, 0]; c = ac[:200, :200].copy(); c[:12, :12] = 0
    print('second peak of the pattern against itself %.2f (rows of sines: 1)' % c.max())
    sh = 1.0 - (gx * -0.41 / 0.83 + gy * 0.37 / 0.83) * 1.0
    Image.fromarray(np.clip(sh * 150, 0, 255).astype('uint8')).save(sys.argv[1] if len(sys.argv) > 1 else '/tmp/gs/ripples.png')
