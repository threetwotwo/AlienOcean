// parts/grow_rd.js v1 (Paint, 20 Nov 2026): GROWN coat marks for parts/paint.js kind "grown".
// Gary 20 Nov 14:55Z "paint is still hand placing patterns instead of obeying the grown not placed rule. solution." (card: Proceed,
// grown only, 14:56Z). Spots, mazes, lines and bars are no longer drawn as shapes: they GROW on the body by Gray-Scott reaction-
// diffusion (Turing), solved on an even point set over the body skin (mesh-free heat-kernel Laplacian: no cage grid, no UV seam), while
// the body grows (the pattern's wavelength starts 1.3x the adult's and shrinks to it, as the skin grows under a fixed tissue wavelength:
// spots split and insert as they do on real fish, so the adult coat is irregular the way real coats are, never a lattice).
// The record holds measured biology only (Species' fields, 20 Nov): spacing_SL, size_SL, ring_SL, cored, grade {s, size, spacing},
// zone {s, region, density_rel, h_top, h_bottom} (one or a list), dir ("around" | "along" | null), ani (v32b: the inhibitor diffuses (1 + ani)x
// faster along dir, so spots grow elongated ACROSS it by growth: measured mark aspect, e.g. trevally flecks long across the body = dir "around"), prepattern (bars: a weak seed only),
// cells, ring_cells. The solver turns them into its own numbers (D from the spacing, F/k from the class, thresholds from the sizes);
// density_SL2, sd_rel and the photo reads are PASS CHECKS (paint/proposals/grown_v1/gp2_measure.py), never inputs.
// No species names in here (CF2). Deterministic: same record + mesh = same coat; and local (5 Dec, maker CT6): the same skin keeps its points and seeds.
"use strict";

const clamp01 = x => x < 0 ? 0 : x > 1 ? 1 : x, sstep = (a, b, x) => { const t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t); };
// Gray-Scott regimes by class (Pearson 1993 map, the dimensionless F/k of the classic stable patterns); LAM0: spacing of the grown pattern
// per sqrt(Du) on this Laplacian, measured on a flat sheet by calibrate() (centre-to-centre spot spacing, stripe period)
const CLASS = {
  // mitosis regime: spots split as the skin grows. v31 maturation: once growth ends, k eases up by 0.0045 (by 0.75 of the solve) into the stable
  // spot regime, so a spot caught mid-split finishes splitting and every spot rounds off (adult ocelli stop dividing when growth stops). Flat
  // sheet, 2 seeds: elongation > 2 falls from 0.24 to 0.04-0.05, the spot count settles (it no longer rises past 0.0045), spacing x 0.966 ->
  // LAM0 24.1 -> 23.3 keeps the v30 spacing; size law RHO_T re-measured with it.
  spots: { F: 0.0367, k: 0.0649, LAM0: 24.33, mature: 0.0045 },   // v31c: LAM0 at 16 points per wavelength, fitted (v31 23.3 kept v30's spacing, 4.6 % wide)
  maze:  { F: 0.029, k: 0.057, LAM0: 22.0 },     // LAM0 not yet calibrated (isotropic maze)
  lines: { F: 0.029, k: 0.057, LAM0: 25.3, ani: 3 },   // flat sheet, u 4x faster across the marks: period 11.5 for lam 10 at LAM0 22 -> 25.3
  bars:  { F: 0.029, k: 0.057, LAM0: 25.3, ani: 3 },
};
const KOFF = 0.075;
const LINES_EXPR = [0.02, 0.3];   // lines_only: expression ramps in over this course weight bo (Gaussian over lines_reach x half width: bo 0.37 at the reach, 0.02 at twice it)
// lines_taper: over how much of the body (SL) a line runs out at its two ends: a number, or [front, rear] for each line (a snapper's lowest stripe thins out toward the lip over its whole cheek, the others end blunt)
// lines_strength: how full each line is inked, 0 to 1 (the lowest of a snapper's fine belly lines only half show on the white)
function taperAt(PB, j, a, b) { const T = PB.lines_taper, q = Array.isArray(T) ? T[j] || [0, 0] : [T, T], e = (d, w) => w > 0 ? Math.min(1, Math.max(0, d / w)) : 1; return Math.min(e(a, q[0]), e(b, q[1])); }
const OUTLINE_SWAY = 0.0015;   // ESTIMATE (SL): how far the grown field sways the edge of a settled band, but never more than LINES_SWAY of the band's breadth (it ate a wrasse's fine lines down to dots)
const LINES_SWAY = 0.12;   // ESTIMATE (own read of the bluestripe photos): how far the grown field sways a held course's width, share of the width
const cutCorners = pl => { for (let k = 0; k < 3; k++) { const o = [pl[0]]; for (let q = 0; q + 1 < pl.length; q++) { const a = pl[q], b = pl[q + 1]; if (q > 0) o.push([0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]]); if (q + 2 < pl.length) o.push([0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]]); } o.push(pl[pl.length - 1]); pl = o; } return pl; };   // a measured polyline as one smooth course, its ends kept
const KBAR = +(typeof process !== "undefined" && process.env.GRD_KBAR || 0.008);   // k lowered along a measured bar (prepattern strength 1); grouper: 0.004 left bar 1 0.024 SL off, 0.008 puts all six within 0.009 SL        // k where no pattern survives (outside a zone the solve eases k to this, so marks shrink and die out at a zone's edge instead of being cut)
const DENS = 16;           // points per wavelength (blue noise): below ~12 the mitosis regime stops splitting (flat sheet, DENS 8 and 10 never fill)
const GROW0 = 1.3;         // juvenile wavelength / adult wavelength at the start of the solve (body growth: early spots split and new ones insert)
const ITER = 6000;         // solver steps (each split into stability sub-steps)
const SUPER_MIN = 8, SUPER_DT = 0.5;   // super time stepping: from this many explicit sub-steps a step on; the reaction's own step
const RCK = +(typeof process !== "undefined" && process.env.GRD_RCK || 3);   // edge cut-off radius in point spacings (kernel weight exp(-9/4) = 0.11 there)


// stable sampling (CT5, 5 Dec): the coat's point sample and its random seeds are LOCAL to the skin they lie on, so a change to one part of the
// body (a head round) leaves every other part's points, seeds and grown pattern bit for bit as they were. Before, the sample was one global
// draw: a single RNG stream picked triangles through the whole skin's area CDF, so any area change anywhere shifted every later draw, the
// Morton order hung on the snout's place, the solve's seeds and noise were one stream over the point order, and the Laplacian's area per
// point and the sub-step count came from whole-skin statistics; a head-only edit re-rolled the trevally's flank pattern (CT5 1.27 -> 1.305).
// Now: every random number is a hash of the record's seed and the place it belongs to (a triangle's own vertex coordinates; a point's own
// coordinates), and every scale the solve needs is a constant of the sampling or a bound from the record, never a statistic of the sample.
// The solver's maths (Gray-Scott, kernel, growth, maturation, expression) is unchanged; only the draw is new.
const F64H = new Float64Array(1), U32H = new Uint32Array(F64H.buffer);
const fmix = h => { h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b); h ^= h >>> 13; h = Math.imul(h, 0xc2b2ae35); h ^= h >>> 16; return h >>> 0; };
const hmix = (h, x) => { F64H[0] = x + 0; h = fmix(Math.imul(h ^ U32H[0], 0x01000193) + 0x9e3779b9); return fmix(Math.imul(h ^ U32H[1], 0x01000193) + 0x7f4a7c15); };   // x + 0: -0 hashes as 0
const mulberry = a => () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
// a point's own uniform number in [0, 1) for (seed, salt): a hash of its coordinates, so it does not depend on which other points exist
const pointRand = (P, i, seed, salt) => { let h = fmix((seed * 0x27d4eb2d) ^ (salt * 0x165667b1) ^ 0x5bd1e995); h = hmix(h, P[3 * i]); h = hmix(h, P[3 * i + 1]); h = hmix(h, P[3 * i + 2]); return h / 4294967296; };
// area per point of the dart throwing below (8 tries per h^2, min distance h), in h^2: measured 1.725-1.729 on the trevally skin at four
// spacings (5 Dec); was At / n of each sample (a whole-skin statistic) in the Laplacian's kernel weight
const AJ_H2 = 1.726;

// even points on a triangle soup (V flat xyz, T flat ids), spacing h (dart throwing on a hash grid); returns {P: Float64Array, n, tri}
// Stable: each triangle throws its own darts (count ~ 8 area / h^2, places and priorities from a generator seeded by the record's seed and
// the triangle's own vertex coordinates, in a canonical vertex order), and all darts are accepted in priority order (random sequential
// adsorption, the same law as the old sequential throws). A triangle that has not moved keeps its darts; the accepted set can only change
// within a few spacings of a triangle that did.
// fault (planted only, checks.py CT6): "global" seeds every triangle's darts from the whole skin's area as well, the old draw's failure (any
// area change anywhere re-rolls every point)
function bluePoints(V, T, h, seed, fault) {
  const nT = T.length / 3, h2 = h * h, NT = 8 / h2, TK = new Uint32Array(nT), TA = new Float64Array(nT), TO3 = new Int32Array(3 * nT), CN = new Int32Array(nT); let At = 0, N = 0;
  let AG = 0; if (fault === "global") for (let t = 0; t < nT; t++) { const a = 3 * T[3 * t], b = 3 * T[3 * t + 1], c = 3 * T[3 * t + 2]; AG += Math.hypot((V[b + 1] - V[a + 1]) * (V[c + 2] - V[a + 2]) - (V[b + 2] - V[a + 2]) * (V[c + 1] - V[a + 1]), (V[b + 2] - V[a + 2]) * (V[c] - V[a]) - (V[b] - V[a]) * (V[c + 2] - V[a + 2]), (V[b] - V[a]) * (V[c + 1] - V[a + 1]) - (V[b + 1] - V[a + 1]) * (V[c] - V[a])); }
  const lt = (a, b) => V[a] !== V[b] ? V[a] < V[b] : V[a + 1] !== V[b + 1] ? V[a + 1] < V[b + 1] : V[a + 2] < V[b + 2];
  for (let t = 0; t < nT; t++) { let a = 3 * T[3 * t], b = 3 * T[3 * t + 1], c = 3 * T[3 * t + 2], q;
    if (lt(b, a)) { q = a; a = b; b = q; } if (lt(c, b)) { q = b; b = c; c = q; } if (lt(b, a)) { q = a; a = b; b = q; }   // canonical order: the triangle's darts do not depend on how the mesh lists it
    const ux = V[b] - V[a], uy = V[b + 1] - V[a + 1], uz = V[b + 2] - V[a + 2], vx = V[c] - V[a], vy = V[c + 1] - V[a + 1], vz = V[c + 2] - V[a + 2], A = Math.hypot(uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx) / 2;
    At += A; TA[t] = A; TO3[3 * t] = a; TO3[3 * t + 1] = b; TO3[3 * t + 2] = c;
    let k = fmix((seed * 0x9e3779b1) ^ 0x85ebca77); if (AG) k = hmix(k, AG); for (const o of [a, b, c]) { k = hmix(k, V[o]); k = hmix(k, V[o + 1]); k = hmix(k, V[o + 2]); } TK[t] = k;
    const r = mulberry(k), e = A * NT, f = Math.floor(e); CN[t] = f + (r() < e - f ? 1 : 0); N += CN[t]; }
  const CX = new Float64Array(3 * N), PR = new Float64Array(N), CT = new Int32Array(N); let m = 0;
  for (let t = 0; t < nT; t++) { if (!CN[t]) continue; const r = mulberry(TK[t]); r(); const a = TO3[3 * t], b = TO3[3 * t + 1], c = TO3[3 * t + 2];
    for (let q = 0; q < CN[t]; q++, m++) { let a1 = r(), a2 = r(); if (a1 + a2 > 1) { a1 = 1 - a1; a2 = 1 - a2; }
      CX[3 * m] = V[a] + a1 * (V[b] - V[a]) + a2 * (V[c] - V[a]); CX[3 * m + 1] = V[a + 1] + a1 * (V[b + 1] - V[a + 1]) + a2 * (V[c + 1] - V[a + 1]); CX[3 * m + 2] = V[a + 2] + a1 * (V[b + 2] - V[a + 2]) + a2 * (V[c + 2] - V[a + 2]);
      PR[m] = (Math.floor(r() * 2097152) * 4294967296 + Math.floor(r() * 4294967296)) / 9007199254740992; CT[m] = t; } }
  const cord = new Int32Array(N); for (let i = 0; i < N; i++) cord[i] = i;
  cord.sort((p, q) => PR[p] - PR[q] || CX[3 * p] - CX[3 * q] || CX[3 * p + 1] - CX[3 * q + 1] || CX[3 * p + 2] - CX[3 * q + 2]);
  const G = new Map(), key = (x, y, z) => (Math.floor(x / h) + 4096) * 67108864 + (Math.floor(y / h) + 4096) * 8192 + (Math.floor(z / h) + 4096), P = [], TR = [], PP = [];
  for (let o = 0; o < N; o++) { const ci = cord[o], x = CX[3 * ci], y = CX[3 * ci + 1], z = CX[3 * ci + 2];
    const cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h); let ok = true;
    for (let dx = -1; dx <= 1 && ok; dx++) for (let dy = -1; dy <= 1 && ok; dy++) for (let dz = -1; dz <= 1 && ok; dz++) { const L = G.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (L) for (const q of L) { const qx = P[3 * q] - x, qy = P[3 * q + 1] - y, qz = P[3 * q + 2] - z; if (qx * qx + qy * qy + qz * qz < h2) { ok = false; break; } } }
    if (!ok) continue; const k = key(x, y, z); if (!G.has(k)) G.set(k, []); G.get(k).push(P.length / 3); P.push(x, y, z); TR.push(CT[ci]); PP.push(PR[ci]); }
  // Morton order (cells of 4h) so neighbours sit near each other in memory: the solve's edge loop is memory-bound on big skins. Cells
  // counted from a fixed origin (not the sample's minimum, which is the snout) and ties by the dart's priority, so the points of an unchanged
  // part keep their relative order, hence each one's neighbour order and the solve's summation order
  const n0 = P.length / 3;
  const spread = v => { v &= 1023; v = (v | (v << 16)) & 0x030000FF; v = (v | (v << 8)) & 0x0300F00F; v = (v | (v << 4)) & 0x030C30C3; v = (v | (v << 2)) & 0x09249249; return v; };
  const mk = new Float64Array(n0), ord = new Int32Array(n0); for (let i = 0; i < n0; i++) { ord[i] = i; mk[i] = spread(Math.floor(P[3 * i] / (4 * h)) + 512) | (spread(Math.floor(P[3 * i + 1] / (4 * h)) + 512) << 1) | (spread(Math.floor(P[3 * i + 2] / (4 * h)) + 512) << 2); }
  ord.sort((a, b) => mk[a] - mk[b] || PP[a] - PP[b]);
  const PO = new Float64Array(3 * n0), TO = new Int32Array(n0), G2 = new Map(); for (let j = 0; j < n0; j++) { const i = ord[j]; PO[3 * j] = P[3 * i]; PO[3 * j + 1] = P[3 * i + 1]; PO[3 * j + 2] = P[3 * i + 2]; TO[j] = TR[i];
    const k = key(PO[3 * j], PO[3 * j + 1], PO[3 * j + 2]); if (!G2.has(k)) G2.set(k, []); G2.get(k).push(j); }
  return { P: PO, n: n0, tri: TO, At, grid: G2, h };
}

// mean row weight sum x h^2 of the kernel below at the sampling's density (1 / (AJ_H2 h^2)), for anisotropy a (metric squeezed along one
// tangent direction) and cut-off radius R spacings: sqrt(1 + a) / (4 pi) x integral over the disc of exp(-(u^2 / (1 + a) + w^2) / 4)
const WB_K = 1.4;
function wsMean(a, R) { let I = 0; const NPH = 720; for (let q = 0; q < NPH; q++) { const ph = (q + 0.5) * 2 * Math.PI / NPH, be = (Math.cos(ph) ** 2 / (1 + a) + Math.sin(ph) ** 2) / 4; I += (1 - Math.exp(-be * R * R)) / (2 * be) * 2 * Math.PI / NPH; }
  return Math.sqrt(1 + a) * I / (4 * Math.PI); }

// heat-kernel Laplacian edges (Belkin-Niyogi, t = h^2); dirA (per point unit vector or null) + ani: the inhibitor u diffuses (1 + ani)x
// faster along dirA (stripes form across the fast direction: "around" -> lines along the body, "along" -> bars across it)
function edges(B, dirA, ani, rcK, dirW) {
  const { P, n, h } = B, tk = h * h, rc = (rcK ?? RCK) * h, rc2 = rc * rc, aj = AJ_H2 * h * h, kn = aj / (4 * Math.PI * tk * tk), cg = rc, G = new Map();
  const kf = (x, y, z) => (Math.floor(x / cg) + 4096) * 67108864 + (Math.floor(y / cg) + 4096) * 8192 + (Math.floor(z / cg) + 4096);
  for (let i = 0; i < n; i++) { const k = kf(P[3 * i], P[3 * i + 1], P[3 * i + 2]); if (!G.has(k)) G.set(k, []); G.get(k).push(i); }
  const EA = [], EB = [], WI = [], WA = [], ws = new Float64Array(n);
  for (let i = 0; i < n; i++) { const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2], cx = Math.floor(x / cg), cy = Math.floor(y / cg), cz = Math.floor(z / cg);
    for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) for (let dz = -1; dz <= 1; dz++) { const L = G.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!L) continue;
      for (const j of L) { if (j <= i) continue; const ex = P[3 * j] - x, ey = P[3 * j + 1] - y, ez = P[3 * j + 2] - z, d2 = ex * ex + ey * ey + ez * ez; if (d2 > rc2) continue;
        const wI = kn * Math.exp(-d2 / (4 * tk)); let wA = wI;
        if (dirA && ani) { const ax = (dirA[3 * i] + dirA[3 * j]) / 2, ay = (dirA[3 * i + 1] + dirA[3 * j + 1]) / 2, az = (dirA[3 * i + 2] + dirA[3 * j + 2]) / 2, al = Math.hypot(ax, ay, az) || 1, c = (ex * ax + ey * ay + ez * az) / al;
          // metric squeezed along the fast direction: d'^2 = c^2 / (1 + ani) + (d^2 - c^2); the weight keeps the kernel's mass (x sqrt(1 + ani))
          const aE = dirW ? ani * 0.5 * (dirW[i] + dirW[j]) : ani, dA = c * c / (1 + aE) + (d2 - c * c); wA = Math.sqrt(1 + aE) * kn * Math.exp(-dA / (4 * tk)); }
        EA.push(i); EB.push(j); WI.push(wI); WA.push(wA); ws[i] += Math.max(wI, wA); ws[j] += Math.max(wI, wA); } } }
  // stable bound on a row's weight sum for the sub-step count (was the sample's own max ws, so a head point re-timed the whole solve): the
  // kernel's mean row sum at the sampling's density (analytic, at the largest anisotropy any edge takes) x WB_K. Trevally skin, 5 Dec:
  // isotropic row sums median 0.775, max 1.12 / h^2 against the mean 0.895 and the bound 1.25 / h^2
  let aMax = dirA && ani ? ani : 0; if (dirA && ani && dirW) { let m = 0; for (let i = 0; i < n; i++) m = Math.max(m, dirW[i]); aMax = ani * m; }
  return { ea: Int32Array.from(EA), eb: Int32Array.from(EB), wi: Float64Array.from(WI), wa: Float64Array.from(WA), ws, wb: WB_K * wsMean(aMax, rcK ?? RCK) / tk };
}

