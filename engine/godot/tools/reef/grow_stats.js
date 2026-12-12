// Reef life: the layout pass checks of a grow file (independent critique of round 1, 5 Dec 2026):
//   Clark-Evans R per zone (nearest neighbour distance / expected for random at the zone's density; < 1 clumped, > 1 regular),
//   share of colonies boxed in (nearest edge gap in 1.24..1.40 x (ra + rb) band = the standoff lattice), share of clonal colonies
//   touching their own kind, colonies >= 1.5 m wide per 100 m2 of wall and their share of colony area, size spread (p90/p10).
// Round 3 (critique r2): kind_pair_corr = share of colony pairs within 1 m that are one kind / that share under random labels (> 1.5 = stands);
//   cover_cv_4m = spread of cover across 4 m boxes of drawn rock (>= 0.5 = patchy, not a field); top_size_share per kind (r >= 0.95 x the largest of its kind grown: colonies piled up at one cap; <= 5 %; kinds with 10+).
// node grow_stats.js <grow.json> [skin.json]   (skin: zone areas from the drawn triangles; without it, the convex area estimate)
const fs = require('fs');
const G = JSON.parse(fs.readFileSync(process.argv[2])), skinP = process.argv[3];
const cols = []; for (const k in G.cells) for (const c of G.cells[k]) cols.push({ k: c[0], x: c[1], y: c[2], z: c[3], nz: c[6], r: c[7] });
const zoneOf = c => c.nz < 0.6 ? 1 : (-c.z < 22 ? 2 : 3);
const CLONAL = new Set(['sponge', 'cup_coral', 'glass_lantern', 'crust', 'whip_forest', 'staghorn']);
// zone areas from the skin (core cells only)
const area = { 1: 0, 2: 0, 3: 0 }, bandA = {};
const BOX = 4, bkey = (x, y, z) => Math.floor(x / BOX) + ',' + Math.floor(y / BOX) + ',' + Math.floor(z / BOX), boxA = new Map(), boxC = new Map();
if (skinP) { const S = JSON.parse(fs.readFileSync(skinP)), P = S.pos, I = S.idx, cell = S.cell;
  const inA = (x, y) => S.cores.some(([cx, cz]) => x >= cx * cell && x < (cx + 1) * cell && y >= -(cz + 1) * cell && y < -cz * cell);
  for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3; const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], vx = P[c] - P[a], vy = P[c + 1] - P[a + 1], vz = P[c + 2] - P[a + 2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-9) continue; if (t / 3 >= (S.rock_from ?? Infinity) && nz / A2 < 0.05) continue; nz = Math.abs(nz) / A2;     // rock undersides grow nothing (grow_cells)
    const cx = P[a] + (ux + vx) / 3, cy = P[a + 1] + (uy + vy) / 3, cz = P[a + 2] + (uz + vz) / 3; if (!inA(cx, cy)) continue;
    area[nz < 0.6 ? 1 : (-cz < 22 ? 2 : 3)] += A2 / 2; const db = Math.floor(-cz / 10); bandA[db] = (bandA[db] || 0) + A2 / 2; const bk = bkey(cx, cy, cz); boxA.set(bk, (boxA.get(bk) || 0) + A2 / 2); } }
// grid for neighbours
const CELL = 3, g = new Map(), key = (x, y, z) => Math.floor(x / CELL) + ',' + Math.floor(y / CELL) + ',' + Math.floor(z / CELL);
cols.forEach((c, i) => { const q = key(c.x, c.y, c.z); if (!g.has(q)) g.set(q, []); g.get(q).push(i); });
const out = { colonies: cols.length, zones: {} };
const per = { 1: [], 2: [], 3: [] };
cols.forEach((c, i) => { let best = 1e9, bj = -1;
  for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of g.get(key(c.x + a * CELL, c.y + b * CELL, c.z + e * CELL)) || []) { if (j === i) continue; const n = cols[j], d = Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z); if (d < best) { best = d; bj = j; } }
  let touchOwn = false; if (CLONAL.has(c.k)) for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of g.get(key(c.x + a * CELL, c.y + b * CELL, c.z + e * CELL)) || []) { if (j === i) continue; const n = cols[j]; if (n.k === c.k && Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z) <= 1.30 * (c.r + n.r)) touchOwn = true; }
  per[zoneOf(c)].push({ c, nn: best, ratio: bj >= 0 ? best / (c.r + cols[bj].r) : 99, touchOwn }); });
for (const z of [1, 2, 3]) { const L = per[z]; if (!L.length) continue;
  const A = area[z] || 1, dens = L.length / A, rObs = L.reduce((s, q) => s + Math.min(q.nn, 10), 0) / L.length, rExp = 0.5 / Math.sqrt(dens);
  const band = L.filter(q => q.ratio >= 1.24 && q.ratio <= 1.40).length / L.length;
  const cl = L.filter(q => CLONAL.has(q.c.k)), own = cl.length ? cl.filter(q => q.touchOwn).length / cl.length : null;
  const big = L.filter(q => q.c.r >= 0.75), aAll = L.reduce((s, q) => s + Math.PI * q.c.r * q.c.r, 0), aBig = big.reduce((s, q) => s + Math.PI * q.c.r * q.c.r, 0);
  const rs = L.map(q => q.c.r).sort((a, b) => a - b), pc = p => rs[Math.min(rs.length - 1, Math.floor(p * rs.length))];
  out.zones[z] = { n: L.length, area_m2: +A.toFixed(0), cover: +(aAll / A).toFixed(3), clark_evans_R: +(rObs / rExp).toFixed(2), boxed_share: +band.toFixed(2), clonal_touch_own: own == null ? null : +own.toFixed(2),
    big_per_100m2: +(big.length / A * 100).toFixed(1), big_area_share: +(aBig / aAll).toFixed(2), r_p10_p50_p90: [pc(0.1), pc(0.5), pc(0.9)].map(v => +v.toFixed(2)) }; }
