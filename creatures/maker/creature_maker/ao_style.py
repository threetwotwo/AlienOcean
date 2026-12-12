"""Style candidates for the project's A/B look comparison (plans/look/STYLE_AB.md): env AO_STYLE=nemo|abzu, read HERE and nowhere
else in the maker. Unset (or empty) = today's maker output, byte for byte: no profile, no code path below runs.

A style changes only the coat, material and fin-material recipe, never the form, cage, rig or swim:
  nemo  Finding Nemo stylised-real. The round-6 grown coat with its pattern drawn at large scale; scales read as shading (no
        micro relief: every scale is under 2 px at the game cameras); silver countershade from a dark blue-green back (the
        record's back tinted by its own iridophore blue) to a mirror flank and belly that actually mirror the water (metal and
        base colour of measured fish silver, flank roughness ~0.25, belly brightest); fins as thin translucent membranes tinted by
        the record's fin colours (lifted out of the photos' near-black, rays barely darker, strong backlight). Maps at 256 px/m (H1:
        fish seen within 2 m).
  abzu  Abzu painterly. Three flat colour zones (back, flank, belly) from the record's measured colours, the bold grown pattern only
        (large marks), countershaded, no scale relief or micro detail, no specular but the eye's; fins as soft solid shapes in a flat
        fin colour (no rays, no spine notches). Maps at 64 px/m (H1).
The build writes the style it used into cage.json ('ao_style'), so the export (blender/export_glb.py) follows the build, not the
environment of a later run.
"""
import os
import numpy as np

ENV = 'AO_STYLE'

# Every number here is a style choice (DEFAULT), documented with what it is for; the record's measured values stay the source of
# every colour, the style only says how they are drawn.
PROFILES = {
    'nemo': dict(
        name='nemo',
        relief=0.0,            # share of the scale relief, lateral line and scale-pocket pigment kept (micro detail: sub-2 px at game cameras)
        irid_scale_var=0.0,    # per-scale variance of the iridophore wash (a scale is ~1 px at the girl camera): an even wash
        back_tint=0.55,        # back colour leans this share to the record's iridophore blue at the back's own luminance (blue-green back)
        line_shift=0.22,       # countershade line moved up (section height) so the mirror flank holds the side
        soft_max=0.45,         # countershade soft width at most this (the record's 1.0 fades back into belly over the whole side)
        zones=None,            # no flat zones: a smooth countershade
        regions=True,          # head regions kept (cheek, gill cover)
        marks=dict(size=2.2, spacing=2.6, min_px=0.0, seat=False),   # grown marks larger and fewer (x2.2 size, x2.6 apart), not seated per scale
        metal=dict(back=0.2, flank=0.92, belly=0.5),     # fish silver (guanine stacks) reflects most of the water: a mirror, not grey paint
        rough=dict(back=0.42, flank=0.24, belly=0.3),
        mirror_rgb_min=0.86,   # base colour (F0) of the mirror zone at least this (linear): measured fish silver reflects 70-95 %
        mirror_tint=0.5,       # the mirror leans this share to the record's iridophore hue at its own luminance (a blue-silver, not the sand's warm white)
        fin=dict(Y_min=0.16, rays=True, ray_dark=0.06, grad=0.1, joint=0.0, relief=0.03, see=0.3, notch=None, sheath=False, rough=0.4, backlight=0.7),
        px_per_m=256.0, fin_px_per_m=256.0,   # H1 texel density (fish may go to 256 px/m)
    ),
    'abzu': dict(
        name='abzu',
        relief=0.0,
        irid_scale_var=0.0,
        back_tint=0.85,
        line_shift=0.18,
        soft_max=None,
        zones=dict(back_hs=0.28, belly_hs=-0.38, soft=0.1, flank_mix=0.5),   # three flat zones in section height, narrow soft joins
        zone_tint=0.5,        # flank and belly lean this share to the record's iridophore hue at their own luminance (cool, apart from the warm sand)
        regions=False,         # no head colour regions: the zones run over the head
        marks=dict(size=8.0, spacing=4.0, min_px=2.0, seat=False),   # bold marks only: x8 in size, x4 apart; a layer kept only if its marks are >= 2 texels at H1
        metal=dict(back=0.0, flank=0.0, belly=0.0),      # H7: specular off except the eye
        rough=dict(back=0.9, flank=0.9, belly=0.9),
        mirror_rgb_min=None,
        fin=dict(Y_min=0.12, rays=False, ray_dark=0.0, grad=0.0, joint=0.0, relief=0.0, see=0.0, notch=0.0, sheath=False, rough=0.9, backlight=0.35),
        px_per_m=64.0, fin_px_per_m=128.0,    # H1 64 px/m; the fin atlas keeps 128 so its alpha outline (a shape) stays a soft edge, not a blur
    ),
}