// v31c: the grown spacing depends on how finely the skin is sampled. The heat-kernel Laplacian on blue-noise points (kernel width h, cut at
// RCK h) is not scale-free against the pattern's wavelength: on the flat sheet (scratchpad mature/calib_d.js, spots, dK 0.0045, 2 seeds) the
// fitted LAM0 is 23.3 at 12 points per wavelength, 24.2 at 16, 25.5 at 20.25 and 26.3 at 25 (least squares 20.62 + 0.232 ppw). A graded or zoned
// layer samples its skin at h = spacing x min(grade) / DENS, so its wider-spaced parts have more points per wavelength, and their marks grew
// further apart than the record says (grouper flank 20 points per wavelength: 2069 marks /SL2 against 2603). Each point's diffusion now
// uses LAM0 at its own points per wavelength (relative to 16, where each class's LAM0 is calibrated), so the record's spacing holds anywhere.
const lamPPW = p => (20.62 + 0.232 * Math.max(10, Math.min(28, p))) / (20.62 + 0.232 * 16);
// Gray-Scott with a per-point wavelength lam (record units) and per-point F/k; the wavelength eases from GROW0 x lam to lam over the first
// 60 % of the solve (growth). seed0 (optional, 0-1 per point) = a weak prepattern the solve starts from. Returns v (0-1).
function solve(B, Eg, lam, cls, opt) {
  const n = B.n, F = cls.F, k = cls.k, LAM0 = cls.LAM0, iters = opt.iters || ITER, sd = opt.seed || 1, rnd = (i, salt) => pointRand(B.P, i, sd, salt), g0 = opt.grow0 ?? (+(typeof process !== "undefined" && process.env.GRD_GROW0) || GROW0), gE = opt.growEnd ?? (+(typeof process !== "undefined" && process.env.GRD_GROWEND) || 0.6);
  const u = new Float32Array(n).fill(1), v = new Float32Array(n), Du0 = new Float64Array(n);   // float32 state: the edge loop is memory-bound
  for (let i = 0; i < n; i++) Du0[i] = (lam[i] / (LAM0 * lamPPW(lam[i] / B.h))) ** 2;
  // seeds: small patches (0.6 wavelength across, a nascent spot) at random places, about one per wavelength^2 (fills by splitting); or the prepattern
  const S0 = opt.seed0, P = B.P;
  // seeds and noise only on skin that can grow the pattern (opt.live, 5 Dec): skin with no competence (k at KOFF) rests at (1, 0) from the
  // start, as it ends anyway, so a change to skin where the layer cannot grow (a head round under a flank-only layer) seeds nothing there;
  // before, a seed patch centred on that skin reached ~0.3 wavelength into the zone, and every head round re-seeded the zone's edge
  const LV = opt.live || null;
  if (S0) { for (let i = 0; i < n; i++) if (S0[i] > 0 && (!LV || LV[i]) && rnd(i, 1) < 0.5 * Math.min(1, S0[i])) { u[i] = 0.5; v[i] = 0.25; } }   // prepattern seeds: half the points of every measured bar (seed0 1), faint or strong alike
  else { const h = B.h; for (let i = 0; i < n; i++) { const r = (opt.seedR ?? 0.3) * lam[i]; if ((!LV || LV[i]) && rnd(i, 2) < (h * h) / ((opt.seedArea ?? 1) * lam[i] * lam[i])) { const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2], R = Math.ceil(r / h) + 1, cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h);
      for (let dx = -R; dx <= R; dx++) for (let dy = -R; dy <= R; dy++) for (let dz = -R; dz <= R; dz++) { const L = B.grid.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (L) for (const q of L) if ((!LV || LV[q]) && (P[3 * q] - x) ** 2 + (P[3 * q + 1] - y) ** 2 + (P[3 * q + 2] - z) ** 2 < r * r) { u[q] = 0.5; v[q] = 0.25; } } } } }
  for (let i = 0; i < n; i++) if (!LV || LV[i]) { u[i] += 0.02 * (rnd(i, 3) - 0.5); v[i] += 0.02 * (rnd(i, 4) - 0.5); }
  const { ea, eb, wi, wa, ws } = Eg, nE = ea.length;
  let wmax = 0, dmax = 0; for (let i = 0; i < n; i++) { wmax = Math.max(wmax, ws[i]); dmax = Math.max(dmax, Du0[i]); }
  // stable sub-steps (5 Dec): the bounds, not the sample's own maxima, so a change elsewhere on the skin does not re-time the solve. The
  // sample's maxima take over only past a bound (a wrong dmax bound, or a fold where two skins meet: still stable to ~2.5x the row bound)
  const wOver = Eg.wb ? wmax > 2.2 * Eg.wb : false, dOver = opt.dmax !== undefined && dmax > opt.dmax * (1 + 1e-9);
  if (Eg.wb && !wOver) wmax = Eg.wb; if (opt.dmax !== undefined && !dOver) dmax = opt.dmax;
  const subOf = g2 => Math.max(1, Math.ceil(dmax * g2 * wmax * 2 / 0.8)), sub = subOf(Math.max(1, g0 * g0)), Fi = opt.Fi, Ki = opt.Ki;   // explicit diffusion stable while dt Du g^2 sum(w) <= 0.4
  // CSR rows (each point gathers from its neighbours; points are in Morton order, so a row reads nearby memory), edge weights x sqrt(Du_a Du_b)
  const rs = new Int32Array(n + 1); for (let e = 0; e < nE; e++) { rs[ea[e] + 1]++; rs[eb[e] + 1]++; } for (let i = 0; i < n; i++) rs[i + 1] += rs[i];
  const col = new Int32Array(2 * nE), cu = new Float32Array(2 * nE), cv = new Float32Array(2 * nE), fill = rs.slice(0, n);
  for (let e = 0; e < nE; e++) { const a = ea[e], b = eb[e], d = Math.sqrt(Du0[a] * Du0[b]); let q = fill[a]++; col[q] = b; cu[q] = wa[e] * d; cv[q] = wi[e] * d; q = fill[b]++; col[q] = a; cu[q] = wa[e] * d; cv[q] = wi[e] * d; }
  let U = u, Vv = v, U2 = new Float32Array(n), V2 = new Float32Array(n);
  const dKM = opt.mature ?? (typeof process !== "undefined" && process.env.GRD_MATURE !== undefined ? +process.env.GRD_MATURE : cls.mature || 0), mA = opt.matureAt ?? 0.75;   // maturation: k eases up by dKM after growth
  // super time step (22 Dec): a pattern much wider than its sampling (bars 0.9 SL apart on points 0.0035 SL apart) needs hundreds of explicit
  // sub-steps a step (they grow with the square of the points per wavelength: damsel 324, goatfish 845, over 30 minutes a coat). Past
  // SUPER_MIN sub-steps the diffusion runs as Runge-Kutta-Legendre stages (RKL1, Meyer, Balsara & Aslam 2014): s stages cover (s^2 + s) / 2
  // explicit sub-steps, so the cost grows with the points per wavelength itself. The reaction is held over SUPER_DT of a step, no longer than
  // the calibrated coats' own sub-step (16 points per wavelength take 2). Coats under SUPER_MIN solve exactly as before.
  const superMin = opt.superMin ?? SUPER_MIN; let Uj = null, Vj = null, Ru = null, Rv = null;
  for (let it = 0; it < iters; it++) { const gr = it < gE * iters ? g0 + (1 - g0) * sstep(0, 1, it / (gE * iters)) : 1, g2 = gr * gr, sb = subOf(g2), dt = 1 / sb, dKm = dKM ? dKM * sstep(gE, mA, it / iters) : 0;
    if (sb > superMin) { const M = Math.round(1 / SUPER_DT), ns = Math.ceil((Math.sqrt(1 + 8 * sb * SUPER_DT) - 1) / 2), w1 = 2 / (ns * ns + ns) * SUPER_DT;
      if (!Uj) { Uj = new Float32Array(n); Vj = new Float32Array(n); Ru = new Float32Array(n); Rv = new Float32Array(n); }
      for (let m = 0; m < M; m++) {
        for (let i = 0; i < n; i++) { const ui = U[i], vi = Vv[i], uvv = ui * vi * vi; Ru[i] = (Fi ? Fi[i] : F) * (1 - ui) - uvv; Rv[i] = uvv - ((Fi ? Fi[i] : F) + (Ki ? Ki[i] : k) + dKm) * vi; }
        // stage j = mu Y(j-1) + nu Y(j-2) + mu w1 (diffusion of Y(j-1) + the held reaction)
        for (let j = 1; j <= ns; j++) { const mu = (2 * j - 1) / j, nu = (1 - j) / j, c = mu * w1, A = U, Bv = Vv;
          for (let i = 0; i < n; i++) { const ui = A[i], vi = Bv[i]; let lu = 0, lv = 0; for (let q = rs[i], q1 = rs[i + 1]; q < q1; q++) { const h = col[q]; lu += (A[h] - ui) * cu[q]; lv += (Bv[h] - vi) * cv[q]; }
            U2[i] = mu * ui + nu * Uj[i] + c * (g2 * lu + Ru[i]); V2[i] = mu * vi + nu * Vj[i] + c * (0.5 * g2 * lv + Rv[i]); }
          const tu = Uj, tv = Vj; Uj = U; Vj = Vv; U = U2; Vv = V2; U2 = tu; V2 = tv; } }
      continue; }
    for (let s = 0; s < sb; s++) {
      for (let i = 0; i < n; i++) { const ui = U[i], vi = Vv[i]; let lu = 0, lv = 0; for (let q = rs[i], q1 = rs[i + 1]; q < q1; q++) { const j = col[q]; lu += (U[j] - ui) * cu[q]; lv += (Vv[j] - vi) * cv[q]; }
        const f = Fi ? Fi[i] : F, kk = (Ki ? Ki[i] : k) + dKm, uvv = ui * vi * vi; U2[i] = ui + dt * (g2 * lu - uvv + f * (1 - ui)); V2[i] = vi + dt * (0.5 * g2 * lv + uvv - (f + kk) * vi); }
      let t = U; U = U2; U2 = t; t = Vv; Vv = V2; V2 = t; } }
  if (U !== u) { u.set(U); v.set(Vv); }
  let mx = 0; for (let i = 0; i < n; i++) mx = Math.max(mx, v[i]); const out = new Float32Array(n); for (let i = 0; i < n; i++) out[i] = mx > 0 ? v[i] / mx : 0;
  return { v: out, sub, wOver, dOver };
}

// each mark's own peak: v over the highest v reachable within rad_i (graph hops of the edge set, each up to RCK point spacings), so every
// spot's size comes from its own grown profile (a weak spot is not a smaller spot)
function localNorm(B, Eg, v, rad) {
  const n = B.n, hop = RCK * B.h, K = new Int32Array(n); let kmax = 0; for (let i = 0; i < n; i++) { K[i] = Math.max(1, Math.ceil(rad[i] / hop)); if (K[i] > kmax) kmax = K[i]; }
  let M = Float32Array.from(v); const M2 = new Float32Array(n), { ea, eb } = Eg;
  for (let it = 0; it < kmax; it++) { M2.set(M); for (let e = 0; e < ea.length; e++) { const a = ea[e], b = eb[e]; if (it < K[a] && M[b] > M2[a]) M2[a] = M[b]; if (it < K[b] && M[a] > M2[b]) M2[b] = M[a]; } M.set(M2); }
  const out = new Float32Array(n); for (let i = 0; i < n; i++) out[i] = M[i] > 1e-6 ? v[i] / M[i] : 0; return out;
}

// connected blobs of {v > t} on the edge graph: count, equivalent diameters (record units), centres
function blobs(B, Eg, v, t, keep) {
  const n = B.n, par = new Int32Array(n); for (let i = 0; i < n; i++) par[i] = i; const f = i => { while (par[i] !== i) { par[i] = par[par[i]]; i = par[i]; } return i; };
  for (let e = 0; e < Eg.ea.length; e++) { const a = Eg.ea[e], b = Eg.eb[e]; if (v[a] > t && v[b] > t && (!keep || (keep[a] && keep[b]))) { const ra = f(a), rb = f(b); if (ra !== rb) par[ra] = rb; } }
  const cnt = new Map(), aj = B.At / n; for (let i = 0; i < n; i++) if (v[i] > t && (!keep || keep[i])) { const r = f(i); cnt.set(r, (cnt.get(r) || 0) + 1); }
  const d = []; for (const c of cnt.values()) d.push(Math.sqrt(4 * c * aj / Math.PI)); d.sort((a, b) => a - b); return d;
}
// threshold whose blobs have the median equivalent diameter dWant (bisection; blobs of 1 point are noise and skipped)
function thrFor(B, Eg, v, dWant, keep) {
  let lo = 0.05, hi = 0.98; for (let it = 0; it < 22; it++) { const t = (lo + hi) / 2, d = blobs(B, Eg, v, t, keep).filter(x => x > 0); const md = d.length ? d[d.length >> 1] : 0; if (md > dWant) lo = t; else hi = t; }
  return (lo + hi) / 2;
}

// interpolate the point field at any surface point (Gaussian over points within 2h)
// v32: kernel sigma 0.75 h (v31: 0.5 h). With 0.5 h the blue-noise points' irregular spacing showed through the interpolated field, so a contour
// (a bar's edge, a large mark's outline) wobbled at the point spacing like torn paper (21 Nov critique G4). 0.75 h is 5 % of the wavelength
// (16 points per wavelength), so the field itself is not blurred.
function sampler(B, v) {
  const { P, grid, h } = B, r2 = 4 * h * h, s2 = 1.125 * h * h;
  return (x, y, z) => { const cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h); let sw = 0, sv = 0, best = 1e30, bv = 0;
    for (let dx = -2; dx <= 2; dx++) for (let dy = -2; dy <= 2; dy++) for (let dz = -2; dz <= 2; dz++) { const L = grid.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!L) continue;
      for (const q of L) { const ex = P[3 * q] - x, ey = P[3 * q + 1] - y, ez = P[3 * q + 2] - z, d2 = ex * ex + ey * ey + ez * ez; if (d2 < best) { best = d2; bv = v[q]; } if (d2 < r2) { const w = Math.exp(-d2 / s2); sw += w; sv += w * v[q]; } } }
    return sw > 0 ? sv / sw : bv; };
}

// flat-sheet calibration of LAM0 per class (run once: node -e "require('./grow_rd.js').calibrate()"): spots = median nearest-neighbour
// distance between blob centres x a hex-packing factor; lines/maze = period from the field's autocorrelation along x
function calibrate(cls = "spots", lam = 10, size = 200) {
  const V = Float64Array.from([0, 0, 0, size, 0, 0, size, size, 0, 0, size, 0]), T = Int32Array.from([0, 1, 2, 0, 2, 3]), h = lam / DENS, B = bluePoints(V, T, h, 3), C = CLASS[cls];
  const Eg = edges(B, null, 0), L = new Float64Array(B.n).fill(lam), t0 = Date.now(), r = solve(B, Eg, L, C, { seed: 2 }), v = r.v;
  // blob centres
  const n = B.n, par = new Int32Array(n); for (let i = 0; i < n; i++) par[i] = i; const f = i => { while (par[i] !== i) { par[i] = par[par[i]]; i = par[i]; } return i; };
  for (let e = 0; e < Eg.ea.length; e++) { const a = Eg.ea[e], b = Eg.eb[e]; if (v[a] > 0.5 && v[b] > 0.5) { const ra = f(a), rb = f(b); if (ra !== rb) par[ra] = rb; } }
  const C2 = new Map(); for (let i = 0; i < n; i++) if (v[i] > 0.5) { const q = f(i), c = C2.get(q) || [0, 0, 0]; c[0] += B.P[3 * i]; c[1] += B.P[3 * i + 1]; c[2]++; C2.set(q, c); }
  const cs = [...C2.values()].filter(c => c[2] > 2).map(c => [c[0] / c[2], c[1] / c[2]]).filter(c => c[0] > 0.15 * size && c[0] < 0.85 * size && c[1] > 0.15 * size && c[1] < 0.85 * size);
  const nn = cs.map((a, i) => Math.min(...cs.map((b, j) => i === j ? 1e9 : Math.hypot(a[0] - b[0], a[1] - b[1])))).sort((a, b) => a - b);
  const med = nn[nn.length >> 1], dens = cs.length / (0.7 * size) ** 2;
  return { cls, lam, n: B.n, ms: Date.now() - t0, blobs: cs.length, nn_median: med, spacing_from_density: 1 / Math.sqrt(dens), LAM0_now: C.LAM0, LAM0_fit: C.LAM0 * (1 / Math.sqrt(dens)) / lam };
}

// size law (spots class, flat sheet, local-normalised field, DENS 16): threshold -> blob equivalent diameter / record spacing.
// v31, with maturation (scratchpad mature/calib.js, dK 0.0045, LAM0 23.3; v30 without it: t 0.5 -> 0.531): matured spots are compact, so the
// same threshold holds a smaller spot. Above t 0.85 the grown peak is a paraboloid: rho = 0.757 sqrt(1 - t).
const RHO_T = [[0.843, 0.04], [0.76, 0.06], [0.707, 0.08], [0.661, 0.1], [0.631, 0.12], [0.593, 0.15], [0.552, 0.2], [0.484, 0.3], [0.442, 0.4], [0.405, 0.5], [0.385, 0.6], [0.364, 0.7], [0.319, 0.8], [0.293, 0.85]];
function tOf(rho) { if (!(rho > 0)) return 2; if (rho >= RHO_T[0][0]) return Math.max(0.03, RHO_T[0][1] - (rho - RHO_T[0][0]) * 0.25);
  if (rho <= 0.293) return Math.min(0.998, 1 - (rho / 0.757) ** 2);
  for (let j = 1; j < RHO_T.length; j++) if (rho >= RHO_T[j][0]) { const a = RHO_T[j - 1], b = RHO_T[j], f = (rho - a[0]) / (b[0] - a[0]); return a[1] + f * (b[1] - a[1]); } return 0.85; }
// size law for stripes (bars, lines): threshold -> stripe width / period. A stripe is a ridge, not a peak, so at the same threshold it is
// narrower than a spot is across (t 0.5: stripe 0.425 of its period, spot 0.531 of its spacing). Measured 20 Nov on the flat sheet, bars class,
// DENS 16, local-normalised field, stripes anchored by a prepattern at full strength (KBAR 0.008), share of the sheet above t
// (scratchpad bars/width.js; free stripes run 0.03-0.05 narrower). Below t 0.95 the ridge top is a parabola: rho = 0.28 sqrt(1 - t).
const RHO_T_STRIPE = [[0.677, 0.15], [0.623, 0.2], [0.538, 0.3], [0.479, 0.4], [0.425, 0.5], [0.376, 0.6], [0.323, 0.7], [0.259, 0.8], [0.214, 0.85], [0.149, 0.9], [0.063, 0.95]];
function tOfStripe(rho) { const T = RHO_T_STRIPE; if (!(rho > 0)) return 2; if (rho >= T[0][0]) return Math.max(0.08, T[0][1] - (rho - T[0][0]) * 0.9);
  if (rho <= T[T.length - 1][0]) return Math.min(0.998, 1 - (rho / 0.28) ** 2);
  for (let j = 1; j < T.length; j++) if (rho >= T[j][0]) { const a = T[j - 1], b = T[j], f = (rho - a[0]) / (b[0] - a[0]); return a[1] + f * (b[1] - a[1]); } return 0.95; }

