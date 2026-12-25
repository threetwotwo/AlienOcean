#!/usr/bin/env python3
"""Made against drawn 0.1.0 (thread "Catch assets the game degrades", 22 Dec 2026): judges what tools/made_vs_drawn/booth.gd photographed.

Every asset was photographed twice from one camera at the game's own pixel size: as MADE (its file, no game code) and as DRAWN (what the
running game has there). Rows, per asset, worst of its views:
  A0 drawn     something is drawn where the asset stands, and it is that asset's file (the style's own export when one ships)
  A1 outline   share of the made outline the game covers (>= COVER), and of the drawn one with nothing made under it (<= EXTRA), 2 px slack (a meadow: 8 px, so the row asks for
               the plants, not for each blade's line)
  A2 form      median depth difference in the pixels both draw, past 1.5 px at that distance, as a share of the asset's size (<= FORM)
  A3 stroke    how wide its pieces read (blades, branches, folds): drawn / made between 1/STROKE and STROKE, and over 1.5 px apart
  A4 lean      the pieces' main direction, for assets that have one: within LEAN degrees
  A5 colour    the paint's mean colour: dE76 <= COLOUR (made paint x the colony's own tint on the reef)
  A6 variety   the paint's spread of colour over the asset: drawn / made >= VARIETY (a coat gone flat)
  A7 detail    the paint's own fine detail (1-3 px): drawn / made >= DETAIL (a texture gone soft)
  A8 texels    a textured asset's file still has a texel for every pixel at the 1.5 m look: median over its area >= TEXEL
Rows for the whole scene:
  S1 layout    every item of the layout is drawn, and its file is not empty
  S2 reef      colonies the cell builder threw away after they grew <= DROPPED of the grown ones
  S3 parts     every part in tests/made_vs_drawn_parts.json (what the reference scene is built from) stands in the game
  S4 one paint the sun and the fill light fall on the same paint: colour difference between the two <= PAINT (sun-only and fill-only
               photos of each ground material, divided by the same shape's in white)
Usage: made_vs_drawn.py BOOTH_DIR [--known FILE] [--learn] [--json OUT] [--sheet OUT.jpg] [--planted]
exit 0 = nothing was lost that is not on the known list. The list (tests/made_vs_drawn_known.json) holds the losses found so far, by owner and reason,
with how bad each is; one that gets worse fails, one that is gone is named. --learn takes off the list what a full run
no longer loses and adds nothing: a new loss is fixed, or written in by hand with its owner and reason; never to turn a red night green.
--planted judges a booth.gd --fault run: exit 0 = every loss made on purpose was seen.
"""
import argparse, fnmatch, io, json, os, re, struct, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

COVER, EXTRA, FORM, STROKE, LEAN, COLOUR, VARIETY, DETAIL, TEXEL, DROPPED, PAINT = 0.90, 0.10, 0.02, 1.35, 15.0, 12.0, 0.6, 0.5, 0.9, 0.05, 1.15
MIN_PX = 200
NEAR = 1.5            # metres: booth.gd NEAR_M


def read(p):
    a = np.asarray(Image.open(p).convert('RGBA'))
    return a[..., :3], a[..., 3] > 127


def depth(rgb):
    r = rgb.astype(np.int64)
    return (r[..., 0] * 65536 + r[..., 1] * 256 + r[..., 2]) / 16777215.0 * 64.0


