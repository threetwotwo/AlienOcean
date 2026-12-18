"""floor17.py: lagoon floor by ONE flow frame (Fable method r17, plans/look/v8/critic/fable_floor_method_r17.md).

Levers, one per build: 0 flow frame (phi -> s, streamline noise N); 1 pavement = bedrock cuestas cut by a streamline-averaged sand
level (raw exposure t < 1 cm, no morphology); 2 bands (ordered sigma); 3 ripples (phase s / lambda); 4 rubble (packed superellipsoids).
Reuses layered_floor (Grid, load_glb, place, raster_rock, outputs) and veneer.transport. Fields on one grid; a TILE run uses a fine
grid (1.25-2 cm) so lips, joints and ripples are geometry.

python3 floor17.py <manifest> <style_nemo dir> --out DIR --bounds x0,y0,x1,y1 [--res 0.0125] [--lever 1]
"""
import os, sys, json, math, time, argparse
import numpy as np
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import layered_floor as LF
import veneer as VN

VERSION = '0.1.0'
P = dict(
    rock_kinds=LF.P['rock_kinds'],
    cuesta=[(0.07, 4.5), (0.045, 2.6)],   # (riser h m, spacing L m) per set; the second set = inner terrace
    riser_w=0.09,                         # riser width (m): rises over 8-10 cm, falls over the rest (dip slope down-current)
    cuesta_n=1.5,                         # N weight in the saw phase (offset segments joined by flow-parallel walls)
    joint=(1.2, 2.5, 0.04, 0.025),        # joint spacing range (m), width, depth
    sand_along=2.5, sand_across=0.4,      # streamline average of B for the sand level (+- along, across, m)
    exposed=0.18,                         # exposed share of the open floor (t < 1 cm), WHOLE floor (no camera gating)
    tau_a=0.06,
)

def lic(G, vx, vy, field, half, step_m, across):
    """line-integral average of field along the flow (+-half m) on G, then a gaussian 'across' (m)"""
    v = np.hypot(vx, vy) + 1e-9; ux, uy = vx / v, vy / v
    acc = field.copy(); n = 1
    I, J = np.mgrid[0:G.ny, 0:G.nx].astype(float)
    for sgn in (1, -1):
        pi, pj = I.copy(), J.copy()
        for _ in range(int(half / step_m)):
            ii = np.clip(pi, 0, G.ny - 1); jj = np.clip(pj, 0, G.nx - 1)
            dx = ndimage.map_coordinates(ux, [ii, jj], order=1, mode='nearest'); dy = ndimage.map_coordinates(uy, [ii, jj], order=1, mode='nearest')
            pj = pj + sgn * dx * step_m / G.r; pi = pi + sgn * dy * step_m / G.r
            acc += ndimage.map_coordinates(field, [pi, pj], order=1, mode='nearest'); n += 1
    out = acc / n
    return ndimage.gaussian_filter(out, across / G.r) if across > 0 else out

def flow_frame(G, solid, U, rng, coarse=0.1):
    """-> sp, vx, vy, s (distance along the current, m), N (streak noise ~unit std): lever 0"""
    step = max(1, int(round(coarse / G.r)))
    sp, vx, vy, phi = potential_flow_phi(G, solid, U, step)
    s = phi / max(np.hypot(*U), 1e-9)
    # streak noise: white noise on a 10 cm lattice, averaged +-3 m along streamlines, 0.25 m across
    Gc = LF.Grid((G.x0, G.y0, G.x0 + (G.nx - 1) * G.r, G.y0 + (G.ny - 1) * G.r), coarse)
    zf = lambda A: ndimage.zoom(A, (Gc.ny / G.ny, Gc.nx / G.nx), order=1)[:Gc.ny, :Gc.nx]
    wn = rng.standard_normal((Gc.ny, Gc.nx))
    Nc = lic(Gc, zf(vx), zf(vy), wn, 3.0, coarse, 0.1)
    Nc = (Nc - Nc.mean()) / (Nc.std() + 1e-9)
    N = ndimage.zoom(Nc, (G.ny / Nc.shape[0], G.nx / Nc.shape[1]), order=3)[:G.ny, :G.nx]
    return sp, vx, vy, s, N

