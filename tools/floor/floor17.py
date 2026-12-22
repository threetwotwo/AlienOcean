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

VERSION = '0.4.1'
P = dict(
    rock_kinds=LF.P['rock_kinds'],
    cuesta=[(0.08, 5.5)],                 # (riser h m, spacing L m): ONE set, dip 1.48 cm/m = 0.85 deg (r17b; successive risers in a lane = terrace)
    riser_w=0.09,                         # riser width (m): rises over 8-10 cm, falls over the rest (dip slope down-current)
    cuesta_n=1.2,                         # stream-function noise weight before the staircase (levels per unit std)
    cuesta_q=0.25,                        # phase jump per stair level (periods): walls ~2 cm
    cuesta_w=2.0,                         # correlation length (m) of the psi noise: at 0.6 m the bed was a wall field (r17b)
    joint=(1.2, 2.5, 0.04, 0.025),        # joint spacing range (m), width, depth
    sand_along=5.5, sand_across=0.4,      # streamline average of B for the sand level: +-one main period, so the level keeps no saw
    crag_h=0.10,                          # colony crag-and-tail outcrop START height (m); bisected per colony until its footprint is bare
    crag_tail=0.8, crag_w=0.4,            # crag tail length / half-width sigma (m) (1.6 m tails made 3 m crag zones round every colony)
    crag_r=0.3, crag_max=0.45,            # footprint radius that must be exposed (R16), height cap (m)
    ramp_h=0.05, ramp_reach=1.2,          # rock-foot bed ramp (m, m)
    chk_foot=1.2,                         # pavement zone = farther than this from rock and off crags: L0 target + checks
    exposed=0.18,                         # exposed share (t < 1 cm) of the PAVEMENT ZONE (a surface-class mask, no camera gating)
    tau_a=0.03, tau_clip=(0.6, 1.4),      # shear term in the level (r17b: 0.06 x raw tau spanned 5 cm = all of the cuesta relief)
    band_rock_w=(1.4, 1.8), band_down=1.6, band_up=0.8,   # stretch: rubble 0.45-0.6 m up-current, 0.9-1.2 m lee (Fable widths)
    band_edge_w=0.8, band_crag_w=0.6, band_n=0.08,   # lever 2 sigma sources (m) and N break
    band_cut=(0.25, 0.6),                 # coarse above the first cut, rubble above the second
    rub_lift=0.5, rub_sink=0.45, rub_sep=0.42,         # lever 4: sand matrix lift (x clast height), clast sink fraction
    rib_a=0.10, rib_across=0.35, rib_lo=0.0, rib_hi=2.0,         # sand ribbons: the level DROPS by up to rib_a in starved lanes, -Nr in [0, 2] std (r17b K6)
    sand_smooth=0.12,                     # sand level smoothing (m), sand-covered cells only (0.30 refills the lanes)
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

def upstream_q(G, vx, vy, U, dist=6.0, step_m=0.1):
    """across-flow coordinate of the point `dist` m UPSTREAM along the streamline (~ stream function psi): constant along a
    streamline wherever the inflow is uniform, so a noise of q gives offsets that change only ACROSS the flow"""
    v = np.hypot(vx, vy) + 1e-9; ux, uy = vx / v, vy / v
    pi, pj = np.mgrid[0:G.ny, 0:G.nx].astype(float)
    for _ in range(int(dist / step_m)):
        ii = np.clip(pi, 0, G.ny - 1); jj = np.clip(pj, 0, G.nx - 1)
        dx = ndimage.map_coordinates(ux, [ii, jj], order=1, mode='nearest'); dy = ndimage.map_coordinates(uy, [ii, jj], order=1, mode='nearest')
        pj = pj - dx * step_m / G.r; pi = pi - dy * step_m / G.r
    X = G.x0 + pj * G.r; Y = G.y0 + pi * G.r; u = np.asarray(U, float) / np.hypot(*U)
    return -X * u[1] + Y * u[0]

def noise1d(q, w, rng):
    """smooth unit noise of q with correlation length ~w (m): cubic interpolation of a random lattice"""
    q0 = np.floor(q.min() / w) - 2; n = int(np.ceil((q.max() - q.min()) / w)) + 6
    lat = rng.standard_normal(n)
    return ndimage.map_coordinates(lat, [(q / w - q0).ravel()], order=3, mode='nearest').reshape(q.shape) / 0.75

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
    # normalise on WATER cells only: rock cells have no flow, so their noise is never averaged (std 1 vs ~0.1 in water);
    # normalising over all cells left N ~0.1 std on the open floor = straight unbroken risers (0.1.0 root of aspect ~1)
    wc = zf(solid.astype(float)) < 0.5
    Nc = (Nc - Nc[wc].mean()) / (Nc[wc].std() + 1e-9); Nc[~wc] = 0.0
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
    # stream function psi (v_x = dpsi/dy, v_y = -dpsi/dx) by least squares over water edges: constant along every streamline,
    # so offsets that are a function of psi change only ACROSS the flow (an upstream trace jumps in rock wakes)
    vxm, vym = np.where(s, 0, gx_), np.where(s, 0, gy_)
    er, ec, ev, eb = [], [], [], []; ne = 0
    for di, dj in ((0, 1), (1, 0)):
        a = fl[:ny - di, :nx - dj] & fl[di:, dj:]; I0, J0 = np.nonzero(a)
        k0 = idx[I0, J0]; k1 = idx[I0 + di, J0 + dj]; m = len(k0)
        if dj: rhs_e = -h * 0.5 * (vym[I0, J0] + vym[I0, J0 + 1])
        else: rhs_e = h * 0.5 * (vxm[I0, J0] + vxm[I0 + 1, J0])
        rr = np.arange(ne, ne + m); er += [rr, rr]; ec += [k1, k0]; ev += [np.ones(m), -np.ones(m)]; eb.append(rhs_e); ne += m
    A2 = sparse.csr_matrix((np.concatenate(ev), (np.concatenate(er), np.concatenate(ec))), shape=(ne, n))
    b2 = np.concatenate(eb); M = (A2.T @ A2).tolil(); M[0, 0] += 1.0; psi = np.zeros(s.shape)
    psi[fl] = spsolve(M.tocsc(), A2.T @ b2)
    psx = psi[fi, fj]
    Z = lambda A: ndimage.zoom(A, (G.ny / ny, G.nx / nx), order=1)[:G.ny, :G.nx]
    potential_flow_phi.psi = ndimage.zoom(psx, (G.ny / ny, G.nx / nx), order=3)[:G.ny, :G.nx]
    return Z(sp), Z(np.where(s, 0, gx_)), Z(np.where(s, 0, gy_)), ndimage.zoom(phx, (G.ny / ny, G.nx / nx), order=3)[:G.ny, :G.nx]

def saw(x, wr):
    """riser over [0, wr) of each period (smoothstep up), then a straight fall to 0 at 1: x in periods"""
    f = np.mod(x, 1.0)
    up = LF.sstep(0, wr, f); fall = np.clip((1 - f) / (1 - wr), 0, 1)
    return np.where(f < wr, up, fall)

def stair(x, n=3):
    """soft staircase: integer steps with flat treads; n passes of x - sin(2 pi x) / 2 pi sharpen the walls"""
    for _ in range(n): x = x - np.sin(2 * math.pi * x) / (2 * math.pi)
    return x

def broad(N, G, wc, across):
    """streak noise widened across the flow (isotropic blur << the 6 m along-flow length), renormalised on water"""
    Nb = ndimage.gaussian_filter(N, across / G.r); Nb = (Nb - Nb[wc].mean()) / (Nb[wc].std() + 1e-9); Nb[~wc] = 0.0
    return Nb

def bedrock17(G, rock, d_rock, s, N, U, BP, hills):
    """B = foot ramp + cuestas (risers facing up-current) + joints + low outcrops under free colonies (analytic in s, N, x, y)"""
    u = np.asarray(U, float) / np.hypot(*U)
    ramp = P['ramp_h'] * (1 - np.minimum(d_rock, P['ramp_reach']) / P['ramp_reach'])
    ben = np.zeros_like(s)
    for k, (h, L) in enumerate(P['cuesta']):
        # phase offset = soft STAIRCASE of the broad streak noise: segments ~0.5-1.5 m across, each a clean saw along the flow,
        # joined by flow-parallel walls where the level changes (0.1.0 used 1.5*N raw at 0.25 m across = a riser every streak)
        off = stair(P['cuesta_n'] * N[k]) * P['cuesta_q']
        ben += h * saw(s / L + off + BP['ph'][k], P['riser_w'] / L)
    ben -= sum(h for h, L in P['cuesta']) * 0.5
    jn = np.zeros_like(s); smin, smax, jw, jd = P['joint']
    wob = ndimage.map_coordinates(ndimage.gaussian_filter(BP['wob'], 1.5), [np.mod(G.Y / 0.8, 63), np.mod(G.X / 0.8, 63)], order=3, mode='wrap')
    for q_, ang in enumerate((0.0, math.radians(70))):
        d_ = np.array([u[0] * math.cos(ang) - u[1] * math.sin(ang), u[0] * math.sin(ang) + u[1] * math.cos(ang)])
        a_ = -(G.X * d_[1]) + G.Y * d_[0]
        q = np.mod(a_ / BP['jsp'][q_] + 0.6 * wob + BP['jph'][q_], 1.0); dq = np.minimum(q, 1 - q) * BP['jsp'][q_]
        jn = np.maximum(jn, jd * (1 - LF.sstep(0, jw / 2, dq)))
    sw = np.zeros_like(s)
    for hl in hills:
        x, y = hl[0], hl[1]; hh = hl[2] if len(hl) > 2 else P['crag_h']
        aa = (G.X - x) * u[0] + (G.Y - y) * u[1]; bb = -(G.X - x) * u[1] + (G.Y - y) * u[0]
        # crag and tail: steep up-current face (0.25 m), long down-current tail (1.6 m), so the outcrop's edges face the way
        # the cuestas' do (a symmetric gaussian made crisp edges on its lee side)
        sa = np.where(aa < 0, 0.25, P['crag_tail'])
        sw = np.maximum(sw, hh * np.exp(-(aa / sa) ** 2 / 2 - (bb / P['crag_w']) ** 2 / 2))
    bedrock17.sw = sw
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
    q = potential_flow_phi.psi / max(np.hypot(*U), 1e-9)   # metres across the current, constant along streamlines
    nrng = np.random.default_rng(seed + 9)
    Nb = np.stack([noise1d(q, P['cuesta_w'], nrng) for _ in P['cuesta']])   # per cuesta set, a noise of the streamline coordinate
    Bc = bedrock17(Gc, rockc, drc, s, Nb, U, BP, hills)[0]; cragc = bedrock17.sw
    _, (fi_, fj_) = ndimage.distance_transform_edt(rockc, return_indices=True)   # rock cells take the nearest water bed
    S0 = lic(Gc, vx, vy, Bc[fi_, fj_], P['sand_along'], 0.1, P['sand_across']) - P['tau_a'] * np.clip(tau, *P['tau_clip'])
    # sand RIBBONS (r17b build B): the level drops in starved lanes along the streak noise, so bedrock shows as flow-aligned
    # lanes with a riser head; one-sided, so the visible sand stays nearly flat. A cuesta under a flat level alone exposes
    # strips along the riser = across the flow (r17b K3: axis 55 deg).
    if P['rib_a'] > 0:
        Nr = broad(N, Gc, ~rockc, P['rib_across'])
        S0 = S0 - P['rib_a'] * LF.sstep(P['rib_lo'], P['rib_hi'], -Nr)
    m = ~rockc & (drc > P['chk_foot']) & (cragc < 0.02); lo, hi = -0.3, 0.3
    for _ in range(12):
        L0 = 0.5 * (lo + hi); tc = VN.transport(Bc, L0 + S0, vx, vy, tau, Gc.r)
        sh = float(((tc < 0.01) & m).sum() / m.sum())
        if sh > P['exposed']: lo = L0
        else: hi = L0
    # R16 (Fable r17 sec 5.2): raise each colony's crag until the process itself exposes its footprint (no forced pads)
    hills = [[x, y, P['crag_h']] for (x, y) in hills]; nfix = 0
    for it_ in range(6):
        bad = []
        for k_, (x, y, hh) in enumerate(hills):
            dsk = (Gc.X - x) ** 2 + (Gc.Y - y) ** 2 < P['crag_r'] ** 2
            tm = float(np.percentile(tc[dsk & ~rockc], 90)) if (dsk & ~rockc).any() else 0.0
            if tm > 0.01 and hh < P['crag_max']: bad.append(k_); hills[k_][2] = min(P['crag_max'], hh + tm + 0.01)
        if not bad: break
        nfix += len(bad)
        Bc = bedrock17(Gc, rockc, drc, s, Nb, U, BP, hills)[0]; cragc = bedrock17.sw
        tc = VN.transport(Bc, L0 + S0, vx, vy, tau, Gc.r)
    r16 = []
    for (x, y, hh) in hills:
        dsk = ((Gc.X - x) ** 2 + (Gc.Y - y) ** 2 < P['crag_r'] ** 2) & ~rockc
        r16.append(bool(not dsk.any() or np.percentile(tc[dsk], 90) <= 0.01))
    log(f'R16 crags: {sum(r16)}/{len(r16)} footprints bare after {it_ + 1} rounds; heights {[round(h[2], 2) for h in hills]}')
    Sc = Bc + tc
    sigc = bands17(Gc, rockc, cragc, tc, N, vx, vy) if P.get('lever', 2) >= 2 else np.zeros_like(tc)
    log(f'sand: L0 {L0:.3f}, exposed {sh*100:.1f} % of the pavement zone ({time.time()-t0:.0f} s)')
    np.savez_compressed(os.path.join(out, 'coarse17.npz'), rock=rockc, d_rock=drc, t=tc, B=Bc, crag=cragc, vx=vx, vy=vy, s=s, bounds=np.array(fb), res=Gc.r,
                        hills=np.array(hills).reshape(-1, 2))
    # detail grid. Coarse arrays are read with the COARSE grid's world->index map (0.1.0 used the detail grid's map, so the tile
    # showed a 4x-shrunk patch of the lagoon away from its bounds: s grew 3.7 m per metre and the cuestas came out 4x too close)
    G = LF.Grid(bounds, res) if bounds else Gc
    smp0 = lambda A, o=1: Gc.sample(A, G.X.ravel(), G.Y.ravel(), order=o).reshape(G.ny, G.nx)
    top, rock, d_rock = (smp0(topc), smp0(rockc.astype(float)) > 0.5, smp0(drc)) if bounds else (topc, rockc, drc)   # rock outline from the 5 cm raster (a 1 cm splat raster has holes)
    smp = lambda A, o=1: Gc.sample(A, G.X.ravel(), G.Y.ravel(), order=o).reshape(G.ny, G.nx) if bounds else A
    sF, NF = (smp(s, 3), smp(N, 3)) if bounds else (s, N)
    NbF = np.stack([smp(a, 3) for a in Nb]) if bounds else Nb
    B, ben, jn = bedrock17(G, rock, d_rock, sF, NbF, U, BP, hills)
    # sand LEVEL: Sc = Bc + tc copies the coarse bed wherever the sand is thin, so the 5 cm joints/risers came back as 3-5 cm
    # bumps in the fine sand surface. The level is taken from sand-covered cells only (normalised convolution, 0.12 m), which
    # also carries it across bare cells at the edge height; the fine bed then shows above it with its own riser and dip slope.
    wsd = ((tc > 0.004) & ~rockc).astype(float); k = P['sand_smooth'] / Gc.r
    Lc = ndimage.gaussian_filter(Sc * wsd, k) / np.maximum(ndimage.gaussian_filter(wsd, k), 1e-6)
    Lc = np.where(ndimage.gaussian_filter(wsd, k) > 1e-4, Lc, Bc)
    S = smp(Lc, 3) if bounds else Lc
    z = np.maximum(B, S); z, t = slump(G, z, B, rock)
    sigF = smp(sigc); pieces = []
    if P.get('lever', 2) >= 4:   # OFF by default: 0.4.1 in-frame = river-pebble cobble fields (see FLOOR.md)
        pieces, lift = rubble17(G, dict(sigma=sigF, rock=rock, z=z), np.random.default_rng(seed + 33))
        z = z + lift; z, t = slump(G, z, B, rock)
        log(f'rubble: {len(pieces)} clasts')
    expo = (t < 0.01) & ~rock
    F = dict(z=z, zp=B, t=t, s=sF, N=NF, sp=smp(sp), vx=smp(vx), vy=smp(vy), tau=smp(tau), rock=rock, top=top, expo=expo, ben=ben, jn=jn, crag=bedrock17.sw, d_rock=d_rock, sigma=sigF)
    log(f'detail {G.nx}x{G.ny} at {res} m ({time.time()-t0:.0f} s)')
    return G, F, dict(version=VERSION, bounds=bounds, res=res, U=U, hills=hills, L0=L0, exposed=sh, r16=r16, _pieces=pieces)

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
    r = {}; res = G.r; rock = F['rock']; vx, vy = F['vx'], F['vy']
    expo = ((np.clip(F['t'] - F['jn'], 0, None) < 0.01) & ~rock) if 'jn' in F else F['expo']   # joint-free pavement mask
    # PAVEMENT zone = open floor outside the rock-foot band (0.6 m) and colony crags (> 2 cm): those zones get the rubble aprons
    # (levers 2 + 4), so their sand forms (horseshoe scour, lee drift) are judged there, not as pavement outlines
    pz = (F['d_rock'] > P['chk_foot']) & (F['crag'] < 0.02) if 'crag' in F else ~rock
    r['pavement_zone_share'] = round(float(pz.sum() / max(1, (~rock).sum())), 2)
    expo = expo & pz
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
    # edges. face = outward normal . flow: < 0 = the edge looks UP-current (the riser side), > 0 = down-current (dip side).
    # (0.1.0 read the sign the other way round, so both facing numbers were inverted.) Facing ratios count front/back edges only
    # (|face| > 0.5); side walls along the flow are neither. Joints are sand-filled 2.5 cm lines INSIDE pavement: the edge mask
    # is taken on the joint-free bed (t + jn), so a joint does not count as a pavement edge (measurement only, geometry unchanged).
    expo_e = expo
    edge = expo_e & ~ndimage.binary_erosion(expo_e)
    gyE, gxE = np.gradient(ndimage.gaussian_filter(expo_e.astype(float), 2), res)
    nl = np.hypot(gxE, gyE) + 1e-9
    face = -(gxE * vx + gyE * vy) / nl / (np.hypot(vx, vy) + 1e-9)
    # crisp / feather by sand thickness sampled OUTWARD along the edge normal (Fable r17 sec 1.5): crisp = >= 2 cm within 0.10 m
    # (a riser with sand half way up); feather = still < 2 cm at 0.30 m (a film thinning over 0.5-1.5 m); between = soft.
    edge &= ndimage.binary_erosion(pz, iterations=2)
    I, J = np.nonzero(edge); nox = (-gxE / nl)[I, J]; noy = (-gyE / nl)[I, J]
    tj = np.clip(F['t'] - F.get('jn', 0), 0, None)
    tout = lambda d: ndimage.map_coordinates(tj, [I + noy * d / res, J + nox * d / res], order=1, mode='nearest')
    crisp1 = tout(0.10) >= 0.02; feath1 = tout(0.30) < 0.02
    crisp = np.zeros_like(edge); crisp[I, J] = crisp1; feath = np.zeros_like(edge); feath[I, J] = feath1
    ne = max(1, edge.sum())
    r['edge_crisp_share'] = round(float(crisp.sum() / ne), 2)      # bar 0.20-0.35
    r['edge_feather_share'] = round(float(feath.sum() / ne), 2)    # bar >= 0.50
    cf = crisp & (np.abs(face) > 0.5); ff = feath & (np.abs(face) > 0.5)
    r['crisp_facing_up'] = round(float((face[cf] < 0).mean()), 2) if cf.any() else None      # bar >= 0.8
    r['feather_facing_down'] = round(float((face[ff] > 0).mean()), 2) if ff.any() else None  # bar >= 0.8
    k15 = max(1, int(0.15 / res)); zmax = ndimage.maximum_filter(F['z'], size=2 * k15 + 1)
    lip = (zmax - F['z'])[crisp]
    r['lip_median_cm'] = round(float(np.median(lip)) * 100, 1) if crisp.any() else None
    r['exposed_share'] = round(float(F['expo'].sum() / max(1, (~rock).sum())), 3)
    return r

# ---------------- revised checks (r17b): lanes on the coarse whole floor, edges on the fine tile ----------------
def comp_shapes(lab, n, res, xs, ys, vx, vy, min_a=1.0, inset=None, curv=False):
    """per component >= min_a m2: area, aspect, axis vs local flow (deg), outline curvature CV"""
    from skimage import measure
    out = []
    objs = ndimage.find_objects(lab)
    for k in range(1, n + 1):
        sl = objs[k - 1]
        if sl is None: continue
        sub = lab[sl] == k; a = sub.sum() * res * res
        if a < min_a: continue
        if inset is not None and (sl[0].start < inset or sl[1].start < inset or sl[0].stop > lab.shape[0] - inset or sl[1].stop > lab.shape[1] - inset): continue
        I, J = np.nonzero(sub); I = I + sl[0].start; J = J + sl[1].start
        pts = np.c_[xs[J], ys[I]]; ev, evec = np.linalg.eigh(np.cov((pts - pts.mean(0)).T))
        fv = np.array([vx[I, J].mean(), vy[I, J].mean()]); fv /= np.linalg.norm(fv) + 1e-9
        cv = None
        if curv:
            cs = measure.find_contours(np.pad(sub.astype(float), 1), 0.5)
            cc = max(cs, key=len)[::2] if cs else []
            if len(cc) > 20:
                d1 = np.gradient(cc, axis=0); d2 = np.gradient(d1, axis=0)
                kap = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]) / (np.hypot(d1[:, 0], d1[:, 1]) ** 3 + 1e-9)
                kap = ndimage.gaussian_filter1d(kap, 2, mode='wrap'); cv = float(kap.std() / (kap.mean() + 1e-9))
        out.append((a, math.sqrt(ev[1] / max(ev[0], 1e-9)), math.degrees(math.acos(min(1, abs(float(evec[:, 1] @ fv))))), cv))
    return out