def name(arg=None):
    """the style asked for: an explicit name (CLI --ao-style) wins, else env AO_STYLE; '' / unset / 'off' / 'none' -> None."""
    v = (arg if arg is not None else os.environ.get(ENV, '')).strip().lower()
    if v in ('', 'off', 'none', 'today'): return None
    if v not in PROFILES: raise SystemExit(f'{ENV}={v!r}: unknown style (nemo, abzu, or unset)')
    return v


def profile(arg=None):
    n = name(arg)
    return None if n is None else dict(PROFILES[n])


def lum(c):
    return float(np.asarray(c, float) @ np.array([0.2126, 0.7152, 0.0722]))


def apply_record(rec, P):
    """the style's record-level changes (rec['paint'] in place): grown mark size and seating, countershade line. -> rec"""
    if P is None: return rec
    PA = rec['paint']
    PA['line'] = float(PA['line']) + P['line_shift']
    if P.get('soft_max'): PA['soft'] = min(float(PA['soft']), P['soft_max'])
    M = P['marks']; keep = []
    sl_m = rec['SL_mm'] / 1000.0
    for L in PA.get('grown') or []:
        L = dict(L)
        L['size_SL'] = float(L.get('size_SL', 0.01)) * M['size']; L['spacing_SL'] = float(L.get('spacing_SL', 0.03)) * M['spacing']
        if 'blur_SL' in L: L['blur_SL'] = float(L['blur_SL']) * M['size']
        if not M.get('seat', True): L.pop('seat', None)
        if M['min_px'] and L['size_SL'] * sl_m * P['px_per_m'] < M['min_px']: continue      # too small to be a bold mark at H1
        keep.append(L)
    PA['grown'] = keep
    rec['ao_style'] = P['name']
    return rec


def back_colour(PA, P):
    """the record's back leaned to its own iridophore blue (record paint.irid.ic) at the back's luminance."""
    b = np.asarray(PA['back'], float)
    ic = np.asarray((PA.get('irid') or {}).get('ic', b), float)
    icl = ic * lum(b) / max(lum(ic), 1e-6)
    return b * (1 - P['back_tint']) + icl * P['back_tint']


def ground(PA, P, hs, wb):
    """the coat ground for a style: (colour rows, back weight, belly weight). nemo: back over a mirror flank and belly through the
    countershade line; abzu: three flat zones."""
    sst = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / max(b - a, 1e-9), 0, 1))
    back = back_colour(PA, P); belly = np.asarray(PA['belly'], float)
    Z = P.get('zones')
    if Z:
        if P.get('zone_tint') and (PA.get('irid') or {}).get('ic'):
            ic = np.asarray(PA['irid']['ic'], float); zt = P['zone_tint']
            belly = np.clip(belly * (1 - zt) + ic * lum(belly) / max(lum(ic), 1e-6) * zt, 0, 1)
        flank = back * (1 - Z['flank_mix']) + belly * Z['flank_mix']
        w_b = sst(Z['back_hs'] - Z['soft'] / 2, Z['back_hs'] + Z['soft'] / 2, hs)
        w_l = 1 - sst(Z['belly_hs'] - Z['soft'] / 2, Z['belly_hs'] + Z['soft'] / 2, hs)
        col = back * w_b[:, None] + belly * w_l[:, None] + flank * (1 - w_b - w_l)[:, None]
        return col, w_b, w_l
    mir = belly.copy()
    if P.get('mirror_rgb_min') and mir.max() < P['mirror_rgb_min']: mir = mir * P['mirror_rgb_min'] / max(mir.max(), 1e-6)
    if P.get('mirror_tint') and (PA.get('irid') or {}).get('ic'):
        ic = np.asarray(PA['irid']['ic'], float); mt = P['mirror_tint']
        mir = np.clip(mir * (1 - mt) + ic * lum(mir) / max(lum(ic), 1e-6) * mt, 0, 1)
    w_l = 1 - sst(-0.75, -0.3, hs)      # the belly: the lower third of the section
    return back * wb[:, None] + mir * (1 - wb)[:, None], wb, w_l * (1 - wb)


def material(P, w_b, w_l, PW):
    """metal and roughness rows: back / flank / belly by their weights, skin over bone a little duller."""
    w_f = np.clip(1 - w_b - w_l, 0, 1)
    m = P['metal']; r = P['rough']
    metal = (m['back'] * w_b + m['flank'] * w_f + m['belly'] * w_l) * (1 - 0.2 * np.clip(PW, 0, 1))
    rough = r['back'] * w_b + r['flank'] * w_f + r['belly'] * w_l + 0.1 * np.clip(PW, 0, 1)
    return metal, rough