// record cell names (Species: mel xan ery irid leu, irid_hue) -> paint.js cells (M X E I Lc, ic)
const CMAP = { mel: "M", xan: "X", ery: "E", irid: "I", leu: "Lc", M: "M", X: "X", E: "E", I: "I", Lc: "Lc" };
// v32: a grown mark is a cell population of its own (where a mark grows, its cell types replace the ground's, as melanophores and xanthophores
// exclude each other in a real pattern), so a cell type the record does not name is absent (0), not the ground's showing through. v31 kept the
// ground's unnamed types: the grouper's ring {mel 0.9, xan 0.1} kept the ground's leucophores and rendered mauve-brown (113,84,75), not black.
function cellsOf(c) { if (!c) return null; const o = { M: 0, X: 0, E: 0, I: 0, Lc: 0 }; for (const k in c) if (CMAP[k]) o[CMAP[k]] = c[k]; if (c.irid_hue || c.ic) o.ic = c.irid_hue || c.ic; return o; }
const num = v => (v && typeof v === "object" && "value" in v) ? v.value : v;
const lerpAt = (g, key, s) => { if (!g || !g.s || !g[key]) return 1; const s0 = g.s[0], s1 = g.s[1], a = g[key][0], b = g[key][1]; return s <= s0 ? a : s >= s1 ? b : a + (b - a) * (s - s0) / (s1 - s0); };
// stable sub-step bound (5 Dec): the longest wavelength the record allows anywhere on the skin, per unit of the layer's spacing (grade x
// zone density_rel x fin grade_out; the girth cap and the region scales are applied by the caller), so the solve's sub-steps never hang on
// where the sample's longest-wavelength point happens to lie
function lamBound(G, Z) { const gM = G && G.s && G.spacing ? Math.max(G.spacing[0], G.spacing[1]) : 1; let dm = 1;
  for (const z of Z) { const d0 = num(z.density_rel) ?? 1, go = z.grade_out ? Math.min(...(z.grade_out.density || [1, 1])) : 1; dm = Math.min(dm, (d0 > 0 ? d0 : 1) * go, d0 > 0 ? d0 : 1); }
  return gM / Math.sqrt(Math.max(0.05, dm)); }
const duOf = (lam, h, LAM0) => (lam / (LAM0 * lamPPW(lam / h))) ** 2;

// zone weight at a body point (s = fraction of SL, h = -1 belly .. 1 back, hLL = the lateral line's h there or null); soft = edge width in s
// v31 default zone of prepattern bars (no zone in the record): the skin turns competent within the quarter interbar gap just ahead of the
// first bar's front edge (and likewise behind the last bar), so a stripe that forms along the zone's edge IS the end bar, and the edge lies in
// the dark interbar (v30 opened a full bar width ahead of bar 1 with a 0.6-spacing edge: grouper grew a free stripe at 0.54 there)
function barZone(PB) {
  const bs = PB.bars_s, nb = bs.length, bw = j => (PB.bars_w ? PB.bars_w[j] : 0.03), sp = nb > 1 ? (bs[nb - 1] - bs[0]) / (nb - 1) : 0.06;
  const mw = PB.bars_w ? PB.bars_w.reduce((a, c) => a + c, 0) / PB.bars_w.length : 0.03, g = Math.max(0.006, (sp - mw) / 2);
  return { s: [bs[0] - bw(0) / 2 - g / 2, bs[nb - 1] + bw(nb - 1) / 2 + g / 2], soft: g / 2, h_top: PB.h_top, h_bottom: PB.h_bottom, soft_h: PB.soft_h, region: "whole" };
}
// v31 per-stripe expression level for prepattern bars: profile of the grown field along s (body points inside the zone), crests and the troughs
// between them, each crest's level = the strength of the nearest measured bar over the strongest; returns level(s), smooth across each trough
function stripeLevels(R, PB, SL) {
  const bs = PB.bars_s, st = PB.strength, mx = Math.max(...st) || 1, nb = bs.length, sp = nb > 1 ? (bs[nb - 1] - bs[0]) / (nb - 1) : 0.06;
  const near = s => { let jb = 0; for (let j = 1; j < nb; j++) if (Math.abs(s - bs[j]) < Math.abs(s - bs[jb])) jb = j; return jb; }, byPlace = s => st[near(s)] / mx;
  const s0 = bs[0] - 2 * sp, s1 = bs[nb - 1] + 2 * sp, db = 0.002, NB = Math.ceil((s1 - s0) / db), acc = new Float64Array(NB), ct = new Float64Array(NB), P = R.B.P, nn = R.vn.length;
  for (let i = 0; i < nn; i++) { if (R.W[i] < 0.5) continue; const b = Math.floor((P[3 * i] / SL - s0) / db); if (b >= 0 && b < NB) { acc[b] += R.vn[i]; ct[b]++; } }
  const raw = Array.from(acc, (a, b) => ct[b] ? a / ct[b] : 0), sg = 1.5, rk = 4, pr = raw.map((_, b) => { let a = 0, w = 0; for (let d = -rk; d <= rk; d++) { const q = b + d; if (q < 0 || q >= NB) continue; const g = Math.exp(-d * d / (2 * sg * sg)); a += g * raw[q]; w += g; } return w ? a / w : 0; });
  const top = Math.max(...pr), sepB = Math.max(2, Math.round(0.4 * sp / db)), cr = [];
  for (let b = 1; b < NB - 1; b++) { if (pr[b] < 0.3 * top) continue; let ok = true; for (let d = -sepB; d <= sepB && ok; d++) { const q = b + d; if (q >= 0 && q < NB && pr[q] > pr[b]) ok = false; } if (ok && !(cr.length && b - cr[cr.length - 1] <= sepB)) cr.push(b); }
  if (!cr.length) { byPlace.bar = near; return byPlace; }
  const cs = cr.map(b => s0 + (b + 0.5) * db), lv = cs.map(byPlace), tr = [];
  for (let k = 1; k < cr.length; k++) { let bm = cr[k - 1]; for (let b = cr[k - 1]; b <= cr[k]; b++) if (pr[b] < pr[bm]) bm = b; tr.push(s0 + (bm + 0.5) * db); }
  const hw = 0.004, jb = cs.map(near);
  const f = s => { let k = 0; while (k < tr.length && s > tr[k] + hw) k++; if (k < tr.length && s > tr[k] - hw) return lv[k] + (lv[k + 1] - lv[k]) * sstep(tr[k] - hw, tr[k] + hw, s); return lv[k]; };
  // v31c: each grown stripe's measured bar (record cells_bars[j]: a bar's own colour, e.g. whitening toward the tail), switched in the trough
  f.bar = s => { let k = 0; while (k < tr.length && s > tr[k]) k++; return jb[k]; };
  return f;
}
// v32 a zone's measured outline: signed distance (negative inside) from (s, h) to the polygon [[s, h], ...], h scaled to SL units by the local
// half height hu (SL), so the edge width is one length all round
// v34 hu: a number scales h to s units (vertical share x local half height, as before), or a function h -> girth arc in s units (paint arcAt):
// an outline traced on a side photo is in vertical shares, which crush the belly and back into a sliver, so distances to it taken in that space
// drew the grouper's chest patch as a squared belt from below (21 Nov 3rd critique N4). Along the skin round the section its edges are surface lengths.
function polySD(O, s, h, hu) { let d = 1e9, inside = false; const F = typeof hu === "function" ? hu : (q => q * hu), Y = F(h), n = O.length, MO = typeof hu === "function" ? (hu._m || (hu._m = new Map())) : null; let OY = MO && MO.get(O); if (MO && !OY) { OY = O.map(q => F(q[1])); MO.set(O, OY); }   // the outline mapped once per station
  for (let a = 0, b = n - 1; a < n; b = a++) { const xa = O[a][0], ya = OY ? OY[a] : F(O[a][1]), xb = O[b][0], yb = OY ? OY[b] : F(O[b][1]);
    if ((ya > Y) !== (yb > Y) && s < (xb - xa) * (Y - ya) / (yb - ya) + xa) inside = !inside;
    const ex = xb - xa, ey = yb - ya, t = Math.max(0, Math.min(1, ((s - xa) * ex + (Y - ya) * ey) / Math.max(1e-12, ex * ex + ey * ey))); d = Math.min(d, Math.hypot(s - xa - t * ex, Y - ya - t * ey)); }
  return inside ? -d : d; }
function zoneW(Z, s, h, hLL, soft, part, hu, arc) {
  // fin membrane: s and h are body coordinates (a tail fin lies past s 1, a dorsal fin above h 1), so they do not place a fin. A fin the layer
  // grows on (grown.fins) is inside a "whole" (or unset) or "fins" zone in full; any other region (above_ll, below_ll, body) leaves the fins out
  if (part === "fin") return (!Z.region || Z.region === "whole" || Z.region === "fins") ? 1 : 0;
  if (Z.region === "fins") return 0;   // a fins zone holds the fin membrane only (its own measured density_rel / size_rel)
  // v32 outline (record zone.outline [[s, h], ...] traced on the photos, edge_SL the 10-90 % edge width, inset_SL moves the edge inwards): a region
  // of the skin with its own measured shape (the grouper's white chest wedge round the pectoral base), not a box or an oval
  if (Array.isArray(Z.outline) && Z.outline.length > 2) { const e = Math.max(1e-4, num(Z.edge_SL) ?? 0.004); return 1 - sstep(-e / 2, e / 2, polySD(Z.outline, s, h, arc || (hu ?? 0.15)) + (num(Z.inset_SL) ?? 0)); }
  const sr = Z.s || [0, 2];
  if (Z.round && Z.h_top !== undefined && Z.h_bottom !== undefined) {   // v31 rounded zone (superellipse in s and h, 2 oval .. 8 box), matching a rounded colour zone
    const sc = (sr[0] + sr[1]) / 2, hs2 = Math.max(1e-4, (sr[1] - sr[0]) / 2), hc = (Z.h_top + Z.h_bottom) / 2, hh2 = Math.max(1e-3, (Z.h_top - Z.h_bottom) / 2), fr = num(Z.soft) ?? soft / hs2;   // a rounded zone's soft is relative to its half length in s (as a rounded colour zone's)
    return 1 - sstep(1 - fr, 1 + fr, Math.pow(Math.pow(Math.abs(s - sc) / hs2, Z.round) + Math.pow(Math.abs(h - hc) / hh2, Z.round), 1 / Z.round)); }
  const a = sstep(sr[0] - soft, sr[0] + soft, s) * (1 - sstep(sr[1] - soft, sr[1] + soft, s));
  let b = 1; const hs = num(Z.soft_h) ?? 0.08;   // v32 soft_h: the zone's own measured fade in h (a bar fades toward the back and belly; v31 cut at 0.08)
  if (Z.h_top !== undefined) b *= 1 - sstep(Z.h_top - hs, Z.h_top + hs, h);
  if (Z.h_bottom !== undefined) b *= sstep(Z.h_bottom - hs, Z.h_bottom + hs, h);
  if (hLL !== null && (Z.region === "above_ll" || Z.region === "below_ll")) { const up = sstep(hLL - hs, hLL + hs, h); b *= Z.region === "above_ll" ? up : 1 - up; }
  return a * b;
}

// tissue variation in the pigment response (a smooth field, correlation ~ one spacing, z-scored over the layer's points): real skin is not
// uniform, so marks grown by one rule differ in size. Its strength comes from the record's measured size spread sd_rel (lognormal sigma, less
// the spread the solve already gives, SD_SOLVE). Not a drawn size: one continuous property of the skin that every mark reads.
const SD_SOLVE = 0.10;   // v31 with maturation (flat sheet diameter cv 0.14 -> 0.08 at t 0.3-0.7; v30 0.17 on the body x 0.58)
const hsh = (x, y, z, s) => { let h = (x * 374761393 + y * 668265263 + z * 1440662683 + s * 1274126177) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); h ^= h >>> 16; return (h >>> 0) / 4294967296; };
function vnoise3(x, y, z, s) { const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z), xf = x - xi, yf = y - yi, zf = z - zi, u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf), w = zf * zf * (3 - 2 * zf); let o = 0;
  for (let q = 0; q < 8; q++) { const a = q & 1, b = (q >> 1) & 1, c = q >> 2; o += (a ? u : 1 - u) * (b ? v : 1 - v) * (c ? w : 1 - w) * hsh(xi + a, yi + b, zi + c, s); } return o; }
function tissue(B, lam, seed) { const n = B.n, f = new Float64Array(n); let m = 0, m2 = 0;
  for (let i = 0; i < n; i++) { const sc = 0.8 * lam[i], x = B.P[3 * i] / sc, y = B.P[3 * i + 1] / sc, z = B.P[3 * i + 2] / sc; f[i] = vnoise3(x, y, z, seed) + 0.5 * vnoise3(2.03 * x, 2.03 * y, 2.03 * z, seed + 1); m += f[i]; m2 += f[i] * f[i]; }
  m /= n; const sd = Math.sqrt(Math.max(1e-12, m2 / n - m * m)); for (let i = 0; i < n; i++) f[i] = (f[i] - m) / sd; return f; }

const CACHE = new Map();
const hashStr = str => { let h1 = 0x811c9dc5 | 0; for (let i = 0; i < str.length; i++) { h1 ^= str.charCodeAt(i); h1 = Math.imul(h1, 16777619); } return (h1 >>> 0).toString(16); };