def checks_lanes(C):
    """b, c (+ curvature CV): pavement-zone exposure components on the coarse whole floor, >= 1 m2, >= 3 m inside the domain"""
    res = float(C['res']); b = C['bounds']; rock = C['rock']
    pz = ~rock & (C['d_rock'] > P['chk_foot']) & (C['crag'] < 0.02); expo = (C['t'] < 0.01) & pz
    lab, n = ndimage.label(expo)
    xs = b[0] + np.arange(rock.shape[1]) * res; ys = b[1] + np.arange(rock.shape[0]) * res
    cs = comp_shapes(lab, n, res, xs, ys, C['vx'], C['vy'], 1.0, int(3.0 / res), curv=True)
    r = {'lane_components': len(cs)}
    if cs:
        A = np.array([c[0] for c in cs]); As = np.array([c[1] for c in cs]); Ax = np.array([c[2] for c in cs])
        wmed = lambda v: float(v[np.argsort(v)][np.searchsorted(np.cumsum(A[np.argsort(v)]) / A.sum(), 0.5)])
        r['lane_aspect_aw_median'] = round(wmed(As), 2)                     # bar >= 3
        r['lane_area_aspect_ge3'] = round(float(A[As >= 3].sum() / A.sum()), 2)   # bar >= 0.60
        r['lane_axis_aw_median_deg'] = round(wmed(Ax), 1)                    # bar <= 20
        cv = [c[3] for c in cs if c[3] is not None]
        r['lane_curv_cv_median'] = round(float(np.median(cv)), 2) if cv else None   # bar >= 1.0
    r['pz_exposed_whole'] = round(float(expo.sum() / max(1, pz.sum())), 3)
    return r

