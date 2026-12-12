// World Maker S2b: the reef flat and back reef grown, not left flat (level design R12, critic r9/r10: from the spawn the back-reef
// bank reads as a flat slab with a ruled top; measured local relief on zones back reef + reef flat: p50 0.16 m, a table).
// Process (how a real reef flat gets its relief): coral larvae settle in patches on the shallow flat; each colony grows out and up
// until its top reaches low water, where the top dies and the colony only spreads sideways (a microatoll: flat dead top, a living
// rim a little proud, a dished centre); colonies stop where they meet a neighbour, leaving sand channels and pools between them.
// Shallow colonies become microatolls, deeper ones stay domed patch heads. Writes the island grid (max with the ground) and the
// substrate (hard, no loose sand on the grown tops). Keep-clear: the record's places, passes and the profile's boxes stay unchanged.
'use strict';
const sm = t => { t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); };
function hash(a, b, s) { let h = (a * 374761393 + b * 668265263 + s * 2246822519) >>> 0; h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0; return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
function vnoise(x, y, s) { const xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi, u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
  const a = hash(xi, yi, s), b = hash(xi + 1, yi, s), c = hash(xi, yi + 1, s), d = hash(xi + 1, yi + 1, s); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; }
function fbm(x, y, cell, s, oct = 3) { let v = 0, amp = 1, tot = 0, f = 1 / cell; for (let k = 0; k < oct; k++) { v += amp * vnoise(x * f + 17.3 * k, y * f - 9.1 * k, s + 31 * k); tot += amp; amp *= 0.5; f *= 2; } return v / tot; }

const DEF = { seed: 5, zones: [1, 2], depth: [-4.5, -1.0], spacing: 5, density: 0.55, patch_cell: 30, steps: 60, rate: 0.12, gap: 0.8,
  up: 0.8, cap: -0.9, cap_jitter: 0.15, dip: 0.25, rim: 0.08, lobes: 0.18, r_max: 4.5, keep_m: 6, boxes: [], zone_grown: 4 };

// isl: Int16Array cm (row = round(-y + 299.5), col = round(x + 299.5)); sub: Buffer rgba same layout; pins: [{x, y, r}] keep-clear
function grow(isl, sub, N, pins, o) {
  o = Object.assign({}, DEF, o || {});
  const idx = (x, y) => { const r = Math.round(-y + (N - 1) / 2), c = Math.round(x + (N - 1) / 2); return r < 0 || c < 0 || r >= N || c >= N ? -1 : r * N + c; };
  const H = k => isl[k] / 100, zone = k => sub[4 * k];
  const clear = (x, y) => { for (const p of pins) if (Math.hypot(x - p.x, y - p.y) < p.r + o.keep_m) return true;
    for (const b of o.boxes) if (x >= b[0] && x <= b[1] && y >= b[2] && y <= b[3]) return true; return false; };
  const ok = (x, y) => { const k = idx(x, y); if (k < 0) return false; const h = H(k); return o.zones.includes(zone(k)) && h > o.depth[0] && h < o.depth[1] && !clear(x, y); };
  // 1. settlement: one chance per spacing cell, jittered, in patches (larvae settle where the last ones did)
  const C = [], S = o.spacing, half = (N - 1) / 2;
  for (let gy = -half; gy < half; gy += S) for (let gx = -half; gx < half; gx += S) {
    const i = Math.round(gx / S), j = Math.round(gy / S), x = gx + S * hash(i, j, o.seed), y = gy + S * hash(i, j, o.seed + 1);
    if (!ok(x, y)) continue;
    const patch = sm((fbm(x, y, o.patch_cell, o.seed + 7) - 0.3) / 0.4);
    if (hash(i, j, o.seed + 2) > o.density * patch) continue;
    const base = H(idx(x, y));
    C.push({ x, y, base, r: 0.3, cap: o.cap + o.cap_jitter * (2 * hash(i, j, o.seed + 3) - 1), rate: o.rate * (0.6 + 0.8 * hash(i, j, o.seed + 4)), ph: 6.283 * hash(i, j, o.seed + 5), k: 3 + Math.floor(3 * hash(i, j, o.seed + 6)), live: true });
  }
  // 2. growth: out and up until the top meets low water; stop at a neighbour (gap) or at the edge of good ground
  const B = new Map(), bk = (x, y) => Math.floor(x / 10) + "," + Math.floor(y / 10);
  C.forEach((c, n) => { const key = bk(c.x, c.y); if (!B.has(key)) B.set(key, []); B.get(key).push(n); });
  const near = c => { const out = [], bx = Math.floor(c.x / 10), by = Math.floor(c.y / 10); for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) { const l = B.get((bx + a) + "," + (by + b)); if (l) out.push(...l); } return out; };
  for (let t = 0; t < o.steps; t++) for (const c of C) { if (!c.live) continue; const r1 = c.r + c.rate;
    let blocked = r1 > o.r_max; for (const n of near(c)) { const d = C[n]; if (d === c) continue; if (Math.hypot(d.x - c.x, d.y - c.y) < r1 + d.r + o.gap) { blocked = true; break; } }
    if (!blocked) for (let a = 0; a < 8; a++) { const th = a * Math.PI / 4; if (!ok(c.x + r1 * Math.cos(th), c.y + r1 * Math.sin(th))) { blocked = true; break; } }
    if (blocked) c.live = false; else c.r = r1; }
  // 3. the colonies as ground: microatoll (top at low water: flat dead top, living rim, dished centre) or domed head
  const h0 = Int16Array.from(isl); let grown = 0, micro = 0, zmax = -99;
  for (const c of C) { if (c.r < 0.8) continue; const top = Math.min(c.base + o.up * c.r, c.cap), isMicro = top >= c.cap - 1e-6; if (isMicro) micro++; grown++;
    const R0 = c.r * (1 + o.lobes);
    for (let y = Math.floor(c.y - R0) - 0.5; y <= c.y + R0 + 1; y++) for (let x = Math.floor(c.x - R0) - 0.5; x <= c.x + R0 + 1; x++) {   // cell centres (half metres)
      const k = idx(x, y); if (k < 0 || clear(x, y)) continue; const dx = x - c.x, dy = y - c.y, rho = Math.hypot(dx, dy), th = Math.atan2(dy, dx);
      const R = c.r * (1 + o.lobes * (0.6 * Math.sin(c.k * th + c.ph) + 0.4 * Math.sin((c.k + 2) * th + 2 * c.ph))); if (rho >= R) continue;
      const q = rho / R; let z;
      if (isMicro) { const side = sm((1 - q) / 0.22), dish = o.dip * (1 - sm((q - 0.35) / 0.4)), rim = o.rim * Math.exp(-Math.pow((q - 0.82) / 0.08, 2));
        z = c.base + (top - c.base) * side - dish * side + rim * side; }
      else z = c.base + (top - c.base) * Math.pow(Math.max(0, 1 - q * q), 0.6);
      const zc = Math.round(z * 100); if (zc > isl[k]) { isl[k] = zc; if (zc - h0[k] > 10) { sub[4 * k] = o.zone_grown; sub[4 * k + 1] = 0; sub[4 * k + 2] = Math.max(sub[4 * k + 2], 225); } zmax = Math.max(zmax, z); } } }   // grown tops are framework (dead coral, crust), not sand
  return { colonies: grown, microatolls: micro, seeds: C.length, z_max: +zmax.toFixed(2) };
}

