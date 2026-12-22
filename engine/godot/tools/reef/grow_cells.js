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
// REGION SETTLEMENT (env REGION_DENS "x,y,r,mult;..." in the LAYOUT frame, Reef life r7h ask "dress the bald key-left head to 30-40 %"): a named
// region's rock gets mult x the settlement samples (more larvae land where the current wraps a head), so its cover is not sample-starved.
// One region per round (region locks): the composer takes only that circle from this grow.
const RD = (process.env.REGION_DENS || '').split(';').filter(Boolean).map(s => s.split(',').map(Number)), LY = 0.92806851863861;
const toLay = (x, y) => { const gx = x - 24, gz = -y - 20, c = Math.cos(-LY), s = Math.sin(-LY); return [c * gx + s * gz, -(-s * gx + c * gz)]; };
const densAt = (x, y) => { if (!RD.length) return 1; const q = toLay(x, y); for (const r of RD) if (Math.hypot(q[0] - r[0], q[1] - r[1]) < r[2]) return r[3]; return 1; };
const KEEP = skin.keep_free || [];
const ROCK_FROM = skin.rock_from ?? Infinity, ROCK_UNDER = P.rock_under ?? 0.05;     // reef_skin 0.2.0: triangles from rock_from on are the 3-D rock
for (let t = 0; t < idx.length; t += 3) {
  const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
  const ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], vx = pos[c] - pos[a], vy = pos[c + 1] - pos[a + 1], vz = pos[c + 2] - pos[a + 2];
  let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-9) continue;
  nx /= A2; ny /= A2; nz /= A2;
  if (t / 3 < ROCK_FROM) { if (nz < 0) { nx = -nx; ny = -ny; nz = -nz; } }     // a height field: the face looks up into the water
  else if (nz < ROCK_UNDER) continue;     // World Maker rock (true outward normals): roofs and undersides stay bare (shade; round 4 critique)
  const cx = pos[a] + (ux + vx) / 3, cy = pos[a + 1] + (uy + vy) / 3; if (!inArea(cx, cy)) continue;
  const want = A2 / 2 * DENS * (t / 3 >= ROCK_FROM ? densAt(pos[a], pos[a + 1]) : 1), n = Math.floor(want) + (hash(t, 1, 3) < want - Math.floor(want) ? 1 : 0);
  for (let s = 0; s < n; s++) { let r1 = hash(t, s, 5), r2 = hash(t, s, 7); if (r1 + r2 > 1) { r1 = 1 - r1; r2 = 1 - r2; }
    const x = pos[a] + r1 * ux + r2 * vx, y = pos[a + 1] + r1 * uy + r2 * vy, z = pos[a + 2] + r1 * uz + r2 * vz; if (!inArea(x, y)) continue;
    if (KEEP.length && KEEP.some(k => (x - k[0]) ** 2 + (y - k[1]) ** 2 + (z - k[2]) ** 2 < (k[3] + 0.3) ** 2)) continue;     // a hand-placed hero colony's spot (skin keep_free; the 0.3 m margin is for GROWN colonies, accents use their own samples)
    const sb = P.substrate === false ? { zone: -1, loose: 0, hard: 1, shelter: 0 } : substrate(x, y), d = -z;
    if (P.ground_loose && t / 3 < ROCK_FROM) sb.loose = 1;     // lagoon v8 (13 Dec): a dress skin's ground is sand (and sand skirts): loose, so SurfGrow leaves it bare (sand kinds = grow_v58 sand rules)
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
// SCOUR (preset scour {sky, nz}, Arch round 2, 12 Dec): a floor (seat nz >= scour.nz) that sees less than scour.sky of the sky has rock over it
// (an arch, a slot, a notch roof); the current squeezed through it scours the floor to sand, so it stays bare (Fable arch critique: domes on the
// sill blocked the slot). Marked as loose cover, the same rule as sand.
if (P.scour && P.sky) { let ns = 0; for (const p of pts) if (p[5] >= (P.scour.nz ?? 0.6) && p[10] < P.scour.sky) { p[7] = Math.max(p[7], (P.bare_loose_m ?? 0.12) + 1); ns++; } console.log('REEF_SCOUR samples', ns); }
// ROUND 6 (12 Dec, Fable critique r5: "independent points thinned by a cap, not neighbours growing outward from footholds"): RELIEF per
// sample (preset relief {R, scale, lo}): convexity c = -mean((q - p) . n) / scale over samples q within R m on the same side (n_q . n_p > 0),
// clamped -1..1: > 0 lips, spur crests, prows (neighbours fall away below the tangent plane), < 0 grooves, hollows, the notch's inner
// corner. Larval supply (SurfGrow o.recruit) = lo + (1 - lo) x smoothstep(0.1, 0.7, c): flow brings larvae to what stands out and sediment
// buries what lies low, so cover clumps on the relief and the outline/agg rules grow the clumps out from those footholds.
const RCELL = 1.0, rkey = (x, y, z) => Math.floor(x / RCELL) + ',' + Math.floor(y / RCELL) + ',' + Math.floor(z / RCELL), rgrid = new Map();
pts.forEach((p, i) => { const k = rkey(p[0], p[1], p[2]); if (!rgrid.has(k)) rgrid.set(k, []); rgrid.get(k).push(i); });
// SIZE BY SEAT (preset seat_fit {bury, hd}, Reef life lagoon v8 13 Dec): a colony grows only as wide as the rock under it is flat. Each sample's fit radius =
// the widest drawn radius (1.0, .75, .5, .35, .25, .15 m) whose rock within it stays inside bury x hd x 2R of its mean plane, rock only (sand laps). The v8 heads
// offered 133 seats for 0.6 m domes while the grow put its medium recruits on curved sides, where the seat shrank them to gravel (0 big / 25 medium of 16 / 239);
// now growth itself stops at the seat's size (p[13] = fit r, SurfGrow o.fitR caps a settler's full size)
if (P.seat_fit && isFinite(ROCK_FROM)) { const SF = P.seat_fit, HG = 0.5, hk = (x, y, z) => Math.floor(x / HG) + ',' + Math.floor(y / HG) + ',' + Math.floor(z / HG), H = new Map();
  for (let t = ROCK_FROM * 3; t < idx.length; t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3, x = (pos[a] + pos[b] + pos[c]) / 3, y = (pos[a + 1] + pos[b + 1] + pos[c + 1]) / 3, z = (pos[a + 2] + pos[b + 2] + pos[c + 2]) / 3;
    const ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], vx = pos[c] - pos[a], vy = pos[c + 1] - pos[a + 1], vz = pos[c + 2] - pos[a + 2];
    const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, q = hk(x, y, z); if (!H.has(q)) H.set(q, []); H.get(q).push([x, y, z, nx, ny, nz]); }
  const RS = [1.0, 0.75, 0.5, 0.35, 0.25, 0.15]; let hist = {};
  for (const p of pts) { let fit = 0.1; const near = []; const K = Math.ceil(RS[0] / HG);
    for (let a = -K; a <= K; a++) for (let b = -K; b <= K; b++) for (let e = -K; e <= K; e++) for (const r of H.get(hk(p[0] + a * HG, p[1] + b * HG, p[2] + e * HG)) || []) { const d2 = (r[0] - p[0]) ** 2 + (r[1] - p[1]) ** 2 + (r[2] - p[2]) ** 2; if (d2 <= 1) near.push([r, d2]); }
    for (const R of RS) { let mx = 0, my = 0, mz = 0, ax = 0, ay = 0, az = 0, m = 0; for (const [r, d2] of near) if (d2 <= R * R) { mx += r[0]; my += r[1]; mz += r[2]; ax += r[3]; ay += r[4]; az += r[5]; m++; }
      if (m < 6) continue; const al = Math.hypot(ax, ay, az) || 1; ax /= al; ay /= al; az /= al; if (ax * p[3] + ay * p[4] + az * p[5] < 0.5) continue; mx /= m; my /= m; mz /= m;
      let lo = 1e9, hi = -1e9; for (const [r, d2] of near) if (d2 <= R * R) { const h = (r[0] - mx) * ax + (r[1] - my) * ay + (r[2] - mz) * az; if (h < lo) lo = h; if (h > hi) hi = h; }
      if (hi - lo <= SF.bury * SF.hd * 2 * R + 0.01) { fit = R; break; } }
    p[13] = fit / P.draw_scale; hist[fit] = (hist[fit] || 0) + 1; }
  console.log('REEF_SEATFIT ' + JSON.stringify(hist)); }
const RP = P.relief || null;
if (RP) { const R = RP.R || 1.5, Rc = Math.ceil(R / RCELL);
  for (const p of pts) { let h = 0, n = 0;
    for (let a = -Rc; a <= Rc; a++) for (let b = -Rc; b <= Rc; b++) for (let e = -Rc; e <= Rc; e++) for (const j of rgrid.get(rkey(p[0] + a * RCELL, p[1] + b * RCELL, p[2] + e * RCELL)) || []) { const q = pts[j];
      const dx = q[0] - p[0], dy = q[1] - p[1], dz = q[2] - p[2]; if (dx * dx + dy * dy + dz * dz > R * R || q[3] * p[3] + q[4] * p[4] + q[5] * p[5] < 0) continue; h += dx * p[3] + dy * p[4] + dz * p[5]; n++; }
    while (p.length < 11) p.push(1); p[11] = n ? Math.max(-1, Math.min(1, -(h / n) / (RP.scale || 0.25))) : 0; } }
