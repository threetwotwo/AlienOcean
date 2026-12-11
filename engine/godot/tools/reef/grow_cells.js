// Reef life 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): grows the reef communities of one AREA of the streamed world
// on the ground the game DRAWS, and splits them into streamed cells. A port, not new growth rules: SurfGrow (project files
// world/reefcomp/surfgrow.js: settlement, stands, growth, crowding, death, cover caps; World Sketch reef composition, 8-12 Nov) runs on
// surface samples taken from the drawn live triangles (tools/reef/reef_skin.gd), then SurfGrow.seat (seat faults r102: the base on
// the skin under its whole foot) and SurfGrow.standoff (L25 standoff 1.24: nothing drawn crosses). Order as World Sketch: grow ->
// seat -> standoff. Layout of an area is authored (its preset: which community, which kinds, cover caps); every colony is grown.
// The substrate record (World Sketch zones + erosion cover, assets/world/island/substrate_1m.rgba, streaming thread 5 Dec) keeps sand
// bare: larvae do not settle where loose cover buries the rock.
// node grow_cells.js <skin.json> <preset name> <out.json>
//   presets: tools/reef/presets.json. Output reef-cells/1: per core cell its colonies [k, x, y, z, nx, ny, nz, r] in SurfGrow's frame.
const fs = require('fs'), path = require('path');
const PF = process.env.PROJECT_FILES || '/mnt/project-files';
const SG = require(PF + '/world/reefcomp/surfgrow.js');
const [skinPath, presetName, outPath] = process.argv.slice(2);
const skin = JSON.parse(fs.readFileSync(skinPath));
const P = JSON.parse(fs.readFileSync(path.join(__dirname, 'presets.json')))[presetName];
if (!P) throw new Error('no preset ' + presetName);
if (process.env.RUN_OVERRIDE) { const ov = JSON.parse(process.env.RUN_OVERRIDE); if (ov.cover_cap) { P.cover_cap = ov.cover_cap; delete ov.cover_cap; } Object.assign(P.run, ov); }     // experiments: {"standoff": 1.17, ...} (the preset file stays the record)
const pos = Float32Array.from(skin.pos), idx = Uint32Array.from(skin.idx), cell = skin.cell, SY = skin.surface_y;
// substrate (island frame 600 x 600 at 1 m, rows +z; godot = island + (-75, -100); SurfGrow y = -godot z)
const SUBP = process.env.SUBSTRATE || path.join(__dirname, '../../assets/world/island/substrate_1m.rgba');
const SUB = fs.existsSync(SUBP) ? fs.readFileSync(SUBP) : null;
function substrate(x, y) {      // SurfGrow x y -> {zone, loose m, hard, shelter}
  if (!SUB) return { zone: -1, loose: 0, hard: 1, shelter: 0 };
  const ix = Math.round(x + 75 + 299.5), iz = Math.round(-y + 100 + 299.5);
  if (ix < 0 || iz < 0 || ix > 599 || iz > 599) return { zone: 5, loose: 0, hard: 1, shelter: 0 };
  const o = (iz * 600 + ix) * 4;
  return { zone: SUB[o], loose: SUB[o + 1] * 2 / 255, hard: SUB[o + 2] / 255, shelter: SUB[o + 3] / 255 };
}
function hash(a, b, c) { let h = 2166136261 ^ a; h = Math.imul(h ^ b, 16777619); h = Math.imul(h ^ c, 16777619); h ^= h >>> 13; h = Math.imul(h, 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; }
// the area: the core cells (growth runs over all of them at once, so cell borders are not seams), in SurfGrow x y
const cores = skin.cores.map(([cx, cz]) => ({ key: cx + ',' + cz, x0: cx * cell, x1: (cx + 1) * cell, y0: -(cz + 1) * cell, y1: -cz * cell }));
const inArea = (x, y) => cores.some(c => x >= c.x0 && x < c.x1 && y >= c.y0 && y < c.y1);
// surface samples: stratified by area over the drawn triangles (SurfGrow wants ~0.5 m apart, area 0.25 m2 each), so a 30 m wall
// gets as many samples per m2 of rock as the crest (a height-field grid would give a steep face almost none)
const DENS = 1 / P.area, pts = [];
const ROCK_FROM = skin.rock_from ?? Infinity, ROCK_UNDER = P.rock_under ?? 0.05;     // reef_skin 0.2.0: triangles from rock_from on are the 3-D rock
for (let t = 0; t < idx.length; t += 3) {
  const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
  const ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], vx = pos[c] - pos[a], vy = pos[c + 1] - pos[a + 1], vz = pos[c + 2] - pos[a + 2];
  let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-9) continue;
  nx /= A2; ny /= A2; nz /= A2;
  if (t / 3 < ROCK_FROM) { if (nz < 0) { nx = -nx; ny = -ny; nz = -nz; } }     // a height field: the face looks up into the water
  else if (nz < ROCK_UNDER) continue;     // World Maker rock (true outward normals): roofs and undersides stay bare (shade; round 4 critique)
  const cx = pos[a] + (ux + vx) / 3, cy = pos[a + 1] + (uy + vy) / 3; if (!inArea(cx, cy)) continue;
  const want = A2 / 2 * DENS, n = Math.floor(want) + (hash(t, 1, 3) < want - Math.floor(want) ? 1 : 0);
  for (let s = 0; s < n; s++) { let r1 = hash(t, s, 5), r2 = hash(t, s, 7); if (r1 + r2 > 1) { r1 = 1 - r1; r2 = 1 - r2; }
    const x = pos[a] + r1 * ux + r2 * vx, y = pos[a + 1] + r1 * uy + r2 * vy, z = pos[a + 2] + r1 * uz + r2 * vz; if (!inArea(x, y)) continue;
    const sb = substrate(x, y), d = -z;
    const zone = nz < P.wall_nz ? 1 : (d < P.top_depth ? 2 : 3);     // 1 wall face, 2 crest and reef top, 3 deep slope and foot
    pts.push([x, y, z, nx, ny, nz, zone, sb.loose, sb.zone, sb.shelter]); } }
