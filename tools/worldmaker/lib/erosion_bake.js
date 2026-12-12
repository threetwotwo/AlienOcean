// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// Loader for the erosion bake (alien-ocean/erosion-bake/1). Bare ground only. Pure functions of world position, so the
// engine, the caves thread and the tile baker all read the SAME eroded ground.
//   const B = ErosionBake.load(json)          // json = parsed handover/island_erosion_1m.json
//   B.dz(x, y)    metres to ADD to gen.js height (+up). gz_eroded(x,y) = -D_gen(x,y) + B.dz(x,y)
//   B.loose(x, y) loose cover thickness m (scree, sand, fans) · B.hard(x, y) rock hardness 0..1 · B.flow(x, y) 0..1
//   B.mask(x, y)  1 where erosion worked (outer slope), 0 protected: use loose/hard/flow only where mask > 0
//   B.flank(x, y) eroded height of the sunken volcano outside the island square (null inside it)
//   B.applyToGen(out[, rec, W]) adds dz to a gen.js output in place (out.D -= dz); any cell size; returns out. With rec (and W = gen.js) it also
//     honours rec.keep_feather_m and rec.roof_floor; without them, or without the keys, the result is unchanged.
const ErosionBake = (() => {
  function unpack(b64, T) {
    let bytes;
    if (typeof Buffer !== "undefined") bytes = require("zlib").gunzipSync(Buffer.from(b64, "base64"));
    else throw new Error("browser: pass pre-inflated arrays via load(json, {inflate})");
    return new T(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
  }
  function grid(G, arr, scale) {
    const { x0, y0, cell, nx, ny } = G;
    return (x, y) => {   // bilinear between cell centres; clamps at the edge
      let u = (x - x0) / cell - 0.5, v = (y - y0) / cell - 0.5; if (u < 0) u = 0; if (v < 0) v = 0; if (u > nx - 1) u = nx - 1; if (v > ny - 1) v = ny - 1;
      const i = Math.min(nx - 2, u | 0), j = Math.min(ny - 2, v | 0), fu = u - i, fv = v - j, c = j * nx + i;
      return scale * ((arr[c] * (1 - fu) + arr[c + 1] * fu) * (1 - fv) + (arr[c + nx] * (1 - fu) + arr[c + nx + 1] * fu) * fv);
    };
  }
  function pinDist(R) {   // metres from each cell centre to the nearest cave cell (Z 8), two-pass chamfer; null when there is none
    const n = R.n, cs = R.cell, Z = R.Z; if (!Z) return null; const BIG = 1e9, d = new Float32Array(n * n); let any = false;
    for (let c = 0; c < n * n; c++) { if (Z[c] === 8) { d[c] = 0; any = true; } else d[c] = BIG; } if (!any) return null;
    const a = cs, b = cs * Math.SQRT2;
    for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const c = j * n + i; let v = d[c]; if (i > 0) v = Math.min(v, d[c - 1] + a); if (j > 0) { v = Math.min(v, d[c - n] + a); if (i > 0) v = Math.min(v, d[c - n - 1] + b); if (i < n - 1) v = Math.min(v, d[c - n + 1] + b); } d[c] = v; }
    for (let j = n - 1; j >= 0; j--) for (let i = n - 1; i >= 0; i--) { const c = j * n + i; let v = d[c]; if (i < n - 1) v = Math.min(v, d[c + 1] + a); if (j < n - 1) { v = Math.min(v, d[c + n] + a); if (i < n - 1) v = Math.min(v, d[c + n + 1] + b); if (i > 0) v = Math.min(v, d[c + n - 1] + b); } d[c] = v; }
    return d;
  }
  function load(J, o) {
    o = o || {}; const inf = o.inflate || unpack, I = J.island, F = J.flank;
    const dz = grid(I, inf(I.dz_cm, Int16Array), 0.01), loose = grid(I, inf(I.loose_u8, Uint8Array), 2 / 255), hard = grid(I, inf(I.hard_u8, Uint8Array), 1 / 255), flow = grid(I, inf(I.flow_u8, Uint8Array), 1 / 255), mask = grid(I, inf(I.mask_u8, Uint8Array), 1 / 255);
    const fh = F ? grid(F, inf(F.h_dm, Int16Array), 0.1) : () => null, fm = F ? grid(F, inf(F.mask_u8, Uint8Array), 1 / 255) : () => 0;   // height-map bakes have no flank
    const rug = I.rug_u8 ? grid(I, inf(I.rug_u8, Uint8Array), 1 / 255) : null, shelter = I.shelter_u8 ? grid(I, inf(I.shelter_u8, Uint8Array), 1 / 255) : null;   // bake 4+: whole grid, crest included
    const ix1 = I.x0 + I.nx * I.cell, iy1 = I.y0 + I.ny * I.cell, inside = (x, y) => x >= I.x0 && x < ix1 && y >= I.y0 && y < iy1;
    const B = {
      format: J.format, stats: J.stats,
      dz: (x, y) => inside(x, y) ? dz(x, y) : 0, loose: (x, y) => inside(x, y) ? loose(x, y) : 0, hard: (x, y) => inside(x, y) ? hard(x, y) : 0.5, flow: (x, y) => inside(x, y) ? flow(x, y) : 0, mask: (x, y) => inside(x, y) ? mask(x, y) : 0,
      rug: (x, y) => rug && inside(x, y) ? rug(x, y) : 0, shelter: (x, y) => shelter && inside(x, y) ? shelter(x, y) : 0,   // rugosity 0..1 (relief at 2 m and 8 m), shelter 0 facing the swell .. 1 in the lee of a spur or down a groove
      flank: (x, y) => inside(x, y) ? null : fh(x, y), flankMask: fm,
      // applyToGen(out, rec, W): rec and W (gen.js) are optional and change nothing when left out or when the record has no key (the ground of record).
      //   rec.keep_feather_m (2.5 on stand-ins from v17): keep rises from 0 at a cave cell (Z 8) to 1 over that many metres outside it, on the curve the locks
      //     use, so the dz no longer stands as a step round every cave patch (root fix 4, same rule as island/standin/tiles/ero/apply.js pinDist).
      //   rec.roof_floor: the height ends with W.applyRoofFloor(out, rec), after the dz (root fix 3; replaces dunes/roof_guard.py).
      applyToGen(out, rec, W) { const n = out.n, cs = out.cell, fe = rec && rec.keep_feather_m > 0 ? rec.keep_feather_m : 0, PD = fe > 0 ? pinDist(out, fe) : null;
        for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const c = j * n + i; let keep = out.Z && out.Z[c] === 8 ? 0 : out.lock ? 1 - Math.min(1, out.lock[c]) : 1; if (keep <= 0) continue;
          if (PD && PD[c] < fe + cs) { const t = Math.max(0, Math.min(1, (PD[c] - cs * 0.5) / fe)); keep *= t * t * (3 - 2 * t); if (keep <= 0) continue; }
          out.D[c] -= keep * B.dz(out.x0 + (i + 0.5) * cs, out.x0 + (j + 0.5) * cs); }
        if (rec && rec.roof_floor && W && W.applyRoofFloor) out.roofLift = W.applyRoofFloor(out, rec);
        return out; },   // pins and gen.js locks stay exactly as drawn at any cell size
      // groundOf(W, rec, cell): the ground with the bake on it, roof floor LAST. gen.js generate() applies rec.roof_floor itself as its last step; with a bake
      //   after it that is too early: the dz was measured against the unfloored generator, so floored generator + dz stands too high by the first lift (up to 2 m
      //   over the v18 roofs). So generate without the key, add the dz, then the floor once (12 Nov 2026, root fix 3 follow-up).
      //   The floor is exact only on its own 0.5 m lattice; on a coarser grid beside a steep cave wall it reads up to 1.5 m above the ground (v18 at 1 m), and an
      //   upsample of that grid would carry the lift into the lattice. floorHere = false leaves the floor to the caller, who holds it on the lattice (ground_f32.js).
      groundOf(W, rec, cell, floorHere) { const nk = rec && rec.roof_floor ? Object.assign({}, rec, { roof_floor: undefined }) : rec;   // nk: for applyToGen only
        return B.applyToGen(W.generate(rec, cell, { roofFloor: false }), floorHere === false ? nk : rec, W); }   // gen.js option (World Sketch 11:51Z): no floor inside generate
    };
    return B;
  }
  return { load };
})();
if (typeof module !== "undefined") module.exports = ErosionBake;
