// Copy of the Unreal-era Rock thread common/colour.js (archive world/rock/common), the colour the ported place builders call; the game paints rock from form (TerrainPaint), so this only fills the builders' own col channel.
// Stylised underwater reef-rock colour (design guide section 5), shared by Arch-style patches. colourMesh(mesh, at, gz, o)
// at(x,y,z) -> field value (>= 0.5 rock); o: { seed, bedT, floorZ (passage/sea floor depth below which up-facing = sand, or -1e9), colour (0..1) }
const I = require("../heads/islets.js"), { fbm3, sm } = I;
function colourMesh(mesh, at, gz, o) { const P = mesh.pos, Nn = mesh.nor, Cc = mesh.col, nv = P.length / 3, k = o.colour == null ? 1 : o.colour;
  const dirs = []; for (let a = 0; a < 14; a++) { const u = (a + 0.5) / 14, th = Math.acos(1 - 2 * u), ph = a * 2.39996; dirs.push([Math.sin(th) * Math.cos(ph), Math.sin(th) * Math.sin(ph), Math.cos(th)]); }
  const mix = (a, b, t) => a.map((u, i) => u + (b[i] - u) * t), fz = o.floorZ == null ? -1e9 : o.floorZ;
  for (let v = 0; v < nv; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2], nzv = Nn[3 * v + 2];
    let occ = 0; for (const d of dirs) for (const r of [1.2, 2.6]) occ += Math.max(0, Math.min(1, at(x + d[0] * r, y + d[1] * r, z + d[2] * r))); occ /= dirs.length * 2;
    const bed = Math.floor((z + 0.4 * fbm3(x, y, 0, 8, o.seed + 41, 2)) / o.bedT), band = I.hash3(bed, 0, 0, o.seed + 42), streak = 0.5 + 0.5 * fbm3(x * 0.25, y * 0.25, z * 0.05, 1, o.seed + 43, 2);   /* broad, faint: fine vertical streaks read as render noise underwater */
    let c = mix([182, 158, 134], [150, 128, 116], band * 0.8); c = c.map(u => u * (0.92 + 0.12 * streak));
    const depthDim = o.depthDim ? Math.min(0.35, Math.max(0, (-z - 15) / 150)) : 0;   /* deeper = cooler and darker (light falls off) */
    const crust = sm((z - fz - 2.5) / 1.5) * sm((nzv - 0.25) / 0.5) * sm((0.55 - occ) / 0.2) * (0.55 + 0.45 * sm(fbm3(x, y, z, 2.5, o.seed + 44, 2) + 0.1)) * (1 - 1.8 * depthDim);
    c = mix(c, [204, 118, 138], Math.max(0, 0.6 * crust * k));
    const roof = sm((-nzv - 0.2) / 0.4), cav = sm((occ - 0.52) / 0.18); c = mix(c, [64, 60, 96], Math.min(0.85, 0.55 * roof + 0.6 * cav) * k);
    const floorW = Math.max(Math.max(0, 1 - Math.abs(z - gz(x, y)) / 0.5), sm((fz + 2.5 - z) / 1.2)) * sm((nzv - 0.55) / 0.2); c = mix(c, [190, 180, 156], 0.85 * floorW);
    if (depthDim > 0) c = mix(c, [70, 92, 118], depthDim);
    const m = (c[0] + c[1] + c[2]) / 3; c = c.map(u => m + (u - m) * (1 + 0.25 * k));
    for (let q = 0; q < 3; q++) Cc[3 * v + q] = Math.max(0, Math.min(255, Math.round(c[q]))); } }
module.exports = { colourMesh };