// the larval supply is conserved, only spread by the relief (Fable critique r6: lowering it on the face deleted colonies instead of moving
// them to the lips): RNORM scales the supply so its mean over the samples that can hold a colony stays 1
let RNORM = 1;
// ROUND 7 (12 Dec, coherence critique S 3.9: "even scatter, no focal cluster, no size hierarchy"): FOCAL CLUSTERS (preset relief.hot
// {spacing, sigma, base, smooth}). Larvae are not spread evenly: eddies behind prows and lip bulges hold them (retention zones; Wolanski &
// Hamner 1988 topographic eddies), so recruits pile up near a few prominent points and early settlers there grow the biggest. Hot spots =
// local maxima of convexity smoothed over `smooth` m, at least `spacing` m apart, on samples that can hold a colony; supply multiplier =
// base + (1 - base) x exp(-d^2 / 2 sigma^2) to the nearest spot (supply still conserved by RNORM below).
const HOT = RP && RP.hot ? RP.hot : null, hotSpots = [];
if (HOT) { const Rs = HOT.smooth || 4, Rc = Math.ceil(Rs / RCELL), sm = new Float32Array(pts.length);
  pts.forEach((p, i) => { let s2 = 0, n = 0; for (let a = -Rc; a <= Rc; a++) for (let b = -Rc; b <= Rc; b++) for (let e = -Rc; e <= Rc; e++) for (const j of rgrid.get(rkey(p[0] + a * RCELL, p[1] + b * RCELL, p[2] + e * RCELL)) || []) { const q = pts[j]; if ((q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2 + (q[2] - p[2]) ** 2 > Rs * Rs) continue; s2 += q[11]; n++; } sm[i] = n ? s2 / n : 0; });
  const order = pts.map((p, i) => i).filter(i => !(pts[i][2] > -P.bare_above_m || pts[i][7] > P.bare_loose_m) && inArea(pts[i][0], pts[i][1]) && sm[i] > 0 && (!HOT.minFit || (pts[i][13] ?? 0) * P.draw_scale >= HOT.minFit)).sort((a, b) => sm[b] - sm[a]);     // hot.minFit (lagoon v8): a spot's heart must seat a hero that wide (drawn m; needs seat_fit)
  for (const i of order) { const p = pts[i]; if (hotSpots.every(h => (h[0] - p[0]) ** 2 + (h[1] - p[1]) ** 2 + (h[2] - p[2]) ** 2 >= HOT.spacing ** 2)) hotSpots.push([p[0], p[1], p[2], sm[i]]); }
  for (const p of pts) { let d2 = 1e9; for (const h of hotSpots) d2 = Math.min(d2, (h[0] - p[0]) ** 2 + (h[1] - p[1]) ** 2 + (h[2] - p[2]) ** 2); p[12] = HOT.base + (1 - HOT.base) * Math.exp(-d2 / (2 * HOT.sigma * HOT.sigma)); }
  console.log('REEF_HOT spots', hotSpots.length); }
const hotOf = p => HOT ? p[12] : 1;
const smooth = (a, b, t) => { t = Math.max(0, Math.min(1, (t - a) / (b - a))); return t * t * (3 - 2 * t); };
if (P.cover_depth) for (const p of pts) p[6] = Math.max(0, Math.floor(-p[2] / 10));
// round 6: the cover cap is a stand-in for what the light and the ground hold, so it is kept per relief class too (preset relief.cap
// {lip, face, groove} x the band's cap, at most 0.85): sediment keeps grooves nearly bare, flow and light let lips crowd (Done 1983
// spur-and-groove; Sebens 1991). Zone = band x 3 + class (0 face, 1 lip c > 0.3, 2 groove c < -0.3)
const RCAP = P.cover_depth && RP && RP.cap ? RP.cap : null;
// relief.lipQ (round 10): the lip class is the most convex (1 - lipQ) share of the samples (spurs and ribs as a share of the face), not a fixed c > 0.3
const LIP_T = RP && RP.lipQ != null ? (() => { const v = pts.map(p => p[11]).sort((a, b) => a - b); return v[Math.floor(RP.lipQ * (v.length - 1))]; })() : 0.3;
if (RP && RP.lipQ != null) console.log('REEF_RELIEF lip threshold', LIP_T.toFixed(3));
// relief.cap.top (round 10): tops (seat nz >= wall_nz, not groove) are their own class, so binding the wall's cover to its spurs (low face cap)
// leaves the crest's own cover alone (round 10 first sweep: face .3 took crest cover .36 -> .23)
const NCLS = RCAP && RCAP.top != null ? 4 : 3;
if (RCAP) for (const p of pts) p[6] = p[6] * NCLS + (p[11] < -0.3 ? 2 : NCLS === 4 && p[5] >= P.wall_nz ? 3 : p[11] > LIP_T ? 1 : 0);
// round 7: supply alone never limits (200 years fill every zone to its cap, so the layout came out even, Clark-Evans 1.25). What a
// retention spot changes is how much cover the place holds: recruits keep arriving, the stand fills and overgrows. So zones split by the
// hot field too (spot: p[12] > 0.5), cap x relief.hot.spotCap there and x relief.hot.restCap elsewhere: clusters with bare rest between
const HSPLIT = HOT && HOT.spotCap ? HOT : null;
if (HSPLIT && RCAP) for (const p of pts) p[6] = p[6] * 2 + (p[12] > 0.5 ? 1 : 0);
if (RP && RP.conserve !== false) { let sum = 0, n = 0; for (const p of pts) { if (p[2] > -P.bare_above_m || p[7] > P.bare_loose_m) continue; sum += hotOf(p) * ((RP.lo ?? 0.1) + (1 - (RP.lo ?? 0.1)) * smooth(0.1, 0.7, p[11])); n++; } RNORM = n && sum ? n / sum : 1; console.log('REEF_RELIEF supply scale', RNORM.toFixed(2)); }
const coverCapOf = P.cover_depth ? (() => { const c = {}; for (let b = 0; b < 12; b++) { const v = Math.min(P.cover_depth.max, P.cover_depth.c0 * Math.exp(-b * 10 / P.cover_depth.efold)); if (RCAP) { const cls = [RCAP.face, RCAP.lip, RCAP.groove, RCAP.top]; for (let k = 0; k < NCLS; k++) { const z = b * NCLS + k; if (HSPLIT) { c[z * 2] = Math.min(0.85, v * cls[k] * HSPLIT.restCap); c[z * 2 + 1] = Math.min(0.85, v * cls[k] * HSPLIT.spotCap); } else c[z] = Math.min(0.85, v * cls[k]); } } else c[b] = v; } return c; })() : P.cover_cap;
const o = Object.assign({}, P.run, { swellFrom: swell, fitR: P.seat_fit ? p => p[13] ?? Infinity : undefined, zone: p => p[6], coverCap: coverCapOf,
  light: P.sky ? p => Math.exp(-0.08 * -p[2]) * (0.1 + 0.9 * p[10]) : undefined,
  capBoost: HOT && HOT.hero ? (HOT.heroPow ? p => { const u = Math.max(0, (p[12] - HOT.base) / (1 - HOT.base)), rim = HOT.rim ?? 1; return rim + (HOT.hero - rim) * u ** HOT.heroPow; }     // lagoon v8 clumps: hero only at the heart (u^heroPow), the clump's own members smaller (rim x)
    : p => 1 + (HOT.hero - 1) * Math.max(0, (p[12] - 0.5) / 0.5) ** 2) : undefined,     // round 8: full size x up to relief.hot.hero at a spot's heart
  recruit: RP ? p => RNORM * hotOf(p) * ((RP.lo ?? 0.1) + (1 - (RP.lo ?? 0.1)) * smooth(0.1, 0.7, p[11])) : P.seat_fit && P.seat_fit.recruit ? p => {     // lagoon v8: larvae that settle where a colony can seat wide
      const [a, b, lo] = P.seat_fit.recruit; return (lo ?? 0.05) + (1 - (lo ?? 0.05)) * smooth(a, b, (p[13] ?? 0) * P.draw_scale); } : undefined,
  bare: p => p[2] > -P.bare_above_m || p[7] > P.bare_loose_m });     // sand (loose cover over bare_loose_m) and the surf zone stay bare
const FAULT = process.env.FAULT || '';     // planted fault 'no_standoff': growth may touch and overlap (R2 must catch it)
if (FAULT === 'no_standoff') { o.standoff = 1; o.contact = 0.4; }
if (process.env.DUMP_PTS) fs.writeFileSync(process.env.DUMP_PTS, JSON.stringify(pts.map(p => p.slice(0, 12))));
const t0 = Date.now(), G = P.brood && process.env.BASE_GROW ? { cols: [], cover: {} } : SG.run(pts, o);     // brood into a composed base: no new main run
if (process.env.DUMP_PRE) require("fs").writeFileSync(process.env.DUMP_PRE, JSON.stringify(G.cols));
let cols = G.cols;
// CLUMPS (preset clumps {minFit, spacing, near, rimShrink, sandBand}, Reef life lagoon v8 13 Dec; coherence lead r3 read of v041: "evenly spaced smooth domes
// = pebbles on the wall"; ask: a hero >= 2x the next, 2-3 mediums, smalls within 1.5 hero D, bare between). AUTHORED LAYOUT, GROWN DETAIL: the clump hearts
// are chosen (the widest seats on the most convex rock = rims and tier lips, >= spacing apart), each gets its hero colony of the brief's zone kind (rule 5:
// lit tops table, mid-light shoulders brain, shaded steep faces wall plates, the apron at the sand staghorn, else boulder) as wide as its seat; the grown
// colonies under its spread go, and those within near x its width that would rival it are held to rimShrink x its size (a dominant colony shades and
// overgrows its neighbours: Connell 1978; Baird and Hughes 2000). The satellites themselves stay grown.
if (P.clumps && P.seat_fit) { const CL = P.clumps, ds = P.draw_scale, sandZ = (() => { let z = 1e9; for (const p of pts) if (p[7] >= 1 && p[5] > 0.95) z = Math.min(z, p[2]); return z; })();
  const lightOf = p => P.sky ? Math.exp(-0.08 * -p[2]) * (0.1 + 0.9 * p[10]) : 1, maxOf = k => (SG.S[k] ? (P.run.maxR && P.run.maxR[k] != null ? P.run.maxR[k] : SG.S[k][1]) : 0.5) * (P.run.capMax || 1);
  const cand = pts.map((p, i) => i).filter(i => { const p = pts[i]; return !(p[2] > -P.bare_above_m || p[7] > P.bare_loose_m) && inArea(p[0], p[1]) && (p[13] ?? 0) * ds >= CL.minFit && !(KEEP.length && KEEP.some(k => (p[0] - k[0]) ** 2 + (p[1] - k[1]) ** 2 + (p[2] - k[2]) ** 2 < (k[3] + CL.minFit) ** 2)); })
    .sort((a, b) => ((pts[b][11] ?? 0) + pts[b][13]) - ((pts[a][11] ?? 0) + pts[a][13]));
  const hearts = []; for (const i of cand) { const p = pts[i]; if (hearts.every(h => (h[0] - p[0]) ** 2 + (h[1] - p[1]) ** 2 + (h[2] - p[2]) ** 2 >= CL.spacing ** 2)) hearts.push(p); }
  // APRON THICKET PER HEAD (clumps.apronPerHead, Fable r4: "an apron thicket at each head foot"): every rock patch (8 m) whose foot holds no apron heart
  // yet gets its widest-seat apron sample as one
  if (CL.apronPerHead) { const byPatch = new Map(); for (const i of cand) { const p = pts[i]; if (p[2] >= sandZ + (CL.sandBand ?? 0.6)) continue; const q = Math.floor(p[0] / 8) + ',' + Math.floor(p[1] / 8); if (!byPatch.has(q) || p[13] > byPatch.get(q)[13]) byPatch.set(q, p); }
    for (const p of byPatch.values()) if (!hearts.some(h => h[2] < sandZ + (CL.sandBand ?? 0.6) && Math.hypot(h[0] - p[0], h[1] - p[1]) < 4) && hearts.every(h => (h[0] - p[0]) ** 2 + (h[1] - p[1]) ** 2 + (h[2] - p[2]) ** 2 >= 1)) hearts.push(p); }
  const heroes = [], kc = {};
  for (const p of hearts) { const L = lightOf(p), nz = p[5], apron = p[2] < sandZ + (CL.sandBand ?? 0.6);
    const k = apron ? 'staghorn' : nz > 0.8 && L > 0.7 ? 'table' : nz < 0.35 && L < 0.55 ? 'wall_plates' : nz >= 0.35 && L >= 0.4 ? (CL.shoulder ? CL.shoulder[heroes.length % CL.shoulder.length] : 'brain') : (CL.other ?? 'boulder');     /* clumps.other (r7b: the olive boulder dome at the gate waterline read flat): the hero kind for the rest;  clumps.shoulder: kinds that take turns as shoulder heroes (Fable r6: 0.6-0.8 m sponges on shoulders) */
    if (!P.run.kinds.includes(k)) continue; const r = Math.min(p[13] * (CL.heroFit ?? 0.85), maxOf(k), CL.heroMaxD && CL.heroMaxD[k] ? CL.heroMaxD[k] / (2 * ds) : 1e9); /* heroFit: a margin under the seat fit (the seat judges by the kind's own height) */ heroes.push({ k, x: p[0], y: p[1], z: p[2], nx: p[3], ny: p[4], nz: p[5], r: +r.toFixed(3), hero: 1 }); kc[k] = (kc[k] || 0) + 1; }
  let gone = 0;
  cols = cols.filter(c => { for (const h of heroes) { const d = Math.hypot(c.x - h.x, c.y - h.y, c.z - h.z); if (d < ds * (h.r + 0.5 * c.r)) { gone++; return false; } } return true; });
  cols = heroes.concat(cols);
  console.log('REEF_CLUMPS ' + JSON.stringify({ hearts: hearts.length, heroes: heroes.length, by_kind: kc, removed_under_hero: gone })); }
// ACCENTS (skin accents [x, y, z, kind, n, r], authored: the coherence lead's warm note at the gate): n colonies of kind at the n rock samples nearest the
// spot (within 0.8 m), drawn radius r each; grown colonies under them go. Placed by intent (composition), seated like the rest.
const ACC_USED = [], ACC_FACE = new Set(['crust', 'wall_plates', 'cup_coral', 'sponge']);     /* r7e: two accents took the same samples (doubled staghorns), and an upright kind took a roof sample (whip hanging in loops) */
// accents seat on the rock AT the authored point: their own fine samples (ACC_DENS per m2 of rock within 1.2 m), not the growth samples (one per
// ~0.25 m2; spires stand on seats within ~40 deg of level: r7j, the crown spires landed 0.3-0.75 m from where they were asked and lower). Inside a placed item's bounds radius only with A[7] = 1.
const ACC_DENS = 400, accSamples = A => { const out = []; for (let t = ROCK_FROM * 3; t < idx.length; t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
    const cx = (pos[a] + pos[b] + pos[c]) / 3, cy = (pos[a + 1] + pos[b + 1] + pos[c + 1]) / 3, cz = (pos[a + 2] + pos[b + 2] + pos[c + 2]) / 3; if (Math.hypot(cx - A[0], cy - A[1], cz - A[2]) > 1.3) continue;
    const ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], vx = pos[c] - pos[a], vy = pos[c + 1] - pos[a + 1], vz = pos[c + 2] - pos[a + 2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-12) continue; nx /= A2; ny /= A2; nz /= A2;
    const want = A2 / 2 * ACC_DENS, n = Math.floor(want) + (hash(t, 3, 9) < want - Math.floor(want) ? 1 : 0);
    for (let q = 0; q < n; q++) { let r1 = hash(t, q, 13), r2 = hash(t, q, 17); if (r1 + r2 > 1) { r1 = 1 - r1; r2 = 1 - r2; } const x = pos[a] + r1 * ux + r2 * vx, y = pos[a + 1] + r1 * uy + r2 * vy, z = pos[a + 2] + r1 * uz + r2 * vz;
      if (A[7] !== 1 && KEEP.some(k => (x - k[0]) ** 2 + (y - k[1]) ** 2 + (z - k[2]) ** 2 < k[3] ** 2)) continue; out.push([x, y, z, nx, ny, nz, 0, 0]); } } return out; };