def checks17b(G, F, U):
    """a, d-i on the fine tile (fable_floor_method_r17b.md table)"""
    r = {}; res = G.r; rock = F['rock']; vx, vy = F['vx'], F['vy']; v = np.hypot(vx, vy) + 1e-9; t = F['t']; z = F['z']
    pz = (F['d_rock'] > P['chk_foot']) & (F['crag'] < 0.02) & ~rock
    tj = np.clip(t - F['jn'], 0, None); expo = (tj < 0.01) & pz
    lab, n = ndimage.label(expo)
    if n:
        sizes = ndimage.sum(expo, lab, range(1, n + 1)) * res * res
        expo &= np.isin(lab, 1 + np.nonzero(sizes >= 0.3)[0]); lab, n = ndimage.label(expo)
    r['a_tile_pz_exposed'] = round(float(expo.sum() / max(1, pz.sum())), 3)       # precondition 0.12-0.25
    r['pz_share'] = round(float(pz.sum() / max(1, (~rock).sum())), 2)
    edge = expo & ~ndimage.binary_erosion(expo) & ndimage.binary_erosion(pz, iterations=2)
    edge[:3] = edge[-3:] = False; edge[:, :3] = edge[:, -3:] = False
    gy, gx = np.gradient(ndimage.gaussian_filter(expo.astype(float), 2), res); nl = np.hypot(gx, gy) + 1e-9
    I, J = np.nonzero(edge)
    if not len(I): return r
    nox = (-gx / nl)[I, J]; noy = (-gy / nl)[I, J]; fc = (-(gx * vx + gy * vy) / nl / v)[I, J]
    so = lambda A, d: ndimage.map_coordinates(A, [I + noy * d / res, J + nox * d / res], order=1, mode='nearest')
    crisp = so(tj, 0.10) >= 0.02; feath = so(tj, 0.30) < 0.02; front = fc < -0.5; side = np.abs(fc) <= 0.5
    L = lab[I, J]; sv = F['s']
    smin = np.asarray(ndimage.minimum(sv, lab, range(1, n + 1))); smax = np.asarray(ndimage.maximum(sv, lab, range(1, n + 1)))
    pos = (sv[I, J] - smin[L - 1]) / np.maximum(smax[L - 1] - smin[L - 1], 1e-6)
    k15 = int(0.15 / res); lip = ndimage.maximum_filter(z, size=2 * k15 + 1)[I, J] - so(z, 0.10)
    r['d_crisp_in_up40'] = round(float((pos[crisp] < 0.4).mean()), 2) if crisp.any() else None   # >= 0.90
    r['e_wall_share'] = round(float((crisp & side).mean()), 2)                                    # <= 0.10
    r['f_front_crisp'] = round(float(crisp[front].mean()), 2) if front.any() else None            # >= 0.50
    r['g_front_lip_2_6cm'] = round(float(((lip >= 0.02) & (lip <= 0.06))[front].mean()), 2) if front.any() else None   # >= 0.40
    r['h_noncrisp'] = round(float((~crisp).mean()), 2)                                            # >= 0.65
    r['h_feather'] = round(float(feath.mean()), 2); r['h_soft'] = round(float((~crisp & ~feath).mean()), 2)
    sand = pz & (t > 0.03); gyz, gxz = np.gradient(ndimage.gaussian_filter(z, 4), res)
    r['i_sand_slope_p95_deg'] = round(float(np.degrees(np.arctan(np.percentile(np.hypot(gxz, gyz)[sand], 95)))), 1) if sand.any() else None  # <= 7
    lab2, n2 = ndimage.label(expo); cs = comp_shapes(lab2, n2, res, G.xs, G.ys, vx, vy, 1.0)
    r['tile_components'] = [(round(c[0], 1), round(c[1], 1), round(c[2])) for c in sorted(cs, reverse=True)[:4]]
    return r