// one grown layer (paint.js kind "grown"). X = { m: mesh {V, F}, faceLab(f), solveLab(label) -> 0 skip | 1 body | 2 fin, PV: sample points,
//   sampleLab(i) -> 0 | 1 | 2, extAt(x) -> {yc, up, lo}, SL (record units, snout tip to caudal base), llF(x) -> lateral line depth fraction
//   below the back (or null), notes }. Returns per sample: core (0-1), ring (0-1 or null), cells, ringCells, info.
function layer(L, X) {
  // v34: the scale an outline zone measures h in: the girth arc at x (paint's arcAt, model units -> SL) when paint gives it, else the half height
  const HU = (x, dy, e) => X.arcAt ? X.arcAt(x).per(SL) : (dy >= 0 ? e.up : e.lo) / SL;
  const cname = L.class || "spots", C = CLASS[cname] || CLASS.spots, SL = X.SL, PB = L.prepattern || null;
  // zone: the record's, else the prepattern's own extent (bars: from the first bar's front edge to the last one's back edge, h_bottom..h_top)
  // v33: a grown zone's s values (its range and its outline points) may be "landmark+offset", as paint.js's other zones: the landmark is the
  // built fish's own (X.lm, in shares of SL), so a patch traced against the pectoral base on a photo follows the pectoral on any body (22 Nov
  // critique N3: a chest trace in absolute s sat two thirds in front of the gill slit). Resolved before the solve key, so it holds the places.
  const svG = v => { if (typeof v === "number" || !X.lm) return v; const mm = /^([a-z0-9]+)\s*([+-]\s*[\d.]+)?$/.exec(String(v).trim()), b = mm ? X.lm(mm[1]) : undefined; if (b === undefined) { if (X.notes) X.notes.push(`paint: grown zone: unknown landmark ${v}`); return 0; } return b + (mm[2] ? +mm[2].replace(/\s/g, "") : 0); };
  const chaikin = (O, it) => { let P = O; for (let k = 0; k < it; k++) { const Q = []; for (let i = 0; i < P.length; i++) { const a = P[i], b = P[(i + 1) % P.length]; Q.push([0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]], [0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]]); } P = Q; } return P; };
  // v33 outline_smooth (22 Nov critique N3): a traced outline is a polygon of a few points, and the skin's patches have no corners; drawn as
  // traced, the 20-point chest trace showed straight runs and right-angle notches. Corner cutting (Chaikin, outline_smooth rounds, default 3)
  // keeps the trace's shape and its larger turns and rounds every corner; 0 draws the polygon as traced.
  const zRes = z0 => (z0 && ((Array.isArray(z0.s) && z0.s.some(v => typeof v === "string")) || Array.isArray(z0.outline))) ? Object.assign({}, z0, Array.isArray(z0.s) ? { s: z0.s.map(svG) } : {}, Array.isArray(z0.outline) ? { outline: chaikin(z0.outline.map(p => [svG(p[0]), +p[1]]), num(z0.outline_smooth) ?? 3) } : {}) : z0;
  const Z0 = (Array.isArray(L.zone) ? L.zone : L.zone ? [L.zone] : PB && PB.bars_s ? [barZone(PB)] : [{ region: "whole" }]).map(zRes);
  // the fin membrane's own zone (record zone_fins, or a zone with region "fins"): its measured density_rel / size_rel / ring / cells hold on each
  // fin's own part, beyond the fin's base band; the base band (paint.fins.<fin>.base) is the body's skin carried onto the fin and takes the body zone
  const Z = L.zone_fins ? Z0.concat([Object.assign({ region: "fins" }, L.zone_fins)]) : Z0, FINZ = Z.some(z => z.region === "fins");
  // v33 zone express_only (22 Nov critique N3): the zone hides the marks but not the pattern. The reaction runs through it as through the skin
  // round it, and only the drawing is off there (mark by mark, whole, from the place each mark grew). Turning the competence off (density_rel 0)
  // made the pattern meet an edge, and a Turing pattern lines its marks up along an edge: a bead row of spots round the grouper's chest patch,
  // empty inside. The photo's spots keep their spacing up to the patch and a few sit half on its edge.
  const XZ = Z.some(z => z.express_only);
  const zoneOf = (s, hh, hLL, part, bw, hu, full) => { let w = 0, j = -1; for (let q = 0; q < Z.length; q++) { const z0 = Z[q]; if (z0.express_only && !full) continue;
      const wz = part === "fin" && FINZ ? (z0.region === "fins" ? 1 - bw : (!z0.region || z0.region === "whole") ? bw : 0) : zoneW(z0, s, hh, hLL, num(z0.soft) ?? Math.max(0.01, 0.6 * spSL), part, hu);
      // v31 overlapping zones: a later zone overrides the earlier ones where it holds (in proportion to its weight), as a later layer does; a
      // zone with density_rel 0 turns the skin's competence off there, so the marks die out by growth (grouper chest patch). v30 kept the
      // heaviest zone, so a zone inside another (both weight 1) was never used.
      const on = (num(z0.density_rel) ?? 1) > 0 ? 1 : 0; if (wz > 0) { w = w * (1 - wz) + wz * on; if (wz >= 0.5 || j < 0) j = q; } } return [w, j]; };
  const spSL = num(L.spacing_SL) ?? (PB && PB.bars_s && PB.bars_s.length > 1 ? (PB.bars_s[PB.bars_s.length - 1] - PB.bars_s[0]) / (PB.bars_s.length - 1) : 0.05);
  const sp0 = spSL * SL, sz0 = (num(L.size_SL) ?? 0.5 * spSL) * SL, rg0 = L.ring_SL ? num(L.ring_SL) * SL : 0, rh0 = L.halo_SL ? num(L.halo_SL) * SL : 0, rmW = L.rim_SL ? num(L.rim_SL) * SL : 0, G = L.grade || null, onFin = !!L.fins;
  // the solve surface: body skin (+ fins when the layer says so), one point set over all of it so marks cross part borders
  const m = X.m, Vf = new Float64Array(3 * m.V.length); m.V.forEach((p, i) => { Vf[3 * i] = p[0]; Vf[3 * i + 1] = p[1]; Vf[3 * i + 2] = p[2]; });
  const T = [], TP = [], TLB = []; m.F.forEach((F, f) => { const lb = X.faceLab(f), k = X.solveLab(lb); if (!k || (k === 2 && !onFin)) return; for (let i = 1; i + 1 < F.length; i++) { T.push(F[0], F[i], F[i + 1]); TP.push(k); TLB.push(k === 2 ? lb : null); } });
  let gmin = 1; if (G && G.spacing) gmin = Math.min(gmin, ...G.spacing);
  const h = sp0 * gmin / DENS;
  // v31d: the lateral line places the above_ll / below_ll zones, so it is part of the solve: the key carries it (sampled along the body), so a
  // changed or missing lateral line never reuses a solve grown on another. A zone that needs it while none is given says so (no silent fallback).
  const LLZ = Z.some(z0 => z0.region === "above_ll" || z0.region === "below_ll"), llSig = LLZ && X.llF ? [0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1].map(t => { const f = X.llF(t * SL); return f === null || f === undefined ? null : Math.round(1e4 * f) / 1e4; }) : null;
  if (LLZ && !X.llF && X.notes) X.notes.push(`paint: grown ${cname} layer: a zone is above_ll / below_ll but no lateral line was given (parts/skin_detail.js missing?), so those zones cover the whole side`);
  // r8 grade_out (fins zone): {o: [o0, o1], density: [root, margin], size: [root, margin]} multipliers of the zone's density_rel / size_rel from the
  // fin's root (o0) to its margin (o1); the fin's margin is its growth zone, so its newest marks are smaller and closer (photo: spots run to the margin)
  const gradeOut = (g, o) => { const oo = Array.isArray(g.o) ? g.o : [0, 1], t = sstep(oo[0], oo[1], o), d = g.density || [1, 1], z = g.size || [1, 1]; return [d[0] + (d[1] - d[0]) * t, z[0] + (z[1] - z[0]) * t]; };
  // r9 (Paint, 21 Nov 2026, Gary 08:09Z "16 nov has the cleanest look"; 08:12Z "still, universal. grown. and clean."): express "soft" draws the
  // grown field itself as soft pigment (the 16 Nov bake: threshold at the record's cover, soft window), with growth epochs for two or more
  // pattern sizes. None of the mark machinery (discs, levelling, reach caps, gutters, rims, halos) runs for such a layer.
  const XO = Z.filter(z => z.express_only), xoF = !XZ ? null : (x, y, z, k) => { const s = x / SL, e = X.extAt(x), dy = y - e.yc, hh = dy / Math.max(1e-6, dy >= 0 ? e.up : e.lo), part = k === 2 ? "fin" : "body"; if (part === "fin" && FINZ) return 1;
      let hLL = null; const f = X.llF ? X.llF(x) : null; if (f !== null && f !== undefined) { const yL = e.yc + e.up - f * (e.up + e.lo); hLL = (yL - e.yc) / Math.max(1e-6, yL >= e.yc ? e.up : e.lo); }
      let a = 1; for (const z0 of XO) { const wz = zoneW(z0, s, hh, hLL, num(z0.soft) ?? Math.max(0.01, 0.6 * spSL), part, HU(x, dy, e)), on = (num(z0.density_rel) ?? 0) > 0 ? 1 : 0; a = a * (1 - wz) + wz * on; } return a; };
  if (L.express === "soft") return softGrown(L, X, { SL, C, cname, Z, zoneOf, HU, sp0, spSL, G, onFin, FINZ, Vf, T, TP, TLB, gmin, PB, gradeOut, xoF });
  const key = hashStr(JSON.stringify([C, cname === "bars" ? "v5" + KBAR : "v2", "c2p2k4", "local5", onFin ? "zf2" : "", Z.some(z => Array.isArray(z.outline) && !z.express_only) ? "girth34" : "", onFin && X.rayKey ? "ray34" + X.rayKey : "", cname, spSL, L.size_SL === undefined, L.grade, Z.map(z0 => [z0.s, z0.region, z0.density_rel, z0.size_rel, z0.h_top, z0.h_bottom, z0.ring === false, z0.soft].concat(z0.express_only ? [["xo"]] : [], z0.round ? [z0.round] : [], z0.soft_h !== undefined ? [["sh", z0.soft_h]] : [], z0.outline ? [["ol", z0.outline, z0.edge_SL, z0.inset_SL]] : [], z0.grade_out ? [["go", z0.grade_out.o, z0.grade_out.density, z0.grade_out.size]] : [])), FINZ ? (X.finKey || "") : "", L.dir, PB, onFin, L.seed, SL, m.V.length, T.length, Vf[0], Vf[Vf.length - 1], DENS, ITER, GROW0].concat(LLZ ? [["ll", llSig]] : [], L.mature !== undefined ? [["mat", L.mature]] : [], L.ani !== undefined ? [["ani", L.ani]] : [], L.cluster ? [["cl", L.cluster.amp, L.cluster.scale_SL]] : [])));
  let R = CACHE.get(key);
  const CDIR = typeof process !== "undefined" && process.env.GRD_CACHE, fsM = CDIR ? require("fs") : null, cfile = CDIR ? CDIR + "/grown_" + key + ".bin" : null;
  if (!R && cfile && fsM.existsSync(cfile)) { try { const buf = fsM.readFileSync(cfile), hd = JSON.parse(buf.slice(4, buf.readUInt32LE(0) + 4).toString().replace(/\0+$/, "")), f32 = (o, len) => new Float32Array(buf.buffer.slice(buf.byteOffset + o, buf.byteOffset + o + 4 * len));
      let o = 4 + buf.readUInt32LE(0); o += (4 - o % 4) % 4; const n = hd.n, Pp = new Float64Array(f32(o, 3 * n)); o += 12 * n; const vn = f32(o, n); o += 4 * n; const W = f32(o, n); o += 4 * n; const fC = f32(o, n); o += 4 * n; const fR = f32(o, n); o += 4 * n; const lam = f32(o, n);
      const grid = new Map(), hh = hd.h, kf = (x, y, z) => (Math.floor(x / hh) + 4096) * 67108864 + (Math.floor(y / hh) + 4096) * 8192 + (Math.floor(z / hh) + 4096); for (let i = 0; i < n; i++) { const k2 = kf(Pp[3 * i], Pp[3 * i + 1], Pp[3 * i + 2]); if (!grid.has(k2)) grid.set(k2, []); grid.get(k2).push(i); }
      R = { B: { P: Pp, n, grid, h: hh }, vn, W, fC, fR, lam, PK: hd.PK, n, ms: 0, sub: hd.sub, cached: true }; CACHE.set(key, R); if (X.notes) X.notes.push(`paint: grown ${cname} layer from cache ${cfile}`); } catch (e) { R = null; } }
  if (!R) { const t0 = Date.now(), B = bluePoints(Vf, Int32Array.from(T), h, (L.seed ?? 7) + 1), n = B.n;
    const lam = new Float64Array(n), Ki = new Float64Array(n), W = new Float32Array(n), JZ = new Int8Array(n), fC = new Float32Array(n), fR = new Float32Array(n), dir = (cname === "lines" || cname === "bars" || (L.dir && num(L.ani) > 0)) ? new Float64Array(3 * n) : null;
    const runAround = L.dir === "around" || (L.dir === undefined && cname === "bars");   // marks that run round the body (bars): u diffuses fast along it
    for (let i = 0; i < n; i++) { const x = B.P[3 * i], y = B.P[3 * i + 1], z = B.P[3 * i + 2], s = x / SL, e = X.extAt(x), dy = y - e.yc, hh = dy / Math.max(1e-6, dy >= 0 ? e.up : e.lo);
      let hLL = null; const f = X.llF ? X.llF(x) : null; if (f !== null && f !== undefined) { const yL = e.yc + e.up - f * (e.up + e.lo); hLL = (yL - e.yc) / Math.max(1e-6, yL >= e.yc ? e.up : e.lo); }
      const part = TP[B.tri[i]] === 2 ? "fin" : "body", bw = part === "fin" && FINZ && X.finBand ? X.finBand(TLB[B.tri[i]], x, y, z) : 0;
      const [w0, jz] = zoneOf(s, hh, hLL, part, bw, HU(x, dy, e)), w = part === "fin" && X.finRay ? w0 * X.finRay(TLB[B.tri[i]], x, y, z) : w0, z0 = jz >= 0 ? Z[jz] : {}, dr0 = num(z0.density_rel) ?? 1, go = part === "fin" && z0.grade_out && X.finOut ? gradeOut(z0.grade_out, X.finOut(TLB[B.tri[i]], x, y, z)) : null, dr = (dr0 > 0 ? dr0 : 1) * (go ? go[0] : 1), sr = (num(z0.size_rel) ?? 1) * (go ? go[1] : 1);   // a zone with no marks (density_rel 0) keeps the layer's wavelength: its competence is off (w), and a long wavelength there would only slow the solve   // sr: the zone's measured mark size against the layer's (size_rel, e.g. smaller spots on the fins)
      const gs = lerpAt(G, "spacing", s), gz = lerpAt(G, "size", s); lam[i] = sp0 * gs / Math.sqrt(Math.max(0.05, dr)); W[i] = w; JZ[i] = jz; Ki[i] = C.k + (KOFF - C.k) * (1 - sstep(0.15, 0.6, w));
      fC[i] = gz * sr / lam[i]; fR[i] = z0.ring !== false ? gz * sr / lam[i] : 0;   // a zone with ring false grows plain dots (no ring)   // v31c: size-free factors; the record's sizes are applied after the solve (below), so a size change never re-solves
      if (PB && PB.bars_s && PB.bars_w && L.size_SL === undefined) { let jb = 0; for (let j = 1; j < PB.bars_s.length; j++) if (Math.abs(s - PB.bars_s[j]) < Math.abs(s - PB.bars_s[jb])) jb = j; fC[i] = PB.bars_w[jb] * SL / lam[i]; }   // a bar's width = the measured width of the bar it grows in
      if (dir) { if (runAround) { dir[3 * i] = 1; } else { const ry = y - e.yc, rl = Math.hypot(ry, z) || 1; dir[3 * i + 1] = -z / rl; dir[3 * i + 2] = ry / rl; } } }
    // measured bar places as positional information: the skin's competence (k) is a little lower along each measured bar (Turing pattern
    // anchored by a prepattern, as segment-tied bars are), so the grown bars lock to where they are measured instead of drifting
    // A bar's place is equally certain whether it is faint or strong: strength is the skin's expression level (EX below), not positional
    // information, so every measured bar is anchored and seeded alike (a faint bar anchored weakly let its stripe slide off; grouper bar 1)
    if (PB && PB.bars_s) for (let i = 0; i < n; i++) { const s = B.P[3 * i] / SL; let b = 0; for (let j = 0; j < PB.bars_s.length; j++) { const w2 = (PB.bars_w ? PB.bars_w[j] : 0.03) / 2; b += Math.exp(-(((s - PB.bars_s[j]) / w2) ** 2)); } Ki[i] -= KBAR * Math.min(1, b); }
    let seed0 = null;
    if (PB && PB.bars_s) { seed0 = new Float32Array(n); for (let i = 0; i < n; i++) { const s = B.P[3 * i] / SL; for (let j = 0; j < PB.bars_s.length; j++) { const w2 = (PB.bars_w ? PB.bars_w[j] : 0.03) / 2; if (Math.abs(s - PB.bars_s[j]) < w2) seed0[i] = 1; } } }
    // v32 cluster (record cluster {amp, scale_SL}, measured on the photos as the spread of local density): the skin's competence varies over a few
    // spacings, so marks bunch in loose groups with bare skin between (A. nigropunctatus); lam x exp(amp z), z a smooth field at that scale.
    // v32 mature (record, 0-1 of the class's maturation): 1 finishes every split (compact round spots), 0 keeps the shapes growth left (pairs,
    // commas, ovals: irregular blots). Both change the solve, so both are in the key.
    const CL = L.cluster && num(L.cluster.amp) ? L.cluster : null;
    if (CL) { const sc = Math.max(1e-6, (num(CL.scale_SL) ?? 0.15) * SL), sd = (L.seed ?? 7) + 11; let m = 0, m2 = 0; const zf = new Float64Array(n);
      for (let i = 0; i < n; i++) { const x = B.P[3 * i] / sc, y = B.P[3 * i + 1] / sc, z = B.P[3 * i + 2] / sc; zf[i] = vnoise3(x, y, z, sd) + 0.5 * vnoise3(2.03 * x, 2.03 * y, 2.03 * z, sd + 1); m += zf[i]; m2 += zf[i] * zf[i]; }
      m /= n; const zs = Math.sqrt(Math.max(1e-12, m2 / n - m * m)); for (let i = 0; i < n; i++) { const e = Math.exp(num(CL.amp) * (zf[i] - m) / zs); lam[i] *= e; fC[i] /= e; fR[i] /= e; } }   // the mark keeps its own size; only the spacing varies
    const MAT = L.mature !== undefined ? Math.max(0, num(L.mature)) * (C.mature || 0) : undefined;
    const Eg = edges(B, dir, dir ? (num(L.ani) ?? C.ani ?? 0) : 0), r = solve(B, Eg, lam, C, { seed: (L.seed ?? 7) + 2, Ki, seed0, mature: MAT, live: Uint8Array.from(Ki, q => q < KOFF ? 1 : 0), dmax: CL ? undefined : duOf(sp0 * lamBound(G, Z), B.h, C.LAM0) }), rad = Float64Array.from(lam, x => 0.6 * x), vn = localNorm(B, Eg, r.v, rad);
    // grown centres (for marks much smaller than their spacing, where the field's peak is too narrow to sample): the top of every grown mark
    // (blobs of vn > 0.8, so a spot caught splitting gives two), its zone weight, and its own grown size against the layer's median
    const par = new Int32Array(n); for (let i = 0; i < n; i++) par[i] = i; const fnd = i => { while (par[i] !== i) { par[i] = par[par[i]]; i = par[i]; } return i; };
    for (let e = 0; e < Eg.ea.length; e++) { const a = Eg.ea[e], b = Eg.eb[e]; if (vn[a] > 0.8 && vn[b] > 0.8) { const ra = fnd(a), rb = fnd(b); if (ra !== rb) par[ra] = rb; } }
    const BL = new Map(); for (let i = 0; i < n; i++) if (vn[i] > 0.8) { const q = fnd(i); let b = BL.get(q); if (!b) BL.set(q, b = { c: 0, top: i, vt: -1 }); b.c++; if (r.v[i] > b.vt) { b.vt = r.v[i]; b.top = i; } }
    const bl = [...BL.values()].filter(b => b.c >= 2), cs = bl.map(b => b.c).sort((a, b) => a - b), cmed = cs.length ? cs[cs.length >> 1] : 1;
    // each centre's own size: the area its mark holds above half the coat's top level (absolute, not normalised): a young spot (inserted late in
    // growth, still low) is small, a spot caught splitting is a large doublet, a mature one is full size
    const pa = new Int32Array(n); for (let i = 0; i < n; i++) pa[i] = i; const fa = i => { while (pa[i] !== i) { pa[i] = pa[pa[i]]; i = pa[i]; } return i; };
    for (let e = 0; e < Eg.ea.length; e++) { const a = Eg.ea[e], b = Eg.eb[e]; if (r.v[a] > 0.5 && r.v[b] > 0.5) { const ra = fa(a), rb = fa(b); if (ra !== rb) pa[ra] = rb; } }
    // area in units of the local wavelength^2 (a sparser zone grows bigger blobs at the same rule; size there still comes from the record)
    const AB = new Map(); for (let i = 0; i < n; i++) if (r.v[i] > 0.5) { const q = fa(i); AB.set(q, (AB.get(q) || 0) + (sp0 * sp0) / (lam[i] * lam[i])); }
    const ab = [...AB.values()].sort((a, b) => a - b), amed = ab.length ? ab[ab.length >> 1] : 1;
    // v31c: the median is taken per zone (the zone at each mark's top), so in every zone the median mark has the record's size (x the zone's
    // size_rel). v31 took one median over the layer: a sparser zone grew relatively smaller blobs, so its marks drew ~7 % under the record and the
    // denser zone's ~7 % over (trevally specks below / above the lateral line, k 0.93 / 1.07)
    const AZ = new Map(); for (const b of bl) { const t = b.top; if (!(r.v[t] > 0.5)) continue; const z = JZ[t]; if (!AZ.has(z)) AZ.set(z, []); AZ.get(z).push(AB.get(fa(t))); }
    const amZ = new Map(); for (const [z, L0] of AZ) { if (L0.length < 5) continue; L0.sort((a, b) => a - b); amZ.set(z, L0[L0.length >> 1]); }
    const PK = bl.map(b => { const t = b.top, a = r.v[t] > 0.5 ? AB.get(fa(t)) : 0, k = a ? Math.sqrt(a / (amZ.get(JZ[t]) ?? amed)) : 0.35 * r.v[t] / 0.5;
      const tt = B.tri[t], a0 = 3 * T[3 * tt], b0 = 3 * T[3 * tt + 1], c0 = 3 * T[3 * tt + 2], ux = Vf[b0] - Vf[a0], uy = Vf[b0 + 1] - Vf[a0 + 1], uz = Vf[b0 + 2] - Vf[a0 + 2], vx = Vf[c0] - Vf[a0], vy = Vf[c0 + 1] - Vf[a0 + 1], vz = Vf[c0 + 2] - Vf[a0 + 2];
      let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const nl = Math.hypot(nx, ny, nz) || 1;
      return { i: t, x: B.P[3 * t], y: B.P[3 * t + 1], z: B.P[3 * t + 2], k: Math.max(0.3, Math.min(3, k)), p: TP[B.tri[t]], n: [+(nx / nl).toFixed(4), +(ny / nl).toFixed(4), +(nz / nl).toFixed(4)] }; });   // v32: p = the part it grew on (1 body, 2 fin); v32b: n = the face it grew on
    R = { B, vn, W, fC, fR, lam, PK, n, ms: Date.now() - t0, sub: r.sub }; CACHE.set(key, R);
    if (cfile) { try { const hd = Buffer.from(JSON.stringify({ n, h: B.h, sub: r.sub, PK })), pad = (4 - (4 + hd.length) % 4) % 4, parts = [Buffer.alloc(4), hd, Buffer.alloc(pad)]; parts[0].writeUInt32LE(hd.length + pad, 0);
      const fb = a => Buffer.from(Float32Array.from(a).buffer); fsM.writeFileSync(cfile, Buffer.concat([...parts, fb(B.P), fb(vn), fb(W), fb(fC), fb(fR), fb(lam)])); } catch (e) { if (X.notes) X.notes.push("paint: grown cache not written: " + e.message); } }
    if (X.notes) X.notes.push(`paint: grown ${cname} layer: ${n} points, h ${h.toFixed(3)}, ${r.sub} sub-steps, ${R.ms} ms`); }
  // sizes (v31c): mark size / wavelength per point = the record's size x the size-free factor from the solve x the skin's tissue response.
  // tissue variation in the pigment response (a smooth field, correlation ~ one spacing, z-scored over the layer's points): real skin is not
  // uniform, so marks grown by one rule differ in size. Its strength comes from the record's measured size spread sd_rel (lognormal sigma, less
  // the spread the solve already gives, SD_SOLVE). size_SL is the MEDIAN true skin diameter (Species 18:50Z: photo median / side-view
  // projection factor), so the response keeps the median (exp(sg z)); v31 kept the mean (exp(sg z - sg^2/2)), which put the median ~10 % low at
  // sd_rel 0.5-0.6. Applied after the solve and the cache: the solve does not depend on size, so a size change never re-solves.
  const szM = PB && PB.bars_s && PB.bars_w && L.size_SL === undefined ? 1 : sz0, sdr = num(L.sd_rel), sg = sdr > SD_SOLVE ? Math.sqrt(Math.log(1 + sdr * sdr - SD_SOLVE * SD_SOLVE)) : 0, tf = sg ? tissue(R.B, R.lam, (L.seed ?? 7) + 5) : null;
  const rhoC = new Float32Array(R.n), rhoR = new Float32Array(R.n), rhoH = rh0 ? new Float32Array(R.n) : null; for (let i = 0; i < R.n; i++) { const e = tf ? Math.exp(sg * tf[i]) : 1; rhoC[i] = szM * R.fC[i] * e; rhoR[i] = rg0 * R.fR[i] * e; if (rhoH) rhoH[i] = rh0 * R.fR[i] * e; }
  // v33 (22 Nov critique N1, Species 21 Nov round 6b): an ocellus has more than one tone. rim_SL = the width of the core's outer band (C. argus: a white
  // centre inside a saturated blue rim, Gary's photo; closed_02 a pale cyan centre in a cyan rim), an absolute width, so a small mark (head, fin
  // margin) is mostly rim; halo_SL = the outer diameter of a diffuse halo outside the ring (closed_01/02: dark olive to 0.0118 SL round a ring
  // ending at 0.0066). Both are drawn round the same grown centre with the mark's own size factor, after the solve (no re-solve).
  // sample: interpolate the normalised field and the size ratios, then the edge. Marks under RHO_DISC of their spacing take the grown centres
  // instead: a disc of the record's size x the mark's own grown size factor round each centre (a mark caught splitting is a doublet)
  // the expression weight (drawing) = the competence with the express_only zones laid over it, at a point of a known part (1 body, 2 fin)
  const { B } = R, PV = X.PV, ns = PV.length, core = new Float32Array(ns), ring = rg0 ? new Float32Array(ns) : null, cen = rmW ? new Float32Array(ns) : null, halo = rh0 ? new Float32Array(ns) : null, sH = rh0 ? sampler(B, rhoH) : null, sLm = rmW ? sampler(B, R.lam) : null, smp = sampler(B, R.vn), sW = sampler(B, R.W), sC = sampler(B, rhoC), sR = rg0 ? sampler(B, rhoR) : null;
  const soft = num(L.edge && L.edge.soft) ?? 0.15, HSOFT = num(L.halo_soft) ?? 0.6, RD0 = 0.26, RD1 = 0.34, STRIPE = cname === "bars" || cname === "lines" || cname === "maze", tO = STRIPE ? tOfStripe : tOf;
  // bars: the skin's expression level (how many pale cells a bar holds; the solve's own amplitude is saturated: a weakly anchored bar grows as
  // tall as a strong one, flat-sheet test 20 Nov, 0.73-0.78 for strengths 0-1). v31: the level belongs to each GROWN stripe, not to a place on
  // the body: the grown stripes are found on the field's profile along s, each takes the measured strength of the bar nearest its crest, and the
  // level changes only in the trough between two grown stripes (the dark interbar). v30 ramped the level between the MEASURED centres, so a
  // grown stripe lying across a ramp was brighter on one side and its centre slid (grouper bar 1 against bar 2).
  const EX = PB && PB.bars_s && PB.strength ? stripeLevels(R, PB, SL) : null;
  // v31c: a bar's own cells (record cells_bars, one entry per measured bar), by the grown stripe each sample lies in
  const CB = Array.isArray(L.cells_bars) && PB && PB.bars_s && L.cells_bars.length === PB.bars_s.length ? L.cells_bars.map(c => cellsOf(c)) : null, BX = CB ? (EX || stripeLevels(R, Object.assign({}, PB, { strength: PB.bars_s.map(() => 1) }), SL)) : null, BID = CB ? new Uint8Array(ns) : null;
  let PKG = null, pg = 0; const pkR = q => 0.5 * rhoC[q.i] * R.lam[q.i] * q.k, pkRR = q => 0.5 * rhoR[q.i] * R.lam[q.i] * q.k, pkRH = q => 0.5 * rhoH[q.i] * R.lam[q.i] * q.k, pkRC = q => Math.max(0, pkR(q) - rmW);
  if (R.PK.length) { let rmax = 0; for (const q of R.PK) rmax = Math.max(rmax, pkR(q), rg0 ? pkRR(q) : 0, rh0 ? pkRH(q) * (1 + HSOFT) / (1 + soft) : 0); pg = Math.max(1e-6, 1.6 * rmax * Math.sqrt(Math.max(1, num(L.mark_aspect) || 1))); PKG = new Map(); for (const q of R.PK) { const kk = (Math.floor(q.x / pg) + 4096) * 67108864 + (Math.floor(q.y / pg) + 4096) * 8192 + (Math.floor(q.z / pg) + 4096); if (!PKG.has(kk)) PKG.set(kk, []); PKG.get(kk).push(q); } }
  // v32: a disc belongs to the surface its mark grew on. Distance is 3D, and where a fin's membrane runs inside the body's thickness (the caudal
  // and dorsal roots in side view) a body mark's ring ball cut the membrane as a ring-only blob with no core (21 Nov critique G1).
  // v32b: a mark shows on the face it grew on. A fin is a thin shell, and a mark on its far face lay within the 3D disc radius of the near face, so
  // it showed through: as a ring with no core where the fin is thicker than the core radius (dark dots on the grouper's navy fins), and as a
  // second, offset set of spots where it is thinner (doubled, overlapping fin spots; 21 Nov critique G1). With the sample's normal (paint
  // opt.samples.N) the test is the sign of the two normals; without it, an offset mostly along the mark's normal is the far face
  let cn = null; const PN = X.PN || null, ORI = (() => { if (!PN || !R.PK.length || !R.PK[0].n) return 1; let sm = 0, c = 0; const QG = new Map(), qg = 2 * Math.max(1e-6, ...R.PK.slice(0, 2000).map(q => R.lam[q.i] || 0));
    for (const q of R.PK) { const kk = (Math.floor(q.x / qg) + 4096) * 67108864 + (Math.floor(q.y / qg) + 4096) * 8192 + (Math.floor(q.z / qg) + 4096); if (!QG.has(kk)) QG.set(kk, []); QG.get(kk).push(q); }
    for (let i = 0; i < ns && c < 4000; i += 97) { if (X.sampleLab(i) !== 1 || !PN[i]) continue; const p = PV[i], L0 = QG.get((Math.floor(p[0] / qg) + 4096) * 67108864 + (Math.floor(p[1] / qg) + 4096) * 8192 + (Math.floor(p[2] / qg) + 4096)); if (!L0) continue;
      let bq = null, bd = 1e30; for (const q of L0) { if (q.p !== 1) continue; const d = Math.hypot(p[0] - q.x, p[1] - q.y, p[2] - q.z); if (d < bd) { bd = d; bq = q; } } if (!bq) continue; sm += Math.sign(PN[i][0] * bq.n[0] + PN[i][1] * bq.n[1] + PN[i][2] * bq.n[2]); c++; }
    return sm < 0 ? -1 : 1; })();
  const face = (q, x, y, z, d) => { if (!q.n) return true; if (cn) return ORI * (cn[0] * q.n[0] + cn[1] * q.n[1] + cn[2] * q.n[2]) > 0; const c = Math.abs((x - q.x) * q.n[0] + (y - q.y) * q.n[1] + (z - q.z) * q.n[2]); return !(c > 0.5 * d && c > 1e-3); };
  // v32b mark_aspect (record, measured on the photos): a disc mark drawn as an oval of that aspect, same area, long axis round the body (across its
  // axis). A trevally fleck is the iridophore plate of one or two scales, so its shape is the scale's, not the reaction's: growing the elongation
  // (dir + ani) bridged neighbouring flecks into long streaks (21 Nov, ani 0.55-0.8)
  const MA = Math.max(1, num(L.mark_aspect) || 1), MAx = Math.sqrt(MA), dEll = (q, x, y, z, d0) => { if (!q._t) { const e = X.extAt(q.x), ry = q.y - e.yc, rl = Math.hypot(ry, q.z) || 1; q._t = [0, -q.z / rl, ry / rl]; }
    const c = (x - q.x) * q._t[0] + (y - q.y) * q._t[1] + (z - q.z) * q._t[2]; return Math.sqrt(Math.max(0, c * c / MA + (d0 * d0 - c * c) * MA)); };
  const disc = (x, y, z, rad = pkR, part = 0, sf = soft) => { if (!PKG) return 0; const cx = Math.floor(x / pg), cy = Math.floor(y / pg), cz = Math.floor(z / pg); let a = 0;
    for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) for (let dz = -1; dz <= 1; dz++) { const Lq = PKG.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!Lq) continue;
      for (const q of Lq) { if (part && q.p && q.p !== part) continue; const rr = rad(q), d0 = Math.hypot(x - q.x, y - q.y, z - q.z); if (d0 < rr * MAx * (1 + sf) && face(q, x, y, z, d0)) { const d = MAx > 1 ? dEll(q, x, y, z, d0) : d0, v = (1 - sstep(rr * (1 - sf / 2), rr * (1 + sf / 2), d)) * mw(q); if (v > a) a = v; } } } return a; };
  // v32b: a disc is drawn whole by its own mark's zone weight (the skin's competence where the mark grew), not cut by the weight at each sample:
  // a mark grown beside a zone with no marks (the grouper's white chest wedge) sits ON its edge, as ocelli sit on the photo's patch edge
  const mw = q => q._w !== undefined ? q._w : (q._w = sstep(0.02, 0.5, sW(q.x, q.y, q.z) * (xoF ? xoF(q.x, q.y, q.z, q.p || 1) : 1)));
  // v32 mark shape (record mark_shape, measured on the photos: aspect ratio and convexity of the marks): "round" draws every mark as a disc round
  // its grown centre (mature ocelli: C. argus, never fused), "grown" draws every mark as the field's own outline (organic blots), unset keeps the
  // size rule below (a disc under RHO_DISC of the spacing, the field above). Larger marks drawn from the field are its low contours, which the
  // neighbours shape into polygons and bridges: the grouper's cores (0.36 of the spacing) and rings (0.64) came out lumpy and fused into 8s.
  const SHAPE = L.mark_shape === "round" ? 1 : L.mark_shape === "grown" ? 0 : -1;
  // v33 (22 Nov critique N5, N6): a "grown" mark is drawn from its own field, levelled to its own crest. The field is normalised over a window
  // (0.6 wavelength), and where a weaker blob lay inside a stronger neighbour's window its crest stayed under the level a full mark reaches, so it
  // was drawn as a speck or a soft grey smudge (the puffer's left side had as many grown blots as the right, 83 to 70, but drew most as specks).
  // A pigment blot is all or nothing: every mark grown is shown whole, in the outline growth gave it, with the same sharp edge.
  // The mark a sample belongs to is the nearest centre whose crest is not under the sample's own field (a weak centre beside a strong blob drew
  // the strong blob's flank as a horseshoe round it), and a mark reaches at most 1.6x its own radius from its centre: growth on a stretched or
  // folded surface (the gill crease) dragged blots into commas and streaks, where the photo's blots are compact, at most ~2.5x as long as wide.
  const pkV = q => q._v !== undefined ? q._v : (q._v = Math.max(0.05, smp(q.x, q.y, q.z)));
  // v31b: the disc or field drawing belongs to the MARK, not to the sample. v31 blended the two per sample by the local size ratio, so a mark
  // whose ratio sat in the blend window was drawn twice at half weight: where the field's mark and the disc disagree (a doublet caught
  // splitting, one centre) the field's other lobe showed as a grey half-tone ghost beside the spot (puffer 3D render 18:45Z). Now each mark
  // (the samples within 0.6 wavelength of its grown centre, nearest centre first) is drawn whole by one path, chosen by its own size ratio.
  // r8 express "field" (advisor HP-PAINT-1 B, 21 Nov): a density ground (melanophore density varying over a naked skin, the puffer's mottle) is the
  // field itself, not a set of marks: tone follows the grown field over a soft window (express_soft, share of the field's range, default 0.5)
  // round the size threshold, with no disc path, levelling, reach cap or gutter (those drew stamped discs and cut blots inside the maze, N2).
  // Also r8: the maze class is a ridge class (in STRIPE), so it never takes the disc path. Absent = r7 drawing.
  const FIELDX = L.express === "field", FXS = num(L.express_soft) ?? 0.5;
  const RHO_DISC = 0.5 * (RD0 + RD1); let TG = null, tg = 0;
  if (!STRIPE && R.PK.length) { let lm = 0; for (const q of R.PK) lm = Math.max(lm, R.lam[q.i]); tg = Math.max(1e-6, 0.6 * lm); TG = new Map(); for (const q of R.PK) { const kk = (Math.floor(q.x / tg) + 4096) * 67108864 + (Math.floor(q.y / tg) + 4096) * 8192 + (Math.floor(q.z / tg) + 4096); if (!TG.has(kk)) TG.set(kk, []); TG.get(kk).push(q); } }
  const markOf = (x, y, z, part = 0, vv) => { const cx = Math.floor(x / tg), cy = Math.floor(y / tg), cz = Math.floor(z / tg); let best = null, bd = 1e30;
    for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) for (let dz = -1; dz <= 1; dz++) { const Lq = TG.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!Lq) continue;
      for (const q of Lq) { if (part && q.p && q.p !== part) continue; const d = Math.hypot(x - q.x, y - q.y, z - q.z); if (d < 0.6 * R.lam[q.i] && d < bd && face(q, x, y, z, d) && !(vv !== undefined && 1.4 * pkV(q) < vv)) { bd = d; best = q; } } } return best; };
  // v34 gutter (21 Nov 3rd critique N7: trevally flecks touched and chained above the peduncle). Two marks the reaction grew apart keep the skin
  // between them: each mark's lateral inhibition holds its neighbour's pigment off. A "grown" mark (drawn from the field's own outline) now fades
  // out where a sample is nearly as close to the next centre as to its own: d1 > d2 - 0.08 wavelength (0.12 left the trevally's flecks at median
  // d 0.0087 SL, under the photo's 0.009-0.014 (TS5); 0.08 gives 0.0091 with the same count). A pair the reaction fused has one centre and stays one mark.
  const gut = (x, y, z, part, q0) => { const cx = Math.floor(x / tg), cy = Math.floor(y / tg), cz = Math.floor(z / tg); let b2 = 1e30;
    for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) for (let dz = -1; dz <= 1; dz++) { const Lq = TG.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!Lq) continue;
      for (const q of Lq) { if (q === q0 || (part && q.p && q.p !== part)) continue; const d = Math.hypot(x - q.x, y - q.y, z - q.z); if (d < b2 && face(q, x, y, z, d)) b2 = d; } }
    const d1 = Math.hypot(x - q0.x, y - q0.y, z - q0.z), g = 0.08 * R.lam[q0.i]; return 1 - sstep(-0.35 * g, 0.35 * g, d1 - (b2 - g)); };
  for (let i = 0; i < ns; i++) { const k = X.sampleLab(i); if (!k || (k === 2 && !onFin)) continue; cn = PN ? PN[i] : null; const p = PV[i], w = sW(p[0], p[1], p[2]) * (xoF ? xoF(p[0], p[1], p[2], k) : 1); if (w < 0.02 && !(PKG && !STRIPE)) continue; const v = smp(p[0], p[1], p[2]), rc = sC(p[0], p[1], p[2]);
    // v32b: a stripe's expression follows the zone weight over its whole fade (a bar fades out towards the back and belly, measured soft_h); v31
    // reached full expression at weight 0.5, so a bar stopped in a flat cut where the grown stripe ended (21 Nov critique G4). The skin turns off
    // below weight ~0.3 (Ki), so the expression is 0 there too
    const ww = STRIPE ? sstep(0.3, 1, w) : sstep(0.02, 0.5, w);
    // the disc path is for point marks only: a stripe is a ridge, continuous along its length however narrow, so its edge always comes from the field
    const mq = TG ? markOf(p[0], p[1], p[2], k) : null, bD = STRIPE ? 0 : SHAPE >= 0 ? SHAPE : mq ? (rhoC[mq.i] < RHO_DISC ? 1 : 0) : 1 - sstep(RD0, RD1, rc), mg = SHAPE === 0 && mq ? markOf(p[0], p[1], p[2], k, v) : null, fld = bD < 1 ? sstep(tO(rc * (1 + soft / 2)), tO(rc * (1 - soft / 2)), mg ? Math.min(1, v / pkV(mg)) : v) * (mg ? (1 - sstep(1.45 * pkR(mg), 1.75 * pkR(mg), Math.hypot(p[0] - mg.x, p[1] - mg.y, p[2] - mg.z))) * gut(p[0], p[1], p[2], k, mg) : 1) : 0, dsc = bD > 0 ? disc(p[0], p[1], p[2], pkR, k) : 0;
    core[i] = (FIELDX ? ww * sstep(tO(rc) - 0.5 * FXS, tO(rc) + 0.5 * FXS, v) : (fld * (1 - bD) * ww + dsc * bD)) * (EX ? EX(p[0] / SL) : 1);
    if (BID) BID[i] = BX.bar(p[0] / SL);
    // v32: the ring belongs to the mark and takes the mark's path (v31 drew every ring from the field, also round a disc core)
    if (ring) { const rr = sR(p[0], p[1], p[2]), rf = bD < 1 ? sstep(tO(rr * (1 + soft / 2)), tO(rr * (1 - soft / 2)), v) : 0, rd = bD > 0 ? disc(p[0], p[1], p[2], pkRR, k) : 0; ring[i] = rf * (1 - bD) * ww + rd * bD; }
    if (cen && core[i] > 0) { const ri = Math.max(0, rc - 2 * rmW / Math.max(1e-6, sLm(p[0], p[1], p[2]))), cf = bD < 1 && ri > 0 ? sstep(tO(ri * (1 + soft / 2)), tO(ri * (1 - soft / 2)), v) : 0, cd = bD > 0 ? disc(p[0], p[1], p[2], pkRC, k) : 0; cen[i] = Math.min(core[i], (cf * (1 - bD) * ww + cd * bD) * (EX ? EX(p[0] / SL) : 1)); }
    if (halo) { const rh = sH(p[0], p[1], p[2]), hf = bD < 1 ? sstep(tO(rh * (1 + HSOFT / 2)), tO(rh * (1 - HSOFT / 2)), v) : 0, hd = bD > 0 ? disc(p[0], p[1], p[2], pkRH, k, HSOFT) : 0; halo[i] = hf * (1 - bD) * ww + hd * bD; } }
  // r8 seat "scale" (advisor HP-PAINT-1 A, 21 Nov): a reflector mark (iridophores in the scale pockets) is a property of whole SCALES. The grown
  // field is read per scale cell of the skin_detail lattice (mean over many points on the scale, view-independent, from the mesh), a scale is ON
  // when its mean passes the quantile that gives the record's measured cover, and the mark is drawn as those scales' exposed plates: a fleck's
  // outline is scale margins, its long axis the row, its tone set scale by scale (tone_sd). No levelling, reach cap, gutter or mark_aspect.
  // Needs the per-vertex lattice (X.latV) and the per-sample one (X.latS); without them the layer draws as before and says so.
  if (L.seat === "scale") { const LV = X.latV, LS = X.latS;
    if (!LV || !LS) { if (X.notes) X.notes.push("paint: seat scale needs opt.lattice + opt.latticeV (paint/lattice.js): drawn unseated"); }
    else { const acc = new Map(), tmp = {}, BW = [[1 / 3, 1 / 3], [0.6, 0.2], [0.2, 0.6], [0.2, 0.2], [0.45, 0.45], [0.1, 0.45], [0.45, 0.1], [0.8, 0.1], [0.1, 0.8], [0.1, 0.1]];
      for (let t = 0; t < TP.length; t++) { if (TP[t] !== 1) continue; const a0 = T[3 * t], a1 = T[3 * t + 1], a2 = T[3 * t + 2];
        if (Math.max(LV.q[a0], LV.q[a1], LV.q[a2]) - Math.min(LV.q[a0], LV.q[a1], LV.q[a2]) > 4 || (LV.mask[a0] + LV.mask[a1] + LV.mask[a2]) < 1.5) continue;
        for (const [u, v] of BW) { const w2 = 1 - u - v, o = LV.at(u * LV.p[a0] + v * LV.p[a1] + w2 * LV.p[a2], u * LV.q[a0] + v * LV.q[a1] + w2 * LV.q[a2], tmp); if (!(o.id >= 0)) continue;
          const x = u * Vf[3 * a0] + v * Vf[3 * a1] + w2 * Vf[3 * a2], y = u * Vf[3 * a0 + 1] + v * Vf[3 * a1 + 1] + w2 * Vf[3 * a2 + 1], z = u * Vf[3 * a0 + 2] + v * Vf[3 * a1 + 2] + w2 * Vf[3 * a2 + 2];
          let c = acc.get(o.id); if (!c) acc.set(o.id, c = [0, 0, 0]); c[0] += smp(x, y, z); c[1] += sW(x, y, z) * (xoF ? xoF(x, y, z, 1) : 1); c[2]++; } }
      const ids = [], gs = []; for (const [id, c] of acc) { const W1 = c[1] / c[2]; if (W1 > 0.5) { ids.push(id); gs.push(c[0] / c[2]); } }
      const cover = num(L.cover) ?? 0.2, srt = gs.slice().sort((p0, q0) => p0 - q0), thr = srt.length ? srt[Math.min(srt.length - 1, Math.floor((1 - cover) * srt.length))] : 1, ON = new Map(), tsd = num(L.tone_sd) ?? 0.15;
      const hsh = (q0, n) => { let h0 = Math.imul(q0 ^ 0x9e3779b9, 0x85ebca6b) ^ Math.imul(n + 0x632be5ab, 0xc2b2ae35); h0 ^= h0 >>> 15; h0 = Math.imul(h0, 0x27d4eb2f); h0 ^= h0 >>> 13; return (h0 >>> 0) / 4294967296; };
      for (const [id, c] of acc) { const g = c[0] / c[2], W1 = c[1] / c[2]; if (W1 > 0.5 && g >= thr) ON.set(id, Math.min(1, 0.65 + 0.35 * sstep(thr, thr + 0.15, g)) * (1 - tsd * hsh(id, 5))); }
      let nOn = 0; for (let i = 0; i < ns; i++) { if (!(LS.mask[i] > 0.5) || X.sampleLab(i) !== 1) continue; const o = LS.at(LS.p[i], LS.q[i], tmp), on = o.id >= 0 ? ON.get(o.id) : undefined;
        core[i] = on ? on * sstep(0.02, 0.14, o.d / (o.k || 1)) * LS.mask[i] : 0; if (on) nOn++; }
      if (X.notes) X.notes.push(`paint: seat scale: ${ON.size} of ${ids.length} scales on (cover ${cover}), ${nOn} samples`); } }
  // zone of each sample (for the pass checks: density inside a zone), from the sample's own body place
  // zone of each sample, from the sample's own place (and on a fin, its base band): the pass checks' zone density, and the zone's own cells
  const ZC = Z.map(z0 => z0.cells ? cellsOf(z0.cells) : null), ZRC = Z.map(z0 => z0.ring_cells ? cellsOf(z0.ring_cells) : null), ZRM = Z.map(z0 => z0.rim_cells ? cellsOf(z0.rim_cells) : null), ZHC = Z.map(z0 => z0.halo_cells ? cellsOf(z0.halo_cells) : null), ZCELLS = ZC.some(c => c) || ZRC.some(c => c) || ZRM.some(c => c) || ZHC.some(c => c);
  let zw = null, zid = null; if (X.zoneOut || ZCELLS) { zw = new Float32Array(ns); zid = new Uint8Array(ns);
    for (let i = 0; i < ns; i++) { const k = X.sampleLab(i); if (!k) continue; const p = PV[i], s = p[0] / SL, e = X.extAt(p[0]), dy = p[1] - e.yc, hh = dy / Math.max(1e-6, dy >= 0 ? e.up : e.lo);
      let hLL = null; const f = X.llF ? X.llF(p[0]) : null; if (f !== null && f !== undefined) { const yL = e.yc + e.up - f * (e.up + e.lo); hLL = (yL - e.yc) / Math.max(1e-6, yL >= e.yc ? e.up : e.lo); }
      const part = k === 2 ? "fin" : "body", bw = part === "fin" && FINZ && X.sampleFinBand ? X.sampleFinBand(i) : 0, [w, j] = zoneOf(s, hh, hLL, part, bw, HU(p[0], dy, e), true); zw[i] = w; if (j >= 0) zid[i] = j; } }
  return { core, ring, cen, halo, rimCells: rmW && L.rim_cells ? cellsOf(L.rim_cells) : null, haloCells: rh0 && L.halo_cells ? cellsOf(L.halo_cells) : null, haloAmt: num(L.halo_amt) ?? 1, zw, zid, barId: BID, barCells: CB, cells: cellsOf(L.cells), ringCells: cellsOf(L.ring_cells), zoneCells: ZCELLS ? ZC : null, zoneRingCells: ZCELLS ? ZRC : null, zoneRimCells: ZCELLS ? ZRM : null, zoneHaloCells: ZCELLS ? ZHC : null, info: { n: R.n, ms: R.ms, h, centres: R.PK.length } };
}

