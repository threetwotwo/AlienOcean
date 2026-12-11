#!/usr/bin/env node
// World Maker 0.1.1 (0.1.1: the descriptor lists the record's places): one command from a world manifest (intent record + ground layer) to the engine's world files.
// Level design thread, 11 Dec 2026 (plan: project files plans/level_design/PLAN.md). Engine-agnostic: node only, I/O by files.
//
//   node worldmaker.js build <world.json> [--out DIR] [--root name=dir ...] [--no-cache]
//   node worldmaker.js check <dir>          verify every exported file against the descriptor's content stamp
//   node worldmaker.js drift <world.json>   cells where the ground layer and record + bake disagree (> 5 cm)
//
// Stages (each a pure function of its inputs, cached by the hash of those inputs under .wm_cache/):
//   S1 landform   lib/gen.js generate(record, cell) -> depth D, zones Z
//   S2 ground     the ground layer of record: "baked-height" = absolute heights exported from an erosion bake (today's island),
//                 checked against S1 + the bake's dz; the cells that disagree are reported as drift, never silently fixed
//   S4 substrate  zone (S1) + loose / hard / shelter cover from the bake (only where the bake's mask > 0)
//   S6 export     height grids (format height-grid/1) + substrate + descriptor (island.json) carrying ONE world stamp:
//                 md5 of every file, of every input, the tool version and the drift count. Readers refuse a mismatch.
// Inputs are named "<root>:<path>" with an md5 pin; roots come from the manifest's "roots" and can be overridden with --root, so a
// foreign project points the same manifest shape at its own files. A pin that does not match is refused (stale input).
"use strict";
const fs = require("fs"), path = require("path"), zlib = require("zlib"), crypto = require("crypto");
const VERSION = "worldmaker/0.1.1";
const HERE = __dirname;
const md5 = b => crypto.createHash("md5").update(b).digest("hex");
const sha = (...parts) => { const h = crypto.createHash("sha256"); for (const p of parts) h.update(typeof p === "string" ? p : Buffer.from(p)); return h.digest("hex").slice(0, 16); };

function args(argv) {
  const a = { _: [], root: [] };
  for (let k = 0; k < argv.length; k++) {
    const s = argv[k];
    if (s === "--root") a.root.push(argv[++k]);
    else if (s.startsWith("--")) { const v = argv[k + 1]; if (v == null || v.startsWith("--")) a[s.slice(2)] = true; else { a[s.slice(2)] = v; k++; } }
    else a._.push(s);
  }
  return a;
}

// ---- inputs: "<root>:<path>" + md5 pin
function resolver(man, manDir, overrides) {
  const roots = { ...(man.roots || {}), here: manDir };
  for (const o of overrides) { const i = o.indexOf("="); roots[o.slice(0, i)] = o.slice(i + 1); }
  return ref => {
    const i = ref.indexOf(":");
    if (i < 0) return path.resolve(manDir, ref);
    const r = roots[ref.slice(0, i)];
    if (r == null) throw new Error("unknown root '" + ref.slice(0, i) + "' in " + ref + " (give --root " + ref.slice(0, i) + "=DIR)");
    return path.resolve(manDir, r, ref.slice(i + 1));
  };
}
function readPinned(res, inp, what) {
  const p = res(inp.path), b = fs.readFileSync(p), m = md5(b);
  if (inp.md5 && inp.md5 !== m) throw new Error("STALE INPUT " + what + ": " + inp.path + " md5 " + m + " but the manifest pins " + inp.md5);
  return { path: inp.path, file: p, bytes: b, md5: m };
}
const dec = s => { let b = Buffer.from(s, "base64"); try { b = zlib.gunzipSync(b); } catch (e) { /* not gzipped */ } return b; };
const i16 = b => new Int16Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));

// ---- cache
function cached(dir, key, make, enc, decf) {
  if (!dir) return make();
  const f = path.join(dir, key);
  if (fs.existsSync(f)) return decf(fs.readFileSync(f));
  const v = make(); fs.mkdirSync(dir, { recursive: true }); fs.writeFileSync(f + ".tmp", enc(v)); fs.renameSync(f + ".tmp", f); return v;
}

// S1: landform from the record
function s1(gen, rec, recMd5, genMd5, cell, cacheDir) {
  const key = "s1_" + sha(recMd5, genMd5, String(cell)) + ".bin";
  return cached(cacheDir, key, () => {
    const W = require(gen.file), g = W.generate(JSON.parse(rec.bytes), cell);
    return { n: g.n, cell: g.cell, D: Float32Array.from(g.D), Z: Uint8Array.from(g.Z), zones: W.ZONES };
  }, v => { const hdr = Buffer.from(JSON.stringify({ n: v.n, cell: v.cell, zones: v.zones }) + "\n");
    return Buffer.concat([Buffer.from(String(hdr.length).padStart(8, "0")), hdr, Buffer.from(v.D.buffer), Buffer.from(v.Z.buffer)]); },
  b => { const hl = +b.subarray(0, 8).toString(), h = JSON.parse(b.subarray(8, 8 + hl).toString()), N = h.n * h.n, o = 8 + hl;
    return { ...h, D: new Float32Array(b.buffer.slice(b.byteOffset + o, b.byteOffset + o + N * 4)), Z: new Uint8Array(b.buffer.slice(b.byteOffset + o + N * 4, b.byteOffset + o + N * 5)) }; });
}