def checks_bands(G, F, nper=24):
    """lever 2: transects outward from each rock foot read rock, rubble, coarse, fine in order, each band >= 0.4 m (r17 sec 2)"""
    rock = F['rock']; sg = F.get('sigma'); r = {}
    if sg is None: return r
    c1, c2 = P['band_cut']; pav = (F['t'] - F['jn']) < 0.01
    cls = np.where(sg > c2, 1, np.where(sg > c1, 2, 3)); cls[pav & ~rock & (sg <= c2)] = 0   # 0 pavement, 1 rubble (on any bed), 2 coarse, 3 fine
    lab, n = ndimage.label(rock); ok = []; widths = {1: [], 2: []}
    gy, gx = np.gradient(ndimage.gaussian_filter(rock.astype(float), 3), G.r); nl = np.hypot(gx, gy) + 1e-9
    for k in range(1, n + 1):
        comp = lab == k
        if comp.sum() * G.r ** 2 < 0.05: continue
        edge = comp & ~ndimage.binary_erosion(comp); I, J = np.nonzero(edge)
        if len(I) < nper: continue
        sel = np.linspace(0, len(I) - 1, nper * 3).astype(int)[::3]
        for i0, j0 in zip(I[sel], J[sel]):
            nx_, ny_ = -gx[i0, j0] / nl[i0, j0], -gy[i0, j0] / nl[i0, j0]
            d = np.arange(1, int(3.0 / G.r)) * G.r
            ii = np.round(i0 + ny_ * d / G.r).astype(int); jj = np.round(j0 + nx_ * d / G.r).astype(int)
            inside = (ii >= 0) & (ii < G.ny) & (jj >= 0) & (jj < G.nx)
            if inside.sum() < len(d) * 0.9: continue
            ii, jj = ii[inside], jj[inside]; rk = rock[ii, jj]
            if rk[:int(0.15 / G.r)].any() and rk[int(0.15 / G.r):].any(): continue   # ray re-enters rock: skip
            seq = cls[ii, jj][~rk]
            if not len(seq): continue
            runs = []; cur = seq[0]; ln = 0
            for c in seq:
                if c == cur: ln += 1
                else: runs.append((cur, ln * G.r)); cur = c; ln = 1
            runs.append((cur, ln * G.r))
            big = [(c, l) for c, l in runs if l >= 0.08]                    # ignore flecks under 8 cm (N break)
            order = [c for c, l in big if c != 0]
            order = [c for q, c in enumerate(order) if q == 0 or c != order[q - 1]]   # a band split by pavement is still one band
            mono = all(order[q] <= order[q + 1] for q in range(len(order) - 1))
            w = {c: sum(l for cc, l in big if cc == c) for c in (1, 2)}
            widths[1].append(w[1]); widths[2].append(w[2])
            ok.append(mono and order[:3] == [1, 2, 3] and w[1] >= 0.4 and w[2] >= 0.4)
            if os.environ.get('BAND_DEBUG'): print('transect', ok[-1], [(int(c), round(l, 2)) for c, l in big])
    r['band_transects'] = len(ok)
    r['band_transects_pass'] = round(float(np.mean(ok)), 2) if ok else None     # bar: all ordered; report share
    r['band_rubble_w_p50'] = round(float(np.median(widths[1])), 2) if widths[1] else None
    r['band_coarse_w_p50'] = round(float(np.median(widths[2])), 2) if widths[2] else None
    return r