for (const A of skin.accents || []) { const near = accSamples(A).filter(p => !(p[7] >= 1) && p[5] >= (ACC_FACE.has(A[3]) ? 0.05 : A[3] === 'cathedral_spire' ? 0.75 : 0.3) && !ACC_USED.some(q => Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]) < 0.1) && Math.hypot(p[0] - A[0], p[1] - A[1], p[2] - A[2]) < 1.2).sort((a, b) => Math.hypot(a[0] - A[0], a[1] - A[1], a[2] - A[2]) - Math.hypot(b[0] - A[0], b[1] - A[1], b[2] - A[2])).reduce((o, p) => { if (o.length < A[4] && o.every(q => Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]) >= (A[6] ?? 0))) o.push(p); return o; }, []);     /* A[6] = min spacing (m): a clonal thicket of n colonies, not n copies on one spot */
  const add = near.map(p => ({ k: A[3], x: p[0], y: p[1], z: p[2], nx: p[3], ny: p[4], nz: p[5], r: A[5] / P.draw_scale, accent: 1 }));
  for (const p of near) ACC_USED.push(p);
  cols = cols.filter(c => c.accent || !add.some(a => Math.hypot(c.x - a.x, c.y - a.y, c.z - a.z) < P.draw_scale * (a.r + c.r)));     /* an accent never clears an earlier accent (an authored cluster of kinds) */
  if (process.env.ACC_DIAG) console.log("ACC_PRE", A[3], JSON.stringify(add.map(a => [+a.x.toFixed(2), +a.y.toFixed(2), +a.z.toFixed(2), +a.nz.toFixed(2)])));
  cols = add.concat(cols); console.log('REEF_ACCENT ' + JSON.stringify({ kind: A[3], asked: A[4], placed: add.length })); }