_M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]]); _WP = np.array([0.95047, 1.0, 1.08883])


def lab(c):
    X = _M @ np.asarray(c, float) / _WP; f = np.where(X > 0.008856, np.cbrt(np.maximum(X, 0)), 7.787 * X + 16 / 116)
    return np.array([116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])])


def lab_rgb(L):
    fy = (L[0] + 16) / 116; f = np.array([fy + L[1] / 500, fy, fy - L[2] / 200])
    X = np.where(f ** 3 > 0.008856, f ** 3, (f - 16 / 116) / 7.787) * _WP
    return np.clip(np.linalg.solve(_M, X), 0, 1)


def fin_colour(c, P):
    """a fin's record colour lifted to the style's least luminance, its measured hue and chroma (Lab a, b) kept: the photos'
    measured fin colours are exposure-dark (the trevally's spiny dorsal L* 15), which drew black triangles in the school. (Scaling
    the linear colour up would scale its chroma with it: a near-black blue turns a loud violet.)"""
    c = np.asarray(c, float); ym = P['fin']['Y_min']
    if lum(c) >= ym: return c
    L = lab(c); L[0] = 116 * np.cbrt(ym) - 16
    return lab_rgb(L)


# ------------------------------------------------------------------ export side (pure numpy / PIL; called by blender/export_glb.py)
def from_cage(C):
    n = C.get('ao_style')
    return None if not n else dict(PROFILES[n])


def fill_empty(A, valid):
    """every texel outside `valid` takes its nearest valid texel's value (so a filtered or mip-mapped read at a chart's edge never
    mixes in black)."""
    from scipy.ndimage import distance_transform_edt
    if valid.all() or not valid.any(): return A
    _, (iy, ix) = distance_transform_edt(~valid, return_indices=True)
    return A[iy, ix]


def resample(path, size, valid=None, out=None, keep_alpha=True):
    """resize an image file to size (w, h) with a box/Lanczos filter after filling its empty texels; `valid` (bool, image rows)
    marks the texels that carry data (default: alpha > 0 for RGBA, all texels otherwise). Writes `out` (default: in place)."""
    from PIL import Image
    im = Image.open(path); mode = im.mode
    A = np.asarray(im.convert('RGBA' if mode == 'RGBA' else 'RGB')).astype(np.float32)
    if valid is None: valid = A[..., 3] > 0 if A.shape[-1] == 4 else np.ones(A.shape[:2], bool)
    if A.shape[-1] == 4:
        rgb = fill_empty(A[..., :3], valid)
        A = np.concatenate([rgb, A[..., 3:]], -1) if keep_alpha else rgb
    else:
        A = fill_empty(A, valid)
    o = Image.fromarray(np.clip(A + 0.5, 0, 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    o.save(out or path)
    return size


def size_for(px_now, px_per_m_now, target, mult=16, lo=32):
    """the image size giving `target` px/m where `px_now` gives `px_per_m_now` (rounded to a multiple of mult, at least lo)."""
    s = px_now * target / max(px_per_m_now, 1e-9)
    return int(max(lo, mult * round(s / mult)))


def body_px_per_m(out, sl_m, res_now):
    """the flank's texel density (px/m) of the body atlas at res_now, from the build's coat stats (texels per SL^2 at the build res)."""
    import json
    cs = json.load(open(os.path.join(out, 'coat_stats.json')))
    t = cs['texels']['flank']; res_b = cs.get('res', res_now)
    return float(np.sqrt(t)) / sl_m * res_now / res_b


def fin_px_per_m(C, FR):
    """the fin atlas's texel density (px/m, median over the fins) at FR px: 3D card area against its atlas area."""
    S = C['SL_mm'] / 1000.0; d = []
    for nm, f in C['fins'].items():
        if nm.endswith('_R'): continue
        V = np.asarray(f['V'], float) * S; UV = np.asarray(f['UV'], float) * FR; a3 = au = 0.0
        for q in f['F']:
            for i in range(1, len(q) - 1):
                a, b, c = q[0], q[i], q[i + 1]
                a3 += np.linalg.norm(np.cross(V[b] - V[a], V[c] - V[a])) / 2
                e1, e2 = UV[b] - UV[a], UV[c] - UV[a]; au += abs(e1[0] * e2[1] - e1[1] * e2[0]) / 2
        if a3 > 0: d.append(np.sqrt(au / a3))
    return float(np.median(d)) if d else FR