BARS = dict(a_tile_pz_exposed=(0.12, 0.25), lane_aspect_aw_median=(3, None), lane_area_aspect_ge3=(0.6, None), lane_axis_aw_median_deg=(None, 20),
            lane_curv_cv_median=(1.0, None), d_crisp_in_up40=(0.9, None), e_wall_share=(None, 0.10), f_front_crisp=(0.5, None),
            g_front_lip_2_6cm=(0.4, None), h_noncrisp=(0.65, None), i_sand_slope_p95_deg=(None, 7), streak_vs_flow_p90_deg=(None, 15))

def verdict(r):
    out = {}
    for k, (lo, hi) in BARS.items():
        v = r.get(k)
        out[k] = None if v is None else bool((lo is None or v >= lo) and (hi is None or v <= hi))
    return out

# ---------------- lever 2: bands = one ordered coordinate sigma (Fable r17 sec 2) ----------------
def flow_distance(G, src_w, vx, vy, max_norm=1.2):
    """normalised flow distance d/w from sources: src_w = w (m) on source cells, 0 elsewhere. Steps cost |e| with the along-flow
    part stretched: downstream / 2, upstream / 0.6 (so a band reaches 2x as far down-current and 0.6x up-current)"""
    v = np.hypot(vx, vy) + 1e-9; ux, uy = vx / v, vy / v
    D = np.where(src_w > 0, 0.0, np.inf); W = np.where(src_w > 0, src_w, 0.0)
    dirs = [(di, dj) for di in (-1, 0, 1) for dj in (-1, 0, 1) if di or dj]
    for _ in range(400):
        changed = False
        for di, dj in dirs:
            # candidate for p from neighbour q = p - e: displacement p - q = e = (dj, di) cells
            Dn = np.roll(np.roll(D, di, 0), dj, 1); Wn = np.roll(np.roll(W, di, 0), dj, 1)
            a = (dj * ux + di * uy) * G.r; c = (-dj * uy + di * ux) * G.r
            cost = np.hypot(np.where(a > 0, a / P['band_down'], a / P['band_up']), c)
            cand = Dn + cost / np.maximum(Wn, 1e-6)
            better = (cand < D - 1e-9) & (cand < max_norm)
            if better.any():
                D = np.where(better, cand, D); W = np.where(better, Wn, W); changed = True
        if not changed: break
    return D

