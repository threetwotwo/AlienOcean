#!/usr/bin/env node
// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// Terrain generator bake: any world record or any height map -> eroded bare ground for the engine / UE5.
// Gary 8 Nov "Will use it for other islands/terrain/levels": nothing island-specific in here; that lives in presets.js.
//
//   World record (gen.js):  node bake.js --preset atoll-maldives --rec ../sketch/rec500.json --cell 1 --caves auto --out handover
//   Height map:             node bake.js --preset volcanic-high --heightmap my.png --size 1024 --zmin -300 --zmax 600 --out out/my
//
// Options: --gen <gen.js> (default ../sketch/gen.js)   --name <file stem> (default island / the height map's name)
//          --caves auto | none | <handover_erosion.json or build dir>   (locks cave patches and opening rings; record runs)
//          --mask m.png (white = erode)   --protect p.png (white = never change)   --wind <deg the swell comes from>
//          --keep <old bake.json> --keep-rec <old record>   (record runs: keep the old bake outside the area whose gen.js
//            ground changed, plus 40 m, feathered over 20 m; erosion is chaotic, so a fresh run nudges ground everywhere)
//          --diff <old bake.json> [--diff-rec <old record>] --tag bake4   (record runs: write changed_cells_<tag>.json, 2 m cells
//            where ground = gen.js + dz moved > 1 cm vs the old bake; --keep implies --diff)
//          --seed N   --set '<json erosion overrides>'   --width W (for .r16 that is not square)   --png 0 (skip pictures)
// Writes <out>/<name>_erosion.json (format alien-ocean/erosion-bake/1; record runs keep the old name island_erosion_<cell>m.json),
// notches, and pictures: <name>_height16.png + .r16 (eroded height, UE5 landscape), _loose/_hard/_flow/_mask.png (8 bit).
const fs = require("fs"), path = require("path"), zlib = require("zlib");
const E = require("./erosion.js"), TP = require("./presets.js"), HM = require("./heightmap.js");

function args(argv) { const a = {}; for (let k = 0; k < argv.length; k++) { const s = argv[k]; if (s.startsWith("--")) { const v = argv[k + 1]; if (v == null || v.startsWith("--")) a[s.slice(2)] = true; else { a[s.slice(2)] = v; k++; } } } return a; }
const { smooth, flowFlush, windExposure } = TP;
function cavesFile(spec, here) {
  if (!spec || spec === "none") return null;
  if (spec === "auto") { const root = process.env.WM_CAVES_DIR || path.join(here, "../caves/rift"); if (!fs.existsSync(root)) return null; const dirs = fs.readdirSync(root).filter(d => /^build_r\d+$/.test(d)).sort((a, b) => +a.slice(7) - +b.slice(7)); return dirs.length ? path.join(root, dirs[dirs.length - 1], "handover_erosion.json") : null; }
  return fs.statSync(spec).isDirectory() ? path.join(spec, "handover_erosion.json") : spec;
}