def potential_flow_phi(G, solid, U, step):
    """layered_floor.potential_flow, also returning phi (rock cells take the nearest water's phi)"""
    s = solid[::step, ::step].copy(); ny, nx = s.shape; h = G.r * step
    lab, nl = ndimage.label(~s); edge_l = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
    s |= ~np.isin(lab, list(edge_l))
    X = G.X[::step, ::step]; Y = G.Y[::step, ::step]
    fl = ~s; idx = -np.ones(s.shape, int); idx[fl] = np.arange(fl.sum()); n = int(fl.sum())
    rows = []; cols = []; vals = []; rhs = np.zeros(n); diag = np.zeros(n)
    I, J = np.nonzero(fl); k = idx[I, J]
    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        I2, J2 = I + di, J + dj
        out = (I2 < 0) | (I2 >= ny) | (J2 < 0) | (J2 >= nx)
        I2c = np.clip(I2, 0, ny - 1); J2c = np.clip(J2, 0, nx - 1)
        sol = ~out & s[I2c, J2c]; inn = ~out & ~sol
        diag[k[~sol]] += 1.0
        rows.append(k[inn]); cols.append(idx[I2c[inn], J2c[inn]]); vals.append(-np.ones(inn.sum()))
        gx = X[I, J] + dj * h; gy = Y[I, J] + di * h
        rhs[k[out]] += (U[0] * gx + U[1] * gy)[out]
    A = sparse.csr_matrix((np.concatenate([diag] + vals), (np.concatenate([np.arange(n)] + rows), np.concatenate([np.arange(n)] + cols))), shape=(n, n))
    phi = np.zeros(s.shape); phi[fl] = spsolve(A.tocsc(), rhs)
    _, (fi, fj) = ndimage.distance_transform_edt(s, return_indices=True); phx = phi[fi, fj]
    gy_, gx_ = np.gradient(phx, h)
    sp = np.hypot(gx_, gy_) / max(np.hypot(*U), 1e-9); sp[s] = 0.0
    Z = lambda A: ndimage.zoom(A, (G.ny / ny, G.nx / nx), order=1)[:G.ny, :G.nx]
    return Z(sp), Z(np.where(s, 0, gx_)), Z(np.where(s, 0, gy_)), ndimage.zoom(phx, (G.ny / ny, G.nx / nx), order=3)[:G.ny, :G.nx]

def saw(x, wr):
    """riser over [0, wr) of each period (smoothstep up), then a straight fall to 0 at 1: x in periods"""
    f = np.mod(x, 1.0)
    up = LF.sstep(0, wr, f); fall = np.clip((1 - f) / (1 - wr), 0, 1)
    return np.where(f < wr, up, fall)

def bedrock17(G, rock, d_rock, s, N, U, BP, hills):
    """B = foot ramp + cuestas (risers facing up-current) + joints + low outcrops under free colonies (analytic in s, N, x, y)"""
    u = np.asarray(U, float) / np.hypot(*U)
    ramp = 0.06 - 0.024 * np.minimum(d_rock, 2.5)
    ben = np.zeros_like(s)
    for k, (h, L) in enumerate(P['cuesta']):
        Nk = N if k == 0 else -N
        ben += h * saw(s / L + P['cuesta_n'] * Nk * (0.6 if k else 1.0) + BP['ph'][k], P['riser_w'] / L)
    ben -= sum(h for h, L in P['cuesta']) * 0.5
    jn = np.zeros_like(s); smin, smax, jw, jd = P['joint']
    wob = ndimage.map_coordinates(ndimage.gaussian_filter(BP['wob'], 1.5), [np.mod(G.Y / 0.8, 63), np.mod(G.X / 0.8, 63)], order=3, mode='wrap')
    for q_, ang in enumerate((0.0, math.radians(70))):
        d_ = np.array([u[0] * math.cos(ang) - u[1] * math.sin(ang), u[0] * math.sin(ang) + u[1] * math.cos(ang)])
        a_ = -(G.X * d_[1]) + G.Y * d_[0]
        q = np.mod(a_ / BP['jsp'][q_] + 0.6 * wob + BP['jph'][q_], 1.0); dq = np.minimum(q, 1 - q) * BP['jsp'][q_]
        jn = np.maximum(jn, jd * (1 - LF.sstep(0, jw / 2, dq)))
    sw = np.zeros_like(s)
    for (x, y) in hills:
        aa = (G.X - x) * u[0] + (G.Y - y) * u[1]; bb = -(G.X - x) * u[1] + (G.Y - y) * u[0]
        sw = np.maximum(sw, 0.10 * np.exp(-(aa / 1.1) ** 2 / 2 - (bb / 0.5) ** 2 / 2))
    return ramp + ben - jn + sw, ben, jn

