"""view_value.py <floor out dir> <manifest> <render.png> <cam>: median rendered luminance per floor class (pav/hash/fine/rub) by camera ray, rock footprints left out. Layers must separate by VALUE in the frame (r7m review); the render compresses albedo steps."""
import sys, json, math, numpy as np
sys.argv_ = sys.argv; sys.argv = ['x']; sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
import layered_floor as L
from PIL import Image
out, man, img, cam = sys.argv_[1:5]
f = dict(np.load(out + '/fields.npz')); b = f['bounds']; res = float(f['res'])
class G_: pass
G = L.Grid(tuple(b), res)
m = json.load(open(man)); cams = dict(m.get('cams', {})); cams.update(m.get('cams_v8', {})); c = cams[cam]
im = np.asarray(Image.open(img).convert('RGB')).astype(float) / 255; h, w = im.shape[:2]
at = np.array(c['at'], float); lk = np.array(c['look'], float); fw = lk - at; fw /= np.linalg.norm(fw)
r_ = np.cross(fw, [0, 0, 1.0]); r_ /= np.linalg.norm(r_); u_ = np.cross(r_, fw)
th = math.tan(math.radians(c.get('vfov', 50)) / 2); a = w / h
py, px = np.mgrid[0:h, 0:w]; sx = (2 * (px + 0.5) / w - 1) * th * a; sy = (1 - 2 * (py + 0.5) / h) * th
D = fw + sx[..., None] * r_ + sy[..., None] * u_; D /= np.linalg.norm(D, axis=-1, keepdims=True)
down = D[..., 2] < -1e-3; tt = np.where(down, -at[2] / np.minimum(D[..., 2], -1e-3), np.inf)
for _ in range(3):
    P = at + D * tt[..., None]; zf = G.sample(f['z'], P[..., 0].ravel(), P[..., 1].ravel()).reshape(h, w)
    tt = np.where(down, (zf - at[2]) / np.minimum(D[..., 2], -1e-3), np.inf)
P = at + D * tt[..., None]; ok = down & (tt < 12)
lum = im @ np.array((0.2126, 0.7152, 0.0722))
for k in ('pav', 'hash', 'fine', 'rub'):
    v = np.zeros((h, w)); v[ok] = G.sample(f[k], P[..., 0][ok], P[..., 1][ok])
    sel = ok & (v > 0.8) & (G.sample(f['rock_top'], P[..., 0].ravel(), P[..., 1].ravel()).reshape(h, w) < 0.02)
    if sel.sum() > 50: print(k, int(sel.sum()), 'lum p50 %.3f' % np.median(lum[sel]), 'rgb', np.median(im[sel], 0).round(3))