// FACE KINDS (preset faces {kind: {cover, agg?, settle?, capLog?, capMax?, years?}}, Reef life lagoon v8 r7a, 13 Dec): tier walls (rock, wall_nz > nz >= rock_under)
// get their own run per kind, zoned per 2 m rock patch: encrusting and plating colonies hold the steep, shaded faces where massive and branching kinds
// cannot settle or are out-competed (Done 1982, coral zonation on reef walls; the main run lets tops win the whole depth band's cover). Seated with the rest.
let FACE_COLS = [];     /* face kinds seat on their own (P.faces_seat): a thin encruster drapes a rim that a rigid head would straddle */
if (P.faces) { const fp = [], FD = P.faces_density ?? 16, FNZ = Math.min(P.rock_under ?? 0.05, ...Object.values(P.faces).map(K => (K.nz || [P.rock_under ?? 0.05])[0]));     /* face samples of their own, FD per m2: the main run's 1 / area is coarser than a 0.3 m crust */
  for (let t = ROCK_FROM * 3; t < idx.length; t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
    const ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], vx = pos[c] - pos[a], vy = pos[c + 1] - pos[a + 1], vz = pos[c + 2] - pos[a + 2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-9) continue; nx /= A2; ny /= A2; nz /= A2;
    if (nz >= P.wall_nz || nz < FNZ) continue;     /* FNZ: the lowest nz any face kind takes (undercut kinds reach roofs) */
    const want = A2 / 2 * FD, n = Math.floor(want) + (hash(t, 2, 3) < want - Math.floor(want) ? 1 : 0);
    for (let s = 0; s < n; s++) { let r1 = hash(t, s, 11), r2 = hash(t, s, 13); if (r1 + r2 > 1) { r1 = 1 - r1; r2 = 1 - r2; }
      const x = pos[a] + r1 * ux + r2 * vx, y = pos[a + 1] + r1 * uy + r2 * vy, z = pos[a + 2] + r1 * uz + r2 * vz;
      if (!inArea(x, y) || z > -P.bare_above_m || (KEEP.length && KEEP.some(k => (x - k[0]) ** 2 + (y - k[1]) ** 2 + (z - k[2]) ** 2 < (k[3] * (P.faces_keep ?? 0.7)) ** 2))) continue;     /* an encruster grows up to a placed colony's base: keep x faces_keep */
      fp.push([x, y, z, nx, ny, nz, 1, 0, -1, 0]); } }
  for (const p of fp) p[16] = (Math.floor(p[0] / 2) + 1024) * 4096 + Math.floor(p[1] / 2) + 1024;
  const fadd = {}; for (const k in P.faces) { const K = P.faces[k], NZ = K.nz || [P.rock_under ?? 0.05, P.wall_nz], kp = fp.filter(p => p[5] >= NZ[0] && p[5] < NZ[1]);     /* K.nz [lo, hi]: undercut kinds (cups, sponges under ledges: shade dwellers) take roofs */
    const R = SG.run(kp, { capLog: K.capLog ? { [k]: K.capLog } : undefined, capMax: K.capMax, kinds: [k], years: K.years ?? 60, dt: 2, area: 1 / FD, agg: K.agg ?? 6, jitter: 0.3, anchors: 0, settle: K.settle ?? 0.01, standoff: 1, coverCap: K.cover ?? 0.3, zone: p => p[16], depthFree: 1, E: P.run.E, swellFrom: swell });
    const add = R.cols.filter(c => !cols.some(o => Math.hypot(c.x - o.x, c.y - o.y, c.z - o.z) < P.draw_scale * (c.r + o.r) * 0.8));     /* the main run's colonies keep their place */
    FACE_COLS = FACE_COLS.concat(add); fadd[k] = [R.cols.length, add.length]; if (process.env.DUMP_FACES) fs.writeFileSync(process.env.DUMP_FACES + '_' + k + '.json', JSON.stringify({ grown: R.cols, kept: add })); }
  console.log('REEF_FACES ' + JSON.stringify({ samples: fp.length, by_kind_grown_kept: fadd })); }
G.cols0 = cols.map(c => ({ r0: c.r }));     // pre-seat sizes for the rule 4 line
// seat on the drawn skin (whole 3 x 3 neighbourhood, so a colony at an area edge still finds the triangles under its foot)
// PAVEMENT (preset pavement {kinds: [..], maxR, keep, nearRock}, Reef life 13 Dec; layered floor, coherence lead r7h): exposed limestone pavement
// (skin floor_from on: the floor's hard part) is hard ground, but scoured, grazed open floor: it carries sparse, low, small colonies
// (encrusters, small massives, soft corals), never the big tables a lit rock top grows. A grown colony whose seat is the pavement height
// field (within 0.12 m) becomes a pavement kind (hashed pick by remapWeight) when it is not one, is drawn no wider than maxR, and passes a hashed keep share (sparser
// further than nearRock m from a rock piece: settlement falls off away from the reef).
if (P.pavement && skin.floor_from > 0) { const PV = P.pavement, FG = 0.25, fk = (x, y) => Math.floor(x / FG) + ',' + Math.floor(y / FG), FZ = new Map(), RZ = new Set();
  for (let t = skin.floor_from * 3; t < idx.length; t += 3) for (let v = 0; v < 3; v++) { const o = idx[t + v] * 3, k = fk(pos[o], pos[o + 1]); FZ.set(k, Math.max(FZ.get(k) ?? -1e9, pos[o + 2])); }
  const RG = 0.25; for (let t = ROCK_FROM * 3; t < skin.floor_from * 3; t += 3) { const o = idx[t] * 3; if (pos[o + 2] < (FZ.get(fk(pos[o], pos[o + 1])) ?? -1e9) + 0.05) continue; RZ.add(Math.floor(pos[o] / RG) + ',' + Math.floor(pos[o + 1] / RG)); }     // rock above the floor only
  const near = c => { const R = Math.ceil((PV.nearRock ?? 1.5) / RG); for (let a = -R; a <= R; a++) for (let b = -R; b <= R; b++) if (a * a + b * b <= R * R && RZ.has((Math.floor(c.x / RG) + a) + ',' + (Math.floor(c.y / RG) + b))) return true; return false; };
  const CLR = (PV.clear || []).map(q => q.slice()), inClear = c => { const q = toLay(c.x, c.y); return CLR.some(r => Math.hypot(q[0] - r[0], q[1] - r[1]) < r[2]); };     // layout circles kept empty (lead r7n: wide foreground centre)
  const KS = new Set(PV.kinds), rep = { on: 0, kind: 0, thin: 0, capped: 0 };
  cols = cols.filter((c, i) => { const z = FZ.get(fk(c.x, c.y)); if (z == null || Math.abs(c.z - z) > 0.12 || c.accent) return true; rep.on++;
    if (inClear(c) || (PV.farKeep === 0 && !near(c))) { rep.thin++; return false; }     // r7n: pavement colonies attach to the rock-foot aprons, not islands on the slab
    if (!KS.has(c.k)) { const KL = PV.kinds, w = PV.remapWeight || {}, T = KL.reduce((a, k) => a + (w[k] ?? 1), 0); let u = hash(Math.round(c.x * 100), Math.round(c.y * 100), 11) * T; c.k = KL.find(k => (u -= (w[k] ?? 1)) < 0) || KL[0]; rep.kind++; }     // the spot is fair settlement; what settles on open pavement is a pavement kind
    if (hash(Math.round(c.x * 100), Math.round(c.y * 100), 7) > (near(c) ? PV.keep : PV.keep * (PV.farKeep ?? 0.4))) { rep.thin++; return false; }
    if (c.r > PV.maxR) { c.r = PV.maxR; rep.capped++; } return true; });
  console.log('REEF_PAVEMENT ' + JSON.stringify(rep)); }
