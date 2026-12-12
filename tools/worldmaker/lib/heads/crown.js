// Crown-shyness cap grower for the Giant Heads canopy (v13, Gary 08:17Z: "might need an algorithm to solve how the canopy grows while avoiding one another").
// Every flat head grows its cap outward from its trunk at the same time (one Dijkstra front per head, one shared queue):
//  - growth is anisotropic (layout ecc/axis) and wobbles with angle and place (lobed edges, not circles);
//  - a cap grows slower where a higher cap already shades it (light), so a lower cap tucks under a higher one only a little way;
//  - a cap stops a gap short of any other cap or dome at a similar level (crown shyness: the light slits between caps);
//  - caps more than vSep apart in level may overlap in plan (layered canopy);
//  - nothing grows over the keep-clear openings (Heads Skylight, curtain crack);
//  - each cap stops at its own size limit (age): layout r times the wobble.
// Cap levels (tierAuto): the biggest (oldest) caps reached the tide line; younger ones sit lower by tierK x (1 - r / rmax).
// crown(heads, grid, o, keepClear, hls) -> { capD: [Float32Array | null per head] (plan signed distance to the cap edge, m, + inside), levels: [z per head], stats }
const { fbm3, hash3 } = require("./islets.js");
function crown(heads, G, o, keep, hls) { const { nx, ny, cs, xa, ya } = G, N = nx * ny, X = i => xa + (i + 0.5) * cs, Y = j => ya + (j + 0.5) * cs, t0 = Date.now();
  const flat = heads.filter(h => h.flat), rmax = Math.max(...flat.map(h => h.r));
  const level = heads.map((h, k) => h.flat ? (o.tierAuto ? hls - o.tierK * Math.pow(1 - h.r / rmax, o.tierPow || 1) - (o.tierJit && !h.dominant ? o.tierJit * (0.5 + 0.5 * Math.sin(12.9898 * (k + 1) + 78.233 * h.r)) : 0) : h.topZ) : h.topZ);   /* v51 tierJit (Gary 12 Nov 07:31Z, varying heights): each tree's top also sits up to tierJit lower by its own chance, so equal sizes do not line up; tierK is the lever for how much lower the young trees stand */
  /* v53 tierPow (Slice look 10:26Z on v51: young crowns 3 m down read as lumpy foam and emptied the canopy view): drop = tierK x (1 - r/rmax)^tierPow; above 1 the big and mid trees stay near the top as one upper tier, only the young ones step down; the oldest stays tallest */
  const M = heads.map(() => new Uint8Array(N)), T = heads.map(() => new Float32Array(N).fill(1e9));
  // domes are obstacles at their own level: a disk of their radius
  heads.forEach((h, k) => { if (h.flat) return; const R = h.r * 1.05; for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) if (Math.hypot(X(i) - h.x, Y(j) - h.y) < R) M[k][j * nx + i] = 1; });
  const forbid = new Uint8Array(N); for (const kc of keep) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) if (Math.hypot(X(i) - kc.x, Y(j) - kc.y) < (kc.overhang_ok ? kc.open_r : kc.clear_r) + o.crownKeep) forbid[j * nx + i] = 1;   /* keep-clear: openings that allow an overhang (skylight) keep open_r clear; the rest keep clear_r */
  if (o.crownEdge) { const E = o.crownEdge; for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const x = X(i), y = Y(j), th = Math.atan2(y - E.y, x - E.x), wb = 1 + (E.wob || 0) * fbm3(Math.cos(th) * 1.2, Math.sin(th) * 1.2, 0, 1, (o.seed || 0) + 611, 2); if (Math.hypot((x - E.x) / (E.a * wb), (y - E.y) / (E.b * wb)) > 1) forbid[j * nx + i] = 1; } }   /* v33 forest outline (Gary 10:38Z 11 Nov: 'The canopy should be fairly round, with no individual trees jutting out like points'): no crown grows past one rounded edge */
  // binary heap of [t, cell, head]
  const H = []; const push = e => { H.push(e); let n = H.length - 1; while (n > 0) { const p = (n - 1) >> 1; if (H[p][0] <= H[n][0]) break; [H[p], H[n]] = [H[n], H[p]]; n = p; } };
  const pop = () => { const top = H[0], last = H.pop(); if (H.length) { H[0] = last; let n = 0; for (;;) { const a = 2 * n + 1, b = a + 1; let m = n; if (a < H.length && H[a][0] < H[m][0]) m = a; if (b < H.length && H[b][0] < H[m][0]) m = b; if (m === n) break; [H[m], H[n]] = [H[n], H[m]]; n = m; } } return top; };
  const lim = heads.map(h => h.r), ax = heads.map(h => (h.axis_deg || 0) * Math.PI / 180), sq = heads.map(h => Math.sqrt(h.ecc || 1));
  heads.forEach((h, k) => { if (!h.flat) return; const i = Math.floor((h.x - xa) / cs), j = Math.floor((h.y - ya) / cs), c = j * nx + i, t0k = (o.crownLate ?? 0.6) * (rmax - h.r); T[k][c] = t0k; push([t0k, c, k]); });   // younger (smaller) heads started later: older caps already shade the ground they grow into
  const gR = Math.ceil(o.crownGap * 1.6 / cs), disk = []; for (let dj = -gR; dj <= gR; dj++) for (let di = -gR; di <= gR; di++) if (di * di + dj * dj <= gR * gR) disk.push([di, dj, Math.hypot(di, dj) * cs]);
  let rejected = 0;
  while (H.length) { const [t, c, k] = pop(); if (M[k][c] || t > T[k][c] + 1e-6) continue; const h = heads[k], i = c % nx, j = (c - i) / nx, x = X(i), y = Y(j);
    // crown shyness: the gap (wobbling 0.6..1.6 x crownGap) to every other cap or dome at a similar level
    const gap = o.crownGap * (1.1 + 0.5 * fbm3(x * 0.25, y * 0.25, 0, 1, o.seed + 81, 2)); let shy = false;
    for (let q = 0; q < heads.length && !shy; q++) { if (q === k || Math.abs(level[q] - level[k]) >= o.vSep) continue; const Mq = M[q];
      for (const [di, dj, d] of disk) { if (d > gap) continue; const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= nx || jj >= ny) continue; if (Mq[jj * nx + ii]) { shy = true; break; } } }
    if (shy) { rejected++; continue; }
    M[k][c] = 1;
    for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) { if (!di && !dj) continue; const ii = i + di, jj = j + dj; if (ii < 4 || jj < 4 || ii >= nx - 4 || jj >= ny - 4) continue; const w = jj * nx + ii; if (M[k][w] || forbid[w]) continue;   // never up to the grid edge (stress test: age 6 caps ran off the grid and were cut)
      const xx = X(ii), yy = Y(jj), dx = xx - h.x, dy = yy - h.y, ca = Math.cos(ax[k]), sa = Math.sin(ax[k]), u = dx * ca + dy * sa, v = -dx * sa + dy * ca, th = Math.atan2(v, u);
      // size limit: elliptic radius against layout r, wobbling with angle (lobes) and a little with place
      const wob = 1 + o.crownWob * fbm3(Math.cos(th) * 1.7, Math.sin(th) * 1.7, k * 3.7, 1, o.seed + 83, 3) + 0.5 * o.crownWob * fbm3(xx * 0.4, yy * 0.4, k, 1, o.seed + 85, 2);
      let lk = lim[k] * (h.dominant ? Math.min(o.crownAge || 1, o.crownAgeDom || 1.15) : (o.crownAge || 1)) * wob; if (o.crownMaxR && !h.dominant) lk = Math.min(lk, o.crownMaxR);   /* v46 (12 Nov): on the real floor there is no outer oval, so an elder standing beside open sand (the bay) spread to 23.6 m; crownMaxR caps any non-dominant crown radius; off by default */   // the dominant head started first; its age is capped so it does not swallow the north half (stress test: 34-44 m caps) if (h.reach) { const dr = Math.hypot(xx - h.reach.x, yy - h.reach.y); if (dr < h.reach.r) lk = 1e9; }   // the dominant head reaches out over the skylight rim (Caves' view)
      // light: under a higher cap growth is slow
      if (o.crownGround && o.gz && o.gz(xx, yy) > level[k] - o.crownGround) continue;   // the cap needs water under it: no growth out over the basin shoulder where the sand rises toward it
      const su = (di * ca + dj * sa) * cs, sv = (-di * sa + dj * ca) * cs; let cost = Math.hypot(su / sq[k], sv * sq[k]) * (1 + (o.crownMeander || 0) * fbm3(xx * 0.3, yy * 0.3, k * 5.3, 1, o.seed + 87, 3));   // each head's own patchy growth rate: fronts meet along meandering slits, not straight Voronoi lines for (let q = 0; q < heads.length; q++) if (q !== k && level[q] > level[k] + 0.05 && M[q][w]) { cost /= o.crownShade; break; }
      const tn = t + cost; if (tn - (o.crownLate ?? 0.6) * (rmax - h.r) > lk) continue; if (tn < T[k][w]) { T[k][w] = tn; push([tn, w, k]); } } }   // growth budget: elliptic path length, slowed under higher caps (light)
  // signed plan distance per flat cap from its (lightly smoothed) mask
  const capD = heads.map((h, k) => { if (!h.flat) return null; let A = Float32Array.from(M[k]); for (let p = 0; p < o.crownSmooth; p++) { const B = A.slice(); for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) { const c = j * nx + i; B[c] = (4 * A[c] + A[c - 1] + A[c + 1] + A[c - nx] + A[c + nx] + 0.5 * (A[c - nx - 1] + A[c - nx + 1] + A[c + nx - 1] + A[c + nx + 1])) / 10; } A = B; }
    const inn = edt(A, nx, ny, v => v >= 0.5), out = edt(A, nx, ny, v => v < 0.5); return Float32Array.from(inn, (a, c) => (a - out[c]) * cs); });
  const area = heads.map((h, k) => h.flat ? +(M[k].reduce((s, v) => s + v, 0) * cs * cs).toFixed(1) : 0);
  return { capD, levels: level, mask: M, stats: { ms: Date.now() - t0, rejected, area } }; }