def bands17(Gc, rockc, cragc, tc, N, vx, vy):
    """sigma on the coarse grid: rock feet (w = 1.2 r_eq, 1.2-1.8 m), exposure edges (0.8 m), crags (0.8 m); broken by N"""
    lab, n = ndimage.label(rockc); area = np.asarray(ndimage.sum(rockc, lab, range(1, n + 1))) * Gc.r ** 2
    weq = np.clip(1.2 * np.sqrt(area / math.pi), *P['band_rock_w'])
    foot = ndimage.binary_dilation(rockc) & ~rockc
    _, (fi, fj) = ndimage.distance_transform_edt(~rockc, return_indices=True); near = lab[fi, fj]
    src = np.zeros_like(tc); src[foot] = weq[near[foot] - 1]
    sig = np.clip(1.0 - flow_distance(Gc, src, vx, vy), 0, 1)                     # rock feet: rubble, then coarse
    expo = (tc < 0.01) & ~rockc; eedge = ndimage.binary_dilation(expo) & ~expo & ~rockc
    # exposure edges shed coarse lag, not rubble: their sigma peaks just under the rubble cut
    se = np.clip(1.0 - flow_distance(Gc, np.where(eedge, P['band_edge_w'], 0.0), vx, vy), 0, 1) * (P['band_cut'][1] - 0.02)
    cr = (cragc > 0.02) & ~rockc
    sc = np.clip(1.0 - flow_distance(Gc, np.where(cr & ~ndimage.binary_erosion(cr), P['band_crag_w'], 0.0), vx, vy), 0, 1)
    sig = np.maximum(sig, np.maximum(se, sc)) + P['band_n'] * N
    sig[rockc] = 1.0
    return np.clip(sig, 0, 1.2)

# ---------------- lever 4: rubble = packed superellipsoid clasts in the rubble band (Fable r17 sec 4) ----------------
def superellipsoid(a, b, c, e, rng, nu=16, nv=10):
    """closed superellipsoid mesh (exponent e ~2.3-2.8 = rounded block), two 8 % lumps; -> V (n,3), F (m,3); base at z = -c"""
    u = np.linspace(-math.pi, math.pi, nu, endpoint=False); v = np.linspace(-math.pi / 2, math.pi / 2, nv)
    U_, V_ = np.meshgrid(u, v); p = 2.0 / e
    sp = lambda w: np.sign(w) * np.abs(w) ** p
    X = a * sp(np.cos(V_)) * sp(np.cos(U_)); Y = b * sp(np.cos(V_)) * sp(np.sin(U_)); Z = c * sp(np.sin(V_))
    P_ = np.stack([X, Y, Z], -1).reshape(-1, 3)
    for _ in range(2):
        d = rng.normal(size=3); d /= np.linalg.norm(d); w = np.exp(-((P_ / [a, b, c] - d) ** 2).sum(1) / 0.5)
        P_ = P_ * (1 + 0.08 * w)[:, None]
    F_ = []
    for i in range(nv - 1):
        for j in range(nu):
            k0 = i * nu + j; k1 = i * nu + (j + 1) % nu; k2 = k0 + nu; k3 = k1 + nu
            F_ += [(k0, k1, k3), (k0, k3, k2)]
    return P_, np.array(F_)

