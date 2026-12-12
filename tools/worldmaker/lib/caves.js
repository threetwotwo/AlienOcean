// Caves (level design R19, 12 Dec 2026): the Caves thread's LOCKED rock set (Gary 12 Nov 10:37Z "Looks good"; build_r16
// standin_v18b, pressed on World Sketch's engine ground v18b = the same Terrain v18 ground the game's atoll uses) ported, not
// rebuilt: the Rift tunnel, the Blue Hole, four skylights and the Drowned Pillars chamber, as 13 x 100 m sheet tiles (one living
// surface: ground + cave walls in one closed-to-water sheet) and 5 mouth solids. Source format caves-rift/5 (gzip + base64 JSON
// per file; contract.json). The game draws them as rock pieces (rock-mesh/2, painted from form by TerrainPaint like the Wall);
// the island grid is pushed under the sheet inside the cells it replaces (the Wall's recess contract), never holed.
"use strict";
const fs = require("fs"), path = require("path"), zlib = require("zlib");

function decodeFile(f) {
  const d = JSON.parse(zlib.gunzipSync(Buffer.from(fs.readFileSync(f, "utf8").trim(), "base64")).toString("utf8"));
  const b64 = (k, T) => { const b = Buffer.from(d[k], "base64"); return new T(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength)); };
  return { name: path.basename(f, ".txt"), pos: b64("pos", Float32Array), nor: b64("nor", Float32Array), idx: b64("idx", Uint32Array), replacesGround: d.replacesGround || [], box: d.box };
}

// every tile and mouth of the set; winding made counter-clockwise seen from the water (normals point rock -> water)
function load(dir) {
  const files = fs.readdirSync(path.join(dir, "tiles")).filter(f => f.endsWith(".txt")).sort().map(f => path.join(dir, "tiles", f))
    .concat(fs.readdirSync(path.join(dir, "mouths")).filter(f => f.endsWith(".txt")).sort().map(f => path.join(dir, "mouths", f)));
  const ho = JSON.parse(fs.readFileSync(path.join(dir, "handover_erosion.json"), "utf8"));
  const meshes = files.map(decodeFile);
  for (const m of meshes) { let agree = 0, n = 0; const P = m.pos, N = m.nor, I = m.idx;
    for (let t = 0; t < I.length; t += 3 * 7) { const a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2];
      const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2];
      const fx = uy * wz - uz * wy, fy = uz * wx - ux * wz, fz = ux * wy - uy * wx; const s = fx * (N[a] + N[b] + N[c]) + fy * (N[a + 1] + N[b + 1] + N[c + 1]) + fz * (N[a + 2] + N[b + 2] + N[c + 2]);
      if (s > 0) agree++; n++; }
    m.flipped = agree < n / 2; m.agree = agree / n;
    if (m.flipped) for (let t = 0; t < I.length; t += 3) { const s = I[t + 1]; I[t + 1] = I[t + 2]; I[t + 2] = s; } }
  return { meshes, handover: ho, cells: ho.replacesGround, roofLock: ho.roofLock, openings: ho.openings };
}

// lowest sheet point near each island grid sample (1 m samples at x = c - 299.5, y = 299.5 - r): a 1 m bucket min, spread r m
function sheetMin(meshes, spread) {
  const N = 600, lo = new Float32Array(N * N).fill(1e9), hi = new Float32Array(N * N).fill(-1e9);
  for (const m of meshes) { const P = m.pos; for (let v = 0; v < P.length; v += 3) { const c = Math.round(P[v] + 299.5), r = Math.round(299.5 - P[v + 1]); if (c < 0 || r < 0 || c >= N || r >= N) continue; const k = r * N + c; if (P[v + 2] < lo[k]) lo[k] = P[v + 2]; if (P[v + 2] > hi[k]) hi[k] = P[v + 2]; } }
  if (!spread) return { lo, hi };
  const out = new Float32Array(N * N).fill(1e9), s = Math.ceil(spread);
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) { let m = 1e9; for (let dr = -s; dr <= s; dr++) for (let dc = -s; dc <= s; dc++) { const rr = r + dr, cc = c + dc; if (rr < 0 || cc < 0 || rr >= N || cc >= N || dr * dr + dc * dc > spread * spread) continue; const q = lo[rr * N + cc]; if (q < m) m = q; } out[r * N + c] = m; }
  return { lo: out, hi };
}