def build17(man, pdir, out, bounds, res, seed=1, log=print):
    """two scales: every process field on the whole lagoon at 5 cm (flow frame, sand level, transport), then the detail grid
    (bounds, res) evaluates the analytic bedrock (cuestas, joints) and lays the 5 cm sand surface over it"""
    t0 = time.time(); os.makedirs(out, exist_ok=True)
    U = man.get('flow', [0.7, -0.7])
    items = man['items']; kinds = man.get('rock_kinds', P['rock_kinds'])
    rock_items = [it for it in items if it['p'].startswith(tuple(kinds)) and 'skirt' not in it['p'].lower() and LF.P['knoll_role'] not in it.get('role', '')]
    colonies = [it for it in items if it.get('seat') == 'hard']
    xs = [it['at'][0] for it in items]; ys = [it['at'][1] for it in items]
    fb = (math.floor(min(xs)) - 6, math.floor(min(ys)) - 6, math.ceil(max(xs)) + 6, math.ceil(max(ys)) + 6)
    cache = {}; rocks = []
    for it in rock_items:
        if it['p'] not in cache: cache[it['p']] = LF.load_glb(os.path.join(pdir, it['p'] + '.glb'))
        rocks.append((LF.place(cache[it['p']][0], it), cache[it['p']][1]))
    def rockgrid(G):
        top, base = LF.raster_rock(G, rocks); rock = (top > 0.02) & (base < 0.25)
        return top, rock, ndimage.distance_transform_edt(~rock) * G.r
    # coarse: the whole lagoon
    rng = np.random.default_rng(seed)
    Gc = LF.Grid(fb, 0.05); topc, rockc, drc = rockgrid(Gc)
    sp, vx, vy, s, N = flow_frame(Gc, rockc, U, rng)
    log(f'flow frame on {Gc.nx}x{Gc.ny} ({time.time()-t0:.0f} s): speed p5/p50/p95 {np.percentile(sp[~rockc], [5, 50, 95]).round(2)}')
    tau = ndimage.gaussian_filter(sp ** 2, 0.15 / Gc.r)
    hills = [tuple(it['at'][:2]) for it in colonies if Gc.sample(topc, *it['at'][:2])[0] < 0.05]
    brng = np.random.default_rng(seed + 5); BP = bed_params(brng, U)
    Bc = bedrock17(Gc, rockc, drc, s, N, U, BP, hills)[0]
    S0 = lic(Gc, vx, vy, np.where(rockc, Bc + 0.1, Bc), P['sand_along'], 0.1, P['sand_across']) - P['tau_a'] * tau
    m = ~rockc; lo, hi = -0.3, 0.3
    for _ in range(12):
        L0 = 0.5 * (lo + hi); tc = VN.transport(Bc, L0 + S0, vx, vy, tau, Gc.r)
        sh = float(((tc < 0.01) & m).sum() / m.sum())
        if sh > P['exposed']: lo = L0
        else: hi = L0
    Sc = Bc + tc
    log(f'sand: L0 {L0:.3f}, exposed {sh*100:.1f} % of the whole floor ({time.time()-t0:.0f} s)')
    # detail grid
    G = LF.Grid(bounds, res) if bounds else Gc
    smp0 = lambda A, o=1: G.sample(A, G.X.ravel(), G.Y.ravel(), order=o).reshape(G.ny, G.nx)
    top, rock, d_rock = (smp0(topc), smp0(rockc.astype(float)) > 0.5, smp0(drc)) if bounds else (topc, rockc, drc)   # rock outline from the 5 cm raster (a 1 cm splat raster has holes)
    smp = lambda A, o=1: G.sample(A, G.X.ravel(), G.Y.ravel(), order=o).reshape(G.ny, G.nx) if bounds else A
    sF, NF = (smp(s, 3), smp(N, 3)) if bounds else (s, N)
    B, ben, jn = bedrock17(G, rock, d_rock, sF, NF, U, BP, hills)
    S = smp(Sc, 3) if bounds else Sc   # the sand surface is smooth at 5 cm; the detail bed shows above it and is dusted in its lows
    z = np.maximum(B, S); z, t = slump(G, z, B, rock)
    expo = (t < 0.01) & ~rock
    F = dict(z=z, zp=B, t=t, s=sF, N=NF, sp=smp(sp), vx=smp(vx), vy=smp(vy), tau=smp(tau), rock=rock, top=top, expo=expo, ben=ben)
    log(f'detail {G.nx}x{G.ny} at {res} m ({time.time()-t0:.0f} s)')
    return G, F, dict(version=VERSION, bounds=bounds, res=res, U=U, hills=hills, L0=L0, exposed=sh)