const cols0seat = cols.map(c => Object.assign({}, c));     /* pre-seat copies (the seat changes colonies in place) */
const S = SG.seat(cols, { pos, idx }, Object.assign({ ds: P.draw_scale, dropUnseated: !!P.drop_unseated, rockFrom: isFinite(ROCK_FROM) ? ROCK_FROM : null }, P.seat || {}));     // lagoon v8 (13 Dec): preset seat {sink, sinkMax, relief} (bumpy grown heads: the default 0.6 r / 0.3 m sink buried colonies 2-20 cm)     // round 5: on 3-D rock a base may find no skin or stay clear: drop it (preset drop_unseated)
if (P.accent_seat && skin.accents && skin.accents.length) { const AC = cols0seat.filter(c => c.accent); if (AC.length) { const AS = SG.seat(AC, { pos, idx }, Object.assign({ ds: P.draw_scale, dropUnseated: !!P.drop_unseated, rockFrom: isFinite(ROCK_FROM) ? ROCK_FROM : null }, P.seat || {}, P.accent_seat)); S.cols = S.cols.filter(c => !c.accent).concat(AS.cols); console.log('REEF_ACCENT_SEAT ' + JSON.stringify({ in: AC.length, kept: AS.cols.length, dropped_why: AS.report.dropped_why })); } }     /* authored accents seat with their own tolerance (an authored colony is shrunk to fit, rarely dropped) */
if (FACE_COLS.length) { const FS = SG.seat(FACE_COLS, { pos, idx }, Object.assign({ ds: P.draw_scale, dropUnseated: !!P.drop_unseated, rockFrom: isFinite(ROCK_FROM) ? ROCK_FROM : null }, P.seat || {}, P.faces_seat || {})); S.cols = S.cols.concat(FS.cols); S.report.faces = { in: FS.report.in, kept: FS.report.kept, dropped_why: FS.report.dropped_why, astride: FS.report.dropped_astride_edge }; console.log('REEF_FACES_SEAT ' + JSON.stringify(S.report.faces)); }
if (process.env.ACC_DIAG) console.log('ACC_DIAG seated', S.cols.filter(c => c.accent).length);
const ACCF = cs => cs.filter(c => c.accent);     /* authored accents stand fixed in the standoff: grown colonies yield to them */
cols = FAULT === 'no_standoff' ? S.cols : SG.standoff(S.cols.filter(c => !c.accent), P.run.standoff || 1, ACCF(S.cols), 0.02, (a, b) => P.run.fuse && a.k === b.k && P.run.fuse[a.k] != null ? P.run.fuse[a.k] : 0).concat(ACCF(S.cols));     // same-kind fuse holds after seating too (SurfGrow v fuse-under-standoff)
if (process.env.ACC_DIAG) console.log('ACC_DIAG after standoff', cols.filter(c => c.accent).length);
// SAND KINDS (preset sand {kind: {d: [lo, hi] m from the rock foot, cover, years?, agg?}}, Reef life lagoon v8 13 Dec; rule 8 halo): the sand samples SurfGrow
// leaves bare get their own run per kind, on the samples inside that kind's distance band from the nearest rock above the sand: halimeda on the apron
// at a head's foot (calcified, unpalatable: it outlasts the grazed halo), turtle grass past the 1-2 m halo (clonal patches). Flat sand: no seat needed.
// R16 hard ground (Gary 13 Dec): only sand dwellers may be sand kinds; a rooted coral or fan listed here is refused, not grown.
if (P.sand) { const HGX = new Set(((P.seat || {}).hardGround || {}).exempt || ['halimeda', 'turtle_grass', 'seagrass']); const no = Object.keys(P.sand).filter(k => !HGX.has(k)); if (no.length) { console.error('REEF_R16 refused: sand kinds must be sand dwellers (seat.hardGround.exempt), not ' + no.join(', ')); process.exit(2); } }
if (P.sand) { const RH = new Map(), rk = (x, y) => Math.floor(x) + ',' + Math.floor(y); let sandZ = -1e9;
  for (const p of pts) if (p[7] >= 1 && p[5] > 0.95) sandZ = Math.max(sandZ, p[2]);     // reported only
  const seenV = new Set(); for (let t = ROCK_FROM * 3; t < idx.length; t++) { const v = idx[t] * 3; if (seenV.has(v)) continue; seenV.add(v); const q = rk(pos[v], pos[v + 1]); if (!RH.has(q)) RH.set(q, []); RH.get(q).push([pos[v], pos[v + 1]]); }     // the rock footprint (rock under the sand was dropped by the skin)
  const dist = p => { let b = 9, bz = 0; for (let a = -3; a <= 3; a++) for (let e = -3; e <= 3; e++) for (const r of RH.get(rk(p[0] + a, p[1] + e)) || []) { const d = Math.hypot(r[0] - p[0], r[1] - p[1]); if (d < b) { b = d; bz = (Math.floor(r[0] / 4) + 512) * 1024 + Math.floor(r[1] / 4) + 512; } } p[15] = bz; return b; };     // p[15]: 4 m rock patch nearest the sample = its cover zone (each head's apron fills on its own)
  const sp = pts.filter(p => p[7] >= 1 && p[5] > 0.6 && inArea(p[0], p[1]));     /* sand banks (skirts) are the apron: up to 53 deg */ for (const p of sp) p[14] = dist(p);
  const added = {}; for (const k in P.sand) { const K = P.sand[k], sub = sp.filter(p => p[14] >= K.d[0] && p[14] < K.d[1]);
    const R = SG.run(sub, { lightWin: K.lightWin ? { [k]: K.lightWin } : undefined, face: K.face ? { [k]: K.face } : undefined, capLog: K.capLog ? { [k]: K.capLog } : undefined, capMax: K.capMax, kinds: [k], years: K.years ?? 60, dt: 2, area: P.area, agg: K.agg ?? 8, jitter: 0.3, anchors: K.anchors ?? 0, settle: K.settle ?? 0.004, standoff: 1, coverCap: K.cover ?? 0.3, zone: p => p[14] < 3 ? p[15] : -1, depthFree: 1, E: P.run.E, swellFrom: swell });
    if (process.env.SAND_DIAG) { const z = {}, zc = {}; for (const p of sub) z[p[15]] = (z[p[15]] || 0) + 1; console.log('SAND_DIAG', k, Object.keys(z).length, 'zones'); }
    for (const c of R.cols) { if (K.sink) { c.x -= K.sink * c.nx; c.y -= K.sink * c.ny; c.z -= K.sink * c.nz; } cols.push(c); } added[k] = [sub.length, R.cols.length]; }     // K.sink: rooted in the sand (the maker's base disc goes under it)
  cols = SG.standoff(cols.filter(c => !c.accent), P.run.standoff || 1, ACCF(cols), 0.02, (a, b) => P.run.fuse && a.k === b.k && P.run.fuse[a.k] != null ? P.run.fuse[a.k] : 0).concat(ACCF(cols));
  console.log('REEF_SAND ' + JSON.stringify({ sand_z: +sandZ.toFixed(2), samples: sp.length, by_kind_samples_cols: added })); }
// CLUMPS, after seating (heroes keep their flag through the seat): rivals within near x a hero's seated width are held to rimShrink x its seated size
if (P.clumps) { const CL = P.clumps, ds = P.draw_scale, H = cols.filter(c => c.hero); let held = 0;
  for (const c of cols) { if (c.hero) continue; for (const h of H) { const d = Math.hypot(c.x - h.x, c.y - h.y, c.z - h.z); if (d < (CL.near ?? 1.5) * 2 * ds * h.r && c.r > (CL.rimShrink ?? 0.45) * h.r) { c.r = +((CL.rimShrink ?? 0.45) * h.r).toFixed(3); held++; } } }
  console.log('REEF_CLUMPS_HELD ' + JSON.stringify({ heroes_seated: H.length, held_below_hero: held, seated: H.map(h => h.k.slice(0, 5) + ':' + (2 * ds * h.r).toFixed(2)) })); }
