// World Maker lib: world_height.js (11 Dec 2026, level design thread, round 4).
// JS port of the game's ONE height function, engine/godot/core/world/world_height.gd (WorldHeight 0.1.2): the island grid
// inside its square, handed over to the flank across the last BLEND_M, the fall to the abyss past the flank, and the 2 x 2
// box-mean levels each mesh step samples (CDLOD mips). Anything World Maker grows on top of the ground (S3 rock) must grow
// from what the engine DRAWS, not from the raw 1 m grid: at the Wall the drawn ground is a third flank and 2 m means.
// Frames: island frame x east, z south (row = +z), as WorldHeight.height(x, z). y north = -z.
'use strict';
const fs = require('fs');
const BLEND_M = 80.0, ABYSS_M = -1200.0, FALL_M = 700.0;

function readGrid(file, g) {
  const b = fs.readFileSync(file), n = g.nx * g.nz, h = new Float32Array(n);
  if (b.length !== n * 2) throw new Error('world_height: ' + file + ' has ' + b.length + ' bytes, want ' + n * 2);
  for (let i = 0; i < n; i++) h[i] = b.readInt16LE(2 * i) * g.scale;
  return { nx: g.nx, nz: g.nz, cell: g.cell, x0: g.x0, z0: g.z0, h };
}
function halve(g) {
  const nx = g.nx >> 1, nz = g.nz >> 1, ox = g.nx, h = g.h, o = new Float32Array(nx * nz);
  for (let j = 0; j < nz; j++) { const r0 = 2 * j * ox, r1 = r0 + ox;
    for (let i = 0; i < nx; i++) o[j * nx + i] = 0.25 * (h[r0 + 2 * i] + h[r0 + 2 * i + 1] + h[r1 + 2 * i] + h[r1 + 2 * i + 1]); }
  // Godot keeps PackedFloat32Array: round each mean to f32 the same way
  return { nx, nz, cell: g.cell * 2, x0: g.x0 + g.cell * 0.5, z0: g.z0 + g.cell * 0.5, h: o };
}
function sample(g, x, z) {
  const fx = Math.min(Math.max((x - g.x0) / g.cell, 0), g.nx - 1.001), fz = Math.min(Math.max((z - g.z0) / g.cell, 0), g.nz - 1.001);
  const i = fx | 0, j = fz | 0, tx = fx - i, tz = fz - j, h = g.h, nx = g.nx;
  const a = h[j * nx + i] + (h[j * nx + i + 1] - h[j * nx + i]) * tx, b = h[(j + 1) * nx + i] + (h[(j + 1) * nx + i + 1] - h[(j + 1) * nx + i]) * tx;
  return a + (b - a) * tz;
}
const smooth = (a, b, x) => { const t = Math.min(Math.max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t); };

// island, flank: {nx, nz, cell, x0, z0, h: Float32Array}
function make(island, flank) {
  const lod = {}; let lv = [island, flank], st = 1;
  while (st < 32) { st *= 2; lv = [lv[0].cell < st ? halve(lv[0]) : lv[0], lv[1].cell < st ? halve(lv[1]) : lv[1]]; lod[st] = lv; }
  const il = [island.x0, island.z0], ih = [il[0] + (island.nx - 1) * island.cell, il[1] + (island.nz - 1) * island.cell];
  const fl = [flank.x0, flank.z0], fh = [fl[0] + (flank.nx - 1) * flank.cell, fl[1] + (flank.nz - 1) * flank.cell];
  function flankH(x, z, f) {
    const fx = Math.min(Math.max(x, fl[0]), fh[0]), fz = Math.min(Math.max(z, fl[1]), fh[1]), e = sample(f, fx, fz), d = Math.hypot(x - fx, z - fz);
    if (d <= 0) return e; const t = Math.min(Math.max(d / FALL_M, 0), 1); return e + (Math.min(ABYSS_M, e) - e) * t * (2 - t);
  }
  // height at island (x, z); step >= 2: the level that mesh step samples (the live tier draws step 2)
  function height(x, z, step) {
    const g = step >= 2 ? lod[step | 0] : [island, flank];
    const din = Math.min(Math.min(x - il[0], ih[0] - x), Math.min(z - il[1], ih[1] - z));
    if (din <= 0) return flankH(x, z, g[1]);
    const w = smooth(0, BLEND_M, din);
    if (w >= 1) return sample(g[0], x, z);
    const f = sample(g[1], x, z); return f + (sample(g[0], x, z) - f) * w;
  }
  // the island grid's weight in the blend at (x, z) (1 inside, 0 at the square's edge)
  function islandWeight(x, z) { const din = Math.min(Math.min(x - il[0], ih[0] - x), Math.min(z - il[1], ih[1] - z)); return din <= 0 ? 0 : smooth(0, BLEND_M, din); }
  // what the live tier DRAWS between its 2 m vertices: the mesh is linear per triangle, so sample the four vertex heights of
  // the step's quad at Godot-aligned positions (gx0, gz0 = island coordinates of a vertex of that lattice) and interpolate
  function drawn(x, z, step, ox, oz) {
    step = step || 2; ox = ox || 0; oz = oz || 0;
    const u = (x - ox) / step, v = (z - oz) / step, i = Math.floor(u), j = Math.floor(v), tx = u - i, tz = v - j;
    const X0 = ox + i * step, Z0 = oz + j * step, a = height(X0, Z0, step), b = height(X0 + step, Z0, step), c = height(X0, Z0 + step, step), d = height(X0 + step, Z0 + step, step);
    // terrain_mesher.gd indices(): each quad splits on the a1-b0 diagonal: (a0, a1, b0) and (a1, b1, b0)
    return tx + tz <= 1 ? a + (b - a) * tx + (c - a) * tz : d + (c - d) * (1 - tx) + (b - d) * (1 - tz);
  }
  // live lattice: Godot vertices sit on multiples of the step from -EXTENT; godot = island + (-75, -100), so island x of a
  // vertex = 1 mod 2, z = 0 mod 2 (LIVE_OX/OZ) for the 2 m step
  return { height, drawn, islandWeight, lod, island, flank, LIVE_OX: 1, LIVE_OZ: 0 };
}

// load from a World Maker / height-grid/1 descriptor directory
function loadDir(dir) {
  const meta = JSON.parse(fs.readFileSync(dir + '/island.json', 'utf8'));
  const [gi, gf] = meta.grids;
  return make(readGrid(dir + '/' + gi.file, gi), readGrid(dir + '/' + gf.file, gf));
}
module.exports = { make, loadDir, readGrid, sample, halve, BLEND_M };