def rubble17(G, F, rng):
    """Poisson-disc pack in sigma > 0.6: D log-graded 28 cm (sigma 1) -> 6 cm (0.6), radius 0.55 D, big first; pieces < 8 cm are left
    to the coarse flecks. Returns pieces + a sand-matrix lift (40-60 % of clast height inside the pack)"""
    sg = F['sigma']; rock = F['rock']; c2 = P['band_cut'][1]
    band = (sg > c2) & ~rock
    D_of = lambda s_: np.exp(np.log(0.06) + (np.log(0.28) - np.log(0.06)) * np.clip((s_ - c2) / (1 - c2), 0, 1) ** 0.6)
    I, J = np.nonzero(band)
    if not len(I): return [], np.zeros_like(F['z'])
    n = min(len(I), int(band.sum() * G.r ** 2 / 0.0025))          # ~1 candidate per 5 x 5 cm
    pick = rng.choice(len(I), n, replace=False); ci, cj = I[pick], J[pick]
    x = G.xs[cj] + rng.uniform(-.5, .5, n) * G.r; y = G.ys[ci] + rng.uniform(-.5, .5, n) * G.r
    D = D_of(sg[ci, cj]) * rng.uniform(0.85, 1.15, n)
    keep = D >= 0.08; x, y, D = x[keep], y[keep], D[keep]
    o = np.argsort(-D); x, y, D = x[o], y[o], D[o]
    cell = 0.16; grid = {}; acc = []
    for k in range(len(D)):
        gx, gy = int(x[k] // cell), int(y[k] // cell); ok = True
        for dx in (-2, -1, 0, 1, 2):
            for dy in (-2, -1, 0, 1, 2):
                for q in grid.get((gx + dx, gy + dy), ()):
                    if (x[q] - x[k]) ** 2 + (y[q] - y[k]) ** 2 < (P['rub_sep'] * (D[q] + D[k])) ** 2: ok = False; break
                if not ok: break
            if not ok: break
        if ok: acc.append(k); grid.setdefault((gx, gy), []).append(k)
    pieces = []; lift = np.zeros_like(F['z']); hsum = np.zeros_like(F['z'])
    for k in acc:
        a = D[k] / 2; b = a * rng.uniform(0.7, 0.8); c = a * rng.uniform(0.6, 0.75)
        pieces.append(dict(x=float(x[k]), y=float(y[k]), a=a, b=b, c=c, e=float(rng.uniform(2.3, 2.8)), yaw=float(rng.uniform(0, 2 * math.pi)),
                           tilt=rng.normal(0, 0.12, 2)))
        i, j = G.ij(x[k], y[k]); i, j = int(round(i)), int(round(j))
        if 0 <= i < G.ny and 0 <= j < G.nx: hsum[i, j] += 2 * c; lift[i, j] += 1
    # sand matrix lifted to ~half the local clast height across the pack (one low mound with crowns)
    k_ = 0.12 / G.r; den = ndimage.gaussian_filter(lift, k_); hm = ndimage.gaussian_filter(hsum, k_) / np.maximum(den, 1e-6)
    cover = np.clip(den / max(den.max(), 1e-6) * 4, 0, 1)
    return pieces, np.where(rock, 0.0, P['rub_lift'] * hm * cover * band)

# ---------------- output stage: the key frame rig loads this like layered_floor (rig_floor.add) ----------------
def outputs17(G, F, out, meta):
    """fields.npz (pav/rub/hash/fine weights, ripple, t, bed, z) + floor_soft.glb / floor_hard.glb (+ _w.npy). Lever 1 has two classes:
    pavement (dust fades in over 0-2 cm of sand, r17 sec 1.6) and fine sand; rubble/hash stay 0 until levers 2 and 4."""
    t = F['t']; rock = F['rock']
    pav = 1.0 - LF.sstep(0.0, 0.02, t); pav[rock] = 1.0
    zero = np.zeros_like(t); sg = F.get('sigma', zero); c1, c2 = P['band_cut']
    rubw = LF.sstep(c2 - 0.03, c2 + 0.03, sg); hashw = LF.sstep(c1 - 0.03, c1 + 0.03, sg) - rubw
    # rubble lies ON the bed (sand or bare pavement) in its band; pavement shows elsewhere; coarse/fine split the sand
    rub = np.where(rock, 0.0, rubw); pav = pav * (1 - rub); pav[rock] = 1.0
    hsh = (1 - pav - rub) * np.clip(hashw, 0, 1); fine = np.clip(1.0 - pav - rub - hsh, 0, 1)
    ripple = np.where(rock, 0.0, LF.sstep(0.03, 0.08, t))   # rig ripples (SANDM) only on thick sand until lever 3 lands
    ripple = ripple * fine / np.maximum(fine + hsh + rub, 1e-6)   # r17 sec 2.4: coarse sand has no ripples
    flds = dict(z=F['z'], pav=pav, rub=rub, hash=hsh, fine=fine, ripple=ripple, sigma=sg, t=t, bed=F['zp'], rock_top=np.where(rock, F['top'], -9.0), hard=(pav > 0.5).astype(float))
    np.savez_compressed(os.path.join(out, 'fields.npz'), bounds=np.array((G.x0, G.y0, G.x0 + (G.nx - 1) * G.r, G.y0 + (G.ny - 1) * G.r), float), res=G.r, **flds)
    sand_lin = np.array((0.86, 0.80, 0.69)) ** 2.2; pav_lin = sand_lin * 0.68   # in-frame value targets r17 sec 2.3 (pavement x0.68)
    A = (pav[..., None] * pav_lin + rub[..., None] * sand_lin * 0.5 + hsh[..., None] * sand_lin * 0.82 + fine[..., None] * sand_lin).reshape(-1, 3)
    W = np.stack([pav, rub, hsh, fine], -1).reshape(-1, 4)
    hq = flds['hard']; hq4 = (hq[:-1, :-1] + hq[:-1, 1:] + hq[1:, 1:] + hq[1:, :-1]) / 4
    for nm, mfn in (('floor_soft', lambda st: hq4 < 0.5), ('floor_hard', lambda st: hq4 >= 0.5)):
        V, Fc, used = LF.grid_mesh(G, F, mfn, 1)
        if len(Fc) == 0: continue
        LF.write_glb(os.path.join(out, nm + '.glb'), V, Fc, col=np.c_[A[used], np.ones(len(used))], extra=W[used], name=nm)
        meta[nm + '_tris'] = int(len(Fc))
    pcs = meta.pop('_pieces', [])
    if pcs:
        rng = np.random.default_rng(77); Vs = []; Fs = []; Cs = []; o = 0
        rock_lin = np.array((0.52, 0.50, 0.46)) ** 2.2 * 0.85; dust_lin = sand_lin * 0.9
        for pc in pcs:
            big = pc['a'] * 2 > 0.12
            V, Fm = superellipsoid(pc['a'], pc['b'], pc['c'], pc['e'], rng, *( (24, 14) if big else (12, 8) ))
            cy, sy = math.cos(pc['yaw']), math.sin(pc['yaw']); tx, ty = pc['tilt']
            V = np.c_[cy * V[:, 0] - sy * V[:, 1], sy * V[:, 0] + cy * V[:, 1], V[:, 2] + tx * V[:, 0] + ty * V[:, 1]]
            zb = float(G.sample(F['z'], pc['x'], pc['y'])[0])
            V = V + [pc['x'], pc['y'], zb + pc['c'] * (1 - 2 * P['rub_sink'])]
            top = np.clip((V[:, 2] - V[:, 2].min()) / max(np.ptp(V[:, 2]), 1e-6), 0, 1) ** 3
            C = rock_lin * (1 - 0.5 * top[:, None]) + dust_lin * 0.5 * top[:, None]
            Vs.append(V); Fs.append(Fm + o); Cs.append(np.c_[C, np.ones(len(V))]); o += len(V)
        LF.write_glb(os.path.join(out, 'rubble.glb'), np.vstack(Vs), np.vstack(Fs), col=np.vstack(Cs), name='floor_rubble')
        meta['rubble_tris'] = int(sum(len(f) for f in Fs)); meta['rubble_n'] = len(pcs)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('manifest'); ap.add_argument('pieces'); ap.add_argument('--out', required=True)
    ap.add_argument('--bounds', default=''); ap.add_argument('--rig', action='store_true', help='write fields.npz + floor glbs for rig_floor'); ap.add_argument('--res', type=float, default=0.0125); ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--set', action='append', default=[])
    a = ap.parse_args()
    for kv in a.set:
        k, v = kv.split('='); P[k] = json.loads(v)
    man = json.load(open(a.manifest)); b = tuple(float(v) for v in a.bounds.split(',')) if a.bounds else None
    G, F, meta = build17(man, a.pieces, a.out, b, a.res, a.seed)
    C = dict(np.load(os.path.join(a.out, 'coarse17.npz')))
    old = checks17(G, F, meta['U'])
    ck = dict(streak_vs_flow_p90_deg=old['streak_vs_flow_p90_deg'], exposed_share_tile=old['exposed_share'])
    ck.update(checks_lanes(C)); ck.update(checks17b(G, F, meta['U'])); ck.update(checks_bands(G, F)); ck['pass'] = verdict(ck)
    meta['checks'] = ck
    pcs = meta.get('_pieces', [])
    if pcs:
        Ds = np.array([2 * p_['a'] for p_ in pcs]); ck['rub_n'] = len(pcs)
        ck['rub_D84_D16'] = round(float(np.percentile(Ds, 84) / np.percentile(Ds, 16)), 2)      # bar >= 3
        near = (F['d_rock'] > 0) & (F['d_rock'] <= 0.4) & ~F['rock']
        cov = np.zeros_like(F['z'])
        for p_ in pcs:
            i, j = G.ij(p_['x'], p_['y']); i, j = int(round(i)), int(round(j)); rr = int(math.ceil(p_['a'] / G.r))
            if 0 <= i < G.ny and 0 <= j < G.nx:
                sl = (slice(max(0, i - rr), min(G.ny, i + rr + 1)), slice(max(0, j - rr), min(G.nx, j + rr + 1)))
                yy, xx = np.mgrid[sl]
                cov[sl] = np.maximum(cov[sl], (((xx - j) * G.r / p_['a']) ** 2 + ((yy - i) * G.r / p_['b']) ** 2 <= 1).astype(float))
        ck['rub_cover_first_0p4m'] = round(float(cov[near].mean()), 2) if near.any() else None     # bar >= 0.55
        lab, n = ndimage.label(F['rock']); per = []
        for k in range(1, n + 1):
            comp = lab == k
            if comp.sum() * G.r ** 2 < 0.5: continue
            ring = ndimage.binary_dilation(comp, iterations=int(1.5 / G.r)) & ~comp
            per.append(int(sum(1 for p_ in pcs if (lambda ij: 0 <= ij[0] < G.ny and 0 <= ij[1] < G.nx and ring[ij])(tuple(int(round(v)) for v in G.ij(p_['x'], p_['y']))))))
        ck['rub_per_main_foot_min'] = min(per) if per else None; ck['rub_per_main_foot_p50'] = int(np.median(per)) if per else None   # bar >= 25
    if a.rig: outputs17(G, F, a.out, meta)
    meta.pop('_pieces', None)
    np.savez_compressed(os.path.join(a.out, 'f17.npz'), **{k: v for k, v in F.items()})
    json.dump(meta, open(os.path.join(a.out, 'report17.json'), 'w'), indent=1, default=str)
    print(json.dumps(meta['checks'], indent=1))

if __name__ == '__main__':
    main()