// BROOD (preset brood, SurfGrow.brood, 22 Dec): families on the rock (founder, followers, youngest) in place of the small grown colonies. Colonies at least brood.keepD wide,
// accents and heroes live on and lead families of their own. env BASE_GROW=<reef-cells json>: the brood grows into that composed reef instead (its rows wider than keepD and its
// hand-composed rows, those with a tone or changed against BASE_OLD, keep their slot; the other small rows become tombstones), so won regions stay and every slot keeps its mesh.
let BASE = null;
if (P.brood) { const B = P.brood, FD = B.density ?? 40, fp = [], LG = new Map(), lk = (x, y, z) => Math.floor(x) + ',' + Math.floor(y) + ',' + Math.floor(z);
  for (const p of pts) { const q = lk(p[0], p[1], p[2]); if (!LG.has(q)) LG.set(q, []); LG.get(q).push(p); }
  const lightAt = (x, y, z, n) => { let b = null, bd = 1e9; for (let a = -1; a <= 1; a++) for (let e = -1; e <= 1; e++) for (let k = -1; k <= 1; k++) for (const p of LG.get(lk(x + a, y + e, z + k)) || []) { const d = Math.hypot(p[0] - x, p[1] - y, p[2] - z) + 0.6 * (1 - p[3] * n[0] - p[4] * n[1] - p[5] * n[2]); if (d < bd) { bd = d; b = p; } } return b ? Math.exp(-0.08 * -z) * (0.1 + 0.9 * (b[10] ?? 1)) : null; };
  // LIVING CORAL IS NOT GROUND (skin coral_pts, reef_skin_dress --game 1: the drawn surface of every hand-placed coral): a colony, taken as a capsule of its drawn width and
  // height, may stand beside or under a placed coral but never on it or through it (v101 grew one through the orange plate). Old skins have no coral_pts: keep spheres as before.
  const CORAL = skin.coral_pts ? new Map() : null, CG = 0.25, ckey = (x, y, z) => Math.floor(x / CG) + ',' + Math.floor(y / CG) + ',' + Math.floor(z / CG), HDK = (P.seat || {}).hd || {};
  if (CORAL) for (const c of skin.coral_pts) for (let i = 0; i < c.pts.length; i += 3) { const q = ckey(c.pts[i], c.pts[i + 1], c.pts[i + 2]); if (!CORAL.has(q)) CORAL.set(q, []); CORAL.get(q).push(i, c.pts); }
  const blocked = c => { if (!CORAL) return false; const R = P.draw_scale * c.r, H = Math.max(R, (HDK[c.k] ?? 0.6) * 2 * R), M = R + 0.03, a = 0.5 * R, b = Math.max(a, H - 0.5 * R), lo = [0, 1, 2].map(q => Math.min(0, [c.nx, c.ny, c.nz][q] * b)), hi = [0, 1, 2].map(q => Math.max(0, [c.nx, c.ny, c.nz][q] * b)), O = [c.x, c.y, c.z];
    for (let i = Math.floor((O[0] + lo[0] - M) / CG); i <= Math.floor((O[0] + hi[0] + M) / CG); i++) for (let j = Math.floor((O[1] + lo[1] - M) / CG); j <= Math.floor((O[1] + hi[1] + M) / CG); j++) for (let k = Math.floor((O[2] + lo[2] - M) / CG); k <= Math.floor((O[2] + hi[2] + M) / CG); k++) { const L = CORAL.get(i + ',' + j + ',' + k); if (!L) continue;
      for (let e = 0; e < L.length; e += 2) { const s = L[e], A = L[e + 1], dx = A[s] - O[0], dy = A[s + 1] - O[1], dz = A[s + 2] - O[2], t = Math.max(a, Math.min(b, dx * c.nx + dy * c.ny + dz * c.nz)); if ((dx - t * c.nx) ** 2 + (dy - t * c.ny) ** 2 + (dz - t * c.nz) ** 2 < M * M) return true; } } return false; };
  let sandTop = -1e9; { const zs = pts.filter(p => p[7] >= 1 && p[5] > 0.98).map(p => p[2]).sort((a, b) => a - b); if (zs.length) sandTop = zs[zs.length >> 1]; console.log('REEF_BROOD_SAND', sandTop); }     // flat sand level (median): rock in the scour line stays free (R16)
  for (let t = ROCK_FROM * 3; t < (skin.floor_from > 0 ? skin.floor_from * 3 : idx.length); t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
    const ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], vx = pos[c] - pos[a], vy = pos[c + 1] - pos[a + 1], vz = pos[c + 2] - pos[a + 2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const A2 = Math.hypot(nx, ny, nz); if (A2 < 1e-9) continue; nx /= A2; ny /= A2; nz /= A2; if (nz < (B.nzMin ?? -0.3)) continue;
    const want = A2 / 2 * FD, n = Math.floor(want) + (hash(t, 4, 3) < want - Math.floor(want) ? 1 : 0);
    for (let s = 0; s < n; s++) { let r1 = hash(t, s, 21), r2 = hash(t, s, 23); if (r1 + r2 > 1) { r1 = 1 - r1; r2 = 1 - r2; } const x = pos[a] + r1 * ux + r2 * vx, y = pos[a + 1] + r1 * uy + r2 * vy, z = pos[a + 2] + r1 * uz + r2 * vz;
      if (!inArea(x, y) || z > -P.bare_above_m || KEEP.some((k, q) => !(CORAL && q < skin.keep_items.length) && (x - k[0]) ** 2 + (y - k[1]) ** 2 + (z - k[2]) ** 2 < (k[3] * (P.faces_keep ?? 0.7)) ** 2)) continue; const L = lightAt(x, y, z, [nx, ny, nz]); if (L == null) continue; if (z < sandTop + (B.aboveSand ?? 0.12)) continue; const p = [x, y, z, nx, ny, nz, 1, 0]; p[14] = L; fp.push(p); } }
  // HOW HIGH ON ITS ROCK (p[15], for brood.kinds[k].high): the seat's height over the sand / that of the highest rock within 2 m of it
  { const T = new Map(), hk = (x, y) => Math.floor(x / 0.5) + ',' + Math.floor(y / 0.5); for (const p of fp) { const q = hk(p[0], p[1]); if (!(T.get(q) >= p[2])) T.set(q, p[2]); }
    for (const p of fp) { let top = p[2]; for (let a = -4; a <= 4; a++) for (let b = -4; b <= 4; b++) if (a * a + b * b <= 16) top = Math.max(top, T.get(hk(p[0] + a * 0.5, p[1] + b * 0.5)) ?? -1e9); p[15] = (p[2] - sandTop) / Math.max(0.3, top - sandTop); } }
  // THIN WITH DISTANCE (brood.thin {at: [x, y] middle of the garden in this frame, r: [near, far] m, lo}) and ISLANDS (skin.isles [[x, y, r, id]], cut_outer.py): p[16], p[17] of brood
  if (B.thin) for (const p of fp) p[16] = 1 - (1 - B.thin.lo) * smooth(B.thin.r[0], B.thin.r[1], Math.hypot(p[0] - B.thin.at[0], p[1] - B.thin.at[1]));
  if (skin.isles) for (const p of fp) { let b = 1e9; for (const [x, y, r, id] of skin.isles) { const d = Math.hypot(p[0] - x, p[1] - y) - r; if (d < b) { b = d; p[17] = id; } } }
  const placed = (skin.keep_items || []).map(q => ({ k: q.kind, x: (q.lo[0] + q.hi[0]) / 2, y: (q.lo[1] + q.hi[1]) / 2, z: (q.lo[2] + q.hi[2]) / 2 }));
  let olds; if (process.env.BASE_GROW) { BASE = JSON.parse(fs.readFileSync(process.env.BASE_GROW)); const OLD = process.env.BASE_OLD ? JSON.parse(fs.readFileSync(process.env.BASE_OLD)).cells : null; olds = []; let cut = 0;
    for (const key in BASE.cells) BASE.cells[key].forEach((r, i) => { if (!(r[7] > 0)) return; const grown = OLD ? OLD[key] && OLD[key][i] && r.length === 8 && OLD[key][i].every((v, q) => v === r[q]) : r.length === 8;
      if (grown && !['halimeda', 'turtle_grass'].includes(r[0]) && 2 * P.draw_scale * r[7] < B.keepD) { r[7] = 0; cut++; return; } olds.push({ k: r[0], x: r[1], y: r[2], z: r[3], nx: r[4], ny: r[5], nz: r[6], r: r[7], look: r.slice(8) }); }); console.log('REEF_BROOD_BASE', olds.length, 'live on,', cut, 'small grown colonies give way'); }
  else { cols = cols.filter(c => c.accent || c.hero || (P.sand || {})[c.k] || 2 * P.draw_scale * c.r >= B.keepD); olds = cols; }
  const so = Object.assign({ ds: P.draw_scale, dropUnseated: true, rockFrom: ROCK_FROM }, P.seat || {}, P.faces_seat || {}, B.seat || {});
  if (process.env.LIB) so.foot = JSON.parse(fs.readFileSync(path.join(process.env.LIB, 'library.json'))).feet;      // the kit's real feet: rock under all of a foot, or no seat
  const nb = SG.brood(fp, olds, cs => SG.seat(cs, { pos, idx }, so).cols, Object.assign({ ds: P.draw_scale, blocked, placed }, B)), g = [0, 0, 0], kc = {}; for (const c of nb) { g[c.gen]++; kc[c.k] = (kc[c.k] || 0) + 1; }
  console.log('REEF_BROOD ' + JSON.stringify({ samples: fp.length, founders: g[0], followers: g[1], youngest: g[2], kinds: kc }));
  // colour.mix (0..1): how far a family leans to another tone. The look is a multiplier on the whole colony, its pale rim too: a full step (lilac -> teal, x 1.8 green) turned rims neon mint and teal bushes
  // hot pink (v110). A lean of .4, each channel held to .6-1.5, keeps the rim pale and the kit's paint box whole.
  // FAMILY COLOUR (brood.colour {albedo: {kind: rgb}, tones: {name: rgb}, kinds: {kind: [names]}, region m, pick}): a family is one brood, so it has one colour; a region (region m wide) holds
  // only `pick` of the tones, so neighbours share a palette. 'raw' = the kind's own colour. Members of an old leader's family take its look; young ones are a little paler (new growth).
  if (B.colour) { const C = B.colour, TN = Object.keys(C.tones), reg = f => [Math.floor(f.x / C.region), Math.floor(f.y / C.region)];
    // DARKNESS FLOOR (colour.floor [light, luminance]; critics of v101: navy rosettes and a near-black barrel on a shaded wall read as holes): paint gets no darker than `luminance`
    // where the seat's light is under `light`, easing to no floor at twice that light. The whole colour is scaled, so its hue stays.
    const lit = c => { if (!C.floor || !C.albedo[c.k]) return; const L = lightAt(c.x, c.y, c.z, [c.nx, c.ny, c.nz]) ?? 0.4, w = Math.max(0, Math.min(1, 2 - L / C.floor[0])), A = C.albedo[c.k], K = c.look, Y = K[0] * (0.2126 * A[0] * K[2] + 0.7152 * A[1] * K[3] + 0.0722 * A[2] * K[4]), want = C.floor[1] * w; if (Y < want) { K[0] = +(K[0] * want / Y).toFixed(3); lifted++; } }; let lifted = 0;
    for (const c of nb) { const f = c.lead, ff = f.old != null ? (olds[f.old].look || []) : null, [rx, ry] = reg(f), set = TN.slice().sort((p, q) => hash(rx + 64, ry + 64, TN.indexOf(p) + 70) - hash(rx + 64, ry + 64, TN.indexOf(q) + 70)).slice(0, C.pick);
      const val = (c.gen === 2 ? 1.1 : c.gen === 1 ? 1.04 : 1) * (0.94 + 0.12 * hash(Math.round(c.x * 100), Math.round(c.y * 100), 81)), KL = C.kinds[c.k] || ['raw'];
      if (c.k === f.k && ff) { c.look = ff.length === 5 ? [+(ff[0] * val).toFixed(3), ...ff.slice(1)] : [+val.toFixed(3), 0, 1, 1, 1]; continue; }
      const ok = KL.filter(n => n === 'raw' || set.includes(n)), L = ok.length ? ok : KL, name = L[Math.floor(hash(f.i, KL.length, 83) * L.length)], T = name === 'raw' ? [1, 1, 1] : C.tones[name].map((v, q) => +Math.max(C.mix ? 0.6 : 0, Math.min(C.mix ? 1.5 : 1e9, (v / C.albedo[c.k][q]) ** (C.mix ?? 1))).toFixed(3)); c.look = [+val.toFixed(3), 0, ...T]; } for (const c of nb) lit(c); if (C.floor) console.log('REEF_BROOD_FLOOR', lifted, 'lifted out of the dark'); }
  if (BASE) { for (const c of nb) { const k = cores.find(q => c.x >= q.x0 && c.x < q.x1 && c.y >= q.y0 && c.y < q.y1); if (k) BASE.cells[k.key].push([c.k, c.x, c.y, c.z, c.nx, c.ny, c.nz, c.r, ...(c.look || [])]); }
    BASE.brood = B; fs.writeFileSync(outPath, JSON.stringify(BASE)); if (process.env.BROOD_OUT) fs.writeFileSync(process.env.BROOD_OUT, JSON.stringify(nb)); console.log('REEF_GROW brood into', process.env.BASE_GROW, '->', outPath); process.exit(0); }
  cols = cols.concat(nb); }