// which island grid samples lie inside the replaced 2 m cells ([x0, y0] lower-left corners), and their distance (m) to the
// nearest sample outside them (chamfer, 1 m steps)
function cellMask(cells) {
  const N = 600, inside = new Uint8Array(N * N);
  for (const [x0, y0] of cells) for (let dx = 0.5; dx < 2; dx += 1) for (let dy = 0.5; dy < 2; dy += 1) { const c = Math.round(x0 + dx + 299.5), r = Math.round(299.5 - (y0 + dy)); if (c >= 0 && r >= 0 && c < N && r < N) inside[r * N + c] = 1; }
  const d = new Float32Array(N * N); for (let k = 0; k < N * N; k++) d[k] = inside[k] ? 1e9 : 0;
  for (let pass = 0; pass < 2; pass++) for (let it = 0; it < N * N; it++) { const k = pass ? N * N - 1 - it : it, r = Math.floor(k / N), c = k % N; if (!inside[k]) continue;
    const nb = pass ? [[0, 1, 1], [1, 0, 1], [1, 1, 1.414], [1, -1, 1.414]] : [[0, -1, 1], [-1, 0, 1], [-1, -1, 1.414], [-1, 1, 1.414]];
    for (const [dr, dc, w] of nb) { const rr = r + dr, cc = c + dc; if (rr < 0 || cc < 0 || rr >= N || cc >= N) continue; const q = d[rr * N + cc] + w; if (q < d[k]) d[k] = q; } }
  return { inside, dist: d };
}

// the recess: inside the replaced cells the island grid goes under the sheet. Within `edge` m of the cells' boundary it is only
// pressed to `press` m under the sheet's lowest point nearby (the sheet there is the old ground, within a few dm of the game's);
// deeper in, it dives `dive` m per m to `under` m below the lowest sheet point (so no ground shows inside cave rooms).
function surfMin(meshes, island, win, spread) {   // lowest sheet point within win m below the ground (the sheet's surface layer, not the tunnels under it)
  const N = 600, lo = new Float32Array(N * N).fill(1e9), s = Math.ceil(spread);
  for (const m of meshes) { const P = m.pos; for (let v = 0; v < P.length; v += 3) { const c0 = Math.round(P[v] + 299.5), r0 = Math.round(299.5 - P[v + 1]);
    for (let dr = -s; dr <= s; dr++) for (let dc = -s; dc <= s; dc++) { const r = r0 + dr, c = c0 + dc; if (r < 0 || c < 0 || r >= N || c >= N || dr * dr + dc * dc > spread * spread) continue; const k = r * N + c, g = island.readInt16LE(2 * k) / 100;
      if (P[v + 2] >= g - win && P[v + 2] < lo[k]) lo[k] = P[v + 2]; } } }
  return lo;
}
function recess(island, cave, o) {
  // Inside the replaced cells: where the sheet's top is an OPENING (top well under the ground: hole, skylight, chamber) and up to
  // `rim` m round it, the ground goes `under` m below the lowest sheet point nearby, so the live 2 m ground's slope from the rim
  // down to the pit runs inside the rim's rock, never through the hole's water. Elsewhere it is only pressed `press` m under the
  // sheet's surface layer (the sheet there is the old ground, within a few dm of the game's). No dive ramps: a ramp is a plane
  // in the open water of a vertical-walled hole (R19 first render, Pillars chamber).
  o = Object.assign({ spread: 2.5, rim: 2.5, press: 0.1, under: 1.0, win: 1.2, open_m: 2 }, o || {});
  const N = 600, top = sheetMin(cave.meshes, 0).hi, sm = sheetMin(cave.meshes, o.spread), sf = surfMin(cave.meshes, island, o.win, 1.5), mk = cellMask(cave.cells), cells = [];
  const open = new Uint8Array(N * N);
  for (let k = 0; k < N * N; k++) if (mk.inside[k] && top[k] > -1e8 && top[k] < island.readInt16LE(2 * k) / 100 - o.open_m) open[k] = 1;
  const near = new Uint8Array(N * N), R = Math.ceil(o.rim);
  for (let k = 0; k < N * N; k++) { if (!open[k]) continue; const r = Math.floor(k / N), c = k % N;
    for (let dr = -R; dr <= R; dr++) for (let dc = -R; dc <= R; dc++) { const rr = r + dr, cc = c + dc; if (rr >= 0 && cc >= 0 && rr < N && cc < N && dr * dr + dc * dc <= o.rim * o.rim) near[rr * N + cc] = 1; } }
  let worst = 0, opened = 0;
  for (let k = 0; k < N * N; k++) { if (!mk.inside[k] || sm.lo[k] > 1e8) continue; const g = island.readInt16LE(2 * k) / 100;
    const want = near[k] ? sm.lo[k] - o.under : (sf[k] < 1e8 ? sf[k] - o.press : g);
    if (near[k]) opened++;
    if (want < g) { island.writeInt16LE(Math.max(-32768, Math.round(want * 100)), 2 * k); cells.push(k); worst = Math.max(worst, g - want); } }
  return { cells, worst, opened, sheet: sm, mask: mk };
}

