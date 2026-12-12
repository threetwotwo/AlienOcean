// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// Alien Ocean World Sketch: reef generator (port of world/terrain_plan/sketch_proto.py, the Python twin).
// Input: a World record (schema alien-ocean/world-record/1). Output: depth, zones, exposure, bommies.
// Frame: metres, x east, y north, origin at the map centre. Depth positive down, mean sea level.
"use strict";
const WorldGen = (() => {
  const SCHEMA = "alien-ocean/world-record/1";

  // ---- noise, identical to the Python twin (64-bit maths reduced to the same low 32 bits)
  function hash(i, j, seed) {
    let h = (Math.imul(i | 0, 374761393) + Math.imul(j | 0, 668265263) + Math.imul(seed | 0, 2147483647)) >>> 0;
    h = Math.imul((h ^ (h >>> 13)) >>> 0, 1274126177) >>> 0;
    h = (h ^ (h >>> 16)) >>> 0;
    return (h & 0xFFFF) / 32767.5 - 1.0;
  }
  function vnoise(x, y, seed) {
    const i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j;
    const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
    const a = hash(i, j, seed) * (1 - sx) + hash(i + 1, j, seed) * sx;
    const b = hash(i, j + 1, seed) * (1 - sx) + hash(i + 1, j + 1, seed) * sx;
    return a * (1 - sy) + b * sy;
  }
  function fbm(x, y, cell, seed, oct = 4) {
    let v = 0, amp = 1, tot = 0, f = 1 / cell;
    for (let k = 0; k < oct; k++) { v += amp * vnoise(x * f + 17.3 * k, y * f - 9.1 * k, seed + 31 * k); tot += amp; amp *= 0.5; f *= 2; }
    return v / tot;
  }
  const ramp = (t, L, e) => (Math.sqrt(t * t + e * e) - Math.sqrt((t - L) * (t - L) + e * e) + L) / (2 * L);
  const sm = t => { t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); };

  // ---- curves
  const SPAN = 24;                       // curve samples per control span (also the spur-anchor unit)
  function catmull(pts) {
    const n = pts.length, out = [];
    if (n < 3) return out;
    const P = k => pts[(k + n) % n];
    for (let k = 0; k < n; k++) {
      const p0 = P(k - 1), p1 = P(k), p2 = P(k + 1), p3 = P(k + 2);
      for (let m = 0; m < SPAN; m++) {
        const t = m / SPAN, t2 = t * t, t3 = t2 * t;
        out.push([0, 1].map(c => 0.5 * (2 * p1[c] + (-p0[c] + p2[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t2 + (-p0[c] + 3 * p1[c] - 3 * p2[c] + p3[c]) * t3)));
      }
    }
    return out;
  }

  // ---- raster helpers
  function insideMask(poly, g) {
    // even-odd scanline fill at cell centres
    const m = new Uint8Array(g.n * g.n);
    for (let j = 0; j < g.n; j++) {
      const y = g.x0 + (j + 0.5) * g.cell, xs = [];
      for (let k = 0; k < poly.length; k++) {
        const a = poly[k], b = poly[(k + 1) % poly.length];
        if ((a[1] > y) !== (b[1] > y)) xs.push(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]));
      }
      xs.sort((p, q) => p - q);
      for (let k = 0; k + 1 < xs.length; k += 2) {
        let i0 = Math.ceil((xs[k] - g.x0) / g.cell - 0.5), i1 = Math.floor((xs[k + 1] - g.x0) / g.cell - 0.5);
        i0 = Math.max(0, i0); i1 = Math.min(g.n - 1, i1);
        for (let i = i0; i <= i1; i++) m[j * g.n + i] = 1;
      }
    }
    return m;
  }
  // exact Euclidean distance transform with the index of the nearest feature cell (Felzenszwalb & Huttenlocher)
  function edt(feat, n) {
    const INF = 1e20, colD = new Float64Array(n * n), colJ = new Int32Array(n * n);
    for (let i = 0; i < n; i++) {           // pass 1: along columns (j), nearest feature row
      let last = -1;
      for (let j = 0; j < n; j++) { if (feat[j * n + i]) last = j; colJ[j * n + i] = last; }
      let next = -1;
      for (let j = n - 1; j >= 0; j--) {
        if (feat[j * n + i]) next = j;
        const a = colJ[j * n + i];
        let best = a, d = a >= 0 ? j - a : INF;
        if (next >= 0 && next - j < d) { best = next; d = next - j; }
        colJ[j * n + i] = best; colD[j * n + i] = best >= 0 ? d * d : INF;
      }
    }
    const dist = new Float64Array(n * n), near = new Int32Array(n * n);
    const v = new Int32Array(n), z = new Float64Array(n + 1), f = new Float64Array(n);
    for (let j = 0; j < n; j++) {           // pass 2: along rows (i), lower envelope of parabolas
      for (let i = 0; i < n; i++) f[i] = colD[j * n + i];
      let k = 0; v[0] = 0; z[0] = -INF; z[1] = INF;
      for (let q = 1; q < n; q++) {
        if (f[q] >= INF) continue;
        if (f[v[0]] >= INF) { v[0] = q; z[0] = -INF; z[1] = INF; k = 0; continue; }
        let s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
        while (s <= z[k]) { k--; s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]); }
        k++; v[k] = q; z[k] = s; z[k + 1] = INF;
      }
      k = 0;
      for (let q = 0; q < n; q++) {
        while (z[k + 1] < q) k++;
        const p = v[k];
        dist[j * n + q] = Math.sqrt((q - p) * (q - p) + f[p]);
        near[j * n + q] = colJ[j * n + p] * n + p;
      }
    }
    return { dist, near };
  }
  function signedDist(poly, g) {
    // + outside, - inside (m); arc, outward normal and the control-span anchor of the nearest curve point
    const n = g.n, ins = insideMask(poly, g), np_ = poly.length;
    const L = [0];
    for (let k = 0; k < np_; k++) { const a = poly[k], b = poly[(k + 1) % np_]; L.push(L[k] + Math.hypot(b[0] - a[0], b[1] - a[1])); }
    const dense = [], segk = [];
    for (let k = 0; k < np_; k++) {
      const a = poly[k], b = poly[(k + 1) % np_], len = L[k + 1] - L[k];
      const m = Math.max(2, Math.floor(len / (g.cell * 0.5)));
      for (let q = 0; q < m; q++) {
        const t = q / m;
        dense.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]); segk.push(k);
      }
    }
    const feat = new Uint8Array(n * n), idx = new Int32Array(n * n).fill(-1);
    dense.forEach((p, q) => {
      const i = Math.min(n - 1, Math.max(0, Math.trunc((p[0] - g.x0) / g.cell)));
      const j = Math.min(n - 1, Math.max(0, Math.trunc((p[1] - g.x0) / g.cell)));
      feat[j * n + i] = 1; idx[j * n + i] = q;
    });
    const { dist, near } = edt(feat, n);
    // exact closest point on the polyline segments around the nearest sample (independent of EDT tie-breaks)
    let area = 0;
    for (let k = 0; k < np_; k++) { const a = poly[k], b = poly[(k + 1) % np_]; area += a[0] * b[1] - b[0] * a[1]; }
    const sgn = area > 0 ? 1 : -1, N2 = n * n;
    const out = { s: new Float64Array(N2), a: new Float64Array(N2), nx: new Float64Array(N2), ny: new Float64Array(N2),
      segi: new Int32Array(N2), loc: new Float64Array(N2), slen: new Float64Array(N2) };
    for (let c = 0; c < N2; c++) {
      const x = g.x0 + ((c % n) + 0.5) * g.cell, y = g.x0 + (Math.floor(c / n) + 0.5) * g.cell;
      const kq = segk[idx[near[c]]];
      let best = Infinity, bk = 0, bt = 0;
      for (let o = -1; o <= 1; o++) {
        const k = ((kq + o) % np_ + np_) % np_, A = poly[k], B = poly[(k + 1) % np_];
        const ex = B[0] - A[0], ey = B[1] - A[1];
        let t = ((x - A[0]) * ex + (y - A[1]) * ey) / (ex * ex + ey * ey + 1e-12); t = t < 0 ? 0 : t > 1 ? 1 : t;
        const d = Math.hypot(x - (A[0] + t * ex), y - (A[1] + t * ey));
        if (d < best - 1e-9) { best = d; bk = k; bt = t; }
      }
      const k0 = Math.floor(bk / SPAN) * SPAN, k1 = Math.min(k0 + SPAN, np_), len = L[bk + 1] - L[bk];
      const A = poly[bk], B = poly[(bk + 1) % np_], ex = B[0] - A[0], ey = B[1] - A[1], el = Math.hypot(ex, ey) + 1e-9;
      out.s[c] = ins[c] ? -best : best; out.a[c] = L[bk] + bt * len;
      out.nx[c] = ey / el * sgn; out.ny[c] = -ex / el * sgn;
      out.segi[c] = Math.floor(bk / SPAN); out.loc[c] = L[bk] - L[k0] + bt * len; out.slen[c] = L[k1] - L[k0];
    }
    return out;
  }
  function gauss(src, n, sigma) {
    // separable Gaussian, scipy.ndimage defaults (mode reflect, truncate 4)
    const r = Math.floor(4 * sigma + 0.5), w = [];
    let sum = 0; for (let k = -r; k <= r; k++) { const v = Math.exp(-0.5 * k * k / (sigma * sigma)); w.push(v); sum += v; }
    for (let k = 0; k < w.length; k++) w[k] /= sum;
    const refl = x => { const p = 2 * n; x = ((x % p) + p) % p; return x < n ? x : p - 1 - x; };
    const tmp = new Float64Array(n * n), out = new Float64Array(n * n);
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { let v = 0; for (let k = -r; k <= r; k++) v += w[k + r] * src[j * n + refl(i + k)]; tmp[j * n + i] = v; }
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { let v = 0; for (let k = -r; k <= r; k++) v += w[k + r] * tmp[refl(j + k) * n + i]; out[j * n + i] = v; }
    return out;
  }

  // ---- the generator
  // v67 CHASMS (Gary 14:11Z 8 Nov "more like a mountain, carved with chasms / deep valleys. explorable. good practice for deep water";
  // card "Mountain under the atoll"): the atoll sits on a drowned volcano, and its flanks are cut by submarine canyons. Each one heads at
  // the reef edge (often at a pass or a collapse), winds down the flank, widens and deepens with distance, has near-vertical walls, a
  // narrower inner gorge on its floor and a ledge part way up each wall. rec.chasms: {pts:[[x,y]...], w:[head, foot], d:[head, foot], mean}.
  // chasmAdd returns how much deeper the ground is at (x, y); the page's seabed ring calls the same function past the island square.
  function chasmPrep(list) { return (list || []).map((K, k) => { const cum = [0]; for (let i = 1; i < K.pts.length; i++) cum.push(cum[i - 1] + Math.hypot(K.pts[i][0] - K.pts[i - 1][0], K.pts[i][1] - K.pts[i - 1][1])); return { K, cum, L: cum[cum.length - 1], sd: 5100 + 17 * k }; }); }
  function chasmAdd(P, x, y) { let add = 0;
    for (const c of P) { const K = c.K, pts = K.pts; let bq = 1e9, bs = 0, ba = 0;
      for (let i = 1; i < pts.length; i++) { const ax = pts[i][0] - pts[i - 1][0], ay = pts[i][1] - pts[i - 1][1], L2 = ax * ax + ay * ay, t = Math.max(0, Math.min(1, ((x - pts[i - 1][0]) * ax + (y - pts[i - 1][1]) * ay) / L2));
        const qx = x - pts[i - 1][0] - ax * t, qy = y - pts[i - 1][1] - ay * t, q = Math.hypot(qx, qy); if (q < bq) { bq = q; bs = (ax * qy - ay * qx) >= 0 ? 1 : -1; ba = c.cum[i - 1] + t * Math.sqrt(L2); } }
      const wMax = K.w[1] * 1.2 + 40; if (bq > wMax) continue;
      const tt = Math.max(0, Math.min(1, ba / c.L)), f01 = (a, b, cell, sd) => 0.5 + 0.58 * fbm(a, b, cell, sd, 2);
      const qs = bs * bq - (K.mean || 6) * 2 * (f01(ba, 1.3, 45, c.sd) - 0.5);                    // the canyon winds
      const hw = (K.w[0] + (K.w[1] - K.w[0]) * tt) / 2 * (0.7 + 0.6 * f01(ba, 4.1, 30, c.sd + 1));  // and pinches and swells
      const dep = (K.d[0] + (K.d[1] - K.d[0]) * Math.sqrt(tt)) * sm(ba / 14) * (0.85 + 0.3 * f01(ba, 8.7, 20, c.sd + 2));
      const aq = Math.abs(qs) + 1.6 * Math.max(0, f01(x, y, 6, c.sd + 3) - 0.5) * 2 * Math.min(1, hw / 6);   // buttresses and spalls on the walls
      const prof = 1 - sm((aq - hw) / Math.max(2.5, 0.12 * hw)), inner = 1 - sm((aq - 0.45 * hw) / (0.3 * hw + 1));
      const ledge = (1 - sm((aq - hw - Math.max(4, 0.25 * hw)) / 2.5)) * (1 - prof);
      add = Math.max(add, dep * (0.82 * prof + 0.18 * inner) + 0.38 * dep * ledge); }
    return add; }
  // ROOF FLOOR (Terrain 12 Nov 2026, root fix that replaces dunes/roof_guard.py; Gary 07:54Z "root problems require root fixes"): the record may carry
  // rec.roof_floor = { n, cell_m, x0, y0, none, z_cm } (world/erosion/dunes/roof_floor.py; z_cm = Int16 LE cm, gzip + base64, row = y): the lowest ground
  // any shape may reach over cave rock. The height ends with z = max(z, floor): generate() applies it last, and whoever changes the ground afterwards
  // (the erosion bake's dz, a stand-in ground laid over it) calls applyRoofFloor(out, rec) again as the last step. Absent key = no limit.
  // The floor is read BILINEAR between the points of its lattice (x0 + (i + 0.5) * cell_m); a corner with no floor gives no weight, and under half the
  // weight there is no limit. In Node the grid is inflated with zlib; a browser page passes inflate(b64, Int16Array) or sets WorldGen.inflate.
  function roofFloor(rec, inflate) {
    const R = rec && rec.roof_floor; if (!R) return null;
    if (!R._z) {
      const inf = inflate || WG_INFLATE[0] || (typeof Buffer !== "undefined" && typeof require !== "undefined" ? (b64, T) => { const b = require("zlib").gunzipSync(Buffer.from(b64, "base64")); return new T(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength)); } : null);
      if (!inf) { if (!WG_INFLATE[1]) { WG_INFLATE[1] = 1; if (typeof console !== "undefined") console.warn("gen.js: rec.roof_floor present but no inflate here: no roof floor applied"); } return null; }
      Object.defineProperty(R, "_z", { value: inf(R.z_cm, Int16Array), enumerable: false });   // not written back into a saved record
    }
    const Z = R._z, n = R.n, cs = R.cell_m, x0 = R.x0, y0 = R.y0, none = R.none;
    return (x, y) => {
      let u = (x - x0) / cs - 0.5, v = (y - y0) / cs - 0.5; if (u < 0 || v < 0 || u > n - 1 || v > n - 1) return -Infinity;
      const i = Math.min(n - 2, u | 0), j = Math.min(n - 2, v | 0), fu = u - i, fv = v - j, c = j * n + i;
      let w = 0, z = 0;
      const a = Z[c], b = Z[c + 1], d = Z[c + n], e = Z[c + n + 1], wa = (1 - fu) * (1 - fv), wb = fu * (1 - fv), wd = (1 - fu) * fv, we = fu * fv;
      if (a > none) { w += wa; z += wa * a; } if (b > none) { w += wb; z += wb * b; } if (d > none) { w += wd; z += wd * d; } if (e > none) { w += we; z += we * e; }
      return w >= 0.5 ? z / w * 0.01 : -Infinity;
    };
  }
  function applyRoofFloor(out, rec, inflate) {
    const F = roofFloor(rec, inflate); if (!F) return { lifted: 0, max: 0 };
    const n = out.n, cs = out.cell, Dsm = out.wall && out.wall.Dsm; let lifted = 0, max = 0;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const c = j * n + i, f = F(out.x0 + (i + 0.5) * cs, out.x0 + (j + 0.5) * cs); if (!(f > -1e9)) continue;
      const up = out.D[c] + f; if (up > 0.0005) { out.D[c] -= up; if (Dsm) Dsm[c] -= up; lifted++; if (up > max) max = up; } }
    return { lifted, max: +max.toFixed(3) };
  }
  const WG_INFLATE = [null, 0];
  function generate(rec, cell, opts) {
    const t0 = (typeof performance !== "undefined" ? performance : Date).now();
    const size = rec.size_m, n = Math.round(size / cell), g = { n, cell, x0: -size / 2 };
    const N2 = n * n, X = new Float64Array(N2), Y = new Float64Array(N2);
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { X[j * n + i] = g.x0 + (i + 0.5) * cell; Y[j * n + i] = g.x0 + (j + 0.5) * cell; }
    const shores = (rec.islands || []).filter(p => p.length >= 3).map(catmull);
    const crests = (rec.crests || []).filter(p => p.length >= 3).map(catmull);
    // shore: union of islands (min signed distance); crest: the nearest reef line wins
    let ds = new Float64Array(N2).fill(1e9);
    for (const sh of shores) { const r = signedDist(sh, g); for (let c = 0; c < N2; c++) ds[c] = Math.min(ds[c], r.s[c]); }
    let C = null;
    for (const cr of crests) {
      const r = signedDist(cr, g);
      if (!C) { C = r; continue; }
      for (let c = 0; c < N2; c++) if (Math.abs(r.s[c]) < Math.abs(C.s[c])) for (const k in C) C[k][c] = r[k][c];
    }
    if (!C) { C = { s: new Float64Array(N2).fill(-1e4), a: new Float64Array(N2), nx: new Float64Array(N2), ny: new Float64Array(N2), segi: new Int32Array(N2), loc: new Float64Array(N2), slen: new Float64Array(N2).fill(1) }; }
    // swell: compass bearing it comes FROM (0 north, 90 east) -> unit vector toward its source
    const b = rec.swell_from_bearing_deg * Math.PI / 180, swx = Math.sin(b), swy = Math.cos(b);
    let E = new Float64Array(N2);
    for (let c = 0; c < N2; c++) E[c] = Math.min(1, Math.max(0, C.nx[c] * swx + C.ny[c] * swy));
    E = gauss(E, n, 40 / cell);
    const D = new Float64Array(N2), Z = new Uint8Array(N2), lock = new Float64Array(N2), P = new Float64Array(N2), PC = new Float64Array(N2);
    // v48 THE GATE (Gary card 14:53Z Nov 7, places first): a pass with a width (w) is a channel cut through the reef rim by the tide,
    // lagoon to ocean, across the reef line at its own spot (reef normal from the nearest crest cell): flat floor with sand waves, near-vertical
    // walls (2.5 m), deepening seaward to 'depth' at the crest and more down the fore reef, a little meander, a flood-tide sand shoal where it opens
    // into the lagoon. PC = channel share (the grow reads it as tidal current). Passes without w keep the old round pass (old islands identical).
    const CHZ = chasmPrep(rec.chasms);
    const CH = (rec.passes || []).filter(ps => ps.w).map(ps => { let bc = 0, bd = 1e18; for (let c = 0; c < N2; c++) { const dd = (X[c] - ps.x) ** 2 + (Y[c] - ps.y) ** 2; if (dd < bd) { bd = dd; bc = c; } }
      const nl = Math.hypot(C.nx[bc], C.ny[bc]) || 1; return { ps, nx: C.nx[bc] / nl, ny: C.ny[bc] / nl }; });
    const PI = new Float32Array(N2), WH = new Float32Array(N2), WS = new Float32Array(N2), WL = new Float32Array(N2);   // edge profile: the wall's height, start and run per cell (close-ups redraw it sharp)
    const lagoon = rec.lagoon_depth_m, h = k => (k * 0.6180339887) % 1.0;
    // REEF EDGE PROFILES (G1, Gary Proceed 19:13Z 6 Nov; realism audit EiReid6uBFet9EjfFQP5ed sec 4): rec.edge_profile 0 = the one
    // template on every side (flat 2.2 m, straight 15 deg ramp, 30 m step), 1 = exposure-driven families, mixed by exposure E:
    // windward = crest rim at 0.3-0.8 m, flat deepening 0.5 -> 1.5 m toward the lagoon with a moat at its back, reef front to 3 m,
    // spur terrace at 2-5 deg to ~12 m, 30-45 deg slope, near-vertical wall 20-40 m tall, 30 deg talus; leeward = no rim (flat
    // ~1.7 m to the edge), a 15-25 deg slope to 40-55 m cut by downslope sand chutes, then a gentle apron. Pins stay as drawn.
    const EP = Math.min(1, Math.max(0, +rec.edge_profile || 0)), D2R = Math.PI / 180;
    const LIPS = (rec.pins || []).filter(p => p.lip > 0);
    const PAVE = (rec.pins || []).filter(p => p.pavement);
    const BAS = (rec.pins || []).filter(p => p.basin);
    const GRV = (rec.pins || []).filter(p => p.grooves && p.grooves.deepen > 0);
    const GOR = (rec.pins || []).filter(p => p.grooves && p.grooves.organic);   // pin.grooves.organic {jitter, len_min, depth_vary, fork, wander, taper, ...} (12 Nov, Gary 03:41Z 'Wall grooves still combed'): the place's own groove habit, blended in over its blend. Absent = unchanged.
    const LEDG = (rec.pins || []).filter(p => p.ledges && p.ledges.step > 0);   // places where rock beds outcrop as ledges (Deep Kelp)   // places whose spur-and-groove is cut deeper (Coral Canyons)   // places with an outcropping rock pavement (Sargassum Forest)
    const SG = rec.spur_groove && rec.spur_groove.lam_wind > 0 ? { lam_lee: 30, amp_wind: 2.6, start: 10, ...rec.spur_groove } : null;
    // spur_groove.avoid: { cells: [[x0, y0] 2 m lower-left], circles: [[x, y, r]], feather: m, smooth: 1 } -> AVf(x, y) 0 inside, 1 beyond the feather
    // makeAV(shrink): the same field with every circle shrunk by shrink m (Caves 9 Nov: the Gate's walls may change from the mouth's
    // brow lock r+4 outward, i.e. the r+10 circles shrunk by 6; cells stay whole). AVf = makeAV(0).
    const makeAV = shrink => { if (!(SG && SG.avoid)) return () => 1; const A = SG.avoid, ac = 2, an = Math.ceil(size / ac), ax0 = -size / 2, dist = new Float32Array(an * an).fill(1e9), fe = A.feather || 8;
      for (const [x0, y0] of A.cells || []) { const i = Math.floor((x0 + 1 - ax0) / ac), j = Math.floor((y0 + 1 - ax0) / ac); if (i >= 0 && j >= 0 && i < an && j < an) dist[j * an + i] = 0; }
      for (const [cx, cy, r0] of A.circles || []) { const r = r0 - shrink; for (let j = Math.max(0, Math.floor((cy - r - ax0) / ac)); j <= Math.min(an - 1, Math.floor((cy + r - ax0) / ac)); j++) for (let i = Math.max(0, Math.floor((cx - r - ax0) / ac)); i <= Math.min(an - 1, Math.floor((cx + r - ax0) / ac)); i++) if (Math.hypot(ax0 + (i + 0.5) * ac - cx, ax0 + (j + 0.5) * ac - cy) <= r) dist[j * an + i] = 0; }
      for (let pass = 0; pass < 2; pass++) for (let q = 0; q < an * an; q++) { const k = pass ? an * an - 1 - q : q, i = k % an, j = (k - i) / an, sg = pass ? 1 : -1; let v = dist[k];
        for (const [di, dj, w] of [[sg, 0, 1], [0, sg, 1], [sg, sg, 1.4142], [-sg, sg, 1.4142]]) { const ii = i + di, jj = j + dj; if (ii >= 0 && jj >= 0 && ii < an && jj < an) v = Math.min(v, dist[jj * an + ii] + w * ac); } dist[k] = v; }
      // avoid.smooth (Terrain 12 Nov 2026, root fix 4): the field was read from the nearest 2 m cell, so every shape it fades (lagoon floor waves, spurs,
      // pavement, ledges) stood as 2 m stairs in the feather band: straight kink lines beside the caves (x 16-21, y -100..-85). With smooth the distance
      // is read bilinear between the cell centres, and starts half a cell later (1.5 cells) so the untouched zone is never smaller. Absent = unchanged.
      if (A.smooth) return (x, y) => { const u = Math.min(an - 1, Math.max(0, (x - ax0) / ac - 0.5)), v = Math.min(an - 1, Math.max(0, (y - ax0) / ac - 0.5)), i = Math.min(an - 2, u | 0), j = Math.min(an - 2, v | 0), fu = u - i, fv = v - j, c = j * an + i;
        return sm(((dist[c] * (1 - fu) + dist[c + 1] * fu) * (1 - fv) + (dist[c + an] * (1 - fu) + dist[c + an + 1] * fu) * fv - 1.5 * ac) / fe); };
      return (x, y) => { const i = Math.min(an - 1, Math.max(0, Math.floor((x - ax0) / ac))), j = Math.min(an - 1, Math.max(0, Math.floor((y - ax0) / ac))); return sm((dist[j * an + i] - ac) / fe); }; };
    const AVf = makeAV(0), AVbrow = (rec.passes || []).some(q => q.natural) ? makeAV(6) : AVf;
    const AFr = rec.apron_front || null;
    const HSt = rec.hole_site || null;
    // pin.basin.shape (11 Nov, World Sketch audit: the basin read as a made arena): the outline wanders (low harmonics, all outward) with
    // a lobe at the entrance, the wall width changes round the basin, a bench on one side, a slump (scar cut back, debris fan on the floor),
    // a rock buttress, a sand channel in from the lagoon (a way in), and a living floor: rises gently away from the cave openings (never
    // deeper than floor), low current drifts, scour hollows at trunk feet with a sand tail downstream. Absent = the plain ellipse.
    // rec.rift_trace {path [[x, y]], depth, w, wobble, sinks {every, r: [min, max], depth: [min, max]}, skip [[x, y, r]]} (11 Nov, World Sketch
    // audit): the fault that cracked the limestone shows on the lagoon floor as a faint sag with a line of small collapse sinks, from place
    // to place along the cave below; never over cave rooms or locks (AVf), only on lagoon floor. Absent = unchanged.
    const RT = rec.rift_trace || null, RTs = [], BR = rec.back_rag && rec.back_rag.amp > 0 ? rec.back_rag : null;
    if (RT) { let acc = 0, k = 0; const P = RT.path, ev = (RT.sinks || {}).every || 38;
      for (let i = 0; i + 1 < P.length; i++) { const L = Math.hypot(P[i + 1][0] - P[i][0], P[i + 1][1] - P[i][1]);
        while (acc < L) { const t = acc / L, ox = P[i][0] + (P[i + 1][0] - P[i][0]) * t, oy = P[i][1] + (P[i + 1][1] - P[i][1]) * t, h1 = 0.5 + 0.5 * hash(k, 3, 191), h2 = 0.5 + 0.5 * hash(k, 4, 192), h3 = hash(k, 5, 193);
          const nx = -(P[i + 1][1] - P[i][1]) / L, ny = (P[i + 1][0] - P[i][0]) / L, rr = RT.sinks ? RT.sinks.r[0] + (RT.sinks.r[1] - RT.sinks.r[0]) * h1 : 0;
          if (RT.sinks) RTs.push([ox + nx * h3 * 2.5, oy + ny * h3 * 2.5, rr, RT.sinks.depth[0] + (RT.sinks.depth[1] - RT.sinks.depth[0]) * h2]);
          acc += ev * (0.55 + 0.9 * (0.5 + 0.5 * hash(k, 6, 194))); k++; } acc -= L; } }
    const BSH = BAS.map(pn => { const B = pn.basin, S = B.shape; if (!S) return null; const sd = S.seed || 7, hk = [];
      for (let k = 2; k <= 6; k++) hk.push([k, (0.5 + 0.5 * hash(k, sd, 181)) / k, Math.PI * (1 + hash(k, sd, 182))]);
      const hn = th => { let v = 0, t = 0; for (const [k, a, ph] of hk) { v += a * Math.cos(k * th + ph); t += a; } return v / t * 1.6; };   // about -1..1
      const hw = []; for (let k = 1; k <= 4; k++) hw.push([k, (0.5 + 0.5 * hash(k, sd, 183)) / k, Math.PI * (1 + hash(k, sd, 184))]);
      const hwn = th => { let v = 0, t = 0; for (const [k, a, ph] of hw) { v += a * Math.cos(k * th + ph); t += a; } return v / t * 1.6; };
      const nth = deg => Math.atan2(Math.sin(deg * D2R) / B.b, Math.cos(deg * D2R) / B.a);   // a world bearing -> the ellipse angle
      const dang = (a, b) => { let d = a - b; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return d; };
      const g = (th, deg, wdeg) => Math.exp(-Math.pow(dang(th, nth(deg)) / (wdeg * D2R), 2));
      const E = S.entrance || null, eB = E ? Math.atan2(E.to[1] - E.from[1], E.to[0] - E.from[0]) * 180 / Math.PI + 180 : 0;
      const RMP = (E ? [E] : []).concat(S.exits || []);   // shape.exits [{from, to, w, fan, bend, z0, side}]: more sand ramps like the entrance (a gentle way on out of the basin)
      return { hn, hwn, g, E, eB, dang, nth, RMP }; });
    const PK = rec.peak || null;
    // rec.peak.stamp {nx, ny, cell, z_cm (base64 int16, rows south to north)}: a real island's ground, scaled (MATCH FIRST, Gary 9 Nov).
    const PKS = PK && PK.stamp ? (() => { const S = PK.stamp, bin = typeof atob === "function" ? Uint8Array.from(atob(S.z_cm), ch => ch.charCodeAt(0)) : Uint8Array.from(Buffer.from(S.z_cm, "base64"));
      const z = new Int16Array(bin.buffer, bin.byteOffset, S.nx * S.ny), ca = Math.cos((PK.rot_deg || 0) * Math.PI / 180), sa = Math.sin((PK.rot_deg || 0) * Math.PI / 180);
      return (x, y) => { const lx = x - PK.x, ly = y - PK.y, u = (lx * ca + ly * sa) / S.cell + S.nx / 2 - 0.5, v = (-lx * sa + ly * ca) / S.cell + S.ny / 2 - 0.5;
        if (u < 0 || v < 0 || u > S.nx - 1.001 || v > S.ny - 1.001) return null; const i = Math.floor(u), j = Math.floor(v), fu = u - i, fv = v - j, k = j * S.nx + i;
        return ((z[k] * (1 - fu) + z[k + 1] * fu) * (1 - fv) + (z[k + S.nx] * (1 - fu) + z[k + S.nx + 1] * fu) * fv) / 100; }; })() : null;
    const FRG = rec.front_rag && rec.front_rag.amp > 0 ? rec.front_rag : null;
    const BOUT = (rec.pins || []).filter(p => p.build_out && p.build_out.m > 0);   // pin.build_out {m, blend} (12 Nov, Coral Canyons moved 10 m out to sea, Gary 03:54Z): the reef front has built out seaward by m inside the pin (faded over blend), so the place keeps its depths. Absent = unchanged.
    const LF = rec.lagoon_floor || null, LFskip = LF ? (rec.pins || []).filter(q => (LF.skip || []).includes(q.place)).concat((LF.flat || []).map(([x, y, r, bl]) => ({ x, y, r, blend: bl }))) : [];   // skip: place names; flat: [[x, y, r, feather]]
   // places with their own drop-off depth (the Wall)
    // SMALL ISLAND (Gary 12:16Z + card 12:18Z 7 Nov: ~500 m across, quality over quantity): rec.edge_scale < 1 shortens the long gentle
    // parts of the reef profile (reef-flat width, windward terrace, leeward slope, talus/apron) so a small island keeps every zone;
    // the steep parts (reef front, slope, wall) keep their real angles. Absent or 1 = unchanged.
    const HS = rec.edge_scale > 0 && rec.edge_scale < 1 ? +rec.edge_scale : 1;
    for (let c = 0; c < N2; c++) {
      const x = X[c], y = Y[c], s = C.s[c], e = E[c];
      // rec.hole_site {x, y, r, rim_w, rim_depth} (9 Nov, Gary: the Blue Hole moves into the lagoon-centre cay, off-centre, bigger):
      // the cay's land and its beach shallows are cut back clear of the hole (lobed edge), so the hole opens in lagoon water.
      const hsD = HSt ? Math.hypot(x - HSt.x, y - HSt.y) : 1e9;
      let dsc = ds[c];
      if (HSt) { dsc = Math.max(dsc, HSt.r + (HSt.rim_w || 10) + (HSt.clear || 30) + 6 * fbm(x, y, 25, 131, 2) - hsD);
        if (HSt.land_west_of != null) { const fd = HSt.cut_r ? sm((HSt.cut_r - hsD) / 25) : 1; dsc += Math.max(0, fd * (x - HSt.land_west_of + 5 * fbm(x, y, 20, 135, 2) - dsc)); } }   // no land east of land_west_of (lobed), within cut_r of the hole (fading over 25 m; absent = everywhere)
      // rec.spur_groove (Reef composition + Coral Canyons, 8 Nov): real windward spur-and-groove, grooves every lam_wind m (8-20 m
      // on real crests), spurs amp_wind m tall, starting right at the crest (start m ramp) instead of 10 m behind it. Absent = as before.
      const W = (22 + 70 * Math.exp(-3 * e)) * HS, lam = SG ? SG.lam_lee - (SG.lam_lee - SG.lam_wind) * e : 46 - 26 * e, G0 = SG ? 1 + (SG.amp_wind - 1) * e : 1 + 1.6 * e;
      const fore = 95 + 8 * fbm(x, y, 60, 13, 2);
      let d = lagoon;
      const sh = sm((dsc + 5) / 60); d = d * sh + 0.3 * (1 - sh);
      // rec.back_rag {amp, lam, fine} (11 Nov, World Sketch audit: the back-reef bands ran as smooth parallel curves like offset lines):
      // the band edges (flat, moat, apron front, lagoon edge) wander in tongues and gaps; fades out toward the crest. Absent = unchanged.
      const sB = BR ? s + (BR.amp * fbm(x, y, BR.lam || 24, 171, 3) + (BR.fine || 2) * fbm(x, y, 8, 172, 2)) * (1 - sm((s + 2) / 3)) : s;
      let back = sm((sB + W + 18) / 18);
      // rec.apron_front {at, lobe, width} (9 Nov, measured on Rose Atoll lidar: lagoon margins reach 51 deg at p99, ours 23): the
      // back-reef sand apron creeps lagoonward and ends in an avalanche face at about the angle of repose, not a soft ramp. The
      // front sits at m into the old ramp, wanders in lobes (lobe m, ~35 m apart) and drops over width m. Absent = unchanged.
      if (AFr) { const sF = -W - 18 + (AFr.at || 6) + (AFr.lobe || 5) * fbm(x, y, 35, 121, 2), bf = sm((sB - sF) / (AFr.width || 2.5));
        back += (bf * (0.82 + 0.18 * back) - back) * AVf(x, y); }
      d = d * (1 - back) + 2.2 * back;
      d -= 0.7 * ramp(sB + W * 0.6, W * 0.6, 4) * back;
      d += 6 * ramp(s, 9, 2.5);
      d += 22.5 * ramp(s - 9, fore - 9, 6);
      d += 30 * ramp(s - fore, 11, 1.5);
      d += 22 * ramp(s - fore - 11, 60, 8);
      d += 120 * ramp(s - fore - 71, 1500, 30);
      let foreZ = fore, deepZ = fore + 75, foreG = fore, gK = 1; let sF = s;   // sF: the profile distance the spurs and grooves follow (front_rag warps it with the profile; else s)
      if (EP > 0) {
        const wnd = sm((e - 0.2) / 0.5), n1 = fbm(x, y, 60, 13, 2), n2 = fbm(x, y, 45, 17, 2), n3 = fbm(x, y, 80, 19, 2);
        let dn = lagoon; dn = dn * sh + 0.3 * (1 - sh);
        // landward of the crest: windward flat 1.5 m at its back -> 0.5 m behind the rim -> rim at crestD; moat in the back fifth
        const crestD = 0.3 + 0.5 * (1 - e) * 0.6 + 0.1 * (0.5 + 0.5 * n2), u = Math.min(1, Math.max(0, (sB + W) / W));
        const sB2 = BR ? s + BR.amp * 0.8 * fbm(x, y, (BR.lam || 24) * 0.8, 173, 3) * (1 - sm((s + 2) / 3)) : s, moat = 0.8 * Math.exp(-Math.pow((sB2 + 0.85 * W) / (0.07 * W + 2), 2)) * (BR ? sm((fbm(x, y, 20, 174, 2) + 0.35) / 0.4) : 1);   // back_rag: the moat wanders on its own and breaks into pools
        const flatW = 1.5 - (1.5 - 0.5) * sm(u / 0.85) - (0.5 - crestD) * sm((s + 6) / 6) + moat;
        const flatL = 2.0 - 0.3 * sm(u);
        dn = dn * (1 - back) + (wnd * flatW + (1 - wnd) * flatL) * back;
        // seaward: ONE profile whose parameters move with exposure (mixing two finished profiles smeared two walls into steps):
        // windward front 12 m to 3 m, terrace to 12 m at 2-5 deg, 30-45 deg slope to the wall top, wall 82 deg, 30 deg talus;
        // leeward no front, a 15-25 deg sandy slope straight to 40-55 m (no steep part, no wall), a 10 deg apron.
        const mix = (l, w) => l + (w - l) * wnd, z0 = wnd * crestD + (1 - wnd) * 1.7;
        let zL = 47 + 8 * n3, zF = mix(z0, 3), zT = mix(zL, 12), zw = mix(zL, 24 + 6 * n3);
        // a place's own drop-off (pin.lip, m): inside that pin (plus its blend) the windward terrace ends straight in the wall at
        // the lip depth; the wall grows taller by what the slope above it gave up, so its foot stays where it was. Absent = unchanged.
        let lipW = 0, lipZ = 0; for (const pn of LIPS) { const t = 1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / Math.max(1, pn.blend || 30)); if (t > lipW) { lipW = t; lipZ = pn.lip; } }
        const zw0 = zw; if (lipW > 0) { zw = zw * (1 - lipW * wnd) + lipZ * lipW * wnd; zT = Math.min(zT, zw - 1.5 * lipW * wnd); }
        const aT = mix(20 + 5 * n1, 3.5 + 1.5 * n1) * D2R, aS = (38 + 7 * n2) * D2R, Hw = wnd * (30 + 10 * n1) + (zw0 - zw), Ta = mix(20, 25), aA = mix(10, 30) * D2R;
        const Lf = 12 * wnd + 0.01, Lt = (zT - zF) / Math.tan(aT) * HS, Ls = (zw - zT) / Math.tan(aS) + 0.01, Lw = Hw / Math.tan(82 * D2R) + 0.01, La = Ta / Math.tan(aA) * HS;
        const sT = Lf + Lt, sW = sT + Ls, sEnd = sW + Lw + La;
        // sand chutes: narrow downslope channels on the leeward slope (spacing 32-40 m along the reef line)
        const lamC = 32 + 8 * n2, ph = C.loc[c] / lamC + 0.15 * fbm(x, y, 50, 23, 2), fr = ph - Math.floor(ph), cw = 3.5 / lamC;
        const chute = (1 - wnd) * Math.exp(-Math.pow((fr - 0.5) / cw, 2)) * sm((s - 4) / 10) * (1 - sm((s - sW) / 15));
        // rec.front_rag {amp, lam, amp2, lam2} (12 Nov, World Sketch M18: the -5 and -8 m contours of the outer front ran straight for 40-60 m, parallel to
        // the crest, because the profile followed distance from the crest alone). Real fronts grow out in buttresses and back in embayments of uneven size, and
        // the deeper steps do not copy the shallow ones: the profile distance wanders (amp m over ~lam m) and a second warp only acts deeper. Absent = unchanged.
        let BOm = 0; for (const pn of BOUT) BOm = Math.max(BOm, pn.build_out.m * (1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.build_out.blend || 30))));
        const sP = (FRG ? s + ((FRG.amp * fbm(x, y, FRG.lam || 45, 191, 3) + (FRG.amp3 ? FRG.amp3 * fbm(x, y, FRG.lam3 || 18, 194, 2) : 0)) * sm((s + (FRG.inw || 22)) / ((FRG.inw || 22) - 2)) + (FRG.amp2 || 0) * (FRG.layer_m ? (() => { const t = Math.max(0, s) / FRG.layer_m, k = Math.floor(t), w = 0.5 - 0.5 * Math.cos(Math.PI * (t - k)); return (1 - w) * fbm(x + 131 * k, y - 71 * k, FRG.lam2 || 22, 192, 2) + w * fbm(x + 131 * (k + 1), y - 71 * (k + 1), FRG.lam2 || 22, 192, 2); })() : fbm(x, y, FRG.lam2 || 22, 192, 2)) * sm((s - 4) / 20)) * (1 - 0.5 * wnd) * (1 - sm((s - sW + 22) / 34)) * AVf(x, y) : s) - BOm; sF = sP;   // front_rag.amp3/lam3 (round 3): buttress-scale bends (~18 m) on the upper front too, so no 40 m stretch of the big warp runs straight; front_rag.layer_m (round 2): the deeper warp changes every layer_m m down the slope (a new noise field cross-faded in), so the -5, -8, -12 m lines no longer copy each other; fades in and out over 20-34 m so d(sP)/ds stays above ~0.5 (a faster fade squeezes the profile knees into creases or folds them into pits) (the profile distance must keep growing seaward, or the warp folds into pits); gone before the wall: the deep slope and its erosion stay as baked
        dn += (zF - z0) * ramp(sP, Lf, 3) + (zT - zF) * ramp(sP - Lf, Lt, 6) + (zw - zT) * ramp(sP - sT, Ls, 2) + Hw * ramp(sP - sW, Lw, 1.2) + Ta * ramp(sP - sW - Lw, La, 6) + 1.6 * chute;
        dn += 120 * ramp(s - BOm - sEnd, 1500, 30);   // deep floor beyond the talus / apron, as today
        d = d * (1 - EP) + dn * EP;
        WH[c] = EP * Hw; WS[c] = sW; WL[c] = Lw;
        foreZ = fore * (1 - EP) + sW * EP; deepZ = (fore + 75) * (1 - EP) + (sEnd + 10) * EP;
        foreG = fore * (1 - EP) + mix(40, sT + 10) * EP; gK = 1 - EP + EP * (0.35 + 0.65 * wnd);
      }
      const lag = 1 - sm((sB + W + 10) / 8);
      d += lag * (0.25 * fbm(x, y, 30, 31) + 0.35 * fbm(x, y, 12, 32));
      const loc = C.loc[c], sl = C.slen[c], si = C.segi[c];
      const cross = sm((loc - (sl - 20)) / 20);
      let sgShape = 0, sgG = 0;   // the last spur profile evaluated (shape 0 groove .. 1 spur top, G its height), for pin.grooves
      // pin.grooves {meander, width_vary} (9 Nov swimmer's eye: Coral Canyons' grooves ran dead parallel at one width, like a rake).
      // Real grooves wander (meander, phase units, ~30 m along the groove) and pinch and swell (width_vary, threshold shift). Inside
      // the pin, faded over its blend and on cave ground. Absent = unchanged.
      let gOrgT = 0, gOrg = null; for (const pn of GOR) { const t = (1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.blend || 15))) * AVf(x, y); if (t > gOrgT) { gOrgT = t; gOrg = pn.grooves.organic; } }
      let gM = 0, gWv = 0, gWd = 0, gRun = 0, gRunW = 0; if (SG) for (const pn of GRV) { if (!pn.grooves.meander && !pn.grooves.width_vary && !pn.grooves.widen && !pn.grooves.run) continue; const t = (1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.blend || 15))) * AVf(x, y);
        gM += t * (pn.grooves.meander || 0); gWv += t * (pn.grooves.width_vary || 0); gWd += t * (pn.grooves.widen || 0); if (pn.grooves.run) { gRun = Math.max(gRun, pn.grooves.run); gRunW = Math.max(gRunW, t); } }   // run (m): inside the pin every groove starts near the crest, runs at least this far and stays open (canyon walls: 'a canyon you swim along')   // widen (organic grooves): + half-width in spacings inside the pin (9 Nov, canyon walls want 4-8 m floors)
      const spurG = (lamX, G0X, stX) => {
        const s = sF;   // front_rag: the spur field rides the warped profile (with plain s the spur start, sm((s+2)/start), stayed ruled straight and creased the slope)
        const warp = 8 * fbm(x, y, 40, 21, 2) / lamX + 0.6 * fbm(x, y, 70, 22, 2) + (gM ? gM * sm((s - 4) / 16) * fbm(x, y, 28, 111, 2) : 0);   // heads stay put at the crest, wander more seaward
        const thr = gWv ? 0.3 + gWv * fbm(x, y, 30, 112, 2) : 0.3;
        // spur_groove.crest_keep {m} + surge {share} (9 Nov, Gary "outlines look unnatural... pinching"; shape probe S1: every groove cut
        // into the crest, so the crest line crimped like a pie crust, 2-4x sharper turns than Rose/Swains). On real windward reefs the algal
        // crest runs on unbroken and grooves begin a few m seaward, each at its own distance; only a few surge channels cut through. Each
        // groove (one period) gets its own head distance (crest_keep x 0.5..1.5) and width; surge share of them reach the crest. Absent = unchanged.
        // spur_groove.organic {jitter, len_min, depth_vary, curve} (9 Nov, Gary "they look like fish gills. too combed"): measured on Rose
        // Atoll lidar, real grooves sit 9-10 m apart with spacing CV ~0.5, only ~55 % run on from one 10 m band to the next (they end,
        // split and merge), and their depth varies about as much as its mean. Each groove gets its own place (jitter x lam off the
        // even comb), width, depth (0.35..1.6x), head (crest_keep) and length (len_min .. the fore reef), and the set bends gently
        // seaward (curve, in spacings). Absent = the crest_keep / even comb below.
        const OG0 = SG && SG.organic, OG = OG0 && gOrgT > 0 ? Object.fromEntries(Object.keys(Object.assign({}, OG0, gOrg)).map(k => [k, typeof gOrg[k] === 'number' ? (OG0[k] || 0) + gOrgT * (gOrg[k] - (OG0[k] || 0)) : OG0[k]])) : OG0, cur = OG ? (OG.curve || 0) * sm((s - 4) / 25) * fbm(x, y, 45, 154, 2) : 0;
        const spurO = OG ? (arcm, sk) => { const ph = arcm / lamX + warp + sk + cur + (OG.phase_warp ? OG.phase_warp * sm((gOrgT - 0.5) / 0.5) * fbm(x, y, OG.phase_lam || 35, 161, 2) : 0), k0 = Math.floor(ph), sg = Math.round(sk * 997); let best = 1;
            const kw = OG.wander || OG.fork ? 2 : 1;   // organic.wander {phase} + fork {share} + taper (12 Nov, Gary "fix anything that looks too straight / generated"): each groove meanders on its own as it runs seaward, some split in two (a Y), ends narrow instead of stopping square. Absent = unchanged.
            for (let k = k0 - kw; k <= k0 + kw; k++) { const r1 = 0.5 + 0.5 * hash(k, sg, 151), r2 = 0.5 + 0.5 * hash(k, sg, 152), r3 = 0.5 + 0.5 * hash(k, sg, 155), r4 = 0.5 + 0.5 * hash(k, sg, 156), r5 = 0.5 + 0.5 * hash(k, sg, 157);
              let ck = k + 0.5 + (OG.jitter || 0.35) * (r5 - 0.5) * 2, hw = 0.13 + 0.12 * r2 + gWd;
              let head = r1 < (SG.surge || 0) ? -2 : (SG.crest_keep || 0) * (0.5 + r1 + 0.25 * fbm(x, y, 9, 153, 2)), len = (OG.len_min || 12) + r4 * Math.max(0, foreG - (OG.len_min || 12));
              if (gRunW > 0) { head += (4 + 3 * r1 - head) * gRunW; len += Math.max(0, gRun * (0.8 + 0.4 * r4) - len) * gRunW; }
              if (OG.wander) ck += OG.wander * sm((s - head) / 12) * fbm(x + 37 * k, y - 53 * k, 16, 160, 2);
              if (OG.taper) hw *= (1 - OG.taper * sm((s - head - 0.55 * len) / (0.45 * len + 1))) * (OG.head_round ? 1 - OG.head_round * (1 - sm((s - head) / 7)) : 1);   // head_round: the head starts narrow (rounded), not as a square bar
              let dk = Math.abs(ph - ck);
              if (OG.fork && 0.5 + 0.5 * hash(k, sg, 158) < OG.fork) { const sf = head + (0.25 + 0.4 * (0.5 + 0.5 * hash(k, sg, 159))) * len, fs = sm((s - sf) / 14);
                if (fs > 0) { const spd = (0.16 + 0.1 * r2) * fs; dk = Math.min(Math.abs(ph - ck - spd), Math.abs(ph - ck + spd)); hw *= 1 - 0.3 * fs; } }
              if (dk > hw + 0.25) continue;
              const along = (1 - sm((s - head) / 5)) + sm((s - head - len) / 8), amt = (0.35 + 1.25 * Math.pow(r3, 1.6) * (OG.depth_vary != null ? OG.depth_vary : 1) + 0.45 * gRunW) * Math.max(0, 1 - along);
              const v = 1 - amt * (1 - sm((dk - hw) / 0.22 + 0.5));
              if (v < best) best = v; }
            return best; } : null;
        const spur = SG && SG.crest_keep ? (arcm, sk) => { const ph = arcm / lamX + warp + sk, gi = Math.floor(ph), r1 = 0.5 + 0.5 * hash(gi, Math.round(sk * 997), 151), r2 = 0.5 + 0.5 * hash(gi, Math.round(sk * 997), 152);
            const v = sm((0.5 + 0.5 * Math.cos(2 * Math.PI * ph) - thr - 0.16 * (r2 - 0.5)) / 0.4), head = r1 < (SG.surge || 0) ? -2 : SG.crest_keep * (0.5 + r1 + 0.25 * fbm(x, y, 9, 153, 2));
            return v + (1 - v) * (1 - sm((s - head) / 5)); }
          : (arcm, sk) => sm((0.5 + 0.5 * Math.cos(2 * Math.PI * (arcm / lamX + warp + sk)) - thr) / 0.4);
        const sp = spurO || spur, shape = (1 - cross) * sp(loc, h(si)) + cross * sp(loc - sl, h(si + 1));
        const G = gK * G0X * sm((s + 2) / stX) * (1 - 0.7 * sm((s - 8) / 72)) * (1 - (1 - 0.85 * gRunW) * sm((s - foreG + 10) / 12)) * (s > -2 ? 1 : 0);   // run pins: grooves stay open over the terrace edge
        sgShape = shape; sgG = G; return G * (shape - 0.45); };
      if (!SG) d -= spurG(lam, G0, 10);
      else { const f = AVf(x, y), gn = spurG(lam, G0, SG.start), dPre = d;   // inside the avoid zones (cave patches, mouths) the old spurs stay exactly
        d -= f >= 1 ? gn : f * gn + (1 - f) * spurG(46 - 26 * e, 1 + 1.6 * e, 10);
        if (d < dPre && d < 0.6) d = Math.min(dPre, 0.6 - 0.2 * Math.tanh((0.6 - d) / 0.2)); }   // a spur top reaches low water (~0.4 m), never out of it
      // pin.grooves {deepen} (8 Nov, hero pass): inside the pin the sand grooves are cut deeper with steep walls, so swimming down
      // one feels like a nave between coral walls (8-places plan, Coral Canyons). Spur tops stay; only groove floors drop, faded by
      // the pin blend and cave ground (AVf). Absent = unchanged.
      if (SG) for (const pn of GRV) { const t = (1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.blend || 15))) * AVf(x, y); if (t <= 0 || sgG <= 0) continue;
        const vary = 0.75 + 0.35 * fbm(x, y, 22, 81, 2) + 0.15 * fbm(x, y, 7, 82, 2);   // grooves deepen and shoal along their length, no two alike
        d += pn.grooves.deepen * t * vary * Math.pow(sm((0.62 - sgShape) / 0.62), 0.8) * sm(sgG / 1.5); }   // U-shaped floor, walls follow the spur's own flank
      let p = 0, piC = 0;
      for (const ps of rec.passes || []) if (!ps.w) p = Math.max(p, 1 - sm((Math.hypot(x - ps.x, y - ps.y) - ps.r) / 10));
      const pd = lagoon + 2 + 4 * sm(s / 30);
      d += p * Math.max(pd - d, 0) * (s > -W - 40 ? 1 : 0);
      for (const ch of CH) { const ps = ch.ps, ox = x - ps.x, oy = y - ps.y, v = ox * ch.nx + oy * ch.ny, u = -ox * ch.ny + oy * ch.nx;
        if (Math.abs(u) > 3 * ps.w + 40 || v < -W - 120 || v > fore + 60) continue;
        let um = u + 2.5 * fbm(x, y, 35, 61, 2), hw = ps.w / 2 * (1 + 0.45 * sm(s / 40)), cw = 1 - sm((Math.abs(um) - hw) / 2.5);
        const IN = ps.inner || null, sIn = IN ? -(W + 18 + (IN.reach || 12)) : 0, inW = IN ? 1 - sm((s + W - 2) / 8) : 0;
        const ln = (IN ? sm((s - sIn) / (IN.ramp || 16)) : sm((s + W + 25) / 12)) * (1 - sm((s - fore - 15) / 15));
        const dep = ps.depth || 12; let dfl = (lagoon + 1.5) + (dep - lagoon - 1.5) * sm((s + W + 10) / (W + 10)) + 8 * sm(s / Math.max(20, fore)) + (IN ? Math.max(0, (IN.sill || 6.5) + 1.7 - lagoon - 1.5) * inW : 0)
          + (ps.natural ? 0 : 0.35 * Math.cos(2 * Math.PI * (s / 7 + 0.4 * fbm(x, y, 20, 63, 2))));   // sand waves across the flow, 7 m apart
        // ps.natural (8 Nov hero pass): real tidal megaripples, not stripes: wavelength 5-9 m, sinuous crests that fork and fade,
        // a steep face down-current, in patches; amplitude 0.1-0.4 m. Absent = the old regular waves.
        if (ps.natural) { const lam = 7 + 2 * fbm(x, y, 45, 69, 2), ph = 2 * Math.PI * (s / lam + 0.9 * fbm(x, y, 16, 63, 2) + 0.25 * fbm(x, y, 6, 72, 2));
          dfl += (0.1 + 0.3 * sm((fbm(x, y, 28, 68, 2) + 0.15) / 0.5)) * (Math.sin(ph) + 0.3 * Math.sin(2 * ph)); }
        if (ps.style === 2) {
          // v67 NATURAL GATE (Gary 14:07Z 8 Nov "too geometric, and not interesting enough"): a real tidal pass is not a ditch. The tide
          // carves a winding channel (bends ~1 channel width deep, ~55 m apart), scours pools on the outside of each bend and leaves sills
          // between them; the width pinches and swells; the walls are broken by buttresses and a mid-height ledge (an old floor the tide
          // cut through); where the flow splits round a harder block a rock island stays standing in mid-channel.
          const f1 = (a, b, cell, sd) => 0.5 + 0.58 * fbm(a, b, cell, sd, 2), ph = 2 * Math.PI * (s + W) / (ps.bend_len || 55) + 0.7;
          const cl = (ps.bend || 0.85) * ps.w * Math.sin(ph) * sm((s + W + 30) / 30) + 5 * (f1(s, 3.1, 30, 64) - 0.5);
          um = u - cl;
          const isl = ps.island ? Math.exp(-Math.pow((s - ps.island[0]) / (ps.island[1] || 10), 2)) : 0;
          hw = ps.w / 2 * (0.62 + 0.8 * f1(s, 7.7, 24, 65)) * (1 + 0.6 * sm(s / 40)) * (1 + 0.9 * isl);
          let hwB = hw - 2.6 * Math.max(0, f1(x, y, 7, 66) - 0.45) * 2;   // buttresses jut into the channel from both walls
          // natural (9 Nov swimmer's-eye): seen from inside, the walls read as one straight curtain. Real pass walls are scalloped:
          // bays and headlands 8-12 m apart, gullies 3-5 m apart cut back into the rim. The wall line wanders about +-2 m (up to 5). Absent = unchanged.
          if (ps.natural) hwB += AVbrow(x, y) * (6 * fbm(x, y, 11, 92, 2) + 1.5 * fbm(x, y, 5, 93, 2));   // never on cave ground or inside a mouth's brow lock (r+4)
          const FM = IN && IN.form;   // R11 (critic r10): the inner reach shaped by its flow, not extruded: a throat where the rim squeezes the
          // flood jet, widening as it slows into the lagoon, banks that wander and break into bays and spurs, a scour pool just inside the throat
          let bankK = 1;
          if (FM) { const tq = Math.max(0, Math.min(1, (-s - W) / ((IN.reach || 12) + 18))), hwIn = (IN.half_w || 8) * ((FM.throat || 0.6) + ((FM.flare || 1.5) - (FM.throat || 0.6)) * sm(tq)) * (1 + (FM.wander || 0.25) * 2 * (f1(s, 13.7, 14, 80) - 0.5));
            hwB += (hwIn - hwB) * inW; bankK = 0.45 + 1.1 * f1(x, y, 9, 81);   // bays (gentle) and spurs (steep) along each bank
            dfl += (FM.pool_m || 2) * Math.exp(-Math.pow((s + W + (FM.pool_at || 6)) / (FM.pool_len || 10), 2)) * inW * (1 - sm((Math.abs(um) - 0.4 * hwB) / (0.6 * hwB + 1))); }
          else if (IN) hwB += Math.max(0, (IN.half_w || 8) - hwB) * inW;
          cw = 1 - sm((Math.abs(um) - hwB) / (3.5 + (IN ? (IN.bank || 8) * bankK * (1 - sm((s + W + 8) / 12)) : 0)));
          const ledW = ps.natural ? 5 * (0.3 + 1.3 * f1(s, 11.3, 18, 70)) : 5, ledOn = ps.natural ? sm((f1(x, y, 14, 71) - 0.3) / 0.35) * (1 - sm((s - 2) / 14)) : 1;   // natural: the ledge widens, narrows and breaks off
          const cwL = (1 - sm((Math.abs(um) - hwB - ledW) / 3)) * ledOn;     // the ledge: a band either side, half way down
          dfl += 2.8 * Math.pow(Math.abs(Math.sin(ph)), 6) * (0.7 + 0.6 * f1(s, 9.9, 15, 67)) - 1.2 * Math.pow(Math.cos(ph), 8);   // pools at bends, sills between
          const dL = d + (dfl - d) * 0.42; d += Math.max(0, dL - d) * cwL * ln * (1 - cw);
          const rock = isl * Math.exp(-(um * um) / (2 * Math.pow((ps.island && ps.island[2]) || 3.2, 2)));   // the mid-channel rock island
          // natural: the island's outline is broken rock (warped, notched along joints), not a smooth teardrop
          const rockN = ps.natural ? rock * (1 + 0.55 * fbm(x, y, 6, 74, 2) + 0.25 * fbm(x, y, 2.5, 75, 2)) + 0.12 * isl * fbm(x, y, 9, 76, 2) : rock;
          if (ps.natural) {   // 9 Nov swimmer's eye: the island read as a flat-topped block at reef-flat height with sheer sides. A real mid-channel
            // rock is worn lower than the rim, highest in the middle and lower at its ends, knobbly on top, with sloping 60-75 deg flanks.
            const cwOld = cw * (1 - sm((rockN - 0.35) / 0.18)), kb = sm((rockN - 0.28) / 0.5), top = Math.min(1, 0.62 + 0.3 * isl + 0.14 * fbm(x, y, 3.5, 77, 2) + 0.06 * fbm(x, y, 9, 78, 2));
            cw = cwOld + (cw * (1 - kb * top) - cwOld) * AVbrow(x, y);   // never on cave ground or inside a mouth's brow lock
          } else cw *= 1 - sm((rockN - 0.35) / 0.3);
        }
        const w = cw * ln;
        d += Math.max(0, dfl - d) * w;
        // flood-tide shoal: tide pours sand through the gate into the lagoon and drops it where the jet spreads (a lobe 2.5x the gate wide)
        const sv = s + W + 35, lobe = Math.exp(-(sv * sv) / (2 * 14 * 14)) * Math.exp(-(um * um) / (2 * (1.3 * ps.w) ** 2)) * (s < -W ? 1 : 0);
        let fanW = 0, fan = 0;
        if (IN && IN.fan) { const Fn = IN.fan, W0 = 92 * HS, s0 = -(W0 + 18 + (IN.reach || 12));   // the mouth: one point per pass (lee W), on the meander's own line
          const cl0 = ps.style === 2 ? (ps.bend || 0.85) * ps.w * Math.sin(2 * Math.PI * (s0 + W0) / (ps.bend_len || 55) + 0.7) : 0;
          const a = s0 - v, bq = u - cl0, rho = Math.hypot(a, bq), phi = Math.atan2(bq, a), sp = (Fn.spread_deg || 60) * D2R;
          const shoal = Fn.kind === "shoal", sup = shoal ? 1.6 : 1.25;
          fanW = (1 - sm((rho - sup * Fn.len) / (0.25 * Fn.len))) * (1 - sm((Math.abs(phi) - sp) / (0.3 * sp)));   // compact support: outside it nothing changes
          if (fanW > 0) {
            const R = Fn.len * ((shoal ? 0.82 : 0.65 + 0.35 * fbm(x, y, 22, 201, 2)) + 0.45 * fbm(1.5 * phi / sp + 3, 0.5, 1, 204, 2)) * (shoal ? 1 : Math.sqrt(Math.max(0, Math.cos(phi / sp * Math.PI / 2))));   // the shoal's horseshoe ends taper by height (lat), not by radius: a radius pinch is a steep side wall   // lobate rim: lobes vary with direction only (3-4 across the fan), so the front stays a smooth ramp in rho; one smooth arc read as drawn
            let cut = 0; for (let k = 0; k < (Fn.channels || 3); k++) { const pk = sp * (2 * (k + 0.5) / (Fn.channels || 3) - 1) * 0.8 + 0.25 * sp * hash(k, 7, 203), q = (phi - pk) * rho / (Fn.chan_w || 3); cut = Math.max(cut, Math.exp(-q * q)); }
            let keep = AVf(x, y); for (const pn of rec.pins || []) if (pn.no_dunes_r) keep *= sm((Math.hypot(x - pn.x, y - pn.y) - pn.no_dunes_r) / 8);
            if (shoal) {   // R10 flood-tide shoal (critic r9): a ramp from the channel mouth up to a flat crest at R, then a slip face at
              // the sand's avalanche angle (face_deg) down to the lagoon floor; spill channels cut through the crest; height tapers
              // to the horseshoe's ends so its sides are ramps too. The flood current carries sand up the ramp and it avalanches off the lee.
              const lat = Math.pow(Math.max(0, Math.cos(Math.min(1, Math.abs(phi) / sp) * Math.PI / 2)), 1.5), H = (Fn.rise || 2) * lat * (0.9 + 0.2 * fbm(x, y, 9, 202, 2));
              const Rf = ph => Fn.len * (0.82 + 0.45 * fbm(1.5 * ph / sp + 3, 0.5, 1, 204, 2)), gR = Math.hypot(1, (Rf(phi + 0.01) - Rf(phi - 0.01)) / 0.02 / Math.max(1, rho));   // |grad(rho - R(phi))|: the face is measured across the crest line, not along the radius (a lobe's flank would steepen)
              const wF = H / Math.tan((Fn.face_deg || 28) * D2R) + 0.5, rampN = sm(Math.min(1, rho / Math.max(1, 0.85 * R))), faceN = Math.max(0, Math.min(1, 1 - (rho - R) / (gR * wF)));
              fan = Math.max(0, H * Math.min(rampN, faceN) - (Fn.cut_m || 1) * cut * sm(rho / Math.max(1, 0.5 * R))) * keep;
            } else
            fan = (Fn.rise || 1.2) * sm(rho / (0.45 * R + 1)) * (1 - sm((rho - R) / (Fn.face || 2.5) + 0.5)) * keep * (1 - 0.7 * cut * sm(rho / 8)) * (0.85 + 0.3 * fbm(x, y, 9, 202, 2)); } }
        d -= Math.max(0.9 * lobe, fan) * Math.min(1, Math.max(0, d - 1));   // the new fan and the old lobe are one deposit: the larger stands (cancelling the lobe over the fan support dug a ring moat)
        piC = Math.max(piC, w * inW); PI[c] = Math.max(PI[c], w * inW); PC[c] = Math.max(PC[c], w); p = Math.max(p, w); }   // PI: only the channel (cut by flow) drops the bake's dz; the fan is a deposit that drapes the ground it lies on (fading the dz under it drew a disc edge, then steepened the slip face by the troughs it removed), not over its whole support (that drew a disc edge)
      P[c] = p;
      const land = dsc < 0;
      if (land) d = -(0.6 * sm(-dsc / 25) + 60 * sm((-dsc - 25) / 260) * (0.6 + 0.4 * fbm(x, y, 90, 41)));
      // rec.peak {x, y, r, h, ridges, sharp, axis_deg, aspect, second:[x,y,h,r]} (9 Nov, Gary: "overall island silhouette can be improved. stylized. art direction"): the
      // last stump of the old volcano still stands above the sea inside the cay, Bora Bora style; rain carved it into ridges and gullies
      // that run from the summit (ridges = how many). Concave flanks (sharp > 1) give steep upper cliffs and a gentler skirt. Rises from the
      // beach over 10 m of land; never touches water cells. Long along axis_deg (aspect), a lower second summit. With foot (m deep) the
      // mass rises from the lagoon floor at that depth and makes its own shoreline where it crosses the sea (bake.js erodes it at real
      // scale, so drowned valleys become bays). Absent = unchanged.
      // stamp: the real ground replaces the drawn mass; it only ever raises the ground (lagoon floor, cay) and makes its own shoreline.
      if (PKS) { const t = PKS(x, y); if (t != null) d = Math.min(d, -t + piC * Math.max(0, d + t)); }
      else if (PK && (land || PK.foot != null)) { const ax = (PK.axis_deg || 0) * D2R, ux = x - PK.x, uy = y - PK.y, u = ux * Math.cos(ax) + uy * Math.sin(ax), v = -ux * Math.sin(ax) + uy * Math.cos(ax);
        const pq = Math.hypot(u / (PK.aspect || 1), v) / PK.r * (1 + 0.22 * fbm(x, y, 70, 143, 2)); if (pq < 1) {
        const th = Math.atan2(y - PK.y, x - PK.x), rib = Math.pow(Math.abs(Math.cos(0.5 * ((PK.ridges || 7) * th + 3.2 * fbm(x, y, 34, 141, 2)))), 0.7);
        const sd = PK.second ? Math.hypot(x - PK.second[0], y - PK.second[1]) / PK.second[3] : 9, s2 = sd < 1 ? PK.second[2] / PK.h * Math.pow(1 - sd, 1.3) : 0;
        const hp = PK.h * Math.max(Math.pow(1 - pq, PK.sharp || 1.5), s2) * (PK.ridges ? 0.6 + 0.4 * rib * sm(pq / 0.12) : 1) * (0.88 + 0.24 * fbm(x, y, 14, 142, 2));
        if (PK.foot != null) d = Math.min(d, PK.foot - hp); else d -= hp * sm(-dsc / 10); } }
      // hole_site rim: real lagoon blue holes are ringed by a reef rim 1-2 m deep, lobed and notched, with lagoon floor outside. Inside r the
      // ground stays flat lagoon floor for Caves to carve (replacesGround). Absent = unchanged.
      if (HSt && hsD < HSt.r + (HSt.rim_w || 10) + 12) { const rw = HSt.rim_w || 10, rr = HSt.r + rw / 2 + 2 * fbm(x, y, 18, 132, 2), q = Math.abs(hsD - rr) - rw / 2 * (0.75 + 0.5 * (0.5 + fbm(x, y, 9, 133, 2)));
        let ring = 1 - sm(q / 5);
        // hole_site.gaps [[bearing deg, half width deg]] (11 Nov, World Sketch audit: a closed ring reads as a crater rim): the rim is broken
        // where currents run through, its ends ragged. Absent = a closed ring.
        if (HSt.gaps) { const hb = Math.atan2(y - HSt.y, x - HSt.x); for (const [gd, gw] of HSt.gaps) { let da = hb - gd * D2R; while (da > Math.PI) da -= 2 * Math.PI; while (da < -Math.PI) da += 2 * Math.PI;
          ring *= sm((Math.abs(da) * hsD - gw * D2R * (HSt.r + rw / 2) * (1 + 0.35 * fbm(x, y, 7, 136, 2))) / 4); } }
        d += ((HSt.rim_depth || 1.5) + 0.25 * fbm(x, y, 5, 134, 2) - d) * ring; }
      // pin.basin {x, y, a, b, floor, shoulder} (9 Nov, Giant Heads, Gary card 07:30Z "basin plus cluster"): tidal currents swirling
      // round the heads keep a sand basin scoured open: an ellipse (half axes a, b m) with a floor at floor m, a smooth shoulder m wide
      // back to the lagoon floor, a faint non-periodic scour on the floor (no ripples: they read as repeats). Only ever deepens. Absent = unchanged.
      if (!land) for (let bi = 0; bi < BAS.length; bi++) { const pn = BAS[bi], B = pn.basin, ex = Math.hypot((x - B.x) / B.a, (y - B.y) / B.b), Q = BSH[bi];
        if (!Q) { const dd = (ex - 1) * Math.min(B.a, B.b);
          if (dd > (B.shoulder || 10)) continue; const t = sm(1 - dd / (B.shoulder || 10)), fl = B.floor + 0.25 * fbm(x, y, 16, 161, 2) + 0.12 * fbm(x, y, 6, 162, 2);
          if (fl > d) d += (fl - d) * t; continue; }
        const S = B.shape, mn = Math.min(B.a, B.b); if (ex > 2.2) continue;
        const th = Math.atan2((y - B.y) / B.b, (x - B.x) / B.a), Lb = S.lobe || {}, Sl = S.slump || {}, Bt = S.buttress || {}, Bn = S.bench || {};
        const gL = Q.E ? Q.g(th, Q.eB, Lb.width_deg || 28) : 0, gS = Sl.deg != null ? Q.g(th, Sl.deg, Sl.width_deg || 20) : 0, gB = Bt.deg != null ? Q.g(th, Bt.deg, Bt.width_deg || 6) : 0, gN = Bn.deg != null ? Q.g(th, Bn.deg, Bn.width_deg || 40) : 0;
        let gP = 0, pIn = 0; for (const pl of S.pull || []) { const g0 = Q.g(th, pl.deg, pl.width_deg || 35); pIn += (pl.in_m || 4) * g0; gP = Math.max(gP, g0 * (pl.wall != null ? 1 : 0)); }   // shape.pull [{deg, width_deg, in_m, wall}]: a side held in (room for a neighbour), its wall steeper
        const R = 1 + (S.wob || 0.07) * (0.5 + 0.5 * Q.hn(th)) + (Lb.out || 0.1) * gL + (Sl.scar || 6) / mn * gS - (Bt.in_m || 4) / mn * gB - pIn / mn;
        const dd = (ex / R - 1) * mn + (S.fine || 1.2) * fbm(x, y, 9, 163, 2);
        const Wd = ((S.wall || [6, 13])[0] + ((S.wall || [6, 13])[1] - (S.wall || [6, 13])[0]) * (0.5 + 0.5 * Q.hwn(th))) * (1 + 0.6 * gS) * (1 - 0.35 * gB) * (1 - 0.45 * gP);
        // the floor: B.floor at the openings, rising (shallower) away from them; low drifts along the current; scour round trunks
        let fl = B.floor + 0.12 * fbm(x, y, 16, 161, 2) + 0.06 * fbm(x, y, 6, 162, 2);
        if (S.rise) { let dO = 1e9; for (const [ox, oy, orr] of S.openings || []) dO = Math.min(dO, Math.hypot(x - ox, y - oy) - orr); fl -= S.rise * sm((dO - 2) / (S.rise_over || 28)); }
        if (S.drift) { const ca = Math.cos((S.drift.deg || 0) * D2R), sa = Math.sin((S.drift.deg || 0) * D2R), u = x * ca + y * sa, v = -x * sa + y * ca;
          fl -= (S.drift.h || 0.3) * sm((fbm(u / (S.drift.stretch || 3), v, S.drift.w || 7, 164, 3) - 0.05) / 0.5); }
        let sc = 0; if (S.trunks) { const ca = Math.cos((S.drift ? S.drift.deg || 0 : 0) * D2R), sa = Math.sin((S.drift ? S.drift.deg || 0 : 0) * D2R);
          for (const [tx, ty, tr, tw] of S.trunks) { const dx = x - tx, dy = y - ty, q = Math.hypot(dx, dy); if (q > tr + 14) continue;   // tw (optional, m): hollow width; a wide spreading base (Giant Heads base_r) pushes the scour out with it
            const along = (dx * ca + dy * sa) / Math.max(q, 1e-3), qq = q - tr;   // along > 0 downstream
            const scd = (S.scour || 0.3) * Math.exp(-Math.pow(qq / (tw || 1.8), 2)) * (0.55 - 0.45 * along); if (S.scour_deep) sc += scd; else fl += scd;   // a crescent hollow on the up-current side, little downstream
            const ux = dx * ca + dy * sa, vx = -dx * sa + dy * ca; if (ux > 0) fl -= 0.25 * Math.exp(-Math.pow(vx / (tr + 0.8), 2)) * Math.exp(-ux / 7) * sm((qq - 1.5) / 2); } }   // sand tail downstream
        fl = Math.min(fl, B.floor - 0.05);   // never deeper than the floor of record (thin cave roofs under it: 1.5 m at the skylight)
        if (sc > 0) { let dO = 1e9; for (const [ox, oy, orr] of S.openings || []) dO = Math.min(dO, Math.hypot(x - ox, y - oy) - orr); fl += sc * sm((dO - (S.scour_deep.keep_m || 6)) / 4); }   // shape.scour_deep {keep_m}: trunk hollows may cut below the floor of record (roof >= 2.8 m under every trunk), never within keep_m of a cave opening
        // the fan of the slump: debris on the floor below the scar
        if (gS > 0.02 && dd < 2) fl -= (Sl.fan_h || 1.2) * gS * sm(1 + dd / (Sl.fan_m || 8)) * (0.8 + 0.4 * (0.5 + 0.5 * fbm(x, y, 7, 165, 2)));
        // the wall: floor -> lagoon over Wd m; on the bench side a lower wall, a flat bench at bench.z, an upper wall
        let tgt; if (dd <= 0) tgt = fl; else { const t = sm(1 - dd / Wd); tgt = fl * t + d * (1 - t);
          if (gN > 0.02) { const w1 = Bn.lower || 4, bw = Bn.w || 5, w2 = Bn.upper || 5, zb = (Bn.z || 6.5) + 0.3 * fbm(x, y, 5, 166, 2);
            const tb = dd < w1 + bw ? zb + (fl - zb) * (1 - sm(dd / w1)) : zb * sm(1 - (dd - w1 - bw) / w2) + d * (1 - sm(1 - (dd - w1 - bw) / w2)); tgt = tgt * (1 - gN) + tb * gN; }
          if (gB > 0.02) tgt -= gB * 1.2 * (0.5 + 0.5 * fbm(x, y, 2.5, 167, 2)) * sm(dd / 2) * sm((Wd - dd) / 2); }   // a knobbly rib top
        // the way in: a sand channel from the lagoon floor down to the basin floor, meandering a little, its sides at the angle of repose
        for (const E of Q.RMP) { const f0 = E.from, f1 = E.to, L = Math.hypot(f1[0] - f0[0], f1[1] - f0[1]), nx = -(f1[1] - f0[1]) / L, ny = (f1[0] - f0[0]) / L, bd = E.bend || 0;
          const c0 = (f0[0] + f1[0]) / 2 + nx * bd, c1 = (f0[1] + f1[1]) / 2 + ny * bd;   // a curved path (quadratic Bezier), not a straight ramp
          const bz = u => [(1 - u) * (1 - u) * f0[0] + 2 * u * (1 - u) * c0 + u * u * f1[0], (1 - u) * (1 - u) * f0[1] + 2 * u * (1 - u) * c1 + u * u * f1[1]];
          let best = 1e9, tt = 0; for (let k = 0; k < 32; k++) { const [ax, ay] = bz(k / 32), [bx, by] = bz((k + 1) / 32), vx = bx - ax, vy = by - ay, w = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy))), q = (x - ax - vx * w) * (x - ax - vx * w) + (y - ay - vy * w) * (y - ay - vy * w); if (q < best) { best = q; tt = (k + w) / 32; } }   // continuous along the path (no steps)
          const dc = Math.sqrt(best), lead = tt > 0 ? 1 : sm(1 - (dc - 0) / 8);   // the top end is rounded
          const hwc = (E.w || 10) / 2 * (1 + (E.fan || 1) * Math.pow(tt, 2)) * (1 + 0.25 * fbm(x, y, 14, 169, 2)), zc = (E.z0 || 4) + (fl - (E.z0 || 4)) * Math.pow(tt, 1.3) + 0.12 * fbm(x, y, 5, 170, 2);
          const sd = (E.side || 6) * (1 + 0.4 * fbm(x, y, 11, 175, 2)), wc = (1 - sm((dc - hwc) / sd)) * lead; if (wc > 0) tgt = tgt * (1 - wc) + Math.max(zc, d) * wc; }   // the ramp replaces the wall inside the channel (a gentle way in), deepens the lagoon floor outside
        if (tgt > d) d = tgt; }
      if (RT && !land) { const wx = x + (RT.wobble || 4) * fbm(x, y, 40, 195, 2), wy = y + (RT.wobble || 4) * fbm(x, y, 40, 196, 2); let dl = 1e9; const P = RT.path;
        for (let i = 0; i + 1 < P.length; i++) { const ax = P[i + 1][0] - P[i][0], ay = P[i + 1][1] - P[i][1], t = Math.max(0, Math.min(1, ((wx - P[i][0]) * ax + (wy - P[i][1]) * ay) / (ax * ax + ay * ay)));
          dl = Math.min(dl, Math.hypot(wx - P[i][0] - ax * t, wy - P[i][1] - ay * t)); }
        let wsk = 1; for (const [kx, ky, kr] of RT.skip || []) wsk = Math.min(wsk, sm((Math.hypot(x - kx, y - ky) - kr) / 10));
        const wt = lag * AVf(x, y) * wsk * sm((d - 1.5) / 1.5); /* lagoon floor only: not on the cay, its beach or the reef flat */ if (wt > 0 && dl < 30) { const hw = (RT.w || 10) / 2 * (1 + 0.4 * fbm(x, y, 25, 197, 2));
          let dd2 = (RT.depth || 0.35) * (1 - sm((dl - 0.3 * hw) / (1.2 * hw))) * (0.7 + 0.3 * (0.5 + 0.5 * fbm(x, y, 12, 198, 2)));
          for (const [kx, ky, kr, kd] of RTs) { const q = Math.hypot(x - kx, y - ky); if (q < kr * 1.6) dd2 = Math.max(dd2, kd * (1 - sm((q - 0.35 * kr) / (1.1 * kr)))); }
          d += dd2 * wt; } }
      // pin.pavement {amp, block} (8 Nov, Sargassum Forest): old reef rock outcrops through the lagoon sand as a pavement of jointed
      // blocks (clints, ~block m) split by narrow cracks (grikes) and tilted a little each, sand pooled in the low cracks: the hard
      // ground Sargassum holds to. Never shallower than 0.6 m; fades out over cave ground (spur_groove.avoid). Absent = unchanged.
      if (!land) for (const pn of PAVE) { const t = (1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.blend || 8))) * AVf(x, y); if (t <= 0) continue;
        // blocks = cells of a jittered grid (Voronoi) on the joint directions (angle, deg; long axis x stretch), so they read as
        // broken rock, not squares; tops are solution-rounded (domed toward the cracks) with a little pitting
        const Bk = pn.pavement.block || 5, Am = pn.pavement.amp || 0.9, an = (pn.pavement.angle != null ? pn.pavement.angle : 28) * Math.PI / 180, st = pn.pavement.stretch || 1.5;
        const ca = Math.cos(an), sa = Math.sin(an), wx0 = x + 0.25 * Bk * fbm(x, y, 3 * Bk, 71, 2), wy0 = y + 0.25 * Bk * fbm(x, y, 3 * Bk, 72, 2);
        const u = (wx0 * ca + wy0 * sa) / (Bk * st), v = (-wx0 * sa + wy0 * ca) / Bk, ci = Math.floor(u), cj = Math.floor(v);
        let d1 = 1e9, d2 = 1e9, bi = 0, bj = 0, p1u = 0, p1v = 0, p2u = 0, p2v = 0;
        for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) { const qi = ci + a, qj = cj + b, pu = qi + 0.5 + 0.42 * hash(qi, qj, 77), pv = qj + 0.5 + 0.42 * hash(qi, qj, 78);
          const du = (u - pu) * st, dv = v - pv, dd = du * du + dv * dv; if (dd < d1) { d2 = d1; p2u = p1u; p2v = p1v; d1 = dd; bi = qi; bj = qj; p1u = pu; p1v = pv; } else if (dd < d2) { d2 = dd; p2u = pu; p2v = pv; } }
        // distance (m) to the crack = distance to the bisector between the two nearest block centres
        const mu = ((p1u + p2u) / 2) * st, mv = (p1v + p2v) / 2, nu = (p2u - p1u) * st, nv = p2v - p1v, nl = Math.hypot(nu, nv) || 1;
        const edge = Math.max(0, ((mu - u * st) * nu + (mv - v) * nv) / nl) * Bk;
        const live = 0.5 + 0.5 * hash(bi, bj, 74) > 0.25 ? 1 : 0;   // a quarter of the blocks still under sand
        const lu = (u - p1u) * st, lv = v - p1v;   // position in the block (block units) for its tilt
        const top = live * (0.6 + 0.4 * (0.5 + 0.5 * hash(bi, bj, 73)) + 0.1 * (hash(bi, bj, 75) * lu + hash(bi, bj, 76) * lv) * Bk / 2 + 0.06 * fbm(x, y, 0.9, 79, 2));
        const crack = sm(edge / 1.2);   // 0 in the grike, a rounded shoulder over 1.2 m (3 cells at 0.5 m: narrower aliases into hatching), then the flat tilted top
        const raise = Am * t * top * crack;
        d = Math.max(Math.min(d, 0.6), d - raise); }
      // pin.ledges {step} (8 Nov hero pass, Deep Kelp): the slope steps down in rock ledges where limestone beds outcrop: flat
      // treads and short steep risers, step height and riser line varying so no two ledges run parallel. Volume-neutral on average
      // (treads rise as much as risers cut). Fades with the pin blend and over cave ground. Absent = unchanged.
      if (!land) for (const pn of LEDG) { const t = (1 - sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.blend || 12))) * AVf(x, y); if (t <= 0) continue;
        const s0 = pn.ledges.step * (0.7 + 0.6 * (0.5 + 0.5 * fbm(x, y, 28, 83, 2))), dw = d + 1.4 * fbm(x, y, 13, 84, 2) + 0.4 * fbm(x, y, 4, 85, 2);
        const q = dw / s0, fr = q - Math.floor(q), r = 0.35;
        d += t * s0 * (sm((fr - (1 - r)) / r) - fr + 0.325); }
      let lk = 0;
      for (const pin of rec.pins || []) { if (pin.depth === undefined || pin.depth === null) continue;   // a place label (v45 small island): names, no terrain change
        // v59 SPUR (Gary 06:38Z 8 Nov "more open, elevated relative to its surrounding" + 06:39Z "lower the paths leading to giants"):
        // a raised rock terrace on the outer slope carries the giants; a sand path rings it lower than the terrace (only ever deepens,
        // so the deep side stays an open drop) and sand chutes run down past it from the lagoon edge to the deep.
        // v61 BOWL (Gary card 07:17Z 8 Nov "Same spot, raised plinth"): the grove stays in the lagoon, but the steep doline becomes a wide
        // gentle bowl (flat floor out to floor_r, smooth sides to rim_r, so ~20 deg at most), opening north as a broad valley into the outer
        // slope (only ever deepens); a raised plinth carries the giant above the bowl floor, the floor round it is the lower ring path,
        // and sand chutes cut down the bowl sides from the lagoon (Gary 06:39Z "lower the paths leading to giants").
        if (pin.bowl) { const B = pin.bowl, F = pin.depth, ox = Math.cos(B.open_deg * Math.PI / 180), oy = Math.sin(B.open_deg * Math.PI / 180), dx = x - pin.x, dy = y - pin.y;
          const t = Math.max(0, Math.min(B.open_len, dx * ox + dy * oy)), rr = Math.hypot(dx - ox * t, dy - oy * t), rc = Math.hypot(dx, dy);
          const sideW = t > 0 ? Math.min(1, t / 30) : 0, rim = B.rim_r + (B.open_rim - B.rim_r) * sideW;   // the valley sides widen as it runs out
          const prof = 1 - sm((rr - B.floor_r) / (rim - B.floor_r)), Tb = F * prof + d * (1 - prof); d = Math.max(d, Tb);
          for (const ch of pin.chutes || []) { const ax = ch[2] - ch[0], ay = ch[3] - ch[1], L2 = ax * ax + ay * ay, tt = Math.max(0, Math.min(1, ((x - ch[0]) * ax + (y - ch[1]) * ay) / L2));
            const q = Math.hypot(x - ch[0] - ax * tt, y - ch[1] - ay * tt), hw = (ch[4] || 7) / 2; d += (ch[5] || 2.5) * Math.exp(-(q / hw) * (q / hw)) * sm(tt * 5) * (1 - sm((B.floor_r + 2 - rc) / 4)); }
          const cy0 = Math.cos(pin.yaw_deg * Math.PI / 180), sy0 = Math.sin(pin.yaw_deg * Math.PI / 180), u = dx * cy0 + dy * sy0, v = -dx * sy0 + dy * cy0;
          const e = Math.hypot(u / B.plinth_a, v / B.plinth_b), pw = 1 - sm((e - 1) / B.plinth_fall); d = d * (1 - pw) + B.plinth_top * pw;
          lk = Math.max(lk, 1 - sm((rr - B.floor_r) / (rim - B.floor_r) * 1.4 - 0.2)); continue; }
        if (pin.spur) { const cy0 = Math.cos(pin.yaw_deg * Math.PI / 180), sy0 = Math.sin(pin.yaw_deg * Math.PI / 180), dx = x - pin.x, dy = y - pin.y;
          const u = dx * cy0 + dy * sy0, v = -dx * sy0 + dy * cy0, SR = pin.spur_rag, e = Math.hypot(u / pin.spur_a, v / pin.spur_b) * (SR ? 1 + SR.amp * fbm(x, y, SR.lam || 28, 201, 2) + (SR.fine || 0) * fbm(x, y, 9, 202, 2) : 1), T = pin.depth, Pd = T + (pin.path_drop || 3) + (SR && SR.floor_vary ? SR.floor_vary * fbm(x, y, 18, 203, 2) : 0);   // pin.spur_rag {amp, lam, fine, floor_vary} (12 Nov, Gary 03:41Z 'perfect oval pit'): the terrace and ring outline wander (no ellipse) and the ring floor rises and falls; the slumps and debris come from dunes/slump.py. Absent = unchanged.
          const ring = 1 - sm((e - 1.6) / 0.6); d += Math.max(0, Pd - d) * ring * (pin.ring_soft ? sm((d - (T - pin.ring_soft)) / pin.ring_soft) : 1);   // v62 ring_soft: no moat dug into slope much shallower than the terrace (the lagoon side ramps down instead)
          for (const ch of pin.chutes || []) { const ax = ch[2] - ch[0], ay = ch[3] - ch[1], L2 = ax * ax + ay * ay, t = Math.max(0, Math.min(1, ((x - ch[0]) * ax + (y - ch[1]) * ay) / L2));
            const q = Math.hypot(x - ch[0] - ax * t, y - ch[1] - ay * t), hw = (ch[4] || 7) / 2; d += (ch[5] || 3) * Math.exp(-(q / hw) * (q / hw)) * sm(t * 6) * sm((1 - t) * 4); }
          const ws = 1 - sm((e - 0.8) / 0.35); d = d * (1 - ws) + (T + (SR && SR.terrace_vary ? SR.terrace_vary * fbm(x, y, SR.terrace_lam || 22, 204, 2) : 0)) * ws; lk = Math.max(lk, SR && SR.unlock ? ws : ring); continue; }   // spur_rag.terrace_vary/terrace_lam (r98): the terrace floor rises and falls gently (no flat oval); spur_rag.unlock: only the terrace stays locked, so the ring and rim take the bake's slump and debris (dunes/slump.py)
        if (pin.pinnacle) {
          // v67 PINNACLE (Gary 14:08Z 8 Nov "just a thin column jutting out"): a real reef pinnacle is a broad, buttressed tower: a talus
          // skirt at its foot, a steep body with rib-like buttresses and ledges, and a crown that leans away from the swell; smaller
          // sister pinnacles stand beside it. Each tower: [dx, dy, top depth, crown radius, lean x, lean y] (metres from the pin).
          const P0 = pin.pinnacle, base = d; let hfM = 0;
          for (const t of P0.towers) { const cx = pin.x + t[0], cy = pin.y + t[1], T = t[2], rC = t[3], lx = t[4] || 0, ly = t[5] || 0, rT = rC * 1.75, rB = rC * 3.2, sd = 900 + Math.round(t[0] * 7 + t[1] * 13);
            const lobed = (px, py, r) => { const th = Math.atan2(py, px); return r * (1 + 0.24 * Math.pow(Math.max(0, Math.cos(5 * th + sd)), 2) + 0.18 * fbm(Math.cos(th) * 40, Math.sin(th) * 40, 18, sd, 2)); };
            const d1 = Math.hypot(x - cx, y - cy) / lobed(x - cx, y - cy, rB), mx = cx + lx * 0.5, my = cy + ly * 0.5, d3 = Math.hypot(x - mx, y - my) / lobed(x - mx, y - my, rT);
            const kx = cx + lx, ky = cy + ly, d2 = Math.hypot(x - kx, y - ky) / lobed(x - kx, y - ky, rC);
            let hf = Math.max(0.28 * sm((1 - d1) / 0.55), 0.78 * sm((1 - d3) / 0.3), 1 - sm((d2 - 0.8) / 0.3));
            hf += 0.035 * Math.sin(hf * Math.PI * 7) * sm(hf / 0.3) + 0.025 * fbm(x, y, 4, sd + 1, 2) * sm(hf / 0.2);   // ledges + rough rock
            const tgt = base - (base - T) * Math.max(0, Math.min(1, hf)); if (tgt < d) d = tgt; hfM = Math.max(hfM, hf); }
          lk = Math.max(lk, sm(hfM / 0.2)); continue; }
        const w = 1 - sm((Math.hypot(x - pin.x, y - pin.y) - pin.r) / pin.blend);
        d = d * (1 - w) + pin.depth * w; lk = Math.max(lk, w);
      }
      if (CHZ.length && s > -4) { const ca = chasmAdd(CHZ, x, y); if (ca > 0) { d += ca * sm((s + 4) / 6); lk *= 1 - sm(ca / 3); } }
      // rec.lagoon_floor {waves, lam, hollows, skip:[place], flat:[[x,y,r,feather]]} (9 Nov swimmer's eye: the lagoon read as blank sand). Real lagoon floors
      // carry sand waves 6-15 m apart and 0.1-0.3 m high, crests along the windward reef (the trade-wind flow crosses the flat into the lagoon) and dying out
      // over about reach m toward the middle and the lee, bending,
      // forking and fading in patches, plus soft blowout hollows 0.2-0.4 m deep. Finer ripples are material work, not ground.
      // Lagoon side only (fades out over the back reef), never in a pass, on cave ground or in a skipped place. Absent = unchanged.
      if (LF && !land) { let t = (1 - sm((s + W + 18) / 12)) * (1 - p) * AVf(x, y);
        for (const pn of LFskip) t *= sm((Math.hypot(x - pn.x, y - pn.y) - pn.r) / (pn.blend || 10));
        if (t > 0) { const lam = (LF.lam || 10) * (1 + 0.35 * fbm(x, y, 70, 101, 2)), ph = 2 * Math.PI * ((BR ? sB : s) / lam + 0.8 * fbm(x, y, 38, 102, 2) + 0.2 * fbm(x, y, 13, 103, 2));
          const patch = sm((fbm(x, y, 55, 104, 2) + 0.15) / 0.45) * (BR && BR.wave_break ? sm((fbm(x, y, BR.wave_break, 106, 2) + 0.05) / 0.35) : 1);   // back_rag.wave_break m: crests end and restart (segments), not endless offset lines
          const inl = Math.max(0, -(s + W + 18)), wv = sm((e - 0.15) / 0.5) * Math.exp(-inl / (LF.reach || 40));   // waves only where the windward flow spills in, dying out toward the middle
          d += t * ((LF.waves || 0) * wv * (0.25 + 0.75 * patch) * (Math.sin(ph) + 0.25 * Math.sin(2 * ph)) + (LF.hollows || 0) * sm((fbm(x, y, 24, 105, 2) - 0.2) / 0.35)); } }
      lock[c] = lk; D[c] = d; if (WH[c] > 0) WH[c] *= 1 - lk;
      let z = 0;
      if (s > -W - 18) z = 1;
      if (s > -W) z = 2;
      if (s > 3) z = 3;
      if (s > foreZ) z = 4;
      if (s > deepZ) z = 5;
      if (p > 0.5 && s < 40) z = 6;
      if (land) z = 7;
      if (lk > 0.5) z = 8;
      Z[c] = z;
    }
    // bommies: one hashed candidate per 8 m cell, priority from the hash, Poisson-disc spacing by zone
    const CB = 8, nc = Math.floor(n * cell / CB), cand = [];
    for (let cj = 0; cj < nc; cj++) for (let ci = 0; ci < nc; ci++) {
      const hx = (hash(ci, cj, rec.seed) + 1) / 2, hy = (hash(ci, cj, rec.seed + 1) + 1) / 2;
      cand.push([g.x0 + (ci + hx) * CB, g.x0 + (cj + hy) * CB, (hash(ci, cj, rec.seed + 2) + 1) / 2, (hash(ci, cj, rec.seed + 3) + 1) / 2, cj * nc + ci]);
    }
    cand.sort((p, q) => p[2] - q[2] || p[4] - q[4]);
    const pts = [], bins = new Map(), BIN = 24;
    for (const [cx, cy, , keep] of cand) {
      const i = Math.trunc((cx - g.x0) / cell), j = Math.trunc((cy - g.x0) / cell);
      if (i < 0 || j < 0 || i >= n || j >= n) continue;
      const c = j * n + i, z = Z[c], dep = D[c];
      if ((z !== 0 && z !== 1) || dep < 2.5 || lock[c] > 0.01) continue;
      if (keep > (z === 1 ? 0.5 : 0.12) * sm((dep - 2.5) / 2)) continue;
      const rmin = z === 1 ? 14 : 24, bx = Math.floor(cx / BIN), by = Math.floor(cy / BIN);
      let ok = true;
      for (let u = -1; u <= 1 && ok; u++) for (let v = -1; v <= 1 && ok; v++) for (const q of bins.get((bx + u) + "," + (by + v)) || []) if (Math.hypot(q[0] - cx, q[1] - cy) < rmin) { ok = false; break; }
      if (!ok) continue;
      pts.push([cx, cy]); const key = bx + "," + by; if (!bins.has(key)) bins.set(key, []); bins.get(key).push([cx, cy]);
    }
    // MASSES (rec.masses, Gary 15:45Z 7 Nov "does not read as a professionally made game": blocking, shape, composition, values).
    // Lagoon patch reefs grow on the knolls of the drowned karst, and their sizes are strongly skewed: a few large knolls,
    // more mid-sized ones, many small ones, and the small ones crowd round the large (karst towers and their outliers), so the
    // lagoon reads as a few big masses with satellites and wide open sand between. Three tiers, each placed by world hash
    // (window-free), each tier spaced from everything already placed. Replaces the even Poisson bommies when on; off = v48.
    if (rec.masses) {
      pts.length = 0; const KN = [];
      const okAt = (x, y, dmin) => { const i = Math.trunc((x - g.x0) / cell), j = Math.trunc((y - g.x0) / cell); if (i < 0 || j < 0 || i >= n || j >= n) return -1;
        const c = j * n + i; return (Z[c] === 0 || Z[c] === 1) && D[c] >= dmin && lock[c] < 0.01 && P[c] < 0.05 ? c : -1; };
      const edgeDist = (x, y) => { let m = 1e9, who = null; for (const k of KN) { const e = Math.hypot(k[0] - x, k[1] - y) - k[2]; if (e < m) { m = e; who = k; } } return [m, who]; };
      const TIERS = [   // cell (m), radius min + span (m), keep near a bigger knoll / keep alone, near band (m from a bigger edge), gap (m)
        { cb: 46, r0: 8, rs: 8, near: 0, alone: 0.6, band: 0, gap: 22, s: 31 },
        { cb: 13, r0: 2.4, rs: 3, near: 0.6, alone: 0.015, band: 14, gap: 4, s: 37 },
        { cb: 5.5, r0: 0.8, rs: 1.4, near: 0.5, alone: 0.002, band: 5, gap: 1.6, s: 41 } ];
      // TRAILS (rec.masses >= 2, Gary 18:32Z 7 Nov "each point of interest should lead to another"): lagoon patch reefs grow on
      // old karst ridges, so they join into networks (reticulate patch reefs). The big knolls and the places in the lagoon are
      // linked by a minimum spanning tree plus short loops; along each link a meandering ridge carries small knolls every 7-11 m
      // (each one in clear view of the next) and a mid-sized stepping stone on long links. After the big tier, before the rest.
      const trails = (rec.masses || 0) >= 2, TR = [];
      const trailsGrow = () => {
        const NODE = KN.map(k => [k[0], k[1], k[2]]);
        for (const pin of rec.pins || []) { const i = Math.trunc((pin.x - g.x0) / cell), j = Math.trunc((pin.y - g.x0) / cell); if (i < 0 || j < 0 || i >= n || j >= n) continue; const z = Z[j * n + i]; if (z <= 2 || z === 6 || z === 8) NODE.push([pin.x, pin.y, Math.min(pin.r || 5, 12)]); }
        const m = NODE.length, inT = new Uint8Array(m), E = []; if (m < 2) return; inT[0] = 1;
        for (let it = 1; it < m; it++) { let best = 1e9, bi = -1, bj = -1; for (let i = 0; i < m; i++) if (inT[i]) for (let j = 0; j < m; j++) if (!inT[j]) { const dd = Math.hypot(NODE[i][0] - NODE[j][0], NODE[i][1] - NODE[j][1]); if (dd < best) { best = dd; bi = i; bj = j; } } inT[bj] = 1; if (best < 140) E.push([bi, bj]); }
        for (let i = 0; i < m; i++) { let best = 1e9, bj = -1; for (let j = 0; j < m; j++) { if (j === i || E.some(e => (e[0] === i && e[1] === j) || (e[0] === j && e[1] === i))) continue; const dd = Math.hypot(NODE[i][0] - NODE[j][0], NODE[i][1] - NODE[j][1]); if (dd < best) { best = dd; bj = j; } } if (bj >= 0 && best < 75 && (hash(i, bj, rec.seed + 51) + 1) / 2 < 0.45) E.push([i, bj]); }   // short loops: a network, not a tree
        for (const [a, b] of E) { const A = NODE[a], B = NODE[b], L = Math.hypot(B[0] - A[0], B[1] - A[1]); if (L < 1) continue; const ux = (B[0] - A[0]) / L, uy = (B[1] - A[1]) / L;
          let t = A[2] + 4, k = 0; const t1 = L - B[2] - 4, mid = (A[2] + 4 + t1) / 2; let midDone = !(t1 - (A[2] + 4) > 36);
          while (t < t1) { const hk = q => (hash(a * 131 + b * 17 + k, q, rec.seed + 61) + 1) / 2;
            const off = 0.14 * L * fbm(A[0] + ux * t, A[1] + uy * t, 0.5 * L + 10, rec.seed + 71 + a + b, 2) * Math.sin(Math.PI * t / L) * 2;
            const cx = A[0] + ux * t - uy * off, cy = A[1] + uy * t + ux * off; const isMid = !midDone && t >= mid; if (isMid) midDone = true;
            const r = isMid ? 2.5 + 1.2 * hk(1) : 0.9 + 1.3 * hk(1) * hk(2);
            if (okAt(cx, cy, 2.2) >= 0 && edgeDist(cx, cy)[0] - r > 1.2) { KN.push([cx, cy, r, isMid ? 1 : 2]); TR.push(KN.length - 1); }
            t += 7 + 4 * hk(3); k++; } } };
      // GROVE (v55, Gary card 19:45Z 7 Nov "Grove of old giants"): a grove pin is a drowned karst doline (its depth sets the basin);
      // its floor keeps the old limestone towers the doline cut round, one every ~9 m (hashed, 70 % kept, r 2.6-4.2 m, 3 m apart
      // edge to edge). Each tower top is hard ground in calm deep water, where grow.js lets a massive head live for centuries.
      const bowlTowerOk = (pin, cx, cy, r, h) => { const B = pin.bowl, dx = cx - pin.x, dy = cy - pin.y, rc = Math.hypot(dx, dy); if (rc < B.floor_r + 6 || rc > B.rim_r - 8 || h > 0.55) return false;
        const ox = Math.cos(B.open_deg * Math.PI / 180), oy = Math.sin(B.open_deg * Math.PI / 180); if (dx * ox + dy * oy > 0 && Math.abs(-dx * oy + dy * ox) < B.floor_r + 8) return false;
        for (const ch of pin.chutes || []) { const ax = ch[2] - ch[0], ay = ch[3] - ch[1], tt = Math.max(0, Math.min(1, ((cx - ch[0]) * ax + (cy - ch[1]) * ay) / (ax * ax + ay * ay))); if (Math.hypot(cx - ch[0] - ax * tt, cy - ch[1] - ay * tt) < (ch[4] || 7) / 2 + r + 3) return false; }
        return true; };
      for (const pin of rec.pins || []) { if (pin.place !== "grove" || pin.depth == null || pin.spur) continue; const GC = 9; const BW = pin.bowl;
        for (let cj = Math.floor((pin.y - pin.r) / GC); cj <= Math.ceil((pin.y + pin.r) / GC); cj++) for (let ci = Math.floor((pin.x - pin.r) / GC); ci <= Math.ceil((pin.x + pin.r) / GC); ci++) {
          const hh = k => (hash(ci, cj, rec.seed + 83 + k) + 1) / 2; if (hh(3) > 0.7) continue;
          const cx = (ci + 0.15 + 0.7 * hh(0)) * GC, cy = (cj + 0.15 + 0.7 * hh(1)) * GC, r = 2.6 + 1.6 * hh(2);
          if (Math.hypot(cx - pin.x, cy - pin.y) > pin.r - 0.4 * r) continue; if (edgeDist(cx, cy)[0] - r < 3) continue;
          if (BW && !bowlTowerOk(pin, cx, cy, r, hh(4))) continue;   // v61: towers only on the bowl sides, clear of the plinth ring, the valley and the chutes
          if (pin.hero && Math.hypot(cx - pin.x, cy - pin.y) < 17) continue;   // v56: the hero colony stands on the doline floor at the pin; towers only round it
          KN.push([cx, cy, r, 1]); } }
      for (const T of TIERS) { if (trails && T === TIERS[1]) trailsGrow(); const nc2 = Math.floor(n * cell / T.cb), cand2 = [], bigger = KN.filter((k, q) => !TR.includes(q));   // trail stones stay a thin line: satellites gather round masses only
        for (let cj = 0; cj < nc2; cj++) for (let ci = 0; ci < nc2; ci++) { const hh = k => (hash(ci, cj, rec.seed + T.s + k) + 1) / 2;
          cand2.push([g.x0 + (ci + hh(0)) * T.cb, g.x0 + (cj + hh(1)) * T.cb, hh(2), hh(3), hh(4)]); }
        cand2.sort((a, b) => a[2] - b[2]);
        for (const [cx, cy, , keep, rh] of cand2) { const r = T.r0 + T.rs * rh * rh; if (okAt(cx, cy, 2.2) < 0) continue;
          let nb = 1e9; for (const k of bigger) nb = Math.min(nb, Math.hypot(k[0] - cx, k[1] - cy) - k[2] - r);
          if (keep > (T.band > 0 && nb < T.band && nb > 0.5 ? T.near : T.alone)) continue;
          const [e] = edgeDist(cx, cy); if (e - r < T.gap * (T.cb > 40 ? 1 : 0.5)) continue;
          KN.push([cx, cy, r, TIERS.indexOf(T)]); } }
      for (const k of KN) pts.push(k);
    }
    // wall (edge profile on): close-ups take the smooth part from the grid and add the wall at their own resolution, so a 30-40 m
    // near-vertical wall is not smeared across 4 m map cells. Dsm = D minus the wall term at the cell's own centre (exact there).
    let wall = null; if (EP > 0) { const Dsm = new Float64Array(N2); for (let c = 0; c < N2; c++) Dsm[c] = D[c] - (WH[c] > 0 ? WH[c] * ramp(C.s[c] - WS[c], WL[c], 1.2) : 0); wall = { H: WH, sW: WS, Lw: WL, Dsm, soft: 1.2 }; }
    // opts.roofFloor === false (Terrain 12 Nov 11:45Z, root fix of the order): a caller that adds a bake dz or lays a stand-in over this ground skips the floor
    // here and calls applyRoofFloor(out, rec) once, after its last layer; the dz was measured against the unfloored generator, so floor-then-dz stood too high
    const roof = (opts && opts.roofFloor === false) ? { lifted: 0, max: 0, skipped: true } : applyRoofFloor({ n, cell, x0: g.x0, D, wall }, rec);   // last: no shape above may thin a cave roof
    return { n, cell, x0: g.x0, D, Z, E, s: C.s, P, PC, PI, lock, edge: EP, wall, roof, bommies: pts, groves: (rec.pins || []).filter(p => p.place === "grove" && p.depth != null).map(p => [p.x, p.y, p.r + (p.blend || 0)]), heroes: (rec.pins || []).filter(p => p.hero).map(p => ({ x: p.x, y: p.y, kind: p.hero, len: p.hero_len || 31.8, w: p.hero_w || 10, yaw: (p.yaw_deg || 0) * Math.PI / 180 })), masses: !!rec.masses, trails: (rec.masses || 0) >= 2, shores, crests,
             ms: (typeof performance !== "undefined" ? performance : Date).now() - t0 };
  }

  const ZONES = ["lagoon", "back reef", "reef flat", "fore reef", "wall and talus", "deep", "pass", "land", "pinned"];
  return { SCHEMA, generate, catmull, ZONES, hash, fbm, ramp, chasmPrep, chasmAdd, roofFloor, applyRoofFloor, set inflate(f) { WG_INFLATE[0] = f; } };
})();
if (typeof module !== "undefined") module.exports = WorldGen;