// V8 RULE 6 (lagoon v8 key frames, plans/look/v8/WORLD_RULES.md: one kind holds 40-50 % of cover): cover share by kind (drawn disc area)
if (P.rules_v8) { const A = {}; let T = 0; const GROUND = new Set(Object.keys(P.sand || {})); for (const c of cols) { if (GROUND.has(c.k)) continue; /* sand kinds are the ground layer (brief kinds 15-16), not reef cover */ const a = Math.PI * (P.draw_scale * c.r) ** 2; A[c.k] = (A[c.k] || 0) + a; T += a; }
  const sh = Object.entries(A).map(([k, a]) => [k, +(a / T).toFixed(3)]).sort((p, q) => q[1] - p[1]);
  // V8 RULE 4 (size hierarchy per 10 m patch, V8_BRIEF palette: big D > 1.5 m, medium 0.5-1.5, small < 0.5; per patch 1-2 big, 4-6 medium, 14-20 small): drawn D = 2 ds r
  const cls = D => D > 1.5 ? 0 : D >= 0.5 ? 1 : 2, pc = new Map(), pre = [0, 0, 0], all = [0, 0, 0];
  for (const c of G.cols0 || []) pre[cls(2 * P.draw_scale * c.r0)]++;
  for (const c of cols) { if (GROUND.has(c.k)) continue; const q = Math.floor(c.x / 10) + ',' + Math.floor(c.y / 10); if (!pc.has(q)) pc.set(q, [0, 0, 0]); const k = cls(2 * P.draw_scale * c.r); pc.get(q)[k]++; all[k]++; }
  // V8 RULE 5 (zonation by light: >= 95 % of colonies inside their kind's band, preset run.lightWin): light of the nearest sample (0.5 m hash)
  const LW = P.run.lightWin || {}, lf = p => Math.exp(-0.08 * -p[2]) * (0.1 + 0.9 * (p[10] ?? 1)), hb = new Map(), hk = (x, y, z) => Math.floor(x / 0.5) + ',' + Math.floor(y / 0.5) + ',' + Math.floor(z / 0.5);
  for (const p of pts) { const q = hk(p[0], p[1], p[2]); if (!hb.has(q)) hb.set(q, []); hb.get(q).push(p); }
  let r5n = 0, r5in = 0; const r5k = {}, lhist = [0, 0, 0, 0, 0];
  for (const p of pts) if (!(p[2] > -P.bare_above_m || p[7] > P.bare_loose_m)) lhist[Math.min(4, Math.floor(lf(p) * 5))]++;
  for (const c of cols) { const w = LW[c.k]; if (!w) continue; let best = null, bd = 1e9;
    for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const p of hb.get(hk(c.x + a * 0.5, c.y + b * 0.5, c.z + e * 0.5)) || []) { const d = (p[0] - c.x) ** 2 + (p[1] - c.y) ** 2 + (p[2] - c.z) ** 2; if (d < bd) { bd = d; best = p; } }
    if (!best) continue; const L = lf(best), inb = L >= w[0] - 0.05 && L <= w[1] + 0.05; r5n++; if (inb) r5in++; const t = r5k[c.k] = r5k[c.k] || [0, 0]; t[0]++; if (inb) t[1]++; }
  // V8 CLUMPS (coherence lead r3 read of v041: "evenly spaced smooth domes, pebbles on the wall"): heroes in falling size (D >= 0.4 m) each take the free colonies
  // within 1.5 hero D; a clump is good if its hero is >= 2x its next member, it holds >= 2 mediums (D 0.3-0.9 x hero... absolute 0.25-0.9 m) and >= 3 smalls
  const RC = cols.filter(c => !GROUND.has(c.k)).map(c => ({ c, D: 2 * P.draw_scale * c.r })).sort((a, b) => b.D - a.D), used = new Set(), clumps = [];
  for (const h of RC) { if (used.has(h) || h.D < 0.4) continue; used.add(h); const m = RC.filter(q => !used.has(q) && Math.hypot(q.c.x - h.c.x, q.c.y - h.c.y, q.c.z - h.c.z) <= 1.5 * h.D);
    for (const q of m) used.add(q); const next = m.length ? m[0].D : 0, med = m.filter(q => q.D >= 0.25 && q.D < 0.9).length, sm = m.filter(q => q.D < 0.25).length;
    clumps.push({ hero: +h.D.toFixed(2), ratio: next ? +(h.D / next).toFixed(2) : 99, med, sm, ok: (!next || h.D >= 2 * next) && med >= 2 && sm >= 3 }); }
  const inClump = clumps.reduce((a, q) => a + 1 + q.med + q.sm, 0);
  const ok = v => v[0] >= 1 && v[0] <= 2 && v[1] >= 3 && v[1] <= 7 && v[2] >= 11 && v[2] <= 25, pp = [...pc.entries()].filter(([, v]) => v[0] + v[1] + v[2] >= 5);
  console.log('REEF_V8 ' + JSON.stringify({ cover_share: Object.fromEntries(sh), dominant: sh[0], rule6_pass: sh[0][1] >= 0.4 && sh[0][1] <= 0.5,
    rule4_big_med_small: all, rule4_pre_seat: pre, rule4_patches: Object.fromEntries(pp), rule4_patch_pass: pp.filter(([, v]) => ok(v)).length + '/' + pp.length,
    clumps: clumps.length, clumps_ok: clumps.filter(q => q.ok).length, clump_ratio_p50: clumps.length ? clumps.map(q => q.ratio).sort((a, b) => a - b)[Math.floor(clumps.length / 2)] : null, in_clumps_share: RC.length ? +(inClump / RC.length).toFixed(2) : null,
    rule5_in_band: r5n ? +(r5in / r5n).toFixed(3) : null, rule5_pass: r5n ? r5in / r5n >= 0.95 : null, rule5_by_kind: r5k, light_hist_0_1_by_02: lhist })); }
const out = { format: 'reef-cells/1', preset: presetName, frame: skin.frame, surface_y: SY, cell, swell_from_deg: swell,
  grower: 'world/reefcomp/surfgrow.js run + seat + standoff', samples: pts.length, grow_ms: Date.now() - t0, cover: G.cover, seat: S.report, run: P.run, cover_cap: P.cover_cap,     // the run's own options (round 2's preset J was only in a shell line)
  fields: ['k', 'x', 'y', 'z', 'nx', 'ny', 'nz', 'r'], cells: {} };