// the bake's island fields (S1 frame: rows = +y north from the south edge)
function bakeFields(bake) {
  const I = bake.island;
  return { n: I.nx, cell: I.cell, dz: i16(dec(I.dz_cm)), loose: dec(I.loose_u8), hard: dec(I.hard_u8), shelter: dec(I.shelter_u8), mask: dec(I.mask_u8) };
}

// S2: the ground of record (game orientation: rows = +z south) and its drift against record + bake
function s2(man, res, L, bf) {
  const lay = man.ground;
  if (lay.kind === "record-plus-dz") {   // the bake's own lineage: ground = landform (S1) + the bake's dz, so drift is 0 by construction
    const N = L.n, b = Buffer.alloc(N * N * 2); let bad = 0;
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
      const s = r * N + c, d = (N - 1 - r) * N + c, h = -L.D[s] + bf.dz[s] / 100;
      if (!Number.isFinite(h)) { bad++; continue; }
      b.writeInt16LE(Math.max(-32768, Math.min(32767, Math.round(h * 100))), d * 2);
    }
    if (bad) throw new Error("record + bake give " + bad + " non-finite heights");
    return { height: { path: "S1+dz", bytes: b, md5: md5(b) }, drift: 0, maxDrift: 0 };
  }
  if (lay.kind !== "baked-height") throw new Error("ground kind " + lay.kind + " not known (baked-height | record-plus-dz)");
  const H = readPinned(res, lay.height, "ground height");
  const N = L.n, g = i16(H.bytes);
  if (g.length !== N * N) throw new Error("ground height has " + g.length + " cells, the record's grid " + N * N);
  let drift = 0, maxDrift = 0, bad = 0;
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    const s = r * N + c, d = (N - 1 - r) * N + c, h = -L.D[s] + bf.dz[s] / 100, e = Math.abs(h - g[d] / 100);
    if (!Number.isFinite(h)) bad++;
    if (e > 0.05) { drift++; if (e > maxDrift) maxDrift = e; }
  }
  if (bad) throw new Error("record + bake give " + bad + " non-finite heights");
  return { height: H, drift, maxDrift: +maxDrift.toFixed(2) };
}

// S4: substrate record (R zone, G loose x 2/255 m, B hard x 1/255, A shelter x 1/255; rows = +z south)
function s4(L, bf) {
  const N = L.n, out = Buffer.alloc(N * N * 4);
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    const s = r * N + c, d = (N - 1 - r) * N + c, m = bf.mask[s] > 0;
    out[d * 4] = L.Z[s]; out[d * 4 + 1] = m ? bf.loose[s] : 0; out[d * 4 + 2] = m ? bf.hard[s] : 0; out[d * 4 + 3] = bf.shelter[s];
  }
  return out;
}

// the record's named places (pins with a place), island frame (x east, y north, metres; Godot z = -y): what cameras, audits and
// critiques aim at, so they follow the record instead of a copied list
function placesOf(rec) {
  return (rec.pins || []).filter(p => p.place && p.place !== "spawn")
    .map(p => ({ name: p.place, x: p.x, y: p.y, r: p.r || 10, ...(p.intent ? { intent: p.intent } : {}) }));
}