// the bake itself: grid g + preset + inputs -> result. Usable from other scripts (require("./bake.js").bake).
function bake(g, presetName, inp) {
  inp = inp || {}; const P = TP.get(presetName), n = g.nx, m = g.ny, N = n * m, cs = g.cell;
  let mask;
  if (inp.mask) mask = Float32Array.from(inp.mask);
  else if (P.mask === "outerSlope") { if (!inp.out) throw new Error("preset " + presetName + " needs a world record (--rec)"); mask = E.outerSlopeMask(inp.out); }
  else mask = TP.maskFor(g, P);
  if (P.edge > 0) TP.featherEdge(g, mask, P.edge);
  const protect = Uint8Array.from(mask, v => v > 0 ? 0 : 1); let caveLocked = 0, roof = null, patch = null;
  if (inp.protect) for (let c = 0; c < N; c++) if (inp.protect[c] > 0.5) protect[c] = 1;
  if (inp.caves) { const J = inp.caves;
    // replacesGround (Caves 8 Nov 21:00Z): "Caves supplies the mesh here, carved into your ground", NOT "un-erode": patch cells
    // erode like everywhere else and, in a --keep bake, keep exactly the ground the caves were carved on (the previous bake)
    patch = new Uint8Array(N);
    for (const [x0, y0] of J.replacesGround) for (let y = y0; y < y0 + 2; y += cs) for (let x = x0; x < x0 + 2; x += cs) { const i = Math.floor((x + cs / 2 - g.x0) / cs), j = Math.floor((y + cs / 2 - g.y0) / cs); if (i >= 0 && j >= 0 && i < n && j < m) patch[j * n + i] = 1; }
    roof = new Uint8Array(N);
    for (const [x0, y0] of J.roofLock || []) for (let y = y0; y < y0 + 2; y += cs) for (let x = x0; x < x0 + 2; x += cs) { const i = Math.floor((x + cs / 2 - g.x0) / cs), j = Math.floor((y + cs / 2 - g.y0) / cs); if (i >= 0 && j >= 0 && i < n && j < m) roof[j * n + i] = 1; if (i >= 0 && j >= 0 && i < n && j < m && !protect[j * n + i]) { protect[j * n + i] = 1; caveLocked++; } }   // caves-handover/2: cave water within 10 m of the ground: never lower it (locked outright)
    for (const [nm, ox, oy, oz, r] of J.openings) { const R2 = r + 4; for (let j = Math.max(0, Math.floor((oy - R2 - g.y0) / cs)); j <= Math.min(m - 1, Math.ceil((oy + R2 - g.y0) / cs)); j++) for (let i = Math.max(0, Math.floor((ox - R2 - g.x0) / cs)); i <= Math.min(n - 1, Math.ceil((ox + R2 - g.x0) / cs)); i++)
      if (Math.hypot(g.x0 + (i + 0.5) * cs - ox, g.y0 + (j + 0.5) * cs - oy) <= R2 && !protect[j * n + i]) { protect[j * n + i] = 1; caveLocked++; } } }
  for (let c = 0; c < N; c++) if (protect[c]) mask[c] = 0;
  let flush = null;
  if (P.flush === "chasms" && inp.W && inp.rec) { const CP = inp.W.chasmPrep(inp.rec.chasms || []); flush = new Float32Array(N); for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) flush[j * n + i] = Math.max(0, Math.min(1, (inp.W.chasmAdd(CP, g.x0 + (i + 0.5) * cs, g.y0 + (j + 0.5) * cs) - 3) / 6)); }
  else if (P.flush === "flow") flush = flowFlush(g, inp.flowArea || 4000);
  // record pins with swept (0..1): a current that keeps the place clean of loose cover (Deep Kelp's upwelling slope), as canyon floors
  let swept = null;   // the same discs, swept again after the last settle (erosion flushLast), so scree that slid back stays off
  if (inp.rec) for (const pn of (inp.rec.pins || []).filter(q => q.swept > 0)) { flush = flush || new Float32Array(N); swept = swept || new Float32Array(N);
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const d = Math.hypot(g.x0 + (i + 0.5) * cs - pn.x, g.y0 + (j + 0.5) * cs - pn.y), w = pn.swept * (1 - smooth((d - pn.r) / (pn.blend || 10))); if (w > flush[j * n + i]) flush[j * n + i] = w; if (w > swept[j * n + i]) swept[j * n + i] = w; } }
  let exposure = null;
  if (inp.out && P.mask === "outerSlope") exposure = Float32Array.from(inp.out.E);
  else if (inp.wind != null || P.wind != null) exposure = windExposure(g, inp.wind != null ? inp.wind : P.wind);
  const fc = TP.forCell(TP.options(presetName, inp.set), cs), opts = { ...fc.opts, mask, flush, protect };
  if (Object.keys(fc.raised).length) console.log("cell " + cs + " m: raised to stay above the grid's resolution", JSON.stringify(fc.raised)); if (exposure) opts.exposure = exposure; if (swept) opts.flushLast = swept; if (inp.seed != null) opts.seed = inp.seed;
  const t = Date.now(), r = E.run(g, opts), ms = Date.now() - t;
  const swell = inp.rec && inp.rec.swell_from_bearing_deg != null ? inp.rec.swell_from_bearing_deg : inp.wind != null ? inp.wind : P.wind != null ? P.wind : null;
  return { r, mask, protect, roof, patch, flush, exposure, caveLocked, ms, preset: presetName, raised: fc.raised, swell };
}