for (const c of cores) out.cells[c.key] = [];
for (const c of cols) { const k = cores.find(q => c.x >= q.x0 && c.x < q.x1 && c.y >= q.y0 && c.y < q.y1); if (k) out.cells[k.key].push([c.k, c.x, c.y, c.z, c.nx, c.ny, c.nz, c.r, ...(c.look || [])]); }
const cnt = {}; for (const c of cols) cnt[c.k] = (cnt[c.k] || 0) + 1;
out.kinds = cnt; out.total = cols.length;
let niche = 0; for (const c of cols) { const K = SG.S[c.k], d = -c.z; if (d < K[2] - 0.3 || d > K[5] + 0.3) niche++; } out.outside_depth_window = niche;     // R4: no colony outside its kind's depth range (+-0.3 m seat moves)
// round 6 checks on the face (seat nz < 0.6): share of face cover within 2 m of a lip/crest sample (c > 0.5), cover of the grooves (samples c < -0.3), nearest
// neighbour spacing CV, share of colonies touching a neighbour (edge gap < 0.15 x (ra + rb)), kinds per 5 m patch (patches of 3+ colonies)
if (RP) { const crest = pts.filter(p => p[11] > 0.5), CG = new Map(), ck = (x, y, z) => Math.floor(x / 2) + ',' + Math.floor(y / 2) + ',' + Math.floor(z / 2);
  crest.forEach(p => { const k = ck(p[0], p[1], p[2]); if (!CG.has(k)) CG.set(k, []); CG.get(k).push(p); });
  const nearCrest = c => { for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const p of CG.get(ck(c.x + a * 2, c.y + b * 2, c.z + e * 2)) || []) if (Math.hypot(p[0] - c.x, p[1] - c.y, p[2] - c.z) < 2) return true; return false; };
  const sampleOf = c => { let best = null, bd = 1e9; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of rgrid.get(rkey(c.x + a, c.y + b, c.z + e)) || []) { const p = pts[j], d = Math.hypot(p[0] - c.x, p[1] - c.y, p[2] - c.z); if (d < bd) { bd = d; best = p; } } return best; };
  const inCore = c => cores.some(q => c.x >= q.x0 && c.x < q.x1 && c.y >= q.y0 && c.y < q.y1), cc = cols.filter(inCore);
  let fA = 0, fNear = 0; for (const c of cc) if (c.nz < 0.6) { const a = Math.PI * c.r * c.r; fA += a; if (nearCrest(c)) fNear += a; }
  let gA = 0, gC = 0; for (const p of pts) if (p[11] < -0.3 && inArea(p[0], p[1])) gA += P.area; for (const c of cc) { const p = sampleOf(c); if (p && p[11] < -0.3) gC += Math.PI * c.r * c.r; }
  const G2 = new Map(), gk = (x, y, z) => Math.floor(x / 3) + ',' + Math.floor(y / 3) + ',' + Math.floor(z / 3); cc.forEach((c, i) => { const k = gk(c.x, c.y, c.z); if (!G2.has(k)) G2.set(k, []); G2.get(k).push(i); });
  const nn = [], touch = []; cc.forEach((c, i) => { let bd = 1e9, bt = false; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of G2.get(gk(c.x + a * 3, c.y + b * 3, c.z + e * 3)) || []) { if (j === i) continue; const n = cc[j], d = Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z); bd = Math.min(bd, d); if (d - c.r - n.r < 0.15 * (c.r + n.r)) bt = true; } if (bd < 1e8) nn.push(bd); touch.push(bt); });
  const m = nn.reduce((s2, v) => s2 + v, 0) / nn.length, sd = Math.sqrt(nn.reduce((s2, v) => s2 + (v - m) ** 2, 0) / nn.length);
  const patch = new Map(); for (const c of cc) { const k = Math.floor(c.x / 5) + ',' + Math.floor(c.y / 5) + ',' + Math.floor(c.z / 5); if (!patch.has(k)) patch.set(k, new Set()); patch.get(k).add(c.k); }
  let pN = 0, p3 = 0; for (const [k, ks] of patch) { const n = cc.filter(c => Math.floor(c.x / 5) + ',' + Math.floor(c.y / 5) + ',' + Math.floor(c.z / 5) === k).length; if (n >= 3) { pN++; if (ks.size >= 3) p3++; } }
  // absolute canopy cover on the lip band (Fable r6): samples within 3 m of a crest sample, 0-15 m deep, against the colonies seated there
  const near3 = (x, y, z) => { for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) for (let e = -2; e <= 2; e++) for (const p of CG.get(ck(x + a * 2, y + b * 2, z + e * 2)) || []) if (Math.hypot(p[0] - x, p[1] - y, p[2] - z) < 3) return true; return false; };
  let lA = 0, lC = 0; for (const p of pts) if (p[2] > -15 && inArea(p[0], p[1]) && !(p[2] > -P.bare_above_m || p[7] > P.bare_loose_m) && near3(p[0], p[1], p[2])) lA += P.area;
  for (const c of cc) if (c.z > -15 && near3(c.x, c.y, c.z)) lC += Math.PI * c.r * c.r;
  // round 10 checks (Fable r9): wall cover on the most convex 30 % of wall samples; crest dome size spread; growth forms per 10 m window
  const wc = pts.filter(p => p[5] < 0.6 && inArea(p[0], p[1]) && !(p[2] > -P.bare_above_m || p[7] > P.bare_loose_m)).map(p => p[11]).sort((a, b) => a - b), c70 = wc.length ? wc[Math.floor(0.7 * (wc.length - 1))] : 0;
  let wA = 0, wT = 0; for (const c of cc) if (c.nz < 0.6) { const p = sampleOf(c), a = Math.PI * c.r * c.r; wA += a; if (p && p[11] >= c70) wT += a; }
  const domes = cc.filter(c => c.nz >= 0.6 && c.z > -10 && (c.k === 'brain' || c.k === 'boulder')).map(c => 2 * c.r), dm = domes.reduce((s2, v) => s2 + v, 0) / (domes.length || 1), dsd = Math.sqrt(domes.reduce((s2, v) => s2 + (v - dm) ** 2, 0) / (domes.length || 1));
  const win = new Map(); for (const c of cc) { const k = Math.floor(c.x / 10) + ',' + Math.floor(c.y / 10) + ',' + Math.floor(c.z / 10); if (!win.has(k)) win.set(k, []); win.get(k).push(c); }
  let wN = 0, w3 = 0, wH = 0; for (const [, L] of win) { if (L.length < 5) continue; wN++; if (new Set(L.map(c => c.k)).size >= 3) w3++; const rs = L.map(c => c.r).sort((a, b) => a - b); if (rs[rs.length - 1] >= 3 * rs[Math.floor(rs.length / 2)]) wH++; }
  out.relief_r10 = { wall_cover_on_convex30: +(wT / (wA || 1)).toFixed(2), crest_dome_D_cv: +(dsd / (dm || 1)).toFixed(2), crest_domes: domes.length, windows10: wN, windows_3forms: +(w3 / (wN || 1)).toFixed(2), windows_hero3x: +(wH / (wN || 1)).toFixed(2) };
  // round 11 checks (Fable r10): same-species nearest neighbour share; largest/median r per 5 m patch (3+ colonies); plate ladders (4+ plates within
  // 0.5 m horizontal of one another in a 3 m column); plain face (wall, not lip/groove, 0-20 m) cover
  let sameN = 0, nnN = 0; cc.forEach(c => { let bd = 1e9, bk = null; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of G2.get(gk(c.x + a * 3, c.y + b * 3, c.z + e * 3)) || []) { const n = cc[j]; if (n === c) continue; const d = Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z); if (d < bd) { bd = d; bk = n.k; } } if (bk) { nnN++; if (bk === c.k) sameN++; } });
  const pr = new Map(); for (const c of cc) { const k = Math.floor(c.x / 5) + ',' + Math.floor(c.y / 5) + ',' + Math.floor(c.z / 5); if (!pr.has(k)) pr.set(k, []); pr.get(k).push(c.r); }
  let hp = 0, hn = 0; for (const [, rs] of pr) { if (rs.length < 3) continue; rs.sort((a, b) => a - b); hn++; if (rs[rs.length - 1] >= 3 * rs[Math.floor(rs.length / 2)]) hp++; }
  const pl = cc.filter(c => c.k === 'plate' || (c.k === 'table' && c.nz < 0.6)); let ladders = 0; for (const c of pl) { const m2 = pl.filter(n => Math.hypot(n.x - c.x, n.y - c.y) < 0.5 && Math.abs(n.z - c.z) < 3).length; if (m2 >= 4) ladders++; }
  let pfA = 0, pfC = 0; for (const p of pts) if (p[5] < 0.6 && p[2] > -20 && inArea(p[0], p[1]) && p[11] <= LIP_T && p[11] >= -0.3 && !(p[2] > -P.bare_above_m || p[7] > P.bare_loose_m)) pfA += P.area;
  for (const c of cc) if (c.nz < 0.6 && c.z > -20) { const p = sampleOf(c); if (p && p[11] <= LIP_T && p[11] >= -0.3) pfC += Math.PI * c.r * c.r; }
  // round 12 (Fable r11): the 15-40 m face: share of colonies within 1.5 m of a lip sample (ledge, rib, overhang lip), Clark-Evans R there
  const LG = new Map(), lk = (x, y, z) => Math.floor(x / 1.5) + ',' + Math.floor(y / 1.5) + ',' + Math.floor(z / 1.5); for (const p of pts) if (p[11] > LIP_T) { const k = lk(p[0], p[1], p[2]); if (!LG.has(k)) LG.set(k, []); LG.get(k).push(p); }
  const nearLip = c => { for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const p of LG.get(lk(c.x + a * 1.5, c.y + b * 1.5, c.z + e * 1.5)) || []) if (Math.hypot(p[0] - c.x, p[1] - c.y, p[2] - c.z) < 1.5) return true; return false; };
  const mf = cc.filter(c => c.nz < 0.6 && c.z < -15 && c.z > -40); let mfA = 0; for (const p of pts) if (p[5] < 0.6 && p[2] < -15 && p[2] > -40 && inArea(p[0], p[1]) && !(p[7] > P.bare_loose_m)) mfA += P.area;
  const mfNN = mf.map(c => { let bd = 1e9; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let e = -1; e <= 1; e++) for (const j of G2.get(gk(c.x + a * 3, c.y + b * 3, c.z + e * 3)) || []) { const n = cc[j]; if (n === c || !(n.nz < 0.6 && n.z < -15 && n.z > -40)) continue; bd = Math.min(bd, Math.hypot(n.x - c.x, n.y - c.y, n.z - c.z)); } return Math.min(bd, 6); });
  const mfR = mf.length > 2 ? (mfNN.reduce((s2, v) => s2 + v, 0) / mf.length) / (0.5 / Math.sqrt(mf.length / (mfA || 1))) : 0;
  Object.assign(out.relief_r10, { midface_n: mf.length, midface_near_lip: +(mf.filter(nearLip).length / (mf.length || 1)).toFixed(2), midface_clark_evans: +mfR.toFixed(2) });
  Object.assign(out.relief_r10, { same_species_nn: +(sameN / (nnN || 1)).toFixed(2), patches5_hero3x: +(hp / (hn || 1)).toFixed(2), plates_in_ladders: ladders, plain_face_cover_0_20: +(pfC / (pfA || 1)).toFixed(3) });
  console.log('REEF_R10', JSON.stringify(out.relief_r10));
  out.relief = { lip_cover_abs: +(lC / (lA || 1)).toFixed(2), lip_area_m2: +lA.toFixed(0), crest_samples: crest.length, face_cover_near_crest: +(fNear / (fA || 1)).toFixed(2), groove_cover: +(gC / (gA || 1)).toFixed(3), nn_cv: +(sd / m).toFixed(2), touching: +(touch.filter(Boolean).length / touch.length).toFixed(2), patches_3kinds: +(p3 / (pN || 1)).toFixed(2), patches: pN };
  console.log('REEF_RELIEF', JSON.stringify(out.relief)); }
fs.writeFileSync(outPath, JSON.stringify(out));
console.log('REEF_GROW', presetName, 'outside depth window', niche, 'samples', pts.length, 'cols', cols.length, 'ms', out.grow_ms, 'cover', JSON.stringify(G.cover), JSON.stringify(cnt), 'seat', JSON.stringify(S.report));