// pass-check measures: local relief (7 m window sd) over the grown zones, cover, highest top, keep-clear untouched
function measure(isl, before, sub, N, pins, o) {
  o = Object.assign({}, DEF, o || {});
  let eligible = 0, covered = 0, clearChanged = 0; const sds = [];
  for (let r = 3; r < N - 3; r++) for (let c = 3; c < N - 3; c++) { const k = r * N + c; if (!o.zones.includes(sub[4 * k])) continue; const x = c - (N - 1) / 2, y = (N - 1) / 2 - r;
    const inClear = pins.some(p => Math.hypot(x - p.x, y - p.y) < p.r + o.keep_m) || o.boxes.some(b => x >= b[0] && x <= b[1] && y >= b[2] && y <= b[3]);
    if (inClear) { if (isl[k] !== before[k]) clearChanged++; continue; }
    const hb = before[k] / 100; if (hb <= o.depth[0] || hb >= o.depth[1]) continue; eligible++; if (isl[k] - before[k] > 10) covered++;
    if ((r + c) % 3) continue; let s = 0, s2 = 0, n = 0; for (let b = -3; b <= 3; b++) for (let a = -3; a <= 3; a++) { const v = isl[k + b * N + a] / 100; s += v; s2 += v * v; n++; } sds.push(Math.sqrt(Math.max(0, s2 / n - (s / n) * (s / n)))); }
  sds.sort((a, b) => a - b);
  return { eligible_m2: eligible, cover: +(covered / Math.max(1, eligible)).toFixed(3), relief_p50: +(sds[sds.length >> 1] || 0).toFixed(3), clear_changed: clearChanged };
}
module.exports = { grow, measure, DEF };