// kind pair correlation (pairs within 1 m, centre to centre)
{ let same = 0, all = 0; const fr = {}; cols.forEach(c => fr[c.k] = (fr[c.k] || 0) + 1); const exp = Object.values(fr).reduce((s, n) => s + (n / cols.length) ** 2, 0);
  cols.forEach((c, i) => { for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of g.get(key(c.x + a * CELL, c.y + b * CELL, c.z + e * CELL)) || []) { if (j <= i) continue; const n = cols[j]; if (Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z) < 1) { all++; if (n.k === c.k) same++; } } });
  out.kind_pair_corr = all ? +((same / all) / exp).toFixed(2) : null; }
// cover spread over 4 m boxes holding >= 4 m2 of rock
if (skinP) { cols.forEach(c => { const bk = bkey(c.x, c.y, c.z); boxC.set(bk, (boxC.get(bk) || 0) + Math.PI * c.r * c.r); });
  const cv = []; for (const [bk, a] of boxA) if (a >= 4) cv.push(Math.min(1, (boxC.get(bk) || 0) / a)); const m = cv.reduce((s, v) => s + v, 0) / cv.length, sd = Math.sqrt(cv.reduce((s, v) => s + (v - m) ** 2, 0) / cv.length);
  out.cover_cv_4m = +(sd / m).toFixed(2); out.boxes_4m = cv.length; }
// share of each kind at its full size
{ let SG = null; try { SG = require((process.env.PF || '/mnt/project-files') + '/world/reefcomp/surfgrow.js'); } catch (e) {}
  if (SG && SG.S) { const mx = Object.assign({}, (G.run && G.run.maxR) || {}), t = {}, top = {}; cols.forEach(c => top[c.k] = Math.max(top[c.k] || 0, c.r));     // a pile-up at the kind's full size, or at the largest it reached (lognormal full sizes have no common cap)
    cols.forEach(c => { const full = mx[c.k] != null ? mx[c.k] : SG.S[c.k][1]; t[c.k] = t[c.k] || [0, 0]; t[c.k][0]++; if (c.r >= 0.95 * top[c.k]) t[c.k][1]++; });
    out.top_size_share = {}; for (const k in t) if (t[k][0] >= 10) out.top_size_share[k] = +(t[k][1] / t[k][0]).toFixed(2); out.top_size_worst = Math.max(...Object.values(out.top_size_share)); } }
// round 5 (Fable critique r4): per 10 m depth band: cover of the drawn rock, Clark-Evans R, largest / median diameter, share of
// 5 m clumps (boxes with 3+ colonies) holding 2+ kinds. Targets: R <= 0.7, max/median >= 5, mixed >= 1 (every clump), cover ~.6/.3/.15 at 5-20/20-40/40-60 m
if (skinP) { out.bands = {}; const byB = {}; cols.forEach((c, i) => { const b = Math.floor(-c.z / 10); (byB[b] = byB[b] || []).push(i); });
  for (const b of Object.keys(byB).sort((p, q) => p - q)) { const L = byB[b], A = bandA[b] || 1;
    let nn = 0; for (const i of L) { const c = cols[i]; let best = 10; for (let a = -1; a <= 1; a++) for (let e = -1; e <= 1; e++) for (let f = -1; f <= 1; f++) for (const j of g.get(key(c.x + a * CELL, c.y + e * CELL, c.z + f * CELL)) || []) { if (j === i) continue; const n = cols[j]; best = Math.min(best, Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z)); } nn += best; }
    const R = (nn / L.length) / (0.5 / Math.sqrt(L.length / A)), ds = L.map(i => cols[i].r).sort((p, q) => p - q);
    const box = new Map(); for (const i of L) { const c = cols[i], k5 = Math.floor(c.x / 5) + ',' + Math.floor(c.y / 5) + ',' + Math.floor(c.z / 5); if (!box.has(k5)) box.set(k5, []); box.get(k5).push(c.k); }
    let cl = 0, mixed = 0; for (const ks of box.values()) if (ks.length >= 3) { cl++; if (new Set(ks).size >= 2) mixed++; }
    out.bands[(b * 10) + '-' + (b * 10 + 10) + ' m'] = { n: L.length, rock_m2: +A.toFixed(0), cover: +(L.reduce((s, i) => s + Math.PI * cols[i].r ** 2, 0) / A).toFixed(2), clark_evans_R: +R.toFixed(2),
      max_over_median: +(ds[ds.length - 1] / ds[Math.floor(ds.length / 2)]).toFixed(1), clumps_5m: cl, mixed_share: cl ? +(mixed / cl).toFixed(2) : null }; } }
console.log(JSON.stringify(out, null, 1));