def bed_params(rng, U):
    """random draws of the bedrock (phases, joint spacings, wobble noise) made ONCE so both scales see the same bed"""
    return dict(ph=[rng.uniform(0, 1) for _ in P['cuesta']], jsp=[rng.uniform(*P['joint'][:2]) for _ in range(2)],
                jph=[rng.uniform(0, 1) for _ in range(2)], wob=rng.standard_normal((64, 64)))

def slump(G, z, B, rock, rep=0.62):
    zz = z.copy(); sandc = (z - B > 0.002) & ~rock; anch = np.where(rock, np.inf, zz)
    for _ in range(60):
        lo = anch.copy()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            lo = np.minimum(lo, np.roll(np.roll(anch, di, 0), dj, 1) + rep * G.r * math.hypot(di, dj))
        new = np.where(sandc, np.maximum(np.minimum(zz, lo), B), zz)
        if np.abs(new - zz).max() < 1e-5: break
        zz = new; anch = np.where(rock, np.inf, zz)
    return zz, np.clip(zz - B, 0, None)

# ---------------- checks (lever 0 + 1) ----------------
def checks17(G, F, U):
    r = {}; res = G.r; expo = F['expo']; rock = F['rock']; vx, vy = F['vx'], F['vy']
    # 0: streak long axis vs local flow (structure tensor of N, 0.6 m window)
    gy, gx = np.gradient(F['N'], res); w = 0.6 / res
    Jxx = ndimage.gaussian_filter(gx * gx, w); Jyy = ndimage.gaussian_filter(gy * gy, w); Jxy = ndimage.gaussian_filter(gx * gy, w)
    ang_grad = 0.5 * np.arctan2(2 * Jxy, Jxx - Jyy)                        # dominant gradient direction = across the streaks
    ang_flow = np.arctan2(vy, vx)
    d = np.abs(((ang_grad + math.pi / 2) - ang_flow + math.pi / 2) % math.pi - math.pi / 2)
    open_ = ~ndimage.binary_dilation(rock, iterations=int(0.5 / res))
    r['streak_vs_flow_p90_deg'] = round(float(np.degrees(np.percentile(d[open_], 90))), 1)
    # 1: exposure components: aspect + axis vs flow, outline curvature CV
    lab, n = ndimage.label(expo); asp = []; axd = []; cvs = []
    from skimage import measure
    for k in range(1, n + 1):
        I, J = np.nonzero(lab == k); a = len(I) * res * res
        if a < 1.0: continue
        pts = np.c_[G.xs[J], G.ys[I]]; c = pts.mean(0); ev, evec = np.linalg.eigh(np.cov((pts - c).T))
        asp.append(math.sqrt(ev[1] / max(ev[0], 1e-9)))
        mi, mj = int(np.mean(I)), int(np.mean(J)); fv = np.array([vx[mi, mj], vy[mi, mj]]); fv /= np.linalg.norm(fv) + 1e-9
        axd.append(math.degrees(math.acos(min(1, abs(float(evec[:, 1] @ fv))))))
        cs = measure.find_contours(np.pad((lab == k).astype(float), 1), 0.5)
        if cs:
            cc = max(cs, key=len)[::2]
            if len(cc) > 20:
                d1 = np.gradient(cc, axis=0); d2 = np.gradient(d1, axis=0)
                kap = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]) / (np.hypot(d1[:, 0], d1[:, 1]) ** 3 + 1e-9)
                kap = ndimage.gaussian_filter1d(kap, 2, mode='wrap'); cvs.append(float(kap.std() / (kap.mean() + 1e-9)))
    r['expo_components_ge1m2'] = len(asp)
    r['expo_aspect_median'] = round(float(np.median(asp)), 2) if asp else None
    r['expo_axis_vs_flow_median_deg'] = round(float(np.median(axd)), 1) if axd else None
    r['outline_curv_cv_median'] = round(float(np.median(cvs)), 2) if cvs else None
    # edges: at exposure boundary, which side faces the current; crisp (sand rises > 2 cm within 10 cm) vs feather
    edge = expo & ~ndimage.binary_erosion(expo)
    gyE, gxE = np.gradient(ndimage.gaussian_filter(expo.astype(float), 2), res)
    nl = np.hypot(gxE, gyE) + 1e-9
    face = -(gxE * vx + gyE * vy) / nl / (np.hypot(vx, vy) + 1e-9)   # >0: the edge's outward normal points UP-current
    k10 = max(1, int(0.10 / res)); tmax = ndimage.maximum_filter(F['t'], size=2 * k10 + 1)
    crisp = edge & (tmax > 0.02); feath = edge & ~crisp
    ne = max(1, edge.sum())
    r['edge_crisp_share'] = round(float(crisp.sum() / ne), 2)
    r['crisp_facing_up'] = round(float((face[crisp] > 0).mean()), 2) if crisp.any() else None
    r['feather_facing_down'] = round(float((face[feath] < 0).mean()), 2) if feath.any() else None
    # lip height: B riser seen at crisp edges (sand top minus exposed bedrock within 15 cm)
    k15 = max(1, int(0.15 / res)); zmax = ndimage.maximum_filter(F['z'], size=2 * k15 + 1)
    lip = (zmax - F['z'])[crisp]
    r['lip_median_cm'] = round(float(np.median(lip)) * 100, 1) if crisp.any() else None
    r['exposed_share'] = round(float(expo.sum() / max(1, (~rock).sum())), 3)
    return r

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('manifest'); ap.add_argument('pieces'); ap.add_argument('--out', required=True)
    ap.add_argument('--bounds', required=True); ap.add_argument('--res', type=float, default=0.0125); ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--set', action='append', default=[])
    a = ap.parse_args()
    for kv in a.set:
        k, v = kv.split('='); P[k] = json.loads(v)
    man = json.load(open(a.manifest)); b = tuple(float(v) for v in a.bounds.split(','))
    G, F, meta = build17(man, a.pieces, a.out, b, a.res, a.seed)
    meta['checks'] = checks17(G, F, meta['U'])
    np.savez_compressed(os.path.join(a.out, 'f17.npz'), **{k: v for k, v in F.items()})
    json.dump(meta, open(os.path.join(a.out, 'report17.json'), 'w'), indent=1, default=str)
    print(json.dumps(meta['checks'], indent=1))

if __name__ == '__main__':
    main()