// rugosity and shelter on the final ground, every cell (crest and lagoon too: Reef composition reads them for niches)
//   rug = 0.5 * |h - mean 2 m| / 0.5 m + 0.5 * |h - mean 8 m| / 2 m, clamped 0..1
//   shelter = max(ground upstream toward the swell rising above this cell within 10 m, as a fraction of a 30 deg horizon;
//             groove depth under the 8 m mean / 1.5 m), 0..1. Without a swell bearing: the groove term only.
function relief(g, h, bearing) {
  const n = g.nx, m = g.ny, N = n * m, cs = g.cell, box = (src, rm) => { const r = Math.max(1, Math.round(rm / cs)), t = new Float32Array(N), o = new Float32Array(N);
    for (let j = 0; j < m; j++) { let a = 0; for (let d = -r; d <= r; d++) a += src[j * n + Math.min(n - 1, Math.max(0, d))]; for (let i = 0; i < n; i++) { t[j * n + i] = a / (2 * r + 1); a += src[j * n + Math.min(n - 1, i + r + 1)] - src[j * n + Math.max(0, i - r)]; } }
    for (let i = 0; i < n; i++) { let a = 0; for (let d = -r; d <= r; d++) a += t[Math.min(m - 1, Math.max(0, d)) * n + i]; for (let j = 0; j < m; j++) { o[j * n + i] = a / (2 * r + 1); a += t[Math.min(m - 1, j + r + 1) * n + i] - t[Math.max(0, j - r) * n + i]; } } return o; };
  const b2 = box(h, 1), b8 = box(h, 4), rug = new Float32Array(N), sh = new Float32Array(N), t30 = Math.tan(30 * Math.PI / 180);
  const ux = bearing != null ? Math.sin(bearing * Math.PI / 180) : 0, uy = bearing != null ? Math.cos(bearing * Math.PI / 180) : 0, steps = Math.round(10 / cs);
  for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const c = j * n + i;
    rug[c] = Math.min(1, 0.5 * Math.abs(h[c] - b2[c]) / 0.5 + 0.5 * Math.abs(h[c] - b8[c]) / 2);
    let s = Math.max(0, Math.min(1, (b8[c] - h[c]) / 1.5));
    if (bearing != null) for (let k = 1; k <= steps; k++) { const ii = Math.round(i + ux * k), jj = Math.round(j + uy * k); if (ii < 0 || jj < 0 || ii >= n || jj >= m) break; s = Math.max(s, Math.min(1, (h[jj * n + ii] - h[c]) / (k * cs) / t30)); }
    sh[c] = s; }
  return { rug, shelter: sh };
}
function pack(g, B) {
  const N = g.nx * g.ny, r = B.r, mask = B.mask, b64 = a => zlib.gzipSync(Buffer.from(a.buffer, a.byteOffset, a.byteLength)).toString("base64");
  const dz = new Int16Array(N), loose = new Uint8Array(N), hard = new Uint8Array(N), flow = new Uint8Array(N); let mxc = 0, mxf = 0, chg = 0, lockChg = 0;
  for (let c = 0; c < N; c++) { const d = r.h[c] - g.h[c]; dz[c] = Math.max(-32767, Math.min(32767, Math.round(d * 100))); if (d < mxc) mxc = d; if (d > mxf) mxf = d; if (Math.abs(d) > 0.01) chg++; if (mask[c] <= 0 && Math.abs(d) > 0) lockChg++;
    loose[c] = Math.min(255, Math.round(r.loose[c] / 2 * 255)); hard[c] = Math.round(Math.max(0, Math.min(1, r.hard[c])) * 255); flow[c] = Math.round(Math.max(0, Math.min(1, r.flow[c])) * 255); }
  const RL = relief(g, r.h, B.swell), u8 = a => Uint8Array.from(a, v => Math.round(Math.max(0, Math.min(1, v)) * 255));
  return { block: { x0: g.x0, y0: g.y0, cell: g.cell, nx: g.nx, ny: g.ny, dz_cm: b64(dz), loose_u8: b64(loose), hard_u8: b64(hard), flow_u8: b64(flow), mask_u8: b64(Uint8Array.from(mask, v => Math.round(Math.max(0, Math.min(1, v)) * 255))), rug_u8: b64(u8(RL.rug)), shelter_u8: b64(u8(RL.shelter)) }, relief: RL,
    stats: { maxCut_m: +mxc.toFixed(2), maxFill_m: +mxf.toFixed(2), cellsChanged: chg, protectedCellsChanged: lockChg }, b64 };
}
// UE5 landscape import numbers for a 16-bit map spanning zmin..zmax (UE: height cm = (v - 32768) * ZScale / 128)
const ue5 = (g, zmin, zmax) => ({ heightmap: "16-bit greyscale PNG (or .r16), north up", resolution: `${g.nx} x ${g.ny}`, scaleXY_cm: +(g.cell * 100).toFixed(3), scaleZ: +((zmax - zmin) * 100 / 512).toFixed(4), locationZ_cm: +((zmin + zmax) / 2 * 100).toFixed(1),
  note: "UE5 wants 2^k*quads+1 sizes (e.g. 505, 1009, 2017) for whole components; other sizes import with padding." });

