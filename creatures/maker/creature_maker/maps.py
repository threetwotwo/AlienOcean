"""Stage 5, MAPS: body textures from the cage, its UVs and the form (numpy). The normal and AO bakes happen in Blender
(blender/export_glb.py) in Blender's own tangent frame; this stage writes what Blender does not compute:
  body_base.png      record ground colours by body-height band (countershading) + scale-pocket pigment
  body_orm_pre.png   R = 1 (AO filled in by Blender), G = roughness, B = metalness
  body_height.npy    fine relief (scales by row rule, lateral line) as UV-space height, never in the SDF
  body_mask.npy      texels covered by the skin
Light (AO, sheen) is never painted into the base colour.
"""
import os
import numpy as np
from PIL import Image
from .mesh import SKIN_TAGS
from .coat import grown as grown_coat

HAMP = 0.0011    # relief height in SL at H = 1 (scales ~1/10 of their length)


def raster(faces, fuv, V, VN, res):
    """rasterise cage triangles in UV space -> per-texel position, normal, tangent frame, face id."""
    Pm = np.full((res, res, 3), np.nan); Nm = np.zeros((res, res, 3)); Tm = np.zeros((res, res, 3)); Fm = -np.ones((res, res), int)
    for fi, (f, uv) in enumerate(zip(faces, fuv)):
        tris = [(0, 1, 2)] if len(f) == 3 else [(0, 1, 2), (0, 2, 3)]
        for t in tris:
            A = uv[list(t)] * res; P = V[[f[k] for k in t]]; N = VN[[f[k] for k in t]]
            x0, y0 = np.floor(A.min(0)).astype(int); x1, y1 = np.ceil(A.max(0)).astype(int)
            xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1 + 1, res)), np.arange(max(y0, 0), min(y1 + 1, res)))
            px, py = xs + 0.5, ys + 0.5
            d = (A[1, 1] - A[2, 1]) * (A[0, 0] - A[2, 0]) + (A[2, 0] - A[1, 0]) * (A[0, 1] - A[2, 1])
            if abs(d) < 1e-12: continue
            w0 = ((A[1, 1] - A[2, 1]) * (px - A[2, 0]) + (A[2, 0] - A[1, 0]) * (py - A[2, 1])) / d
            w1 = ((A[2, 1] - A[0, 1]) * (px - A[2, 0]) + (A[0, 0] - A[2, 0]) * (py - A[2, 1])) / d
            w2 = 1 - w0 - w1; m = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
            if not m.any(): continue
            W = np.stack([w0[m], w1[m], w2[m]], -1)
            yy, xx = ys[m], xs[m]
            Pm[yy, xx] = W @ P; n = W @ N; Nm[yy, xx] = n / np.linalg.norm(n, axis=1, keepdims=True)
            e1, e2 = P[1] - P[0], P[2] - P[0]; du1, du2 = A[1] - A[0], A[2] - A[0]       # tangent = dP/du
            r = du1[0] * du2[1] - du2[0] * du1[1]
            Tm[yy, xx] = (e1 * du2[1] - e2 * du1[1]) / (r if abs(r) > 1e-12 else 1)
            Fm[yy, xx] = fi
    return Pm, Nm, Tm, Fm