// ---------------------------------------------------------------------------------------------------------------------------------------
// r9 softGrown (Paint, 21 Nov 2026): a grown layer expressed as soft pigment, with growth epochs.
// WHY (Paint regression finding 21 Nov, round8/earlier_vs_now.jpg): rounds 4-8 turned the grown field into hard single-size marks (discs,
// levelling, gutters, rims, halos), one rule at a time; the 16 Nov board Gary calls the cleanest was the raw Gray-Scott field drawn softly
// (turing_v1/bake_rd.py: threshold at a cover quantile, soft window). Real pigment patterns are density fields of chromatophores, so their
// edges are soft at the cell scale, and an adult's pattern carries its growth history (advisor HP2 D): the coarse pattern laid down when the
// fish was small is carried outward as the skin grows, and the reaction inserts finer structure in its gaps. So:
//   growth { span, persist, couple }: span = adult length / length at pattern onset -> K = round(log2 span) + 1 epochs at wavelengths
//     lam x 2^(K-1) .. lam (oldest first). Each later epoch's competence is lowered inside the earlier epochs' marks (couple, default 1), so the
//     fine pattern inserts in the gaps: coupled generations, not independent octaves. persist = tone of each finer epoch against the one
//     before (number, or one value per epoch oldest first; default 0.6).
//   cover (share of the competent skin the marks take; default from size/spacing), soft (window as a share of the field's range; 16 Nov 0.3).
//   epoch_cells [cells per epoch, oldest first] optional: a later generation may carry another cell mix (e.g. dark speckle on paler blotches).
//   ring_cover optional: a second level set of the same field (ring_cells) round each mark, e.g. a pale or dark rim: same growth, one more tone.
// Zones (region, s, h, outline, density_rel, size_rel, fins, grade_out) act on the competence exactly as in layer(). Record without
// express "soft": this function never runs.
// soft-layer resolution: the point spacing is capped at HMAX_SL of the body length, so a wide pattern (bars at 0.1 SL) still has a smooth
// edge (21 Nov r9: 16 points per 0.11 SL wavelength drew wobbly bar edges); finer than DENS per wavelength only adds points, the solve's
// wavelength holds (lamPPW, calibrated to 28 points per wavelength)
const HMAX_SL = 0.0035, SMOOTH_IT = 4;
function smoothPts(B, v, it) { if (!it) return v; const { P, n, grid, h } = B, r2 = 4 * h * h, s2 = 1.44 * h * h; let a = Float32Array.from(v), b2 = new Float32Array(n);
  for (let k = 0; k < it; k++) { for (let i = 0; i < n; i++) { const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2], cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h); let sw = 0, sv = 0;
      for (let dx = -2; dx <= 2; dx++) for (let dy = -2; dy <= 2; dy++) for (let dz = -2; dz <= 2; dz++) { const Lq = grid.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!Lq) continue;
        for (const q of Lq) { const d2 = (P[3 * q] - x) ** 2 + (P[3 * q + 1] - y) ** 2 + (P[3 * q + 2] - z) ** 2; if (d2 < r2) { const w = Math.exp(-d2 / s2); sw += w; sv += w * a[q]; } } }
      b2[i] = sw > 0 ? sv / sw : a[i]; } const t = a; a = b2; b2 = t; } return a; }