// sky per vertex (u8): 255 = nothing of the sheet straight above (from 0.6 m up), else 0: the paint's ledge-top test (rock-mesh/2)
function sky(meshes) {
  const B = new Map(), key = (i, j) => i * 100000 + j;
  meshes.forEach((m, mi) => { const P = m.pos, I = m.idx; for (let t = 0; t < I.length; t += 3) { const a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2];
    const i0 = Math.floor(Math.min(P[a], P[b], P[c])), i1 = Math.floor(Math.max(P[a], P[b], P[c])), j0 = Math.floor(Math.min(P[a + 1], P[b + 1], P[c + 1])), j1 = Math.floor(Math.max(P[a + 1], P[b + 1], P[c + 1]));
    for (let i = i0; i <= i1; i++) for (let j = j0; j <= j1; j++) { const k = key(i, j); let l = B.get(k); if (!l) B.set(k, l = []); l.push(mi, t); } } });
  return meshes.map(m => { const P = m.pos, nv = P.length / 3, out = new Uint8Array(nv).fill(255);
    for (let v = 0; v < nv; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2] + 0.6, l = B.get(key(Math.floor(x), Math.floor(y))) || [];
      for (let q = 0; q < l.length; q += 2) { const M = meshes[l[q]], Q = M.pos, I = M.idx, t = l[q + 1], a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2];
        const d = (Q[b + 1] - Q[c + 1]) * (Q[a] - Q[c]) + (Q[c] - Q[b]) * (Q[a + 1] - Q[c + 1]); if (Math.abs(d) < 1e-12) continue;
        const u = ((Q[b + 1] - Q[c + 1]) * (x - Q[c]) + (Q[c] - Q[b]) * (y - Q[c + 1])) / d, w = ((Q[c + 1] - Q[a + 1]) * (x - Q[c]) + (Q[a] - Q[c]) * (y - Q[c + 1])) / d;
        if (u < 0 || w < 0 || u + w > 1) continue; if (u * Q[a + 2] + w * Q[b + 2] + (1 - u - w) * Q[c + 2] > z) { out[v] = 0; break; } } }
    return out; });
}

// the pieces: lod 0 = the locked mesh decimated to lod0_ratio (1 = as locked), lod 1 = lod1_ratio (far and the collision); 64 m
// tiles, rock-mesh/2 layout ('AORP' pieces with a sky byte per vertex), each piece tagged part "Caves"
function pack(meshes, o) {
  o = Object.assign({ lod0_ratio: 1, lod1_ratio: 0.1, tile: 64 }, o || {});
  const RH = require("./rock_heads.js"), RW = require("./rock_wall.js"), parts = [], pieces = [];
  const asView = m => ({ pos: m.pos, nor: m.nor, col: new Uint8Array(m.pos.length), age: new Uint8Array(m.pos.length / 3), tip: new Uint8Array(m.pos.length / 3), idx: m.idx });
  const levels = [[0, o.lod0_ratio], [1, o.lod1_ratio]].map(([lod, ratio]) => [lod, meshes.map(m => ratio >= 1 ? m : RH.lod1(asView(m), ratio))]);
  for (const [lod, ms] of levels) { const sk = sky(ms);
    ms.forEach((m, mi) => { const withSky = { pos: m.pos, nor: m.nor, idx: m.idx }, S = sk[mi];
      // split keeps vertex order per piece through its map; carry sky by position hash
      const H = new Map(); for (let v = 0; v < m.pos.length / 3; v++) H.set(m.pos[3 * v] + "," + m.pos[3 * v + 1] + "," + m.pos[3 * v + 2], S[v]);
      for (const pc of RW.split(withSky, o.tile)) { const nv = pc.pos.length / 3, nt = pc.idx.length / 3, pad = (4 - nv % 4) % 4, b = Buffer.alloc(20 + nv * 24 + nt * 12 + nv + pad);
        b.writeInt32LE(lod, 0); b.writeInt32LE(pc.tx, 4); b.writeInt32LE(pc.ty, 8); b.writeUInt32LE(nv, 12); b.writeUInt32LE(nt, 16); let q = 20;
        Buffer.from(pc.pos.buffer).copy(b, q); q += nv * 12; Buffer.from(pc.nor.buffer).copy(b, q); q += nv * 12; Buffer.from(pc.idx.buffer).copy(b, q); q += nt * 12;
        for (let v = 0; v < nv; v++) { const s = H.get(pc.pos[3 * v] + "," + pc.pos[3 * v + 1] + "," + pc.pos[3 * v + 2]); b[q + v] = s === undefined ? 255 : s; }
        parts.push(b); pieces.push({ lod, tx: pc.tx, ty: pc.ty, tris: nt, part: "Caves", src: m.name }); } }); }
  const head = Buffer.alloc(8); head.write("AORP", 0); head.writeUInt32LE(parts.length, 4);
  return { bytes: Buffer.concat([head, ...parts]), pieces };
}

