// Place rock (level design R18, 12 Dec 2026): joins a ported Unreal-era place builder's 3-D rock field (the Arch, later Pillars,
// Pinnacle...) to World Maker's drawn ground the SAME way as the Wall (lib/rock_wall.js): the builder's own changed columns keep its
// field; round them, the rock rides `ride` m over the drawn ground for `margin` m, then dives under it (no z-fight, no seam), and the
// island grid is recessed under the footprint (rock_wall.recess, so the passage under a bridge opens in the live ground and collider).
// The builders' old seam (patch border snapped/tucked on the old engine ground bake) is not used: this replaces it.
// wrap(res, gz, o) -> r with { S, grid {nx, ny, nz, cs, x0, y0, z0}, dOut, opts {margin, keep}, changed } for rock_wall.mesh/recess/seam.
'use strict';
const DEF = { margin: 7, keep: 4, ride: 0.35, dive: 2.0, tol: 0.25 };
function wrap(res, gz, o) {
  o = Object.assign({}, DEF, o || {});
  // the builder's box can end where its rock still meets the ground (the Arch's z0 -40 on a fore reef falling past it; its front
  // reaching the box side): pad the box by margin + 2 m sideways (plain ground columns) and with solid rock layers under it down
  // to 3 m below the lowest ground, so the margin and the dive always close inside the box (no open mesh edge at its sides)
  const b = res.grid, cs = b.cs, bx0 = b.xa != null ? b.xa : b.x0, by0 = b.ya != null ? b.ya : b.y0, P = Math.ceil((o.margin + 2) / cs);
  const nx = b.nx + 2 * P, ny = b.ny + 2 * P, NXY = nx * ny, x0 = bx0 - P * cs, y0 = by0 - P * cs, X = i => x0 + (i + 0.5) * cs, Y = j => y0 + (j + 0.5) * cs;
  const G = new Float32Array(NXY); let gmin = Infinity;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; G[c] = gz(X(i), Y(j)); gmin = Math.min(gmin, G[c]); }
  const pad = Math.max(0, Math.ceil((b.z0 - (gmin - 3)) / cs)), nz = b.nz + pad, z0 = b.z0 - pad * cs, Z = k => z0 + (k + 0.5) * cs;
  const F = new Float32Array(NXY * nz), bNXY = b.nx * b.ny;
  for (let k = 0; k < nz; k++) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, bi = i - P, bj = j - P, bk = k - pad;
    F[k * NXY + c] = (bi >= 0 && bj >= 0 && bi < b.nx && bj < b.ny) ? (bk < 0 ? 1 : res.field[bk * bNXY + bj * b.nx + bi]) : Math.max(0, Math.min(1, G[c] - Z(k) + 0.5)); }
  const S = new Float32Array(F.length);
  // 1. changed columns: the builder's field differs from a plain ground fill somewhere in the column
  const ch = new Uint8Array(NXY);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i;
    for (let k = 0; k < nz; k++) { const fill = Math.max(0, Math.min(1, G[c] - Z(k) + 0.5)); if (Math.abs(F[k * NXY + c] - fill) > o.tol) { ch[c] = 1; break; } } }
  // 2. distance out of the changed footprint (chamfer, m)
  const d = new Float32Array(NXY).fill(1e9); for (let c = 0; c < NXY; c++) if (ch[c]) d[c] = 0;
  const a1 = cs, a2 = cs * Math.SQRT2;
  for (let pass = 0; pass < 2; pass++) {
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; let v = d[c];
      if (i > 0) v = Math.min(v, d[c - 1] + a1); if (j > 0) v = Math.min(v, d[c - nx] + a1); if (i > 0 && j > 0) v = Math.min(v, d[c - nx - 1] + a2); if (i < nx - 1 && j > 0) v = Math.min(v, d[c - nx + 1] + a2); d[c] = v; }
    for (let j = ny - 1; j >= 0; j--) for (let i = nx - 1; i >= 0; i--) { const c = j * nx + i; let v = d[c];
      if (i < nx - 1) v = Math.min(v, d[c + 1] + a1); if (j < ny - 1) v = Math.min(v, d[c + nx] + a1); if (i < nx - 1 && j < ny - 1) v = Math.min(v, d[c + nx + 1] + a2); if (i > 0 && j < ny - 1) v = Math.min(v, d[c + nx - 1] + a2); d[c] = v; } }
  // 3. the join: changed columns keep the builder's field; the margin rides over the column's highest ground; past it the rock dives
  const h = cs / 2;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i;
    if (ch[c]) { for (let k = 0; k < nz; k++) S[k * NXY + c] = F[k * NXY + c]; continue; }
    const x = X(i), y = Y(j), Gt = Math.max(G[c], gz(x - h, y - h), gz(x + h, y - h), gz(x - h, y + h), gz(x + h, y + h));
    const T = d[c] <= o.margin ? Gt + o.ride : (d[c] <= o.margin + 1 ? Gt + o.ride - o.dive * (d[c] - o.margin) : -1e9);
    for (let k = 0; k < nz; k++) S[k * NXY + c] = Math.max(0, Math.min(1, T - Z(k) + 0.5)); }
  return { S, G, grid: { nx, ny, nz, cs, x0, y0, z0 }, dOut: d, opts: o, changed: ch.reduce((a, v) => a + v, 0) };
}
module.exports = { wrap, DEF };