def dilate(A, M, n=12):
    A = A.copy(); M = M.copy()
    for _ in range(n):
        acc = np.zeros_like(A); cnt = np.zeros(M.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            sh = np.roll(np.roll(M, dy, 0), dx, 1); acc += np.roll(np.roll(A * M[..., None], dy, 0), dx, 1); cnt += sh
        new = (~M) & (cnt > 0); A[new] = acc[new] / cnt[new][:, None]; M = M | new
    return A


def save_png(a, path, srgb=True):
    a = np.clip(a, 0, 1)
    if srgb: a = np.where(a <= 0.0031308, 12.92 * a, 1.055 * a ** (1 / 2.4) - 0.055)
    Image.fromarray((a[::-1] * 255 + 0.5).astype(np.uint8)).save(path)


def texel_stats(P, TA, TOK, rec, form):
    """texels per SL^2 (median) by body area: face (3 eye radii), head (ahead of the gill opening), flank, belly (below the section's mid
    height behind the gill), tail root (x > 0.8)."""
    E_ = rec['eye']; R_ = E_['d'] / 2; x = P[:, 0]
    de = np.sqrt((x - E_['x']) ** 2 + (P[:, 1] - E_['y']) ** 2 + (np.abs(P[:, 2]) - abs(E_.get('z', 0.0))) ** 2)
    c_, a_, _ = form.sec(np.clip(x, 0, form.XEND)); hs = (P[:, 1] - c_) / np.maximum(a_, 1e-9)
    g = rec['gill_u']; A = dict(face=de < 3 * R_, head=(x < g) & (de >= 3 * R_), flank=(x > g + 0.05) & (x < 0.8) & (hs > -0.3),
                               belly=(x > g + 0.05) & (x < 0.8) & (hs <= -0.3), tail_root=x >= 0.8)
    return {k: float(np.median(1.0 / np.maximum(TA[m & TOK], 1e-12))) if (m & TOK).any() else None for k, m in A.items()}


def mark_diameter(IMG, AI, min_area):
    """CT5's built spot diameter (SL): the median equivalent diameter of the connected marks of IMG (bool atlas), each mark's area the sum
    of its texels' own skin areas AI (SL^2 per texel). 5 Dec: was the texel count over the flank's texel density, so a mark on the face
    (TX1: twice the flank's texels per SL^2) read 1.4x its size, and a head round that moved the face's texels moved CT5. Marks under three
    flank texels (min_area) are noise and skipped."""
    from scipy import ndimage as _nd
    lb_, n_ = _nd.label(IMG)
    if not n_: return None
    ar = _nd.sum(AI, lb_, range(1, n_ + 1)); ar = ar[ar >= min_area]
    return float(np.median(2 * np.sqrt(ar / np.pi))) if len(ar) else None


def fin_points(fins, out, FR=1024):
    """fin cards for the grown solve: vertices, triangles and one 3D point per fin-atlas texel inside a card (fins.py FR), paired fins
    by their left card (left and right share one atlas rectangle). -> (Vf, Ff, Pf, (rows, cols))"""
    Vs, Fs, P_, R_, C_ = [], [], [], [], []; nv = 0
    for nm, fd in fins.items():
        if nm.endswith('_R'): continue
        V_ = np.asarray(fd['V'], float); UV = np.asarray(fd['UV'], float); Fq = [list(q) for q in fd['F']]
        Pm, _, _, _ = raster(Fq, [UV[q] for q in Fq], V_, np.tile([0.0, 0.0, 1.0], (len(V_), 1)), FR)
        m = ~np.isnan(Pm[..., 0]); rr, cc = np.nonzero(m)
        P_.append(Pm[m]); R_.append(rr); C_.append(cc)
        for q in Fq: Fs += [[q[0] + nv, q[i] + nv, q[i + 1] + nv] for i in range(1, len(q) - 1)]
        Vs.append(V_); nv += len(V_)
    if not P_: return None
    return np.concatenate(Vs), np.asarray(Fs, int), np.concatenate(P_), (np.concatenate(R_), np.concatenate(C_))


def bake_body(B, uvr, res, out, fins=None):
    form, chart, rec, mesh = B.form, B.chart, B.rec, B.mesh; V, VN = B.V, B.VN; XEND = form.XEND
    sk = [k for k, t in enumerate(mesh.ftag) if t in SKIN_TAGS]          # skin faces only (the interior has its own texture)
    Pm, Nm, Tm, Fm = raster([mesh.faces[k] for k in sk], [uvr['face_uv'][k] for k in sk], V, VN, res)
    M = ~np.isnan(Pm[..., 0])
    P = Pm[M]
    # texel density (Ptex idea, Gary 4 Dec): skin area per texel from the raster's own neighbours, so a check can see whether the face (the focal
    # point) gets at least the flank's texels per SL^2 (checks.py TX1)
    du_ = np.gradient(np.nan_to_num(Pm), axis=1); dv_ = np.gradient(np.nan_to_num(Pm), axis=0)
    ok_ = M & np.roll(M, 1, 0) & np.roll(M, -1, 0) & np.roll(M, 1, 1) & np.roll(M, -1, 1)
    TA = np.linalg.norm(np.cross(du_, dv_), axis=-1)[M]; TOK = ok_[M]
    _, PID, PW = form.plates(P)          # which bone lies under the skin, and its share of that bone's step (0 at its outline)
    # a fleshy plate (the pectoral's base) is scaled skin, not bone: no head skin, no duller sheen over it (r2: the damsel's base
    # came out a bare pad in front of the fin, its outline drawn by the scales stopping round it)
    fl_ = np.array([0] + [bool(p_.get('flesh')) for p_ in form.PLATES], bool)[PID]; PID = np.where(fl_, 0, PID); PW = np.where(fl_, 0.0, PW)
    # fine relief = UV-space height (scales by row rule from the record count, lateral line); never in the SDF
    x = P[:, 0]; th = form.theta_of(P[:, 0], P[:, 1], P[:, 2]); arc = chart.arc_of(x, th)
    SC = rec['scales']; sp0 = 1.0 / max(SC['lateral_line'], 1.0)    # 0 rows = naked skin: relief zeroed below
    cap = chart.arc_of(x, np.full(x.shape, np.pi))
    fh = arc / np.maximum(cap, 1e-6)                       # 0 dorsal .. 1 ventral
    area = 1 - 0.22 * np.exp(-((fh - 0.9) / 0.12) ** 2) - 0.2 * np.clip((x - 0.8) / 0.15, 0, 1) - 0.18 * np.exp(-((fh - 0.02) / 0.06) ** 2)
    sp = sp0 * area                                         # body-area pass: smaller scales on belly, tail root, back ridge
    a_ = x / sp; b_ = arc / (sp * 0.82)
    best = np.full(x.shape, 1e9); h = np.zeros(x.shape); SID = np.zeros(x.shape)
    for dk in (-1, 0, 1):
        k = np.floor(b_) + dk; off = 0.5 * (np.mod(k, 2))
        for dj in (-1, 0, 1):
            jx = np.floor(a_ - off) + dj + off
            du = a_ - jx; dv = (b_ - (k + 0.5)) * 0.82
            rr = np.sqrt(du ** 2 + dv ** 2); cov = rr < 0.78
            take = cov & (jx < best)                       # the most anterior covering scale lies on top
            best = np.where(take, jx, best); h = np.where(take, np.clip((du + 0.78) / 1.56, 0, 1) ** 1.6, h)
            SID = np.where(take, jx * 7919.0 + k * 104729.0, SID)
    on_head = (PID > 0) | (x < rec['gill_u'])   # head = in front of the record's gill opening
    if SC['lateral_line'] <= 0: h = np.zeros_like(h)
    h = h * (~on_head) * np.clip((x - rec['gill_u']) / 0.03, 0, 1) * np.clip((0.985 - x / XEND) / 0.03, 0, 1)
    ll = np.exp(-((fh - SC['ll_frac'] * (1 + 0.6 * np.clip((x - 0.55) / 0.4, 0, 1))) / 0.006) ** 2) * (x > 0.3)
    PA = rec['paint']; c_, a_, _ = form.sec(np.clip(x, 0, XEND)); hs = np.clip((P[:, 1] - c_) / a_, -1, 1)   # section height: -1 belly .. 1 back
    # countershade line (record paint.ground.line, soft; Paint's rule: back weight = smoothstep over line -+ soft / 2 in section height)
    wb = np.clip((hs - (PA['line'] - PA['soft'] / 2)) / max(PA['soft'], 1e-6), 0, 1); wb = wb * wb * (3 - 2 * wb)
    # (the reflector's per-scale tilt, Gur et al. 2014, is parked: written as height it stepped at every scale edge and failed P6,
    # 125 specks and 44 deg at the 1st percentile on the trevally; it needs its own normal term, not the height map)
    H = np.zeros((res, res)); H[M] = h * 0.55 + ll * 0.5
    np.save(os.path.join(out, 'body_height.npy'), H.astype(np.float32))
    # coat ground: the record's back over its belly through the countershade line (grown marks are laid over it below)
    c_back, c_bel = np.array(PA['back']), np.array(PA['belly'])
    col = c_back * wb[:, None] + c_bel * (1 - wb)[:, None]
    # head regions (record paint.ground.regions): 'head' fades in ahead of the gill opening below the countershade line, a plate's name over that bone (by its share
    # of the bone's step: 0 at the outline, 1 on the plate)
    for nm, R_ in (PA.get('regions') or {}).items():
        if nm == 'head':   # the cheek and the throat, under the countershade line: the nape keeps the back's colour (a head colour
            # laid over the whole head ahead of the gill opening cut the dark back with a vertical seam, trevally 29 Nov)
            w_ = np.clip((rec['gill_u'] - x) / max(R_['soft'], 1e-6) + 0.5, 0, 1) * (1 - wb)
        else:
            ids_ = [i + 1 for i, p_ in enumerate(form.PLATES) if p_['name'].replace(' ', '_') == nm.replace(' ', '_')]
            if not ids_: continue
            w_ = np.isin(PID, ids_) * np.clip(PW, 0, 1)
            # the plate's measured colour on its own side of the countershade line (record.region_side): a belly-like median covers
            # the bone below the line, a back-like one above it, a colour unlike both the whole bone
            k_ = float(R_.get('side', 0.0)); w_ = w_ * (1 - max(k_, 0) * wb - max(-k_, 0) * (1 - wb))
        w_ = w_ * w_ * (3 - 2 * w_); col = col * (1 - w_[:, None]) + np.array(R_['rgb'])[None, :] * w_[:, None]
    IR = PA.get('irid')
    if IR and IR['share'] > 0:
        # blue iridophore layer over the back (record paint.ground.irid, "suffused with blue"): each scale's plates catch their own
        # share of blue, 2 share u with u uniform per scale, whose mean is the record's share of blue back pixels: a wash that
        # varies scale to scale (all-or-none or long-tailed shares read as stuck-on blue chips on the render). Where no scale is
        # drawn (head, fin roots) the layer is its mean, share. It fades in above lower_hs over half the countershade soft width.
        wi = np.clip((hs - IR['lower_hs']) / max(PA['soft'] / 2, 1e-6), 0, 1); wi = wi * wi * (3 - 2 * wi)
        r3 = np.mod(np.sin(SID * 93.9898 + 47.233) * 15731.743, 1.0)
        scaled = (h > 0) & (SID != 0)
        q = np.where(scaled, np.minimum(2 * IR['share'] * r3, 1.0), IR['share'])
        col = col + (np.array(IR['ic'])[None, :] - col) * (q * wi)[:, None]
    # coat marks grown on the skin (record paint.marks kind grown; Paint round 11's solver, coat/grown.py): solved on the skin mesh, read at
    # every texel, laid over the ground by their coverage
    if PA.get('grown'):
        from .record import cells_rgb
        T3 = []
        for k in sk:
            f = mesh.faces[k]; T3 += [[f[0], f[i], f[i + 1]] for i in range(1, len(f) - 1)]
        # fin membranes (ported 4 Dec): when a layer's record says fins true, the fin cards join the solve and their atlas texels are painted
        FP = fin_points(fins, out) if fins and any(L.get('fins') for L in PA['grown']) else None
        G = grown_coat.grow(PA['grown'], V, np.array(T3), P, form, chart, rec, cache=os.environ.get('GRD_CACHE') or os.path.join(out, 'grown_cache'),
                            fin=FP[:3] if FP else None)
        nb = len(P)
        col = grown_coat.paint(col, [dict(g, core=g['core'][:nb], ring=None if g['ring'] is None else g['ring'][:nb]) for g in G], cells_rgb, P, PA['grown'])
        # coat stats for the coat checks (checks.py coat_checks: CT2 face calm, CT3 fins carry a fins-true layer)
        E_ = rec['eye']; R_ = E_['d'] / 2; de = np.sqrt((P[:, 0] - E_['x']) ** 2 + (P[:, 1] - E_['y']) ** 2 + (np.abs(P[:, 2]) - abs(E_.get('z', 0.0))) ** 2)
        face = de < 3 * R_; head = (P[:, 0] < rec['gill_u']) & ~face; flank = (P[:, 0] > rec['gill_u'] + 0.05) & (P[:, 0] < 0.75)
        CS = []
        for L, g in zip(PA['grown'], G):
            a_ = np.maximum(g['core'][:nb], g['ring'][:nb] if g['ring'] is not None else 0)
            dia = None
            if g['cls'] in ('spots',):     # built mark diameter (CT5): connected marks (core > 0.5) on the atlas, each by its own skin area
                IMG = np.zeros((res, res), bool); IMG[M] = g['core'][:nb] > 0.5
                a_fl = float(np.median(TA[TOK & flank]))          # skin area of a flank texel (SL^2); texels at the atlas edge take it
                AI = np.zeros((res, res)); AI[M] = np.where(TOK, TA, a_fl); dia = mark_diameter(IMG, AI, 3 * a_fl)
            CS.append(dict(cls=g['cls'], diameter_SL=dia, fins=bool(L.get('fins')), areas=L.get('areas', True), face=float(a_[face].mean()) if face.any() else None, head=float(a_[head].mean()) if head.any() else None,
                           flank=float(a_[flank].mean()) if flank.any() else None, fin=float(np.maximum(g['core'][nb:], 0).mean()) if FP and len(g['core']) > nb else None))
        import json as _json
        _json.dump(dict(layers=CS, texels=texel_stats(P, TA, TOK, rec, form)), open(os.path.join(out, 'coat_stats.json'), 'w'), indent=1)
        if FP:
            fb = np.asarray(Image.open(os.path.join(out, 'fin_base.png')).convert('RGBA'), float)[::-1] / 255.0
            lin = np.where(fb[..., :3] <= 0.04045, fb[..., :3] / 12.92, ((fb[..., :3] + 0.055) / 1.055) ** 2.4)
            yy, xx = FP[3]; fc = lin[yy, xx]
            fc = grown_coat.paint(fc, [dict(g, core=g['core'][nb:], ring=None if g['ring'] is None else g['ring'][nb:]) for g in G], cells_rgb, FP[2], PA['grown'])
            lin[yy, xx] = fc; fb[..., :3] = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * np.clip(lin, 0, 1) ** (1 / 2.4) - 0.055)
            Image.fromarray((np.clip(fb[::-1], 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(out, 'fin_base.png'))
    col = col * (0.86 + 0.14 * h[:, None])                  # scale-pocket pigment only
    mt = PA['metal']; metal = mt['back'] * wb + mt['belly'] * (1 - wb)
    # skin over bone is duller, by the bone's share of its step: it runs out with the bone, so a buried outline draws no line
    metal = metal * (0.75 + 0.25 * h) * (1 - 0.2 * PW) if not PA.get('silvery') else metal * (1 - 0.2 * PW)
    rough0 = PA['rough'] * wb + (PA.get('rough_mirror', PA['rough']) if PA.get('silvery') else PA['rough']) * (1 - wb)
    rough = rough0 + 0.18 * (1 - h) * (h > 0) * (wb if PA.get('silvery') else 1) + 0.1 * PW

    def img(a, fill):
        o = np.zeros((res, res) + a.shape[1:]) + fill; o[M] = a; return o
    BASE = img(col, 0); ORM = np.stack([img(np.ones(len(P)), 1), img(rough, 0.5), img(metal, 0)], -1)
    np.save(os.path.join(out, 'body_mask.npy'), M)
    BASE = dilate(BASE, M); ORM = dilate(ORM, M)
    save_png(BASE, os.path.join(out, 'body_base.png')); save_png(ORM, os.path.join(out, 'body_orm_pre.png'), False)
    return [dict(region='scales (height, UV)', source='row rule: record scales.lateral_line, body-area size pass'),
            dict(region='lateral line (height, UV)', source='record scales.ll_frac')]
