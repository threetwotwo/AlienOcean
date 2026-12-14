// Ported unchanged from the Unreal-era Rock thread (archive/ue_era/world.tar.gz world/rock/pillars/pillars.js, v2 per-column profile), level design R20, 12 Dec 2026: only the require paths and the layout file name changed.
// Drowned Pillars (Rock thread, v1 9 Nov 2026): survivors of a cave chamber whose roof fell in (Caves plan_B room "pillars").
// Columns are speleothem-and-limestone posts: flared foot, waist, flared top, vertical drip flutes, subtle lean (<= 4 deg, Gary: skew subtle),
// a stub of the old roof bed on the tallest two, one snapped stump. Layout = layout_v1.json (shared with Caves, footprints cut from their floor).
// Pillars.grow(opts) -> { mesh, list, grid, field, at, stats }
const I = require("../heads/islets.js"), { fbm3, sm, hash3 } = I, { colourMesh } = require("./colour.js"), fs = require("fs");
const DEF = { cs: 0.25, layout: __dirname + "/pillars_layout_v1.json", leanMax: 4, flutes: 0.22, lobes: 0.1, dome: 0.5, smooth: 1, colour: 1, seed: 71, sink: 1.5, vary: 1 };
function grow(o) { o = Object.assign({}, DEF, o || {}); const t0 = Date.now(), L = JSON.parse(fs.readFileSync(o.layout)), cs = o.cs;
  const P = L.pillars.map((p, k) => { const h = (a) => (hash3(k, a, 3, o.seed) + 1) / 2, an = 2 * Math.PI * h(1), le = Math.tan(o.leanMax * Math.PI / 180) * (0.4 + 0.6 * h(2));
    return Object.assign({}, p, { sw: 0.5 + o.vary * 0.18 * (h(5) * 2 - 1), wk: 1 + o.vary * (h(6) * 0.7 - 0.25), ff: 0.4 * (1 + o.vary * (h(7) - 0.5)), tf: 0.35 * (1 + o.vary * (h(8) - 0.5)), zb: p.foot_z - o.sink, lx: Math.cos(an) * le, ly: Math.sin(an) * le, nf: 7 + Math.floor(h(3) * 5), ph: 6.28 * h(4), sd: k }); });
  let xa = 1e9, xb = -1e9, ya = 1e9, yb = -1e9; for (const p of P) { const R = Math.max(p.foot_d, p.top_d) / 2 + 2 + (p.roof_stub ? p.roof_stub.len + 1 : 0); xa = Math.min(xa, p.x - R); xb = Math.max(xb, p.x + R); ya = Math.min(ya, p.y - R); yb = Math.max(yb, p.y + R); }
  const z0 = Math.min(...P.map(p => p.zb)) - 0.5, zt = 0, nx = Math.ceil((xb - xa) / cs), ny = Math.ceil((yb - ya) / cs), nz = Math.ceil((zt - z0) / cs), NXY = nx * ny, S = new Float32Array(NXY * nz);
  const X = i => xa + (i + 0.5) * cs, Y = j => ya + (j + 0.5) * cs, Z = k => z0 + (k + 0.5) * cs;
  for (const p of P) { const top = p.top_z, H = top - p.foot_z, rw = p.waist_d / 2, rf = p.foot_d / 2, rt = p.top_d / 2, R = Math.max(rf, rt) * 1.3 + 0.5;
    for (let k = 0; k < nz; k++) { const z = Z(k); if (z < p.zb - 0.01 || z > top + 0.6) continue; const s = Math.max(0, Math.min(1, (z - p.foot_z) / H)), cx = p.x + p.lx * (z - p.zb), cy = p.y + p.ly * (z - p.zb);
      const rwk = Math.min(Math.min(rf, rt) * 0.82, rw * p.wk), r0 = rwk + (rf - rwk) * (1 - sm(s / (p.sw * 2 * p.ff / 0.4 * 0.4 + 0.05))) + (rt - rwk) * sm((s - Math.max(p.sw + 0.08, 0.5 + p.tf * 0.4)) / 0.28);   // per-column profile: waist height, waist girth and flare lengths vary   // flared foot -> waist -> flared top
      const i0 = Math.max(0, Math.floor((cx - R - xa) / cs)), i1 = Math.min(nx - 1, Math.ceil((cx + R - xa) / cs)), j0 = Math.max(0, Math.floor((cy - R - ya) / cs)), j1 = Math.min(ny - 1, Math.ceil((cy + R - ya) / cs));
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const px = X(i) - cx, py = Y(j) - cy, d = Math.hypot(px, py), th = Math.atan2(py, px);
        const fl = o.flutes * (0.4 + 0.6 * Math.sin(Math.PI * s)) * Math.cos(p.nf * th + p.ph + 0.6 * fbm3(0, 0, z, 6, o.seed + p.sd, 2));   /* drip flutes: vertical, strongest mid-height */
        const r = r0 * (1 + fl + o.lobes * fbm3(Math.cos(th) * 1.5, Math.sin(th) * 1.5, z * 0.35, 1, o.seed + 10 + p.sd, 2));
        let capZ = top - o.dome * Math.pow(Math.min(1.3, d / Math.max(0.5, rt)), 2) + 0.25 * fbm3(X(i), Y(j), 0, 1.5, o.seed + 20, 2);
        if (p.stump) capZ = top + 0.9 * (px * Math.cos(p.ph) + py * Math.sin(p.ph)) / Math.max(0.5, rt) * 0.5 + 0.45 * fbm3(X(i) * 2, Y(j) * 2, 0, 1, o.seed + 30, 2);   /* snapped: a tilted, jagged break */
        const v = Math.max(0, Math.min(1, 0.5 + (r - d) / (2 * cs))) * Math.max(0, Math.min(1, 0.5 + (capZ - z) / (2 * cs))); const q = k * NXY + j * nx + i; if (v > S[q]) S[q] = v; } }
    if (p.roof_stub) { const st = p.roof_stub, a = st.dir_deg * Math.PI / 180, ux = Math.cos(a), uy = Math.sin(a), w = p.top_d * 0.45, tx = p.x + p.lx * (top - p.zb), ty = p.y + p.ly * (top - p.zb);   // one bed of the old roof
      for (let k = 0; k < nz; k++) { const z = Z(k); if (z > top + 0.3 || z < top - st.thick - 0.6) continue;
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const dx = X(i) - tx, dy = Y(j) - ty, al = dx * ux + dy * uy, ac = -dx * uy + dy * ux; if (al < -rt || al > st.len + rt + 1) continue;
          const len = rt + st.len * (0.75 + 0.35 * fbm3(ac * 0.8, 0, 0, 1, o.seed + 40 + p.sd, 2)), wid = w * (1 - 0.35 * sm((al - rt) / st.len)) + 0.25 * fbm3(al, 0, 0, 1.2, o.seed + 41, 2);   /* broken end, narrowing */
          const bot = top - st.thick + 0.15 * fbm3(X(i), Y(j), 0, 1.5, o.seed + 42, 2) + 0.25 * sm((al - rt) / st.len), tp = top - 0.1 - 0.12 * sm((al - rt) / st.len);
          const v = Math.min(Math.max(0, Math.min(1, 0.5 + (len - al) / (2 * cs))), Math.max(0, Math.min(1, 0.5 + (wid - Math.abs(ac)) / (2 * cs))), Math.max(0, Math.min(1, 0.5 + (z - bot) / (2 * cs))), Math.max(0, Math.min(1, 0.5 + (tp - z) / (2 * cs))));
          const q = k * NXY + j * nx + i; if (v > S[q]) S[q] = v; } } } }
  let F = S; for (let pass = 0; pass < o.smooth; pass++) { const T = F; F = T.slice(); for (let q = NXY; q < F.length - NXY; q++) { const c = q % NXY, i = c % nx, j = (c - i) / nx; if (i < 1 || j < 1 || i >= nx - 1 || j >= ny - 1) continue; F[q] = (4 * T[q] + T[q + 1] + T[q - 1] + T[q + nx] + T[q - nx] + T[q + NXY] + T[q - NXY]) / 10; } }
  for (let c = 0; c < NXY; c++) F[c] = Math.max(F[c], F[c + NXY]);   // keep the sunk feet closed at the bottom
  const G = new Float32Array(NXY).fill(z0 + 0.25);
  const mo = Object.assign({}, I.DEF, { seed: o.seed, notchZ: 99, closeBase: 1, faceNormals: 1, _sty: 1 }), mesh = I.nets(F, nx, ny, nz, cs, xa, ya, z0, G, mo);
  const at = (x, y, z) => { const i = Math.floor((x - xa) / cs), j = Math.floor((y - ya) / cs), k = Math.floor((z - z0) / cs); return i < 0 || j < 0 || k < 0 || i >= nx || j >= ny || k >= nz ? (z < L.chamber.floor_z ? 1 : 0) : F[k * NXY + j * nx + i]; };
  if (o.colour) colourMesh(mesh, at, () => L.chamber.floor_z, { seed: o.seed, bedT: 2.6, floorZ: L.chamber.floor_z, colour: o.colour, depthDim: 1 });
  return { mesh, list: P, grid: { nx, ny, nz, cs, xa, ya, z0 }, field: F, at, layout: L, o, stats: { tris: mesh.idx.length / 3, ms: Date.now() - t0 } }; }
module.exports = { grow, DEF };
if (require.main === module) { const r = grow(JSON.parse(process.argv[2] || "{}")); console.log(JSON.stringify(r.stats), r.grid.nx, r.grid.ny, r.grid.nz); }