function crestNorm(B, v, it) { const { P, n, grid, h } = B, r2 = 4 * h * h; let M = Float32Array.from(v), M2 = new Float32Array(n);
  for (let k = 0; k < it; k++) { for (let i = 0; i < n; i++) { const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2], cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h); let m = M[i];
      for (let dx = -2; dx <= 2; dx++) for (let dy = -2; dy <= 2; dy++) for (let dz = -2; dz <= 2; dz++) { const Lq = grid.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (!Lq) continue;
        for (const q of Lq) if (M[q] > m && (P[3 * q] - x) ** 2 + (P[3 * q + 1] - y) ** 2 + (P[3 * q + 2] - z) ** 2 < r2) m = M[q]; }
      M2[i] = m; } const t = M; M = M2; M2 = t; }
  const o = new Float32Array(n); for (let i = 0; i < n; i++) o[i] = M[i] > 0.05 ? v[i] / M[i] : 0; return o; }

// r11 contact race (advisor HP-PAINT-4, Fable 21 Nov, grown_v1/advisor_hp4/answer.md): reticulated / honeycomb coats are a FROZEN CONTACT
// pattern: each grown spot's pigment patch spreads with the body until it meets its neighbour's, leaving a line of pale cells. A net is not a
// level set of one Gray-Scott field (advisor: 0-3 closed polygons of ~44 in every regime tried). Two Dijkstra races on the skin point graph
// from the grown centres: race 1 = arrival T1 + owner; race 2 = when the neighbour's front would have arrived (T2). Speed = competence x
// tissue noise (amp), birth time from spot strength (beta): seams curve and vary in width; amp = beta = 0 is the plain Voronoi (r10, fails the
// check). Field handed on: min(1, (T2 - T1) / (tau lam), (reach lam - T1) / (tau lam)); then the usual blur + cover threshold.
function contactRace(B, v, W, lamE, CT, seed) {
  const { P, n, grid, h } = B, amp = num(CT.amp) ?? 0.2, beta = num(CT.beta) ?? 0.15, tau = num(CT.tau) ?? 0.45, reach = num(CT.reach) ?? 1.2;
  const r2 = (2.2 * h) ** 2, nb = new Array(n);
  for (let i = 0; i < n; i++) { const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2], cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h), L = [];
    for (let dx = -3; dx <= 3; dx++) for (let dy = -3; dy <= 3; dy++) for (let dz = -3; dz <= 3; dz++) { const Q = grid.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (Q) for (const q of Q) if (q !== i) { const d2 = (P[3 * q] - x) ** 2 + (P[3 * q + 1] - y) ** 2 + (P[3 * q + 2] - z) ** 2; if (d2 < r2) L.push(q, Math.sqrt(d2)); } }
    nb[i] = L; }
  // centres: local maxima of v (within 0.3 wavelength), strength = peak
  const cen = [], R2 = (0.3 * lamE) ** 2, rc = Math.ceil(0.3 * lamE / h);
  for (let i = 0; i < n; i++) { if (v[i] < 0.35 || W[i] < 0.3) continue; const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2]; let top = true;
    for (let dx = -rc; dx <= rc && top; dx++) for (let dy = -rc; dy <= rc && top; dy++) for (let dz = -rc; dz <= rc && top; dz++) { const Q = grid.get((Math.floor(x / h) + dx + 4096) * 67108864 + (Math.floor(y / h) + dy + 4096) * 8192 + (Math.floor(z / h) + dz + 4096)); if (Q) for (const q of Q) if (q !== i && (v[q] > v[i] || (v[q] === v[i] && q < i)) && (P[3 * q] - x) ** 2 + (P[3 * q + 1] - y) ** 2 + (P[3 * q + 2] - z) ** 2 < R2) { top = false; break; } }
    if (top) cen.push(i); }
  // 'spacing' = the grown centres' own median nearest-neighbour distance (not the record wavelength: the mitosis regime packs tighter)
  const nnd = cen.map(i => { let b = 1e30; for (const j of cen) if (j !== i) { const d = (P[3 * i] - P[3 * j]) ** 2 + (P[3 * i + 1] - P[3 * j + 1]) ** 2 + (P[3 * i + 2] - P[3 * j + 2]) ** 2; if (d < b) b = d; } return Math.sqrt(b); }).sort((a, b) => a - b);
  // (the nearest-centre median is reported only: split pairs make it smaller than the territory scale; tau/reach use the wavelength)
  const nnMed = nnd.length ? nnd[nnd.length >> 1] : 0;
  const mm = cen.reduce((a, i) => a + v[i], 0) / Math.max(1, cen.length), t0 = cen.map(i => beta * lamE * (1 - v[i] / mm)), tmin = Math.min(0, ...t0);
  const tis = tissue(B, new Float64Array(n).fill(lamE), seed + 31), sp = new Float32Array(n); for (let i = 0; i < n; i++) sp[i] = Math.max(0.05, W[i]) * Math.exp(amp * tis[i]);
  const heapRun = (T, OW, seeds) => { const hp = []; const push = (d, i, o) => { hp.push([d, i, o]); let c = hp.length - 1; while (c > 0) { const pa = (c - 1) >> 1; if (hp[pa][0] <= hp[c][0]) break; [hp[pa], hp[c]] = [hp[c], hp[pa]]; c = pa; } };
    const pop = () => { const top = hp[0], last = hp.pop(); if (hp.length) { hp[0] = last; let c = 0; for (;;) { const l = 2 * c + 1, r = l + 1; let m = c; if (l < hp.length && hp[l][0] < hp[m][0]) m = l; if (r < hp.length && hp[r][0] < hp[m][0]) m = r; if (m === c) break; [hp[m], hp[c]] = [hp[c], hp[m]]; c = m; } } return top; };
    for (const [d, i, o] of seeds) if (d < T[i]) { T[i] = d; if (OW) OW[i] = o; push(d, i, o); }
    while (hp.length) { const [d, i, o] = pop(); if (d > T[i]) continue; const L = nb[i]; for (let q = 0; q < L.length; q += 2) { const k = L[q], nd = d + L[q + 1] * 2 / (sp[i] + sp[k]); if (nd < T[k]) { T[k] = nd; if (OW) OW[k] = o; push(nd, k, o); } } } };
  const T1 = new Float64Array(n).fill(1e30), OW = new Int32Array(n).fill(-1); heapRun(T1, OW, cen.map((i, j) => [t0[j] - tmin, i, j]));
  const seeds2 = []; for (let i = 0; i < n; i++) { const L = nb[i]; for (let q = 0; q < L.length; q += 2) { const k = L[q]; if (OW[k] !== OW[i] && OW[k] >= 0) seeds2.push([T1[k] + L[q + 1] * 2 / (sp[i] + sp[k]), i, 0]); } }
  const T2 = new Float64Array(n).fill(1e30); heapRun(T2, null, seeds2);
  // r11b (critique 8: grouper seams broken, cells fused): the seam is a share of the MEASURED centre spacing (nn), at least 2.5 point spacings
  // wide, and the field is drawn at the fixed level 0.5 (the cover quantile cut the seams to under one point spacing: f q25 0.03)
  const f = new Float32Array(n), tl = Math.max(2.5 * h, (num(CT.seam) ?? 0.14) * nnMed) * 2, rl = reach * nnMed; for (let i = 0; i < n; i++) f[i] = T1[i] > 1e29 ? 0 : Math.max(0, Math.min(1, (T2[i] - T1[i]) / tl, (rl - T1[i]) / tl));
  const fs = Array.from(f).sort((a, b) => a - b), q = p => fs[Math.floor(p * (n - 1))].toFixed(3); let own = 0; for (let i = 0; i < n; i++) if (OW[i] >= 0) own++;
  return { f, centres: cen.length, info: `lam ${(lamE).toFixed(2)} nn ${nnMed.toFixed(2)} h ${h.toFixed(2)} T1med ${Array.from(T1).sort((a,b)=>a-b)[n>>1].toFixed(2)} dTmed ${Array.from(T1).map((t,i)=>T2[i]-t).sort((a,b)=>a-b)[n>>1].toFixed(2)} nbmed ${nb[n>>1].length/2} spmed ${Array.from(sp).sort((a,b)=>a-b)[n>>1].toFixed(2)}, f q10 ${q(0.1)} q25 ${q(0.25)} q50 ${q(0.5)}, owned ${own}/${n}, seeds2 ${seeds2.length}` };
}
function softGrown(L, X, c) {
  const { SL, C, cname, Z, zoneOf, HU, sp0, spSL, G, onFin, FINZ, Vf, T, TP, TLB, gmin, PB, gradeOut, xoF } = c;
  // r10 body areas (critique 6: 5 of 6 records had one rule everywhere; Gary 21 Nov 09:35Z "needs belly, head and fin zones"). Default for
  // every soft layer, record areas {belly, belly_h, head, head_R, fin} overrides, areas false = the exception. head / fin scale the reaction's
  // wavelength (marks grow smaller on the head and on fin membrane, as on real fish: the newest, slowest-growing skin); belly fades the
  // expression below the flank (belly_h in half-heights, 0 = midline, -1 = belly edge), so the pattern thins out on the pale belly by growth,
  // not by an edge (the reaction runs through, as express_only).
  // r11 plan regions (advisor HP3 2.5): belly, head and fins are default regions every fish has; they act on the reaction BEFORE the solve
  // (competence = marks thin or merge by growth; wavelength scale), not on the drawing. Head ramp gill-0.06..gill+0.10 (wide: a step draws a wall). regions {head: {cover, scale}, belly: {cover, h}, fin: {scale}}
  // from the record's paint.plan.regions override; regions false = the exception. Plan masses (X.plan) add their own marks {cover, scale}.
  const RG0 = (X.planRegions === false || L.areas === false) ? null : X.planRegions || {}, ORI = cname === "bars" || cname === "lines", RG = RG0 ? { head: Object.assign(ORI ? { cover: 1, scale: 1, calm: 0 } : { cover: 1, scale: 1, calm: 0.35, calm_R: 3 }, RG0.head || {}), belly: Object.assign({ cover: 0.15, h: [-0.05, -0.55] }, RG0.belly || {}), fin: Object.assign({ scale: FINZ || ORI ? 1 : 0.8 }, RG0.fin || {}) } : null;
  // head default r11b: smaller marks at the SAME cover (cover 0.7 lightened every head the same way: Q4 on the stress 31 went from 56 to 189
  // look-alike pairs; Gary 09:37Z distinct species IMPORTANT). A calmer or bolder face is record data (regions.head, plan masses at the eye).
  // oriented classes (bars, lines): Gray-Scott changes MORPHOLOGY with k (a stripe region with lowered competence breaks into spots: r11 first
  // board, trevally belly and fins), so for them a region's cover thins the marks' pigment density (expression) and the reaction is left whole
  const gillS = X.lm ? X.lm("gill") : undefined, PLN = X.plan || null, PMK = PLN ? PLN.masses.map(M => M.marks || {}) : null, SGIRTH = num(L.spacing_girth) ?? 3;
  const gr = L.growth || {}, span = Math.max(1, num(gr.span) ?? 1), K = Math.max(1, Math.min(4, Math.round(Math.log2(span)) + 1)), cpl = num(gr.couple) ?? 1;
  const persOf = e => Array.isArray(gr.persist) ? (num(gr.persist[e]) ?? 1) : Math.pow(num(gr.persist) ?? 0.6, e);
  const STR = cname === "bars" || cname === "lines" || cname === "maze", szSL = num(L.size_SL) ?? 0.5 * spSL;
  const cover = num(L.cover) ?? (STR ? Math.min(0.7, szSL / spSL) : Math.min(0.7, 0.907 * (szSL / spSL) ** 2)), soft = num(L.soft) ?? 0.3;
  const FACE = L.face === false ? null : (L.face || {}), faceAni = FACE ? (num(FACE.ani) ?? 0) : 0, baseDir = cname === "lines" || cname === "bars" || (L.dir && num(L.ani) > 0);
  // face.ani (record): a pattern with no direction of its own (maze, spots) still runs radially toward the eye near it, with this anisotropy
  // (map puffer's eye lines); away from the eye it stays isotropic (per-point anisotropy weight = the lead weight)
  const seed = L.seed ?? 7, dirOn = baseDir || faceAni > 0, runAround = L.dir === "around" || (L.dir === undefined && cname === "bars");
  let vsum = 0; for (let i = 0; i < Vf.length; i += 97) vsum += Vf[i];
  // only the face fields that change the solve enter the key (accent, spread and reach on an unoriented layer act after it)
  const faceK = (() => { if (!dirOn || !L.face || typeof L.face !== "object") return dirOn ? L.face : undefined; const o = Object.assign({}, L.face); delete o.accent; delete o.spread; return Object.keys(o).length ? o : undefined; })();
  const key = "soft11_" + hashStr(JSON.stringify([RG, gillS, PLN ? [PLN.key, PMK] : 0, SGIRTH, X.arcAt ? 1 : 0, C, cname, spSL, G, Z, K, cpl, L.dir, L.ani, seed, PB, onFin, faceK, dirOn && X.eye ? [Math.round(X.eye.u), Math.round(X.eye.y)] : 0, X.finKey || "", X.rayKey || "", Vf.length, T.length, Math.round(vsum * 1e4), L.mature]));   // soft11 (5 Dec): the local draw; a cache grown by the old global draw is never reused
  const CDIR = typeof process !== "undefined" && process.env.GRD_CACHE, fsM = CDIR ? require("fs") : null;
  const ext = (x, y) => { const e = X.extAt(x), dy = y - e.yc; return { e, dy, hh: dy / Math.max(1e-6, dy >= 0 ? e.up : e.lo) }; };
  const hLLof = (x, e) => { const f = X.llF ? X.llF(x) : null; if (f === null || f === undefined) return null; const yL = e.yc + e.up - f * (e.up + e.lo); return (yL - e.yc) / Math.max(1e-6, yL >= e.yc ? e.up : e.lo); };
  // r10 big-shape tier (Gary 10:13Z squint test; 12 Nov coats read by body-scale value masses; reef scans FF-25/37, FM-03): growth.big
  // {SL, a, cover, couple} grows one more, much coarser generation first (wavelength SL x body length, the body's earliest pattern), drawn at
  // alpha a with the layer's own cells, so the coat carries a few big masses (saddles, broad bars, blotches) under the fine marks. Fine marks
  // still grow inside the masses unless couple > 0. Off unless the record asks (big shapes are species-specific).
    // (r10 default big tier for fine coats retired after critique 7: no squint gain, unpositioned patches; record option only)
  // r11b: growth.big DELETED (critique 8 audit: advisor HP3 retired it; the coarse tier drew unpositioned patches)
  if (gr.big && X.notes) X.notes.push("paint: growth.big retired (r11b), ignored");
  const BIG = null, NB = 0, KT = K;
  const regionAt = (x, y, z, s, hh, part) => {
    let rc = 1, sc2 = 1, rb = 1, pc = 1; if (RG) { if (part === "fin") sc2 *= num(RG.fin.scale) ?? 1; else { if (gillS !== undefined) { const wH = 1 - sstep(gillS - 0.06, gillS + 0.10, s); rc *= 1 + ((num(RG.head.cover) ?? 1) - 1) * wH; sc2 *= 1 + ((num(RG.head.scale) ?? 1) - 1) * wH; }
            if (hh < 0) { const bh = RG.belly.h || [-0.05, -0.55]; rb = 1 - (1 - (num(RG.belly.cover) ?? 1)) * (1 - sstep(bh[1], bh[0], hh)); } } }
        if (PLN) { const wm = PLN.at(x, y, z); for (let j = 0; j < wm.length; j++) if (wm[j] > 0) { const mk = PMK[j]; if (mk.cover !== undefined) { rc = rc * (1 - wm[j]) + (num(mk.cover)) * wm[j]; pc = pc * (1 - wm[j]) + num(mk.cover) * wm[j]; } if (mk.scale !== undefined) sc2 *= 1 + (num(mk.scale) - 1) * wm[j]; } }
    return [rc, sc2, rb * pc, rb]; };
  // the longest wavelength per unit of sp0 x sc anywhere (sub-step bound): grade, zones, and the region and plan-mass scales at their largest
  // on the body the girth cap (below) holds it under the largest half girth / SGIRTH, on the record's own sections (the arc table)
  const PMX = PMK ? PMK.reduce((a, mk) => a * Math.max(1, mk.scale !== undefined ? num(mk.scale) : 1), 1) : 1, LB0 = lamBound(G, Z);
  const LBb = LB0 * (RG ? Math.max(1, num(RG.head.scale) ?? 1) : 1) * PMX, LBf = onFin ? LB0 * (RG ? Math.max(num(RG.fin.scale) ?? 1, 0) : 1) * PMX : 0;
  let GMX = Infinity; if (SGIRTH > 0 && !ORI && X.arcAt) { GMX = 0; for (let q = 0; q <= 512; q++) { const af = X.arcAt(q / 512 * 1.2 * SL); GMX = Math.max(GMX, (af(1) - af(-1)) / SGIRTH); } }
  const lamB = sc => Math.max(Math.min(sp0 * sc * LBb, GMX), sp0 * sc * LBf);
  const EP = []; const t0 = Date.now();
  for (let e = 0; e < KT; e++) {
    const ri = e - NB, sc = ri < 0 ? num(BIG.SL) / spSL : Math.pow(2, K - 1 - ri), h = Math.min(sp0 * sc * gmin / DENS, HMAX_SL * SL), cf = CDIR ? `${CDIR}/grown_${key}_e${ri < 0 ? "B" + Math.round(1000 * num(BIG.SL)) : ri}.bin` : null;
    let B = null, v = null, W = null;
    if (cf && fsM.existsSync(cf)) { try { const buf = fsM.readFileSync(cf), n = buf.readUInt32LE(0), hh = buf.readFloatLE(4), f = new Float32Array(buf.buffer.slice(buf.byteOffset + 8, buf.byteOffset + 8 + 20 * n));
        const P = new Float64Array(3 * n); for (let i = 0; i < 3 * n; i++) P[i] = f[i]; v = f.slice(3 * n, 4 * n); W = f.slice(4 * n, 5 * n);
        const grid = new Map(); for (let i = 0; i < n; i++) { const k2 = (Math.floor(P[3 * i] / hh) + 4096) * 67108864 + (Math.floor(P[3 * i + 1] / hh) + 4096) * 8192 + (Math.floor(P[3 * i + 2] / hh) + 4096); if (!grid.has(k2)) grid.set(k2, []); grid.get(k2).push(i); }
        B = { P, n, grid, h: hh }; } catch (err) { B = null; } }
    if (!B) {
      B = bluePoints(Vf, Int32Array.from(T), h, seed + 1 + 13 * (ri < 0 ? 97 : ri)); const n = B.n, lam = new Float64Array(n), Ki = new Float64Array(n), live = new Uint8Array(n); W = new Float32Array(n);
      const dir = dirOn ? new Float64Array(3 * n) : null, dirW = dirOn && !baseDir ? new Float64Array(n) : null, prev = EP.filter(q => !q.big || (num(BIG.couple) ?? 0) > 0).map(q => ({ s: sampler(q.B, q.v), t: q.t, sw: q.sw }));
      for (let i = 0; i < n; i++) { const x = B.P[3 * i], y = B.P[3 * i + 1], z = B.P[3 * i + 2], s = x / SL, { e: ex, dy, hh } = ext(x, y), part = TP[B.tri[i]] === 2 ? "fin" : "body", lb = TLB[B.tri[i]];
        const bw = part === "fin" && FINZ && X.finBand ? X.finBand(lb, x, y, z) : 0, [w0, jz] = zoneOf(s, hh, hLLof(x, ex), part, bw, HU(x, dy, ex)), w = part === "fin" && X.finRay ? w0 * X.finRay(lb, x, y, z) : w0;
        const z0 = jz >= 0 ? Z[jz] : {}, go = part === "fin" && z0.grade_out && X.finOut ? gradeOut(z0.grade_out, X.finOut(lb, x, y, z)) : null, dr0 = num(z0.density_rel) ?? 1, dr = (dr0 > 0 ? dr0 : 1) * (go ? go[0] : 1);
        lam[i] = sp0 * sc * lerpAt(G, "spacing", s) / Math.sqrt(Math.max(0.05, dr))
        // r11 regions + plan masses: rc = the skin's competence share (1 = full pattern, 0 = none), sc2 = wavelength scale
        const [rc, sc2] = regionAt(x, y, z, s, hh, part);
        lam[i] *= sc2;
        // r11 spacing_girth (advisor HP3 2.5, critique 7 slender bodies): at least SGIRTH wavelengths round the half girth, so a slender body
        // grows a pattern, not a row of glyphs one wavelength tall
        // r11b: not for oriented classes (critique 8 trevally: bars broke into blobs at the eye and the peduncle where the girth cap shrank the
        // wavelength; a bar runs round the girth, so the slender-body rule has nothing to fix)
        if (SGIRTH > 0 && !ORI && part === "body" && X.arcAt) { const af = X.arcAt(x), hg = (af(1) - af(-1)); if (hg > 0) lam[i] = Math.min(lam[i], hg / SGIRTH); }
        W[i] = w; Ki[i] = C.k + (KOFF - C.k) * (1 - sstep(0.15, 0.6, w) * (ORI ? 1 : clamp01(rc))); live[i] = Ki[i] < KOFF ? 1 : 0;
        // coupling: inside an earlier generation's marks the skin is already pigmented, so the reaction's competence there is lower
        if (cpl && prev.length) { let m = 0; for (const p of prev) m = Math.max(m, sstep(p.t - p.sw / 2, p.t + p.sw / 2, p.s(x, y, z))); Ki[i] += cpl * (KOFF - C.k) * 0.5 * m; }
        if (dir) { if (!baseDir) { dir[3 * i] = 1; } else if (runAround) dir[3 * i] = 1; else { const ry = y - ex.yc, rl = Math.hypot(ry, z) || 1; dir[3 * i + 1] = -z / rl; dir[3 * i + 2] = ry / rl; }
          // face lead (Gary 21 Nov 09:34Z, the face is the focal point): near the eye an oriented pattern (stripes, bars, maze with a direction)
          // runs toward the eye, so its lines lead the viewer's eye in (lionfish head bars, puffer eye lines). The reaction's fast direction turns
          // to the circle round the eye, so stripes grow along the radius. face.lead (record, default 1; 0 or face false = the exception) and
          // face.reach in eye radii (default 5).
          const FC = FACE, lead = FC ? (num(FC.lead) ?? 1) : 0;
          if (lead > 0 && X.eye) { const E = X.eye, dx = x - E.u, dy2 = y - E.y, dd = Math.hypot(dx, dy2, Math.abs(z) - Math.abs(E.z)), wl = lead * (1 - sstep(1.5 * E.R, (num(FC.reach) ?? 5) * E.R, dd));
            if (dirW) dirW[i] = Math.max(0, wl); if (wl > 0) { const rl2 = Math.hypot(dx, dy2) || 1, tx = -dy2 / rl2, ty = dx / rl2, bx = dir[3 * i] * (1 - wl) + tx * wl, by = dir[3 * i + 1] * (1 - wl) + ty * wl, bz = dir[3 * i + 2] * (1 - wl), bl = Math.hypot(bx, by, bz) || 1; dir[3 * i] = bx / bl; dir[3 * i + 1] = by / bl; dir[3 * i + 2] = bz / bl; } } } }
      let seed0 = null;
      // prepattern lines (layout authored from the photos, detail grown): PB.lines [[ [s, h], [s, h], ... ], ...] polylines in (s, h), PB.lines_w
      // their measured widths (SL). The skin's competence is a little lower along each, as for bars, so the grown stripes lock to the measured
      // course instead of wandering; the stripe's edge, width variation and ends are the reaction's own.
      if (PB && Array.isArray(PB.lines) && ri === K - 1) { seed0 = new Float32Array(n); const LW = PB.lines_w || [];
        // the measured stations are joined as one smooth course (corner cutting, ends kept), and lines_taper (SL) lets a course's width run out
        // toward its two ends: a snapper's stripe ends in a point, the reaction alone rounds it off like a brush mark
        const TPR = Array.isArray(PB.lines_taper) ? 1 : num(PB.lines_taper) ?? 0, LINES = TPR > 0 ? PB.lines.map(cutCorners) : PB.lines;
        for (let i = 0; i < n; i++) { const x = B.P[3 * i], y = B.P[3 * i + 1], s = x / SL, { e: ex, dy, hh } = ext(x, y), hu = (dy >= 0 ? ex.up : ex.lo) / SL; let b = 0, bo = 0, bestD = 1e9;
          LINES.forEach((pl, j) => { let w2 = (num(LW[j]) ?? 0.012) / 2; let d = 1e9, tg = null; for (let q = 0; q + 1 < pl.length; q++) { const ax = pl[q][0], ay = pl[q][1] * hu, bx = pl[q + 1][0], by = pl[q + 1][1] * hu, px = s, py = hh * hu, vx = bx - ax, vy = by - ay, t = clamp01(((px - ax) * vx + (py - ay) * vy) / Math.max(1e-12, vx * vx + vy * vy)), dd = Math.hypot(px - ax - t * vx, py - ay - t * vy); if (dd < d) { d = dd; tg = [vx, vy]; } }
            if (dir && tg && d < bestD) { bestD = d; const tl = Math.hypot(tg[0], tg[1]) || 1, ry = y - ex.yc, zz = B.P[3 * i + 2], rl = Math.hypot(ry, zz) || 1, ay = -zz / rl, az = ry / rl, tx = tg[0] / tl, ty = tg[1] / tl; dir[3 * i] = -ty; dir[3 * i + 1] = tx * ay; dir[3 * i + 2] = tx * az; }   // the reaction's fast direction runs across the nearest measured course, so the stripe grows along it (a diagonal course does not break into dashes)
            if (TPR > 0) { const e = taperAt(PB, j, s - pl[0][0], pl[pl.length - 1][0] - s), out = s < pl[0][0] || s > pl[pl.length - 1][0]; w2 *= out ? 0.08 : 0.08 + 0.92 * Math.sqrt(e); }
            b += Math.exp(-((d / w2) ** 2)); if (d < w2) seed0[i] = 1; bo = Math.max(bo, Math.exp(-((d / (PB.lines_reach ?? 2.5) / w2) ** 2))); });
          // lines_only: the skin is competent only along the measured courses (stripes laid down on positional bands, no free stripes between)
          if (PB.lines_only) { Ki[i] = KOFF + (Ki[i] - KOFF) * bo; W[i] *= sstep(LINES_EXPR[0], LINES_EXPR[1], bo); } Ki[i] -= KBAR * Math.min(1, b); } }
      // lines_only also EXPRESSES only along the courses (head thread 5 Dec): k = KOFF does not stop the lines class's reaction (its feed
      // rate sits in the self-replicating spot regime), so spots budded off the stripes and spread over the whole skin; the zone's weight
      // hid them outside the zone, and the records kept their zones narrow for it (snapper: 'free spots grow far from the courses').
      // With the zone opened to fit a curved course, they showed as a row of pale dots along the back
      if (PB && PB.bars_s && ri === K - 1) { seed0 = new Float32Array(n); for (let i = 0; i < n; i++) { const s = B.P[3 * i] / SL; let b = 0; for (let j = 0; j < PB.bars_s.length; j++) { const w2 = (PB.bars_w ? PB.bars_w[j] : 0.03) / 2; b += Math.exp(-(((s - PB.bars_s[j]) / w2) ** 2)); if (Math.abs(s - PB.bars_s[j]) < w2) seed0[i] = 1; } Ki[i] -= KBAR * Math.min(1, b); } }
      const HOLD0 = PB && num(PB.lines_hold) >= 1;      // field_iters (23 Dec): under courses that are wholly settled the field only sways the edges; it need not be grown to its end
      const MAT = L.mature !== undefined ? Math.max(0, num(L.mature)) * (C.mature || 0) : undefined;
      const Eg = edges(B, dir, dir ? (baseDir ? (num(L.ani) ?? C.ani ?? 0) : faceAni) : 0, undefined, dirW), r = solve(B, Eg, lam, C, { iters: HOLD0 && num(PB.field_iters) ? PB.field_iters : undefined, seed: seed + 2 + 13 * (ri < 0 ? 97 : ri), Ki, seed0, mature: MAT, dmax: duOf(lamB(sc), B.h, C.LAM0), live: (() => { for (let i = 0; i < n; i++) if (Ki[i] < KOFF) live[i] = 1; return live; })() }); v = r.v;
      if ((r.wOver || r.dOver) && X.notes) X.notes.push(`paint: grown ${cname} epoch ${ri}: sub-steps from the sample's own maxima (${r.wOver ? 'row weight past 2.2x its bound' : ''}${r.dOver ? ' wavelength past its bound' : ''}), not stable under edits elsewhere`);
      if (cf) { try { const hd = Buffer.alloc(8); hd.writeUInt32LE(n, 0); hd.writeFloatLE(B.h, 4); fsM.writeFileSync(cf, Buffer.concat([hd, Buffer.from(Float32Array.from(B.P).buffer), Buffer.from(Float32Array.from(v).buffer), Buffer.from(Float32Array.from(W).buffer)])); } catch (err) { if (X.notes) X.notes.push("paint: soft cache not written: " + err.message); } }
    }
    // the 16 Nov bake smoothed the point field over ~2 texels before the threshold (the point set's irregular spacing otherwise shows as a
    // torn-paper edge). Here: SMOOTH_IT Jacobi passes of a Gaussian over each point's neighbours within 1.5 h (well under the wavelength)
    v = smoothPts(B, v, SMOOTH_IT);
    // r11 contact race (record contact: {amp, beta, tau, reach}): the net as the frozen contact of growing patches (advisor HP4)
    if (L.contact && ri === K - 1) { const CR = contactRace(B, v, W, sp0 * sc, L.contact, seed); v = CR.f; if (X.notes) X.notes.push(`paint: contact race: ${CR.centres} centres, ${CR.info}`); }
    // level "crest" (record): each grown mark expresses to its own crest (the field over its local maximum within ~half a wavelength), so a
    // weakly anchored stripe is drawn as whole as a strong one instead of breaking into its peaks (r9 snapper lower stripe)
    // r11 blur_SL (record): the grown field blurred before the threshold (Gaussian ~blur_SL), so neighbouring marks' tails sum and a high
    // threshold leaves a net along the saddles between them: polygon (honeycomb) coats from the field itself; the net curves and changes width
    // with each mark's size and strength (replaces the Voronoi spread). Expression only: no re-solve.
    if (L.level === "crest") v = crestNorm(B, v, Math.max(1, Math.round(0.5 * sp0 * sc / (2 * B.h))));
    if (num(L.blur_SL) > 0 && ri >= 0) v = smoothPts(B, v, Math.min(60, Math.round((num(L.blur_SL) * SL / (0.85 * B.h)) ** 2)));
    // spread_SL + net_SL (record, shares of SL): pigment spreading from each grown centre until it meets its neighbour's (contact inhibition),
    // as polygon (honeycomb, reticulated) coats form. Each mark grows out from its centre (the grown field's peaks) at one rate, so marks meet
    // along the lines equidistant from two centres, keeping a pale seam net_SL wide; spread_SL caps how far a mark reaches from its centre.
    // r11: spread_SL / net_SL (Voronoi d2 - d1 polygons: straight seams by construction, critique 7 "stained glass") DELETED; a polygon coat is
    // the grown field's own high-cover level set (cover ~0.6-0.75: marks merge, a curved pale net of varying width stays)
    if (num(L.spread_SL) > 0 && X.notes && ri === K - 1) X.notes.push("paint: spread_SL / net_SL retired (r11): polygon coats come from the field's level set (raise cover)");
    const SPREAD = null;
    // the 16 Nov expression: threshold at the cover quantile of the competent skin, window = soft x the field's 1-99 % range
    const vs = []; for (let i = 0; i < B.n; i++) if (W[i] > 0.5) vs.push(v[i]); vs.sort((a, b) => a - b); const qq = p => vs.length ? vs[Math.min(vs.length - 1, Math.floor(p * vs.length))] : 0.5;
    const CTL = !!(L.contact && ri === K - 1), ce = ri < 0 ? (num(BIG.cover) ?? 0.4) : num(Array.isArray(L.epoch_cover) ? L.epoch_cover[ri] : undefined) ?? cover, t = CTL ? 0.5 : qq(1 - ce), sw = CTL ? Math.max(1e-4, soft) : Math.max(1e-4, soft * (qq(0.99) - qq(0.01))), rcv = num(L.ring_cover), tr = rcv ? qq(1 - Math.min(0.95, ce + rcv)) : 0;
    EP.push({ B, v, W, t, sw, tr, a: ri < 0 ? (num(BIG.a) ?? 0.35) : persOf(ri), SPREAD, rng: qq(0.99) - qq(0.01), big: ri < 0 });
  }
  if (X.notes) X.notes.push(`paint: grown ${cname} soft layer: ${K} epoch(s), points ${EP.map(q => q.B.n).join("/")}, ${Date.now() - t0} ms`);
  // prepattern lines_hold (0-1): the pattern once it has settled on its measured courses. A stripe narrower than the reaction's own wavelength
  // starves and beads (22 Dec, snapper: the two upper stripes broke into dots, ends swelled), while in the adult fish the band of light
  // cells is locked to its course from end to end. So at each skin sample the band is the course itself, lines_w wide and running out over
  // lines_taper, its width swayed up to LINES_SWAY by the grown field; lines_edge (SL) = the dark margin. Expression only: no re-solve
  // outlines (22 Dec, clownfish): the same for bands with a shape of their own, polygons [[s, h], ...] traced on the photo (h past 1 = over the
  // back): settled domains of pale cells with a dark margin lines_edge wide, their edge swayed by the grown field
  // above true (28 Dec, squirrelfish seen head-on): this mark's outlines are drawn from above, [[s, z], ...], z = how far out from the midline (SL), under 0 = across it. A brow is nearly flat:
  // from the side its whole width is a few thousandths of a height, and stripes placed by height swerved over the eyes. Only the upper side of the fish carries them
  const TOPV = !!(PB && PB.above);
  const HO = PB && Array.isArray(PB.outlines) ? PB.outlines.map(o => { let q = o; for (let r = 0; r < 2; r++) q = q.flatMap((a, k) => { const b = q[(k + 1) % q.length]; return [[0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]], [0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]]]; }); return q; }) : null;
  const HW2 = HO ? HO.map(o => { const m = X.extAt(SL * o.reduce((q, p) => q + p[0], 0) / o.length), hu = TOPV ? 1 : (m.up + m.lo) / 2 / SL; let A = 0, U = 0; o.forEach((p, k) => { const q = o[(k + 1) % o.length]; A += (p[0] * q[1] - q[0] * p[1]) * hu / 2; U += Math.hypot(q[0] - p[0], (q[1] - p[1]) * hu); }); return 2 * Math.abs(A) / Math.max(1e-9, U); }) : null;      // (a band's mean breadth, SL)
  const HB = HO ? HO.map(o => o.reduce((b, p) => [Math.min(b[0], p[0]), Math.max(b[1], p[0]), Math.min(b[2], p[1]), Math.max(b[3], p[1])], [9, -9, 9, -9])) : null;      // (a coat of twenty lines: each skin sample asks only the bands it lies near)
  const HOLD = PB && (Array.isArray(PB.lines) || HO) ? clamp01(num(PB.lines_hold) ?? 0) : 0, HL = HOLD > 0 ? (PB.lines || []).map(cutCorners) : null, HE = HOLD > 0 ? num(PB.lines_edge) ?? 0 : 0;
  const held = (x, y, val, z) => { const eb = X.extAt(x), dy = y - eb.yc, half = dy >= 0 ? eb.up : eb.lo, hu = half / SL, s = x / SL, ph = dy / SL, q = EP[KT - 1], sway = 1 + LINES_SWAY * (2 * clamp01((val - q.t) / Math.max(1e-6, q.rng) + 0.5) - 1); let a = 0, r = 0;
    HL.forEach((pl, j) => { const s0 = pl[0][0], s1 = pl[pl.length - 1][0], w0 = (num((PB.lines_w || [])[j]) ?? 0.012) / 2; if (s < s0 - w0 || s > s1 + w0) return; let d = 1e9; for (let k = 0; k + 1 < pl.length; k++) { const ax = pl[k][0], bx = pl[k + 1][0]; if (s < Math.min(ax, bx) - 0.03 || s > Math.max(ax, bx) + 0.03) continue; const ay = pl[k][1] * hu, vx = bx - ax, vy = pl[k + 1][1] * hu - ay, t = clamp01(((s - ax) * vx + (ph - ay) * vy) / Math.max(1e-12, vx * vx + vy * vy)); d = Math.min(d, Math.hypot(s - ax - t * vx, ph - ay - t * vy)); }
      const tp = PB.lines_taper ? Math.pow(taperAt(PB, j, s - s0, s1 - s), 0.8) : 1, w2 = w0 * tp * sway, sf = Math.max(0.0008, 0.5 * soft * w0), st = num((PB.lines_strength || [])[j]) ?? 1; a = Math.max(a, st * (1 - sstep(w2 - sf, w2 + sf, d))); r = Math.max(r, st * (1 - sstep(w2 + HE * tp - sf, w2 + HE * tp + sf, d)) * sstep(0, 0.3, tp)); });
    if (HO && !(TOPV && dy <= 0)) { const hy = TOPV ? h => h : h => h * (h >= 0 ? eb.up : eb.lo) / SL; const hq = TOPV ? Math.abs(z) / SL : dy / Math.max(1e-6, half), hm = 0.012 / (TOPV ? 1 : Math.max(1e-6, hu)); for (let j = 0; j < HO.length; j++) { const o = HO[j], bb = HB[j]; if (s < bb[0] - 0.012 || s > bb[1] + 0.012 || hq < bb[2] - hm || hq > bb[3] + hm) continue; const d = polySD(o, s, hq, hy) - Math.min(OUTLINE_SWAY, LINES_SWAY * HW2[j]) * (sway - 1) / LINES_SWAY, sf = Math.min(0.0015, 0.3 * HW2[j]); a = Math.max(a, 1 - sstep(-sf, sf, d)); r = Math.max(r, 1 - sstep(HE - sf, HE + sf, d)); } }
    return [a, r]; };
  const PV = X.PV, ns = PV.length, RCS = new Float32Array(ns), core = new Float32Array(ns), ring = num(L.ring_cover) ? new Float32Array(ns) : null, EID = KT > 1 ? new Uint8Array(ns) : null;
  const S = EP.map(q => sampler(q.B, q.v)), SW = sampler(EP[KT - 1].B, EP[KT - 1].W);
  for (let i = 0; i < ns; i++) { const k = X.sampleLab(i); if (!k || (k === 2 && !onFin)) continue; const p = PV[i], ww = sstep(0.02, 0.5, SW(p[0], p[1], p[2])); if (ww <= 0) continue;
    let keep = 1, kr = 1, best = 0, be = 0;
    // areas.back (r10 squint test, Gary 10:13Z): the marks widen toward the back (pigment cover rises dorsally), so the coat carries a big
    // dark-back / pale-belly value shape at a squint, as countershaded fish do; the pattern itself is unchanged (same solve, threshold shifted)
    // r11: areas.back (height threshold shift) and face.accent (radial threshold shift) DELETED (advisor HP3 section 4: surface constructions
    // that drew their own shapes, the "back cap" and the eye "bruise"); the plan carries the body-scale value read
    // face accent (r10, Gary 11:05Z trevally face at a squint): face.accent > 0 widens the marks round the eye (the bar through the eye grows
    // bolder), so the face holds the coat's strongest dark; < 0 thins them (calmer face). Same solve, threshold shifted; record only (default 0)
    for (let e = 0; e < KT; e++) { const q = EP[e], val = S[e](p[0], p[1], p[2]), tt = q.t, a = q.a * sstep(tt - q.sw / 2, tt + q.sw / 2, val); keep *= 1 - a; if (a > best) { best = a; be = e; }
      if (ring) kr *= 1 - q.a * sstep(q.tr - q.sw / 2, q.tr + q.sw / 2, val); }
    let ex1 = 1; if (xoF) ex1 *= xoF(p[0], p[1], p[2], k);
    { const eb = X.extAt(p[0]), dyb = p[1] - eb.yc, RA = regionAt(p[0], p[1], p[2], p[0] / SL, dyb / Math.max(1e-6, dyb >= 0 ? eb.up : eb.lo), k === 2 ? "fin" : "body"); if (ORI) ex1 *= clamp01(RA[0]);
      // r11b (critique 8: belly cut bare, stranded blobs): the belly fades the marks' EXPRESSION for every class (cells stay, paler), it no
      // longer lowers competence; calm face (critique 8 fix 2, Gary 09:34Z face focal): unoriented marks fade toward the eye, regions.head.calm
      // at the eye rim (default 0.35) to none at calm_R eye radii; oriented classes keep the face lead instead
      ex1 *= clamp01(RA[3]); if (!ORI && RG && X.eye && (num(RG.head.calm) ?? 0) > 0) { const E = X.eye, dd = Math.hypot(p[0] - E.u, p[1] - E.y, Math.abs(p[2]) - Math.abs(E.z || 0)); ex1 *= 1 - num(RG.head.calm) * (1 - sstep(1.2 * E.R, (num(RG.head.calm_R) ?? 3) * E.R, dd)); }
      RCS[i] = clamp01(RA[2]) * ww * ex1; }   // tone share: belly countershade x plan mass covers (the head region changes the marks, not the tone) (head and plan covers change the marks, not the region's tone)
    if (HOLD > 0 && k !== 2) { const [ha, hr] = held(p[0], p[1], S[KT - 1](p[0], p[1], p[2]), p[2]); keep = keep * (1 - HOLD) + (1 - ha) * HOLD; kr = kr * (1 - HOLD) + (1 - Math.max(ha, hr)) * HOLD; }
    core[i] = ww * ex1 * (1 - keep); if (ring) ring[i] = Math.max(0, ww * ex1 * (1 - kr) - core[i]); if (EID) EID[i] = Math.max(0, be - NB); }
  // per-epoch cells ride on paint's zone-cells path (zid = the generation that carries the sample)
  const EC = Array.isArray(L.epoch_cells) && EID ? L.epoch_cells.map(cc => cc ? cellsOf(cc) : null) : null;
  let zw = null, zid = null; if (EC) { zw = new Float32Array(ns).fill(1); zid = EID; }
  return { core, ring, cen: null, halo: null, rimCells: null, haloCells: null, haloAmt: 1, zw, zid, barId: null, barCells: null, cells: cellsOf(L.cells), ringCells: cellsOf(L.ring_cells),
    zoneCells: EC, zoneRingCells: EC ? EC.map(() => null) : null, zoneRimCells: null, zoneHaloCells: null, rc: RCS, info: { n: EP.map(q => q.B.n), epochs: K, soft: true } };
}