// tuck: the tile sheets carry ground-level surface past the cells they replace (pressed on v18b; the game's ground there has since
// moved by up to ~1.4 m: Heads moats, Gate pass). Outside the replaced cells the game's ground is the surface, so ground-like sheet
// vertices there (near the ground, facing up) go under it by `below` m: no double surface, no sheet floating over a lowered floor.
function tuck(cave, island, o) {
  o = Object.assign({ below: 0.2, win: 2.5, up: 0.3 }, o || {});
  const N = 600, mk = cellMask(cave.cells), g = (x, y) => { const c = x + 299.5, r = 299.5 - y, i = Math.max(0, Math.min(N - 2, Math.floor(c))), j = Math.max(0, Math.min(N - 2, Math.floor(r))), fx = c - i, fy = r - j, h = k => island.readInt16LE(2 * k) / 100;
    return (h(j * N + i) * (1 - fx) + h(j * N + i + 1) * fx) * (1 - fy) + (h((j + 1) * N + i) * (1 - fx) + h((j + 1) * N + i + 1) * fx) * fy; };
  let moved = 0, worst = 0;
  for (const m of cave.meshes) { if (m.name.startsWith("mouth") || m.name.startsWith("extra_")) continue; const P = m.pos, Nn = m.nor;
    for (let v = 0; v < P.length; v += 3) { const x = P[v], y = P[v + 1]; if (Math.abs(x) > 299 || Math.abs(y) > 299) continue; const k = Math.round(299.5 - y) * N + Math.round(x + 299.5); if (mk.inside[k]) continue;
      const gz = g(x, y), z = P[v + 2]; if (Math.abs(z - gz) > o.win || Nn[v + 2] < o.up) continue; const t = gz - o.below; if (z > t) { worst = Math.max(worst, z - t); P[v + 2] = t; moved++; } } }
  return { moved, worst };
}

// extras: rock the Caves lab drew inside its rooms from other builders (CAVE_EXTRA): the Drowned Pillars (Rock thread, ported
// lib/places/pillars.js). Their feet sink 1.5 m under the chamber floor, so they need no join; they go to pack only.
function extras(list) {
  const out = [];
  for (const e of list || []) { if (e.kind !== "pillars") throw new Error("caves.extras: unknown kind " + e.kind);
    const P = require("./places/pillars.js"), M = require("./places/pillars_checks.js"), r = P.grow(e.opts || {}), m = M.measure(r);
    out.push({ name: "extra_" + e.kind, pos: Float32Array.from(r.mesh.pos), nor: Float32Array.from(r.mesh.nor), idx: Uint32Array.from(r.mesh.idx), measures: { pass: m.pass, top_err_max: m.top_err_max, waist_ratio_max: m.waist_ratio_max, top_flare_min: m.top_flare_min, lean_max: m.lean_max, n: m.n, tris: m.tris } }); }
  return out;
}

module.exports = { extras, tuck, sky, pack, load, decodeFile, sheetMin, surfMin, cellMask, recess };
