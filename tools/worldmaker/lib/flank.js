// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// The sunken volcano under the atoll (Gary 14:11Z Nov 8 "Island = mountain"): extends the island square outward into the
// volcano's flank, down to ~420 m, with the record's canyons (rec.chasms via gen.js chasmAdd) and rugged old lava relief keyed
// to world position. Erosion's valleys model then carves it as it was when the volcano stood above the sea.
// Flank.build(rec, WorldGen, out2m, { size: 1600, cell: 8 }) -> { grid, mask } (mask 1 on the flank, 0 inside the island square)
const Flank = (() => {
  function build(rec, W, out, o) {
    o = o || {}; const size = o.size || 1600, cs = o.cell || 8, n = Math.round(size / cs), x0 = -size / 2, half = rec.size_m / 2;
    const h = new Float32Array(n * n), mask = new Float32Array(n * n), CP = W.chasmPrep(rec.chasms || []), on = out.n, oc = out.cell, ox = out.x0;
    const isl = (x, y) => { const i = Math.min(on - 1, Math.max(0, Math.floor((x - ox) / oc))), j = Math.min(on - 1, Math.max(0, Math.floor((y - ox) / oc))); return -out.D[j * on + i]; };
    const fbm0 = W.fbm, fbm = (x, y, sc, sd, oct) => fbm0(x, y, Math.max(sc, 3 * cs), sd, Math.max(1, Math.min(oct, 1 + Math.floor(Math.log2(Math.max(sc, 3 * cs) / (3 * cs))))));   // no detail finer than 3 cells: finer octaves alias into blotches on the 8 m grid
    const seed = (rec.seed | 0) + 400, slope = o.slope || 0.72, floor = o.floor || -420;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
      const x = x0 + (i + 0.5) * cs, y = x0 + (j + 0.5) * cs, c = j * n + i;
      // the volcano is round: a cone from a lobed rim (230-300 m out) trims the island square's corners and sets the flank
      const th0 = Math.atan2(y, x), rr = Math.hypot(x, y), rim = 265 + 35 * fbm(Math.cos(th0) * 200, Math.sin(th0) * 200, 150, seed + 31, 3);
      const lobe0 = 0.75 + 0.5 * (0.5 + 0.5 * fbm(Math.cos(th0) * 300, Math.sin(th0) * 300, 160, seed + 21, 3));
      const cone = Math.max(floor, -60 - slope * lobe0 * Math.max(0, rr - rim));
      if (Math.abs(x) < half && Math.abs(y) < half) { let s = 0, k = 0; for (let dy = -cs / 2 + 1; dy < cs / 2; dy += 2) for (let dx = -cs / 2 + 1; dx < cs / 2; dx += 2) { s += isl(x + dx, y + dy); k++; } const zi = s / k;
        const tc = Math.max(0, Math.min(1, (rr - rim) / 40)), zc = cone + tc * (12 * fbm(x, y, 95, seed + 7, 4)) - W.chasmAdd(CP, x, y);
        h[c] = Math.min(zi, zi * (1 - tc) + Math.min(zi, zc) * tc); mask[c] = tc * (zi < -40 ? 1 : 0); continue; }
      const ex = Math.max(-half + 1, Math.min(half - 1, x)), ey = Math.max(-half + 1, Math.min(half - 1, y)), d = Math.hypot(x - ex, y - ey), z0 = isl(ex, ey);
      const t = Math.min(1, d / 120);
      // old lava: broad lobes, ridged flows and blocky rubble, growing in from the island edge
      const th = Math.atan2(y, x), lobe = 0.75 + 0.5 * (0.5 + 0.5 * fbm(Math.cos(th) * 300, Math.sin(th) * 300, 160, seed + 21, 3));   // rift-zone lobes: some bearings fall away gentler
      const zi = Math.max(floor, z0 - slope * lobe * d), tc = Math.max(0, Math.min(1, (rr - rim) / 40)), zc = cone + tc * (12 * fbm(x, y, 95, seed + 7, 4)) - W.chasmAdd(CP, x, y);
      const zb = Math.min(zi, zi * (1 - tc) + Math.min(zi, zc) * tc);   // the same blend as inside the square, so the square's edge leaves no seam
      const extra = t * (26 * fbm(x, y, 280, seed, 5) + 3 * fbm(x, y, 22, seed + 13, 3));   // broad lava lobes grow in away from the square
      h[c] = Math.max(floor - 30, zb + extra); mask[c] = 1;
    }
    return { grid: { nx: n, ny: n, cell: cs, x0, y0: x0, h }, mask };
  }
  return { build };
})();
if (typeof module !== "undefined") module.exports = Flank;