// r11 planField (advisor HP-PAINT-3 section 2, Paint 21 Nov 2026): the fish-level PLAN, grown first, that carries the coat's squint read.
// WHY: a reaction with one rule everywhere has a constant local mean, so it squints to one tone (critique 7: every maze/spot stress plan a flat
// beige body). Real coats get their body-scale masses from position: pigment cells settle along anatomical courses (eye, gill, fin bases,
// dorsal midline, lateral line, segment boundaries) and spread from there. Here each record mass names a landmark + a course type and grows from
// it as a FRONT: arrival time of a spreading population over the whole skin (body + fins), speed varied by the tissue (seeded noise at the mass's
// own scale), so the border bends with girth, differs by seed and moves with the landmark (squint_check Q5). The mass is the region the front
// reaches within size_SL / 2 (soft edge edge_SL), limited dorsoventrally to span_h.
//   PL.masses[]: { at: landmark ("eye", "gill", "pect", "d0", "d1", "a0", "a1", "tail", any fin name+0/1, or a number s), course: "point" |
//     "dv" | "dorsal" | "ap", size_SL, span_h [h0, h1] (-1 belly .. 1 back), dL | cells, edge_SL, s: [s0, s1] (ap only), marks {cover, scale} }
// Returns { R: [per-sample weight array per mass], at(i, x, y, z) -> per-mass weights at any skin point (for the solve), info }.
// X: { m, faceLab, solveLab, PV, sampleLab, extAt, SL, lm(name) -> s share, eye {u, y, z, R}, notes }
const PLAN_H_SL = 0.008;
function planField(PL, X) {
  const MS = (PL && Array.isArray(PL.masses)) ? PL.masses : []; if (!MS.length) return null;
  const SL = X.SL, m = X.m, Vf = new Float64Array(3 * m.V.length); m.V.forEach((p, i) => { Vf[3 * i] = p[0]; Vf[3 * i + 1] = p[1]; Vf[3 * i + 2] = p[2]; });
  const T = []; m.F.forEach((F, f) => { const k = X.solveLab(X.faceLab(f)); if (!k) return; for (let i = 1; i + 1 < F.length; i++) T.push(F[0], F[i], F[i + 1]); });
  const seed = num(PL.seed) ?? 11, h = PLAN_H_SL * SL, B = bluePoints(Vf, Int32Array.from(T), h, seed + 101), n = B.n, P = B.P;
  // neighbour graph (within 2.2 h)
  const nb = []; const r2 = (2.2 * h) ** 2; for (let i = 0; i < n; i++) { const x = P[3 * i], y = P[3 * i + 1], z = P[3 * i + 2], cx = Math.floor(x / h), cy = Math.floor(y / h), cz = Math.floor(z / h), L = [];
    for (let dx = -3; dx <= 3; dx++) for (let dy = -3; dy <= 3; dy++) for (let dz = -3; dz <= 3; dz++) { const Q = B.grid.get((cx + dx + 4096) * 67108864 + (cy + dy + 4096) * 8192 + (cz + dz + 4096)); if (Q) for (const q of Q) if (q !== i) { const d2 = (P[3 * q] - x) ** 2 + (P[3 * q + 1] - y) ** 2 + (P[3 * q + 2] - z) ** 2; if (d2 < r2) L.push(q, Math.sqrt(d2)); } }
    nb.push(L); }
  const hOf = i => { const x = P[3 * i], e = X.extAt(x), dy = P[3 * i + 1] - e.yc; return dy / Math.max(1e-6, dy >= 0 ? e.up : e.lo); };
  const HH = new Float32Array(n); for (let i = 0; i < n; i++) HH[i] = hOf(i);
  const sOf = v => typeof v === "number" ? (X.notes && X.notes.push(`paint: plan: numeric at ${v} rejected (r11b: masses start from named landmarks only)`), NaN) : (X.lm && X.lm(String(v)) !== undefined ? X.lm(String(v)) : (X.notes && X.notes.push(`paint: plan: unknown landmark ${v}`), 0.5));
  const Rpts = [];
  MS.forEach((M, j) => {
    const r = 0.5 * (num(M.size_SL) ?? 0.1) * SL, e = Math.max(h, 0.5 * (num(M.edge_SL) ?? 0.02) * SL), sp = Array.isArray(M.span_h) ? M.span_h.map(Number) : [-1, 1], course = M.course || "point";
    const sL = M.at === "eye" && X.eye ? X.eye.u / SL : sOf(M.at), seeds = [];
    // tissue: the front's speed varies with the skin (seeded value noise at the mass's own scale, +-35 %), so its border is a grown front
    const lamT = new Float64Array(n).fill(Math.max(2 * h, 0.6 * r)), tis = tissue(B, lamT, seed + 7 * j + (num(M.seed) ?? 0));
    for (let i = 0; i < n; i++) { const s = P[3 * i] / SL, hh = HH[i];
      if (course === "point") { if (M.at === "eye" && X.eye) { const E = X.eye; if (Math.hypot(P[3 * i] - E.u, P[3 * i + 1] - E.y) < Math.max(1.5 * h, 1.3 * E.R) && Math.abs(P[3 * i + 2]) > 0.3 * Math.abs(E.z || 1)) seeds.push(i); }
        else { const hc = (sp[0] + sp[1]) / 2; if (Math.abs(s - sL) < 1.5 * h / SL && Math.abs(hh - hc) < 0.12) seeds.push(i); } }
      else if (course === "dv") { if (Math.abs(s - sL) < 0.8 * h / SL && hh >= sp[0] && hh <= sp[1]) seeds.push(i); }
      else if (course === "dorsal") { if (Math.abs(s - sL) < 0.8 * h / SL && hh > 0.85) seeds.push(i); }
      else if (course === "ap") { const ss = Array.isArray(M.s) ? M.s.map(sOf) : [sL, 0.95], hc = (sp[0] + sp[1]) / 2; if (s >= ss[0] && s <= ss[1] && Math.abs(hh - hc) < 0.06) seeds.push(i); } }
    if (!seeds.length && X.notes) X.notes.push(`paint: plan mass ${j} (${course} at ${M.at}): no seed points`);
    // Dijkstra arrival time (binary heap)
    const Ta = new Float64Array(n).fill(1e30), hp = [], push = (d, i) => { hp.push([d, i]); let c = hp.length - 1; while (c > 0) { const pa = (c - 1) >> 1; if (hp[pa][0] <= hp[c][0]) break; [hp[pa], hp[c]] = [hp[c], hp[pa]]; c = pa; } },
      pop = () => { const top = hp[0], last = hp.pop(); if (hp.length) { hp[0] = last; let c = 0; for (;;) { const l = 2 * c + 1, rr = l + 1; let mn = c; if (l < hp.length && hp[l][0] < hp[mn][0]) mn = l; if (rr < hp.length && hp[rr][0] < hp[mn][0]) mn = rr; if (mn === c) break; [hp[mn], hp[c]] = [hp[c], hp[mn]]; c = mn; } } return top; };
    for (const i of seeds) { Ta[i] = 0; push(0, i); }
    const lim = r + 3 * e; while (hp.length) { const [d, i] = pop(); if (d > Ta[i] || d > lim) continue; const L = nb[i], vi = Math.exp(0.35 * tis[i]);
      for (let q = 0; q < L.length; q += 2) { const k = L[q], vk = Math.exp(0.35 * tis[k]), nd = d + L[q + 1] * 2 / (vi + vk); if (nd < Ta[k]) { Ta[k] = nd; push(nd, k); } } }
    // dorsoventral reach: the span edge is soft over the same edge width (in half-heights at that station)
    const R = new Float32Array(n); for (let i = 0; i < n; i++) { if (Ta[i] > lim) continue; const ex = X.extAt(P[3 * i]), hu = Math.max(1e-6, HH[i] >= 0 ? ex.up : ex.lo), eh = e / hu;
      const ws = course === "point" ? 1 : sstep(sp[0] - eh, sp[0] + eh, HH[i]) * (1 - sstep(sp[1] - eh, sp[1] + eh, HH[i])); R[i] = (1 - sstep(r - e, r + e, Ta[i])) * ws; }
    { let a = 0; for (let i = 0; i < n; i++) a += R[i]; if (X.notes) X.notes.push(`paint: plan mass ${j} (${course} at ${M.at}): ${seeds.length} seeds, area ${(a / n).toFixed(3)} of skin points`); }
    Rpts.push(smoothPts(B, R, 2)); });
  const S = Rpts.map(v => sampler(B, v)), PV = X.PV, ns = PV.length, RS = Rpts.map(() => new Float32Array(ns));
  for (let i = 0; i < ns; i++) { if (!X.sampleLab(i)) continue; const p = PV[i]; for (let j = 0; j < S.length; j++) RS[j][i] = clamp01(S[j](p[0], p[1], p[2])); }
  return { R: RS, at: (x, y, z) => S.map(f => clamp01(f(x, y, z))), masses: MS, info: { n, seeds: MS.length }, key: hashStr(JSON.stringify([MS.map(M => [M.at, M.course, M.size_SL, M.span_h, M.edge_SL, M.s, M.seed]), seed, n])) };   // tone (dL, cells) is not in the solve key
}

module.exports = { planField, CLASS, KOFF, DENS, GROW0, ITER, RCK, bluePoints, pointRand, AJ_H2, wsMean, edges, solve, localNorm, blobs, thrFor, sampler, calibrate, sstep, tOf, tOfStripe, cellsOf, zoneW, layer, softGrown };
