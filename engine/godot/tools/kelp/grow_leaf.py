#!/usr/bin/env python3
"""Kelp leaves, grown (thread "Grow a forest of kelp", 29 Dec 2026; Gary 12:58Z: "It has to match quality of the best assets").
Four leaves side by side in one picture, look/kelp_leaf.png (1024 x 1024; across a leaf 256, foot at row 0, tip at the last row).
 R, G  which way its skin leans (across, along; .5 = flat)
 B     how thick it is there: an even sheet with soft patches, a little thicker down its middle. NOT its ridges: a wrinkle is the sheet buckled, as thick as everywhere; drawn as a thick bar it lets less light through and the leaf looks like wood
 A     where there is leaf: its edge with the teeth (.5 = the edge)
The ridges are not drawn. They fold as they do on the living leaf: a skin that grows faster than what holds it buckles at one width (Swift and Hohenberg's equation); the pull along the leaf is strong
at its foot, so they start there as long folds, and lets go toward the middle, where they wander, fork and break up.
  python3 tools/kelp/grow_leaf.py [preview.png]"""
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter, zoom
from PIL import Image
W, H, N = 256, 1024, 4                       # a leaf in the picture; stands for .24 x 1.25 m
DX, DY = 240.0 / W, 1250.0 / H               # mm a texel
FOLD = [11.0, 9.5, 12.5, 10.5]              # mm from ridge to ridge
def folds(seed, lam):
    r = np.random.default_rng(seed); w, h = W // 2 * 2, H // 2; dx, dy = 480.0 / w, DY * 2       # a sheet twice as wide as the leaf, so its edges know nothing of the sheet's
    kx = np.fft.fftfreq(w, dx) * lam; ky = np.fft.fftfreq(h, dy)[:, None] * lam; k2 = kx**2 + ky**2; L = -(1 - k2)**2; v = (np.arange(h) / h)[:, None]
    hold = 0.07 + 0.9 * np.exp(-(v / 0.09)**2) + 0.10 * np.clip((v - .85) / .15, 0, 1); soft = gaussian_filter(r.standard_normal((h, w)), 22, mode="wrap"); hold = hold * (1 + 1.2 * soft / soft.std() * .5).clip(.15, 3)
    u = 0.2 * r.standard_normal((h, w)); dt = 0.35
    for i in range(260):
        f = np.fft.fft2(u); pull = -hold * np.real(np.fft.ifft2(np.minimum(ky**2, 1.2) * f)) * 1.1
        n = 0.42 * u + pull - u**3 + 0.18 * u * u; u = np.real(np.fft.ifft2((f + dt * np.fft.fft2(n)) / (1 - dt * L))); u = np.clip(u, -3, 3)
    return zoom(u[:, w // 4: w // 4 + w // 2], (2, 2), order=3)
def leaf(i):
    r = np.random.default_rng(90 + i); u = folds(7 + i, FOLD[i]); u /= np.percentile(abs(u), 90); x = (np.arange(W) + .5) / W * 2 - 1; y = (np.arange(H) + .5) * DY; v = y / 1250.0; X, V = np.meshgrid(x, v)
    ridge = 1 / (1 + np.exp(-2.6 * (u + 0.15)))                                    # broad round ridges, narrow grooves
    calm = np.clip((1 - abs(X)) / .16, 0, 1) ** .7; calm *= 0.35 + 0.65 * np.clip(V / .05, 0, 1); beads = gaussian_filter(r.standard_normal((H, W)), (5.0, 4.5)); beads = np.clip(0.60 + 0.55 * beads / beads.std(), 0.05, 1.3) * np.clip(V / .22, 0, 1) + (1 - np.clip(V / .22, 0, 1))      # a ridge is not one height all along: it breaks into short hills
    height = gaussian_filter(np.clip(0.42 + (ridge - 0.42) * calm * beads, 0, 1), 1.3)
    mm = 2.3 * height + 2.2 * gaussian_filter(u, 14) * calm                        # the ridges, and the slow swell under them
    gy, gx = np.gradient(mm, DY, DX)
    # the edge: teeth that lean toward the tip, each where the last one left room; the tip worn by the water
    A = np.zeros((H, W))
    for s in (0, 1):
        edge = np.full(H, 0.905); at = 60.0
        while at < 1215: size = r.uniform(.45, .7); d = y - at; long_ = 15.0 * size; edge = np.maximum(edge, .905 + .085 * size * np.clip(1 + d / long_, 0, 1) ** 1.8 * (d <= 0) + 0 * d); edge = np.maximum(edge, np.where(d > 0, .905 + .085 * size * np.clip(1 - d / 4.0, 0, 1), .905)); at += r.uniform(17, 26)
        side = X if s else -X; A = np.where(side > 0, (gaussian_filter(edge, .8)[:, None] - side) * W / 2, A)
    worn = gaussian_filter(r.standard_normal(W), 16, mode="nearest"); worn /= abs(worn).max(); tip = [2.0, 26.0, 8.0, 44.0][i]; A = np.minimum(A, (1250.0 - tip * (1 + worn)[None, :] - y[:, None]) / DY)
    q = np.zeros((H, W, 4)); q[..., 0] = .5 + .5 * np.clip(-gx * .8, -1, 1); q[..., 1] = .5 + .5 * np.clip(-gy * .8, -1, 1); patch = gaussian_filter(r.standard_normal((H, W)), (34, 20)); q[..., 2] = np.clip(.5 + .16 * patch / patch.std() + .16 * (1 - X**2) - .10, 0, 1); q[..., 3] = np.clip(.5 + A / 12.0, 0, 1)
    # what lies in it, look/kelp_leaf_in.png: R how high the skin stands (its folds are shaded, from the other side the hills are the folds), G pigment: cells and fibres that drink light, drawn out along the leaf,
    # B crust: colonies of moss animals that settle and spread outward until they meet, a lace of small cells; most on the older half
    fib = gaussian_filter(r.standard_normal((H, W)), (2.5, 1.6)); dots = gaussian_filter(r.standard_normal((H, W)), (1.5, 1.2)); w_ = np.zeros((H, W, 4)); w_[..., 0] = height; w_[..., 1] = np.clip(.5 + .08 * fib / fib.std() + .20 * np.clip(dots / dots.std() - .6, 0, 2), 0, 1)
    age = np.full((H, W), 9.0); yy, xx = np.mgrid[0:H, 0:W]; wob = gaussian_filter(r.standard_normal((H, W)), 7); wob /= wob.std()
    for c_ in range(11): cy, cx, size = r.uniform(.25, .97) * H, r.uniform(.05, .95) * W, r.uniform(5, 15); age = np.minimum(age, np.hypot((yy - cy) * DY, (xx - cx) * DX) / size + .16 * wob)
    cells = np.cos(xx * DX * 2.4 + (yy % 2)) * np.cos(yy * DY * 1.9); w_[..., 2] = np.clip((1 - age) * 6, 0, 1) * np.clip(.72 + .28 * cells + .2 * np.clip(age, 0, 1), 0, 1); w_[..., 3] = 1
    return np.concatenate([q, w_], 2)
from concurrent.futures import ProcessPoolExecutor as Pool
out = np.concatenate(list(Pool(N).map(leaf, range(N))), 1); inside = (out[..., 4:] * 255 + .5).astype(np.uint8); out = out[..., :4]; im = (out * 255 + .5).astype(np.uint8); here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../look/kelp_leaf.png"); Image.fromarray(im, "RGBA").save(here); Image.fromarray(inside[..., :3], "RGB").save(here.replace("kelp_leaf", "kelp_leaf_in")); print("leaf picture", im.shape, os.path.getsize(here) // 1024, "KB")
if len(sys.argv) > 1:
    nx, ny = (out[..., 0] - .5) * 2.5, (out[..., 1] - .5) * 2.5; l = np.clip((nx * -.5 + ny * -.4 + .75) / np.sqrt(1 + nx**2 + ny**2), 0, 1); c = (np.array([.55, .42, .08]) * (.35 + .8 * l * (0.6 + .5 * out[..., 2]))[..., None]) ; a = (out[..., 3] > .5)[..., None]; Image.fromarray((np.clip(np.where(a, c, .85), 0, 1) ** .6 * 255).astype(np.uint8)).save(sys.argv[1])