const swell = JSON.parse(fs.readFileSync(PF + '/world/sketch/rec500.json')).swell_from_bearing_deg;
// ROUND 5 (11 Dec, World Maker's 3-D Wall: notches, ledges, buttresses): LIGHT FROM THE REAL RELIEF (preset sky {rays, reach}). SurfGrow's
// light was depth x facing only, so a ledge under a notch roof was as lit as an open one. Here each sample's sky view is measured: cosine-
// weighted rays over its outward hemisphere marched through a 0.5 m voxel grid of the drawn skin (rock and ground) out to reach m; light =
// exp(-0.08 d) x (0.1 + 0.9 x sky view) (open flat rock 1, open face ~0.5, as before; shaded under roofs and in the alcove, lit on prows).
// COVER BY LIGHT (preset cover_depth {max, efold}): cover cap per 10 m depth band b = min(max, c0 x exp(-10 b / efold)) (light-limited cover: about
// .6/.3/.15 at 5-20/20-40/40-60 m, critique r4), replacing the wall/crest/deep caps (cover_cap stays the record for older runs).
if (P.sky) { const VS = 0.5, vox = new Set(), vk = (i, j, k) => (i + 4096) + (j + 4096) * 8192 + (k + 512) * 67108864;
  for (let t = 0; t < idx.length; t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
    const L = Math.max(Math.hypot(pos[b] - pos[a], pos[b + 1] - pos[a + 1], pos[b + 2] - pos[a + 2]), Math.hypot(pos[c] - pos[a], pos[c + 1] - pos[a + 1], pos[c + 2] - pos[a + 2])), n = Math.max(1, Math.ceil(L / (VS * 0.5)));
    for (let e = 0; e <= n; e++) for (let f = 0; f <= n - e; f++) { const s1 = e / n, s2 = f / n;
      vox.add(vk(Math.floor((pos[a] + s1 * (pos[b] - pos[a]) + s2 * (pos[c] - pos[a])) / VS), Math.floor((pos[a + 1] + s1 * (pos[b + 1] - pos[a + 1]) + s2 * (pos[c + 1] - pos[a + 1])) / VS), Math.floor((pos[a + 2] + s1 * (pos[b + 2] - pos[a + 2]) + s2 * (pos[c + 2] - pos[a + 2])) / VS))); } }
  const NR = P.sky.rays || 24, REACH = P.sky.reach || 30, dirs = [];
  for (let q = 0; q < NR; q++) { const u = (q + 0.5) / NR, ph = q * 2.399963; const r = Math.sqrt(u); dirs.push([r * Math.cos(ph), r * Math.sin(ph), Math.sqrt(1 - u)]); }     // cosine-weighted about +z (Fibonacci)
  let vsum = 0; for (const p of pts) { const n = [p[3], p[4], p[5]], t1 = Math.abs(n[2]) < 0.9 ? [-n[1], n[0], 0] : [1, 0, 0], tl = Math.hypot(...t1), T = t1.map(v => v / tl), B = [n[1] * T[2] - n[2] * T[1], n[2] * T[0] - n[0] * T[2], n[0] * T[1] - n[1] * T[0]];
    let open = 0; for (const d of dirs) { const w = [d[0] * T[0] + d[1] * B[0] + d[2] * n[0], d[0] * T[1] + d[1] * B[1] + d[2] * n[1], d[0] * T[2] + d[1] * B[2] + d[2] * n[2]];
      let hit = false; for (let s = 1.0; s < REACH && !hit; s += VS) { const z = p[2] + w[2] * s; if (z > 0) break; if (vox.has(vk(Math.floor((p[0] + w[0] * s) / VS), Math.floor((p[1] + w[1] * s) / VS), Math.floor(z / VS)))) hit = true; }
      if (!hit) open += w[2] > 0 ? 1 : 0.35; }     // light comes from above: a ray to the open sea below still carries scattered light
    p.push(open / NR); vsum += open / NR; }
  console.log('REEF_SKY samples', pts.length, 'mean sky view', (vsum / pts.length).toFixed(3)); }
