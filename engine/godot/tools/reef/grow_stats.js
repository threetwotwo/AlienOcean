// Reef life: the layout pass checks of a grow file (independent critique of round 1, 5 Dec 2026):
//   Clark-Evans R per zone (nearest neighbour distance / expected for random at the zone's density; < 1 clumped, > 1 regular),
//   share of colonies boxed in (nearest edge gap in 1.24..1.40 x (ra + rb) band = the standoff lattice), share of clonal colonies
//   touching their own kind, colonies >= 1.5 m wide per 100 m2 of wall and their share of colony area, size spread (p90/p10).
// node grow_stats.js <grow.json> [skin.json]   (skin: zone areas from the drawn triangles; without it, the convex area estimate)
const fs = require('fs');
const G = JSON.parse(fs.readFileSync(process.argv[2])), skinP = process.argv[3];
const cols = []; for (const k in G.cells) for (const c of G.cells[k]) cols.push({ k: c[0], x: c[1], y: c[2], z: c[3], nz: c[6], r: c[7] });
const zoneOf = c => c.nz < 0.6 ? 1 : (-c.z < 22 ? 2 : 3);
const CLONAL = new Set(['sponge', 'cup_coral', 'glass_lantern', 'crust', 'whip_forest', 'staghorn']);
// zone areas from the skin (core cells only)
const area = { 1: 0, 2: 0, 3: 0 };
if (skinP) { const S = JSON.parse(fs.readFileSync(skinP)), P = S.pos, I = S.idx, cell = S.cell;
  const inA = (x, y) => S.cores.some(([cx, cz]) => x >= cx * cell && x < (cx + 1) * cell && y >= -(cz + 1) * cell && y < -cz * cell);
  for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3; const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], vx = P[c] - P[a], vy = P[c + 1] - P[a + 1], vz = P[c + 2] - P[a + 2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-9) continue; nz = Math.abs(nz) / A2;
    const cx = P[a] + (ux + vx) / 3, cy = P[a + 1] + (uy + vy) / 3, cz = P[a + 2] + (uz + vz) / 3; if (!inA(cx, cy)) continue;
    area[nz < 0.6 ? 1 : (-cz < 22 ? 2 : 3)] += A2 / 2; } }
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
console.log(JSON.stringify(out, null, 1));