// chamfer distance (cells) from each cell where in(v) holds to the nearest cell where it does not; 0 outside
function edt(A, nx, ny, inside) { const D = new Float32Array(nx * ny), a = 1, b = Math.SQRT2;
  for (let c = 0; c < nx * ny; c++) D[c] = inside(A[c]) ? 1e6 : 0;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (!D[c]) continue; let m = D[c]; if (i > 0) m = Math.min(m, D[c - 1] + a); if (j > 0) { m = Math.min(m, D[c - nx] + a); if (i > 0) m = Math.min(m, D[c - nx - 1] + b); if (i < nx - 1) m = Math.min(m, D[c - nx + 1] + b); } if (i === 0 || j === 0 || i === nx - 1 || j === ny - 1) m = Math.min(m, 1); D[c] = m; }
  for (let j = ny - 1; j >= 0; j--) for (let i = nx - 1; i >= 0; i--) { const c = j * nx + i; if (!D[c]) continue; let m = D[c]; if (i < nx - 1) m = Math.min(m, D[c + 1] + a); if (j < ny - 1) { m = Math.min(m, D[c + nx] + a); if (i < nx - 1) m = Math.min(m, D[c + nx + 1] + b); if (i > 0) m = Math.min(m, D[c + nx - 1] + b); } D[c] = m; }
  for (let c = 0; c < nx * ny; c++) if (D[c]) D[c] -= 0.5; return D; }
module.exports = { crown };