if (P.cover_depth) for (const p of pts) p[6] = Math.max(0, Math.floor(-p[2] / 10));
const coverCapOf = P.cover_depth ? (() => { const c = {}; for (let b = 0; b < 12; b++) c[b] = Math.min(P.cover_depth.max, P.cover_depth.c0 * Math.exp(-b * 10 / P.cover_depth.efold)); return c; })() : P.cover_cap;
const o = Object.assign({}, P.run, { swellFrom: swell, zone: p => p[6], coverCap: coverCapOf,
  light: P.sky ? p => Math.exp(-0.08 * -p[2]) * (0.1 + 0.9 * p[10]) : undefined,
  bare: p => p[2] > -P.bare_above_m || p[7] > P.bare_loose_m });     // sand (loose cover over bare_loose_m) and the surf zone stay bare
const FAULT = process.env.FAULT || '';     // planted fault 'no_standoff': growth may touch and overlap (R2 must catch it)
if (FAULT === 'no_standoff') { o.standoff = 1; o.contact = 0.4; }
const t0 = Date.now(), G = SG.run(pts, o);
let cols = G.cols;
// seat on the drawn skin (whole 3 x 3 neighbourhood, so a colony at an area edge still finds the triangles under its foot)
const S = SG.seat(cols, { pos, idx }, { ds: P.draw_scale, dropUnseated: !!P.drop_unseated });     // round 5: on 3-D rock a base may find no skin or stay clear: drop it (preset drop_unseated)
cols = FAULT === 'no_standoff' ? S.cols : SG.standoff(S.cols, P.run.standoff || 1, [], 0.02, (a, b) => P.run.fuse && a.k === b.k && P.run.fuse[a.k] != null ? P.run.fuse[a.k] : 0);     // same-kind fuse holds after seating too (SurfGrow v fuse-under-standoff)
const out = { format: 'reef-cells/1', preset: presetName, frame: skin.frame, surface_y: SY, cell, swell_from_deg: swell,
  grower: 'world/reefcomp/surfgrow.js run + seat + standoff', samples: pts.length, grow_ms: Date.now() - t0, cover: G.cover, seat: S.report, run: P.run, cover_cap: P.cover_cap,     // the run's own options (round 2's preset J was only in a shell line)
  fields: ['k', 'x', 'y', 'z', 'nx', 'ny', 'nz', 'r'], cells: {} };
for (const c of cores) out.cells[c.key] = [];
for (const c of cols) { const k = cores.find(q => c.x >= q.x0 && c.x < q.x1 && c.y >= q.y0 && c.y < q.y1); if (k) out.cells[k.key].push([c.k, c.x, c.y, c.z, c.nx, c.ny, c.nz, c.r]); }
const cnt = {}; for (const c of cols) cnt[c.k] = (cnt[c.k] || 0) + 1;
out.kinds = cnt; out.total = cols.length;
let niche = 0; for (const c of cols) { const K = SG.S[c.k], d = -c.z; if (d < K[2] - 0.3 || d > K[5] + 0.3) niche++; } out.outside_depth_window = niche;     // R4: no colony outside its kind's depth range (+-0.3 m seat moves)
fs.writeFileSync(outPath, JSON.stringify(out));
console.log('REEF_GROW', presetName, 'outside depth window', niche, 'samples', pts.length, 'cols', cols.length, 'ms', out.grow_ms, 'cover', JSON.stringify(G.cover), JSON.stringify(cnt), 'seat', JSON.stringify(S.report));
