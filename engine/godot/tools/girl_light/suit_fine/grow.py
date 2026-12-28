"""Folds grown on a flat chart of her cloth. A padded cloth is longer than the thread it is sewn to, so it buckles (Swift-Hohenberg):
narrow and strong at the stitches; farther out the folds join, widen and end. Nothing is placed by hand."""
import numpy as np
from scipy.fft import rfft2, irfft2, fftfreq, rfftfreq
from scipy.ndimage import gaussian_filter

def soft(shape, s, seed):
    """soft uneven clouds, spread 1; s = size down and round, mm; closed round the limb"""
    x = gaussian_filter(np.random.default_rng(seed).normal(size=shape), s, mode=("nearest", "wrap"))
    return x / x.std()

def grow(eps, wl, ay, ax, seed, T=34.0, dt=0.25):
    """eps: how much too long the cloth is; wl: mm from fold to fold; ay, ax: how much a fold hates to change down and round. Rows go down, columns round (closed), 1 mm each."""
    pad = 24; W = eps.shape[1]; ends = ((pad, pad), (0, 0))
    e = np.pad(eps, ends, constant_values=-1.0); w, A, B = (np.pad(q, ends, mode="edge") for q in (wl, ay, ax))
    k2 = (2 * np.pi / w) ** 2; kc = float(np.median(k2[e > 0])) if (e > 0).any() else float(np.median(k2))
    K = 2 * np.pi * fftfreq(e.shape[0])[:, None]; Q = 2 * np.pi * rfftfreq(W)[None]; L = K ** 2 + Q ** 2; a0, b0 = A.max(), B.max(); C = 0.6
    stiff = (L - kc) ** 2 / kc ** 2 + a0 * K ** 2 / kc + b0 * Q ** 2 / kc
    h = gaussian_filter(np.random.default_rng(seed).normal(size=e.shape), 2, mode=("nearest", "wrap")) * 0.2
    dyy = lambda q: np.roll(q, 1, 0) + np.roll(q, -1, 0) - 2 * q
    dxx = lambda q: np.roll(q, 1, 1) + np.roll(q, -1, 1) - 2 * q
    for _ in range(int(T / dt)):
        N = (e + C) * h - h ** 3 - (2 * (k2 - kc) * (dyy(h) + dxx(h)) + (k2 ** 2 - kc ** 2) * h) / kc ** 2 - (a0 - A) * dyy(h) / kc - (b0 - B) * dxx(h) / kc
        h = np.clip(irfft2((rfft2(h) + dt * rfft2(N)) / (1 + dt * (stiff + C)), s=h.shape), -3, 3)
    return h[pad:-pad]