def lab(rgb):
    c = rgb.astype(np.float32) / 255; c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    X = c @ np.array([[.4124, .2126, .0193], [.3576, .7152, .1192], [.1805, .0722, .9505]], np.float32) / np.array([.95047, 1, 1.08883], np.float32)
    f = np.where(X > .008856, np.cbrt(np.maximum(X, 0)), 7.787 * X + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def runs(edge, mask):
    """lengths (px) of the unbroken runs between edges, along rows"""
    out = []
    lab_, n = ndi.label(mask & ~edge, structure=[[0, 0, 0], [1, 1, 1], [0, 0, 0]])
    return np.bincount(lab_.ravel())[1:] if n else np.zeros(0, int)


def stroke(z, m, step):
    """how wide the pieces read: the pixel-weighted median run between depth steps, the narrower of rows and columns"""
    zz = np.where(m, z, 1e3); w = []
    for ax in (1, 0):
        d = np.abs(np.diff(zz, axis=ax)) > step
        e = np.zeros_like(m); (e[:, 1:] if ax == 1 else e[1:])[:] = d
        # an edge starts a new run without eating a pixel: label on the doubled grid is not needed, runs are counted from edge to edge
        q = (e | ~m) if ax == 1 else (e | ~m).T
        mm = m if ax == 1 else m.T
        idx = np.cumsum(q, axis=1) + np.arange(q.shape[0])[:, None] * (q.shape[1] + 1)
        r = np.bincount(idx[mm]); r = r[r > 0]
        if len(r): o = np.sort(r); w.append(float(o[np.searchsorted(np.cumsum(o), o.sum() / 2)]))
    return min(w) if w else 0.0


def lean(z, m, step):
    """(angle in degrees, strength 0-1) of the pieces' main direction, from the depth steps"""
    zz = np.where(m, z, np.nan); gx = np.zeros(z.shape); gy = np.zeros(z.shape)
    gx[:, 1:-1] = zz[:, 2:] - zz[:, :-2]; gy[1:-1] = zz[2:] - zz[:-2]
    ok = np.isfinite(gx) & np.isfinite(gy) & (np.hypot(gx, gy) > step)
    if ok.sum() < MIN_PX: return 0.0, 0.0
    a = 2 * np.arctan2(gy[ok], gx[ok]); c, s = np.cos(a).mean(), np.sin(a).mean()
    return (np.degrees(np.arctan2(s, c)) / 2 + 90) % 180, float(np.hypot(c, s))


def band(L, m):
    """fine detail: the 1-3 px band of lightness inside the asset"""
    w = m.astype(np.float32); n = lambda s: ndi.gaussian_filter(L * w, s) / np.maximum(ndi.gaussian_filter(w, s), 1e-3)
    core = ndi.binary_erosion(m, iterations=3)
    return float(np.std((n(0.7) - n(2.0))[core])) if core.sum() > MIN_PX else None


def judge_view(d, v, size, painted=True, slack=2, px_per_m1=579.0, membrane=False):
    P = lambda side, k: read(os.path.join(d, f"{v['name']}_{side}_{k}.png"))
    (mz, mm), (dz, dm) = P('made', 'form'), P('drawn', 'form')
    (mp, mpm), (dp, dpm) = P('made', 'paint'), P('drawn', 'paint')
    r = dict(view=v['name'].split('__')[1], px=int(mm.sum()), px_drawn=int(dm.sum()))
    if mm.sum() < MIN_PX: return None
    if dm.sum() < 0.02 * mm.sum(): r['cover'] = 0.0; return r
    k = np.ones((2 * slack + 1,) * 2, bool); mz, dz = depth(mz), depth(dz)
    seen = dpm if membrane else dm      # a sea fan's skin is a sieve in the paint pass only: that pass says whether the skin is still there
    r['cover'] = float((mm & ndi.binary_dilation(seen, k)).sum() / mm.sum())
    r['extra'] = float((dm & ~ndi.binary_dilation(mm, k)).sum() / dm.sum())
    both = mm & dm
    if both.sum() > MIN_PX: r['form'] = float(max(np.median(np.abs(mz - dz)[both]) - 1.5 * v['dist'] / px_per_m1, 0.0) / size)
    step = max(0.004 * v['dist'], 0.01)
    a, b = stroke(mz, mm, step), stroke(dz, dm, step); r['stroke_px'] = [a, b]; r['stroke'] = b / max(a, 1e-6) if abs(a - b) > 1.5 else 1.0
    (la, sa), (lb, sb) = lean(mz, mm, step), lean(dz, dm, step)
    # judged only when both were measured (lean() gives strength 0 under MIN_PX steps: a fan's thin far view read as 89.5 deg off),
    # and not when the file's direction only just clears 0.25 while the game's is also below it (two bushes without a clear direction)
    if sa > 0.25 and sb > 0 and not (sa < 0.3 and sb <= 0.25): r['lean'] = float(abs((la - lb + 90) % 180 - 90)); r['lean_deg'] = [round(la), round(lb)]
    if not painted: return r      # the made file carries no paint (a sand skirt: the ground's material is its paint)
    A, B = lab(mp), lab(dp); a, b = A[mpm], B[dpm]
    r['colour'] = float(np.linalg.norm(a.mean(0) - b.mean(0))); r['lab'] = [a.mean(0).round(1).tolist(), b.mean(0).round(1).tolist()]
    va, vb = float(np.linalg.norm(a.std(0))), float(np.linalg.norm(b.std(0)))
    if va > 3.0: r['variety'] = vb / va
    fa, fb = band(A[..., 0], mpm), band(B[..., 0], dpm)
    if fa is not None and fb is not None and fa > 0.6: r['detail'] = fb / fa
    r['spread'] = [round(va, 1), round(vb, 1)]; r['fine'] = [fa, fb]
    return r


def texels(path, need):
    """per material with a base texture: texels per metre (area-weighted median) over the pixels per metre the near look needs"""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; got = {}
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; dt = np.dtype({5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']])
        k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]; w = dt.itemsize * k; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride') or w
        raw = np.frombuffer(B, 'u1', (a['count'] - 1) * st + w, o); x = np.lib.stride_tricks.as_strided(raw, (a['count'], w), (st, 1)).copy().view(dt).astype(float)
        return x / np.iinfo(dt).max if a.get('normalized') else x
    for m in j.get('meshes', []):
        for q in m['primitives']:
            mat = j['materials'][q['material']] if 'material' in q else {}; t = mat.get('pbrMetallicRoughness', {}).get('baseColorTexture')
            if not t or 'TEXCOORD_0' not in q['attributes'] or mat.get('name') == 'interior': continue      # nobody looks at the inside of the head from 1.5 m
            im = j['images'][j['textures'][t['index']]['source']]
            if 'bufferView' not in im: continue
            v = j['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0); px = Image.open(io.BytesIO(B[o:o + v['byteLength']])).size
            P, U, I = acc(q['attributes']['POSITION']), acc(q['attributes']['TEXCOORD_0']) * px, acc(q['indices']).astype(int).reshape(-1, 3)
            e, f = P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]; area = np.linalg.norm(np.cross(e, f), axis=1)
            g, h = U[I[:, 1]] - U[I[:, 0]], U[I[:, 2]] - U[I[:, 0]]; got.setdefault(mat.get('name', '?'), [px, [], []]); got[mat.get('name', '?')][1].append(area); got[mat.get('name', '?')][2].append(abs(g[:, 0] * h[:, 1] - g[:, 1] * h[:, 0]))
    out = {}
    for name, (px, a, u) in got.items():
        a, u = np.concatenate(a), np.concatenate(u); ok = a > 1e-10; den = np.sqrt(u[ok] / a[ok]); o = np.argsort(den); w = np.cumsum(a[ok][o])
        out[name] = (float(den[o][np.searchsorted(w, w[-1] / 2)]) / need, px)
    return out


ROWS = [('A1 outline lost', 'cover', lambda x: x >= COVER, min), ('A1 outline added', 'extra', lambda x: x <= EXTRA, max),
        ('A2 form', 'form', lambda x: x <= FORM, max), ('A3 stroke', 'stroke', lambda x: 1 / STROKE <= x <= STROKE, lambda q: max(q, key=lambda t: abs(np.log(max(t, 1e-6))))),
        ('A4 lean', 'lean', lambda x: x <= LEAN, max), ('A5 colour', 'colour', lambda x: x <= COLOUR, max),
        ('A6 variety', 'variety', lambda x: x >= VARIETY, min), ('A7 detail', 'detail', lambda x: x >= DETAIL, min)]
HIGH_IS_BAD = ('A1 outline added', 'A2 form', 'A4 lean', 'A5 colour', 'S2 reef', 'S4 one paint')


def judge(d, asset, root, need):
    """-> [(row, value)] that fail, and every view's numbers"""
    if asset.get('error') or asset.get('empty'): return [('S1 layout', asset.get('error') or 'its file is empty')], []
    size = float(np.linalg.norm(asset['size'])); vs = [judge_view(d, v, size, asset.get('painted', True), 8 if 'seagrass' in asset['id'] else 2, need * NEAR, asset.get('membrane', False)) for v in asset['views']]; vs = [v for v in vs if v]
    out = []
    if vs and all(v['px_drawn'] < 0.02 * v['px'] for v in vs): return [('A0 drawn', 'nothing is drawn')], vs
    if asset.get('other'): out.append(('A0 drawn', asset['other']))
    for name, k, ok, worst in ROWS:
        q = [v[k] for v in vs if k in v]
        if q and not ok(worst(q)): out.append((name, round(float(worst(q)), 3)))
    if asset['made'].endswith('.glb'):
        t = {k: v for k, v in texels(os.path.join(root, asset['made'].replace('res://', '')), need).items() if v[0] < TEXEL}
        if t: k = min(t, key=lambda n: t[n][0]); out.append(('A8 texels', round(t[k][0], 3)))
    return out, vs


def one_paint(l):
    """how far apart, channel against channel, the paint the fill sees is from the paint the sun sees (1 = the same)"""
    A = {w: (np.array(l[w]['fill']), np.array(l[w]['both'])) for w in ('surface', 'card', 'black')}
    fill = {w: a[0][:, :3] - A['black'][0][:, :3] for w, a in A.items()}; sun = {w: (a[1] - a[0])[:, :3] for w, a in A.items()}
    ok = (A['surface'][0][:, 3] > 0.9) & (A['card'][0][:, 3] > 0.9) & (np.minimum(sun['card'], fill['card']).min(1) > 1e-3) & (sun['surface'].min(1) > 1e-3)
    if ok.sum() < 20: return None
    paint = {k: np.median((v['surface'] / np.maximum(v['card'], 1e-6))[ok], 0) for k, v in (('sun', sun), ('fill', fill))}
    r = paint['fill'] / np.maximum(paint['sun'], 1e-6)
    return float(r.max() / r.min()), {k: v.round(3).tolist() for k, v in paint.items()}


def scene_rows(B, parts):
    out = []; L = B['ledger']; empty = {a['id'] for a in B['assets'] if a.get('empty') or a.get('error')}      # said once, on the asset
    for m in L['dress_missing']:
        if not m['why'].startswith('opt ') and m['p'] not in empty: out.append((m['p'], 'S1 layout', m['why']))
    r = L['reef']
    if r.get('colonies'):
        q = r.get('dropped_by_builder', 0) / (r['colonies'] + r.get('dropped_by_builder', 0))
        if q > DROPPED: out.append(('reef cells', 'S2 reef', round(q, 3)))
    for p in parts:
        if p['name'] not in L['parts']: out.append((p['name'], 'S3 parts', 'not in the game: ' + p['what']))
    for l in B.get('light', []):
        q = one_paint(l)
        if q is None: out.append((l['shader'], 'S4 one paint', 'could not be measured'))
        elif q[0] > PAINT: out.append((l['shader'], 'S4 one paint', round(q[0], 3)))
        print(f"     one paint  {l['shader']:28s} " + ('-' if q is None else f'{q[0]:.2f}  {q[1]}'))
    return out


def is_known(groups, aid, row, val):
    """on the list, and no worse than when it was put there (a tenth of slack: the booth repeats to within that)"""
    for g in groups:
        to = g.get('lost', {}).get(aid, {}).get(row)
        if to is None: continue
        if isinstance(val, str) or isinstance(to, str): return val == to
        if row == 'A3 stroke': return abs(np.log(max(val, 1e-6))) <= abs(np.log(max(to, 1e-6))) + np.log(1.1)      # too wide or too fine: no further off than it was
        if row in HIGH_IS_BAD: return val <= to * 1.1
        return val >= to * 0.9
    return False


def learn(path, doc, lost):
    """take off the list what this run no longer loses. It never adds: a new loss is fixed, or written in by hand with its owner and reason"""
    still = {(i, r) for i, r, _ in lost}
    for g in doc['groups']:
        g['lost'] = {i: q for i, rows in g['lost'].items() if (q := {r: v for r, v in rows.items() if (i, r) in still})}
    doc['groups'] = [g for g in doc['groups'] if g['lost']]
    txt = json.dumps(doc, indent=1); txt = re.sub(r'\{\s+("[AS]\d [^{}]*?)\s+\}', lambda m: '{' + re.sub(r'\s*\n\s*', ' ', m[1]) + '}', txt)
    open(path, 'w').write(txt + '\n')


def sheet(d, names, out, n=8):
    ims = []
    for v in names[:n]:
        r = Image.new('RGB', (384 * 4, 384))
        for k, s in enumerate(('made_paint', 'drawn_paint', 'made_form', 'drawn_form')):
            im = Image.open(os.path.join(d, f'{v}_{s}.png')).convert('RGBA')
            if 'form' in s: im = Image.merge('RGBA', (im.split()[1],) * 3 + (im.split()[3],))
            b = Image.new('RGBA', im.size, (40, 60, 80, 255)); b.alpha_composite(im); r.paste(b.convert('RGB'), (384 * k, 0))
        ImageDraw.Draw(r).text((6, 6), v + '     made | drawn | made form | drawn form', fill='white'); ims.append(r)
    if ims:
        o = Image.new('RGB', (1536, 384 * len(ims))); [o.paste(r, (0, 384 * k)) for k, r in enumerate(ims)]; o.save(out, quality=85)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser(); ap.add_argument('dir'); ap.add_argument('--known', default=os.path.join(here, 'made_vs_drawn_known.json')); ap.add_argument('--learn', action='store_true')
    ap.add_argument('--parts', default=os.path.join(here, 'made_vs_drawn_parts.json')); ap.add_argument('--json'); ap.add_argument('--sheet'); ap.add_argument('--planted', action='store_true'); a = ap.parse_args()
    B = json.load(open(os.path.join(a.dir, 'booth.json'))); root = os.path.dirname(here); n = len(B['assets'])
    doc = json.load(open(a.known)) if os.path.exists(a.known) else {'groups': []}; groups = doc['groups']; parts = json.load(open(a.parts))['parts'] if os.path.exists(a.parts) else []
    with ProcessPoolExecutor() as ex: got = list(ex.map(judge, [a.dir] * n, B['assets'], [root] * n, [B['px_per_m']] * n, chunksize=4))
    lost = [(s['id'], row, val) for s, (f, _) in zip(B['assets'], got) for row, val in f] + (scene_rows(B, parts) if not B.get('only') else [])
    if a.planted:      # a run of booth.gd --fault: every loss made on purpose must be seen by its own row
        want = {'gone': ('A0 drawn',), 'shrunk': ('A1 outline lost',), 'one colour': ('A5 colour', 'A6 variety'), 'straps': ('A3 stroke',)}; bad = not B.get('plants')
        for aid, how in B.get('plants', {}).items():
            hit = any(i == aid and r in want[how] for i, r, _ in lost); bad |= not hit; print(('caught: ' if hit else 'NOT CAUGHT: ') + f'{aid} {how}')
        sys.exit(bad)
    lost = list(dict.fromkeys(lost)); new, known = {}, {}
    if a.learn: learn(a.known, doc, lost); groups = doc['groups']
    for aid, row, val in lost: (known if is_known(groups, aid, row, val) else new).setdefault(aid, []).append(f'{row} {val}')
    for aid, f in known.items(): print(f'known {aid:44s} ' + '; '.join(f))
    for aid, f in new.items(): print(f'FAIL  {aid:44s} ' + '; '.join(f))
    if not B.get('only'):
        here_ = {(i, r) for i, r, _ in lost}
        gone = [f'{i} {r}' for g in groups for i, rows in g['lost'].items() for r in rows if (i, r) not in here_]
        if gone:
            ids = {s['id'] for s in B['assets']}; left = [q for q in gone if q.split(' ')[0] not in ids and q.split(' ')[1][0] == 'A']
            for what, l in (('no longer lost', [q for q in gone if q not in left]), ('of assets that are not in the level any more', left)):
                if l: print(f"GONE  {len(l)} known losses {what} (--learn takes them off the list): " + '; '.join(l[:12]))
    if a.json: json.dump([dict(id=s['id'], group=s['group'], fails=f, views=v) for s, (f, v) in zip(B['assets'], got)], open(a.json, 'w'), indent=1)
    if a.sheet: sheet(a.dir, [s['views'][0]['name'] for s in B['assets'] if s['id'] in new and s.get('views')], a.sheet)
    print(f"MADE VS DRAWN {'RED' if new else 'GREEN'}: {n} assets, {len(new)} with a new loss, {len(known)} with a known one")
    sys.exit(bool(new))


if __name__ == '__main__': main()
