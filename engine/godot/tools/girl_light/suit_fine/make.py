"""python make.py OUT      her finer suit (28 Dec 2026): reads today's girl.glb, girl_bind.json and the suit's two sheets from GIRL (assets/girl/light), writes OUT/girl.glb, girl_suit_fine_color.png, girl_suit_fine_relief.png. About a minute; needs numpy, scipy, numba, Pillow."""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, find_objects, gaussian_filter, label
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sheet import *
import legs, boots, top, body
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
forms = {sd: legs.leg(sd) for sd in (-1, 1)}
for sd in (-1, 1): boots.boot(sd)
top.all_(); felt(.05); normals = body.even_normals(); body.build(GIRL + "girl.glb", out + "/girl.glb", forms, normals)
# the slopes are written against the body's evened normals
N = normals[body.NEAR].astype(float); t = M["TANGENT"][:, :3].astype(float); t -= N * (t * N).sum(1)[:, None]; t /= np.maximum(np.linalg.norm(t, axis=1), 1e-6)[:, None]; hand = np.sign(tn[:, 3])[:, None]
n2 = at(N).astype(float); n2 /= np.linalg.norm(n2, axis=1)[:, None]; T2 = at(t).astype(float); T2 -= n2 * (T2 * n2).sum(1)[:, None]; T2 /= np.maximum(np.linalg.norm(T2, axis=1), 1e-6)[:, None]; B2 = np.cross(n2, T2) * hand
T = tn[:, :3] - n * (tn[:, :3] * n).sum(1)[:, None]; T /= np.maximum(np.linalg.norm(T, axis=1), 1e-6)[:, None]; o = T * r0[:, :1] + np.cross(n, T) * hand * r0[:, 1:2] + n * r0[:, 2:]; o /= np.linalg.norm(o, axis=1)[:, None]
# the old relief holds two things: the true round form that the few triangles lost, which stays, and the old gathers, which give way to the new
isle, _ = label(ok); full = np.zeros(ok.shape + (3,), np.float32); full[ok] = o; low = np.zeros_like(full)
for i, sl in enumerate(find_objects(isle), 1): q = (isle[sl] == i).astype(np.float32); w = np.maximum(gaussian_filter(q, 6 * S / 2048), 1e-4); low[sl] += np.stack([gaussian_filter(full[sl][..., k] * q, 6 * S / 2048) / w * q for k in range(3)], -1)
o = o * keep[:, None] + low[ok] * (1 - keep[:, None]); o /= np.maximum(np.linalg.norm(o, axis=1), 1e-6)[:, None]; o -= G3 - n * (G3 * n).sum(1)[:, None]; o /= np.linalg.norm(o, axis=1)[:, None]
r = np.stack([(o * T2).sum(1), (o * B2).sum(1), np.maximum((o * n2).sum(1), .12)], 1); r /= np.linalg.norm(r, axis=1)[:, None]; A, R_ = C0.copy(), N0.copy(); A[ok] = (srgb(np.clip(col, 0, 1)) * 255 + .5).clip(0, 255).astype(np.uint8); R_[ok] = ((r * .5 + .5) * 255 + .5).clip(0, 255).astype(np.uint8)
d, i = distance_transform_edt(~ok, return_indices=True); k = d > 0      # past a piece's edge its last colour goes on, all the way to the next piece: the smaller copies of the sheet mix what lies beside it into its edge, and a dark crooked line showed where two pieces meet on her arm
for S_, name in ((A, "color"), (R_, "relief")): S_[k] = S_[i[0][k], i[1][k]]; Image.fromarray(S_).save(out + "/girl_suit_fine_%s.png" % name)