function pictures(dir, name, g, r, mask, RL) {
  let lo = 1e9, hi = -1e9; for (let c = 0; c < r.h.length; c++) { if (r.h[c] < lo) lo = r.h[c]; if (r.h[c] > hi) hi = r.h[c]; }
  const zmin = Math.floor(lo - 1), zmax = Math.ceil(hi + 1), d16 = HM.writeHeight16(path.join(dir, name + "_height16.png"), g, r.h, zmin, zmax);
  HM.writeR16(path.join(dir, name + "_height16.r16"), g, d16);
  HM.write8(path.join(dir, name + "_loose.png"), g, r.loose, 0.5); if (RL) { HM.write8(path.join(dir, name + "_rug.png"), g, RL.rug, 1); HM.write8(path.join(dir, name + "_shelter.png"), g, RL.shelter, 1); } HM.write8(path.join(dir, name + "_hard.png"), g, r.hard, 1); HM.write8(path.join(dir, name + "_flow.png"), g, r.flow, 1); HM.write8(path.join(dir, name + "_mask.png"), g, mask, 1);
  return { zmin, zmax, files: ["_height16.png", "_height16.r16", "_loose.png", "_hard.png", "_flow.png", "_mask.png", "_rug.png", "_shelter.png"].map(s => name + s) };
}