function build(manPath, a) {
  const t0 = Date.now(), manDir = path.dirname(path.resolve(manPath));
  const man = JSON.parse(fs.readFileSync(manPath));
  if (man.schema !== "worldmaker/1") throw new Error("manifest schema " + man.schema + ", want worldmaker/1");
  const res = resolver(man, manDir, a.root || []);
  const cacheDir = a["no-cache"] ? null : path.join(HERE, ".wm_cache");
  const rec = readPinned(res, man.record, "record");
  const gen = { file: path.join(HERE, "lib/gen.js") }; gen.md5 = md5(fs.readFileSync(gen.file));
  const bake = readPinned(res, man.bake, "erosion bake"), B = JSON.parse(bake.bytes), bf = bakeFields(B);
  const cell = man.cell || 1, times = {};
  let t = Date.now(); const L = s1(gen, rec, rec.md5, gen.md5, cell, cacheDir); times.s1_ms = Date.now() - t;
  if (L.n !== bf.n || L.cell !== bf.cell) throw new Error("record grid " + L.n + " at " + L.cell + " m vs bake " + bf.n + " at " + bf.cell + " m");
  t = Date.now(); const G = s2(man, res, L, bf); times.s2_ms = Date.now() - t;
  t = Date.now(); const sub = s4(L, bf); times.s4_ms = Date.now() - t;
  // flank: absolute dm heights from the bake, rows flipped to +z south
  const F = B.flank, fh = i16(dec(F.h_dm)), fo = Buffer.alloc(fh.length * 2);
  for (let j = 0; j < F.ny; j++) for (let i = 0; i < F.nx; i++) fo.writeInt16LE(fh[(F.ny - 1 - j) * F.nx + i], (j * F.nx + i) * 2);
  const files = { "island_1m_cm.i16": G.height.bytes, "flank_8m_dm.i16": fo, "substrate_1m.rgba": sub };
  const out = path.resolve(a.out || res(man.export.dir));
  fs.mkdirSync(out, { recursive: true });
  const stamp = {}; for (const [k, b] of Object.entries(files)) stamp[k] = { md5: md5(b), bytes: b.length };
  const inputs = { record: rec.md5, gen: gen.md5, bake: bake.md5, ground: G.height.md5 };
  const world = sha(...Object.keys(stamp).sort().map(k => stamp[k].md5));
  const c = F.cell;
  const desc = { format: "alien-ocean/height-grid/1",
    note: "heights (m, up +, sea level 0) = int16 x scale, little-endian; row = +z (south), col = +x (east); x0/z0 = the corner cell's centre, metres in the island's frame (its square is -300..300); the flank's rows were flipped to match (World Sketch y is north, Godot z is south)",
    grids: [{ file: "island_1m_cm.i16", nx: L.n, nz: L.n, cell: L.cell, x0: -L.n * L.cell / 2 + L.cell / 2, z0: -L.n * L.cell / 2 + L.cell / 2, scale: 0.01 },
            { file: "flank_8m_dm.i16", nx: F.nx, nz: F.ny, cell: c, x0: F.x0 + c / 2, z0: -F.y0 - c / 2 - (F.ny - 1) * c, scale: 0.1 }],
    substrate: { file: "substrate_1m.rgba", channels: "R zone index into zones, G loose x 2/255 m, B hard x 1/255, A shelter x 1/255", zones: L.zones },
    places: placesOf(JSON.parse(rec.bytes)),
    worldmaker: { version: VERSION, world: world, name: man.name, files: stamp, inputs, drift_cells: G.drift, drift_max_m: G.maxDrift,
      drift_note: G.drift ? "cells where the ground layer differs from record + bake by > 5 cm: the record moved after the bake (repair with a local rebake)" : "none" } };
  for (const [k, b] of Object.entries(files)) fs.writeFileSync(path.join(out, k), b);
  fs.writeFileSync(path.join(out, "island.json"), JSON.stringify(desc, null, 1) + "\n");
  times.total_ms = Date.now() - t0;
  return { out, world, stamp, drift: G.drift, maxDrift: G.maxDrift, times };
}

// readers call this (or the same rule in their own language): every file the descriptor stamps must match it
function check(dir) {
  const d = JSON.parse(fs.readFileSync(path.join(dir, "island.json"))), wm = d.worldmaker, probs = [];
  if (!wm) return ["island.json carries no worldmaker stamp"];
  for (const [k, s] of Object.entries(wm.files)) {
    const p = path.join(dir, k);
    if (!fs.existsSync(p)) { probs.push("missing " + k); continue; }
    const b = fs.readFileSync(p);
    if (b.length !== s.bytes || md5(b) !== s.md5) probs.push("STALE " + k + ": md5 " + md5(b) + " vs stamp " + s.md5);
  }
  const w = sha(...Object.keys(wm.files).sort().map(k => wm.files[k].md5));
  if (w !== wm.world) probs.push("world stamp " + wm.world + " does not match its files (" + w + ")");
  return probs;
}

function main() {
  const a = args(process.argv.slice(2)), cmd = a._[0];
  if (cmd === "build") {
    const r = build(a._[1], a);
    console.log("BUILD world " + r.world + " -> " + r.out);
    for (const [k, s] of Object.entries(r.stamp)) console.log("  " + k + " " + s.md5 + " " + s.bytes);
    console.log("  drift cells " + r.drift + " (max " + r.maxDrift + " m)  times " + JSON.stringify(r.times));
  } else if (cmd === "check") {
    const p = check(a._[1]); if (p.length) { console.log("CHECK FAIL\n  " + p.join("\n  ")); process.exit(2); } console.log("CHECK OK " + a._[1]);
  } else if (cmd === "drift") {
    const r = build(a._[1], { ...a, out: path.join(require("os").tmpdir(), "wm_drift") }); console.log("drift cells " + r.drift + ", max " + r.maxDrift + " m");
  } else { console.log(fs.readFileSync(__filename, "utf8").split("\n").slice(1, 8).join("\n")); process.exit(1); }
}
if (require.main === module) { try { main(); } catch (e) { console.error("ERROR " + e.message); process.exit(3); } }
module.exports = { build, check, VERSION };