function main() {
  const a = args(process.argv.slice(2)), here = __dirname;
  if (!a.preset || (!a.rec && !a.heightmap)) { console.log("usage: node bake.js --preset <" + TP.names.join("|") + "> (--rec rec.json [--cell 1] [--caves auto] | --heightmap file.png --size M --zmin Z --zmax Z) --out dir"); process.exit(1); }
  const outDir = a.out || "."; fs.mkdirSync(outDir, { recursive: true });
  const set = a.set ? JSON.parse(a.set) : undefined, seed = a.seed != null ? +a.seed : undefined, wind = a.wind != null ? +a.wind : undefined, png = a.png !== "0";
  const rel = f => path.relative(path.join(here, "../.."), path.resolve(f)).replace(/\\/g, "/");
  if (a.rec) {
    const W = require(path.resolve(a.gen || path.join(here, "gen.js"))), recPath = path.resolve(a.rec), rec = JSON.parse(fs.readFileSync(recPath)), cell = +(a.cell || 1);
    const out = W.generate(rec, cell), g = E.fromWorldGen(out), cf = cavesFile(a.caves, here), caves = cf ? JSON.parse(fs.readFileSync(cf)) : null;
    const B = bake(g, a.preset, { out, W, rec, caves, set, seed, wind, mask: a.mask ? HM.readMask(a.mask, g) : null, protect: a.protect ? HM.readMask(a.protect, g) : null });
    let kept = null;
    if (a.keep) {   // local edit: the new run only inside the changed area (gen.js ground moved > 1 cm), dilated 40 m, feathered 20 m
      const EB = require("./erosion_bake.js"), old = EB.load(JSON.parse(fs.readFileSync(a.keep))), N = g.nx * g.ny, n = g.nx, gOld = E.fromWorldGen(W.generate(JSON.parse(fs.readFileSync(a["keep-rec"] || recPath)), cell));
      const dist = new Float32Array(N).fill(1e9);
      for (let c = 0; c < N; c++) if (Math.abs(gOld.h[c] - g.h[c]) > 0.01) dist[c] = 0;
      { const oldRec = JSON.parse(fs.readFileSync(a["keep-rec"] || recPath)), key = q => q.place || q.name, om = new Map((oldRec.pins || []).map(q => [key(q), JSON.stringify(q)]));   // pins whose own fields changed (swept, pavement...) count as changed ground too
        for (const q of rec.pins || []) if (om.get(key(q)) !== JSON.stringify(q)) { const R = (q.r || 10) + (q.blend || 10); for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) if (Math.hypot(g.x0 + (i + 0.5) * cell - q.x, g.y0 + (j + 0.5) * cell - q.y) <= R) dist[j * n + i] = 0; } }
      for (let pass = 0; pass < 2; pass++) for (let j0 = 0; j0 < n; j0++) for (let i0 = 0; i0 < n; i0++) {   // two-pass chamfer distance (m)
        const j = pass ? n - 1 - j0 : j0, i = pass ? n - 1 - i0 : i0, c = j * n + i, sg = pass ? 1 : -1; let v = dist[c];
        for (const [di, dj, w] of [[sg, 0, 1], [0, sg, 1], [sg, sg, 1.4142], [-sg, sg, 1.4142]]) { const ii = i + di, jj = j + dj; if (ii >= 0 && jj >= 0 && ii < n && jj < n) v = Math.min(v, dist[jj * n + ii] + w * cell); }
        dist[c] = v; }
      // --keep-dz: a small landform edit (grooves cut deeper, a pin moved) keeps the old erosion change everywhere and rides it on the
      // new gen.js ground, so a fresh run cannot drift chutes far from the edit (seen 8 Nov: a 2.5 m groove edit moved deep chutes 23 m)
      const keepDz = !!a["keep-dz"];
      const r = B.r; let inNew = 0;
      for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const c = j * n + i, w = B.protect[c] ? 1 : keepDz ? 0 : 1 - smooth((dist[c] - 40) / 20); if (w >= 1) { inNew++; continue; }   // locked cells (pins, caves) always take the new run: exactly gen.js
        const x = g.x0 + (i + 0.5) * cell, y = g.y0 + (j + 0.5) * cell, hOld = g.h[c] + old.dz(x, y);   // old eroded ground on the new gen (same outside the change)
        r.h[c] = w * r.h[c] + (1 - w) * hOld; r.loose[c] = w * r.loose[c] + (1 - w) * old.loose(x, y); r.hard[c] = w * r.hard[c] + (1 - w) * old.hard(x, y); r.flow[c] = w * r.flow[c] + (1 - w) * old.flow(x, y);
        B.mask[c] = w * B.mask[c] + (1 - w) * old.mask(x, y); }
      // patch cells: exactly the old ground (old gen + old dz), whatever the new gen or run did there
      let patchKept = 0; if (B.patch) for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const c = j * n + i; if (!B.patch[c]) continue;
        const x = g.x0 + (i + 0.5) * cell, y = g.y0 + (j + 0.5) * cell; r.h[c] = gOld.h[c] + old.dz(x, y); r.loose[c] = old.loose(x, y); r.hard[c] = old.hard(x, y); r.flow[c] = old.flow(x, y); B.mask[c] = old.mask(x, y); patchKept++; }
      if (patchKept) console.log("cave patch cells kept at the old ground:", patchKept);
      // roofLock: the ground over a cave room is never LOWER than the bake the cave was built against (raising is fine)
      let roofRaised = 0; if (B.roof) for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const c = j * n + i; if (!B.roof[c]) continue;
        const hOld = gOld.h[c] + old.dz(g.x0 + (i + 0.5) * cell, g.y0 + (j + 0.5) * cell); if (hOld > r.h[c] + 1e-4) { r.h[c] = hOld; roofRaised++; } }   // old ground = OLD gen + old dz
      if (roofRaised) console.log("roofLock: raised", roofRaised, "cells back to the old ground");
      kept = { from: rel(a.keep), oldRec: rel(a["keep-rec"] || recPath), newCells: inNew, dilate_m: 40, feather_m: 20, keepDz };
      console.log("kept the old bake outside the change:", JSON.stringify(kept)); }
    const K = pack(g, B), P = TP.get(a.preset); let flank = null, msF = 0;
    if (P.flank) { const F = require("./flank.js"), fl = F.build(rec, W, cell === 2 ? out : W.generate(rec, 2), { cell: P.flank.cell, size: P.flank.size || 1600 }), t = Date.now();
      const rf = E.run(fl.grid, { mask: fl.mask, ...P.flank.erosion }); msF = Date.now() - t;
      const fh = new Int16Array(fl.grid.h.length); for (let c = 0; c < fh.length; c++) fh[c] = Math.round(rf.h[c] * 10);
      flank = { x0: fl.grid.x0, y0: fl.grid.y0, cell: fl.grid.cell, nx: fl.grid.nx, ny: fl.grid.ny, h_dm: K.b64(fh), mask_u8: K.b64(Uint8Array.from(fl.mask, v => Math.round(v * 255))) }; }
    const name = a.name || "island", r = B.r;
    const J = { format: "alien-ocean/erosion-bake/1", made: new Date().toISOString(), module: E.VERSION, preset: a.preset, set: set || null, rec: rel(recPath), gen: rel(a.gen || path.join(here, "gen.js")),
      note: "Bare ground only (no coral). Island: dz = eroded minus gen.js height (cm, +up); add to -D (gen.js depth is +down, so D -= dz/100). Protected cells (mask 0: lagoon, reef flat, passes, land, pins, cave patches) are exactly 0. loose = loose cover thickness 0..2 m (scree, sand, fans; u8 x 2/255 m); hard = rock hardness 0..1 (0 where loose > 0.3 m); flow = where the rain ran 0..1. mask = where erosion worked; rug = rugosity 0..1 and shelter = 0 facing the swell .. 1 in a spur\'s lee or a groove, both on EVERY cell (crest and lagoon too); use loose/hard/flow only where mask > 0, elsewhere the engine's own substrate stands." + (flank ? " Flank: absolute eroded height of the sunken volcano around the island (dm, +up); the island square inside it is the island grid." : ""),
      island: K.block, flank,
      kept,
      caves: caves ? { from: rel(cf), openings: caves.openings.length, replacesGround: caves.replacesGround.length, roofLock: (caves.roofLock || []).length, lockedCells1m: B.caveLocked } : null,
      stats: { ms_island: B.ms, ms_flank: msF, ...K.stats, ...r.stats } };
    if (png) J.pictures = { ...pictures(outDir, name + "_" + cell + "m", g, r, B.mask, K.relief) }, J.ue5 = ue5(g, J.pictures.zmin, J.pictures.zmax);
    fs.writeFileSync(path.join(outDir, `notches_${cell}m.json`), JSON.stringify({ format: "erosion-notches/1", note: "[x, y, z_old_sea, cliff_m]: wave notches cut at old sea levels on the eroded ground (a height grid cannot overhang; caves may carve them)", pts: r.notches }));
    const f = path.join(outDir, `${name}_erosion_${cell}m.json`); fs.writeFileSync(f, JSON.stringify(J));
    const dOld = a.diff || a.keep;
    if (dOld) {   // the engine bounds its regrowth and pass check with this list (Engine thread, 8 Nov)
      const EB = require("./erosion_bake.js"), A = EB.load(JSON.parse(fs.readFileSync(dOld))).applyToGen(W.generate(JSON.parse(fs.readFileSync(a["diff-rec"] || a["keep-rec"] || recPath)), cell)), Bn = EB.load(J).applyToGen(W.generate(rec, cell));
      const n = A.n, x0 = A.x0, cells = [], per = {}, st = Math.max(1, Math.round(2 / cell)); let mx = 0;
      for (let j = 0; j < n; j += st) for (let i = 0; i < n; i += st) { let m = 0; for (let b = 0; b < st; b++) for (let q = 0; q < st; q++) { const k = (j + b) * n + i + q; if (j + b < n && i + q < n) m = Math.max(m, Math.abs(A.D[k] - Bn.D[k])); }
        if (m > 0.01) { const x = x0 + i * cell, y = x0 + j * cell; cells.push([x, y, +m.toFixed(2)]); const key = Math.floor((x - x0) / 100) + "_" + Math.floor((y - x0) / 100); per[key] = (per[key] || 0) + 1; mx = Math.max(mx, m); } }
      const tag = a.tag || "new", cf2 = path.join(outDir, "changed_cells_" + tag + ".json");
      fs.writeFileSync(cf2, JSON.stringify({ format: "erosion-changed-cells/1", note: "2 m cells [x0, y0 lower-left, max |height change| m] where this bake (" + tag + ") differs from " + rel(dOld) + " by > 1 cm. Ground = gen.js + dz. 100 m chunks from x0 = y0 = " + x0 + ".", vs: rel(dOld), cells, perChunk: per, maxChange_m: +mx.toFixed(2) }));
      console.log("changed cells vs old bake:", cells.length, "max", mx.toFixed(2), JSON.stringify(per)); }
    console.log(f, fs.statSync(f).size, "preset", a.preset, "ms", B.ms, msF, "cut", K.stats.maxCut_m, "fill", K.stats.maxFill_m, "changed", K.stats.cellsChanged, "protChanged", K.stats.protectedCellsChanged);
    return;
  }
  const g = HM.read(a.heightmap, { size: a.size && +a.size, cell: a.cell && +a.cell, zmin: a.zmin != null ? +a.zmin : null, zmax: a.zmax != null ? +a.zmax : null, width: a.width && +a.width });
  const B = bake(g, a.preset, { set, seed, wind, mask: a.mask ? HM.readMask(a.mask, g) : null, protect: a.protect ? HM.readMask(a.protect, g) : null }), K = pack(g, B), r = B.r;
  const name = a.name || path.basename(a.heightmap).replace(/\.[^.]+$/, "");
  const J = { format: "alien-ocean/erosion-bake/1", made: new Date().toISOString(), module: E.VERSION, preset: a.preset, set: set || null, source: { heightmap: path.basename(a.heightmap), zmin: +a.zmin, zmax: +a.zmax, cell: g.cell },
    note: "Bare ground only. dz = eroded minus the input height map (cm, +up). loose 0..2 m (u8 x 2/255), hard 0..1, flow 0..1, mask = where erosion worked (feathered to 0 at the map edge so tiles still meet). The _height16.png is the eroded height for UE5 (see ue5).",
    island: K.block, stats: { ms: B.ms, ...K.stats, ...r.stats } };
  if (png) { J.pictures = pictures(outDir, name, g, r, B.mask, K.relief); J.ue5 = ue5(g, J.pictures.zmin, J.pictures.zmax); }
  fs.writeFileSync(path.join(outDir, name + "_notches.json"), JSON.stringify({ format: "erosion-notches/1", pts: r.notches }));
  const f = path.join(outDir, name + "_erosion.json"); fs.writeFileSync(f, JSON.stringify(J));
  console.log(f, fs.statSync(f).size, "preset", a.preset, "grid", g.nx + "x" + g.ny, "@", g.cell, "m  ms", B.ms, "cut", K.stats.maxCut_m, "fill", K.stats.maxFill_m, "changed", K.stats.cellsChanged, "protChanged", K.stats.protectedCellsChanged);
  if (J.ue5) console.log("UE5:", JSON.stringify(J.ue5));
}
if (require.main === module) main();
module.exports = { bake, pack, cavesFile, ue5 };
