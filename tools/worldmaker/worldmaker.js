#!/usr/bin/env node
// World Maker 0.3.0 (0.3.0: S3 heads, the approved Giant Heads coral-tree forest ported from its Unreal-era builder and grown on the drawn ground; 0.2.0: S3 rock, the Wall face grown in 3-D over a recessed ground; 0.1.1: the descriptor lists the record's places): one command from a world manifest (intent record + ground layer) to the engine's world files.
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
//   S3 rock       (profile "rock") lib/rock_wall.js: a 0.5 m rock field grown on the DRAWN ground (lib/world_height.js, the
//                 engine's own function) by stillstand notches, hard benches, coral accretion, a joint alcove and window; meshed
//                 (surface nets) into one file rock_wall.bin (format rock-mesh/2, pieces on 64 m tiles, 2 LODs), the island grid recessed under it
//   S4 substrate  zone (S1) + loose / hard / shelter cover from the bake (only where the bake's mask > 0)
//   S6 export     height grids (format height-grid/1) + substrate + descriptor (island.json) carrying ONE world stamp:
//                 md5 of every file, of every input, the tool version and the drift count. Readers refuse a mismatch.
// Inputs are named "<root>:<path>" with an md5 pin; roots come from the manifest's "roots" and can be overridden with --root, so a
// foreign project points the same manifest shape at its own files. A pin that does not match is refused (stale input).
"use strict";
const fs = require("fs"), path = require("path"), zlib = require("zlib"), crypto = require("crypto");
const VERSION = "worldmaker/0.3.0";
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
    // PI (level design R9): 0..1 where a pass's inner reach or its fan reshaped the landform; the bake's dz is faded there (s2)
    return { n: g.n, cell: g.cell, D: Float32Array.from(g.D), Z: Uint8Array.from(g.Z), PI: g.PI ? Float32Array.from(g.PI) : new Float32Array(g.n * g.n), zones: W.ZONES };
  }, v => { const hdr = Buffer.from(JSON.stringify({ n: v.n, cell: v.cell, zones: v.zones }) + "\n");
    return Buffer.concat([Buffer.from(String(hdr.length).padStart(8, "0")), hdr, Buffer.from(v.D.buffer), Buffer.from(v.PI.buffer), Buffer.from(v.Z.buffer)]); },
  b => { const hl = +b.subarray(0, 8).toString(), h = JSON.parse(b.subarray(8, 8 + hl).toString()), N = h.n * h.n, o = 8 + hl, sl = (a, n) => b.buffer.slice(b.byteOffset + a, b.byteOffset + a + n);
    return { ...h, D: new Float32Array(sl(o, N * 4)), PI: new Float32Array(sl(o + N * 4, N * 4)), Z: new Uint8Array(sl(o + N * 8, N)) }; });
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
      const s = r * N + c, d = (N - 1 - r) * N + c, h = -L.D[s] + bf.dz[s] / 100 * (1 - L.PI[s]);   // dz faded where a pass reshaped the landform (R9)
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
    const s = r * N + c, d = (N - 1 - r) * N + c, h = -L.D[s] + bf.dz[s] / 100 * (1 - L.PI[s]), e = Math.abs(h - g[d] / 100);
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
// S3: rock pieces + recessed island grid. Cached by the hash of the ground, flank, options and the two libs.
function s3(man, L, islandBytes, flankBytes, F, cacheDir) {
  const WH = require("./lib/world_height.js"), RW = require("./lib/rock_wall.js");
  const libMd5 = md5(Buffer.concat(["lib/rock_wall.js", "lib/world_height.js"].concat((man.rock.places || []).length ? ["lib/places/place_rock.js", "lib/places/arch.js", "lib/places/arch_checks.js"] : []).map(f => fs.readFileSync(path.join(HERE, f)))));
  const key = sha("s3", VERSION, md5(fs.readFileSync(__filename)), md5(islandBytes), md5(flankBytes), JSON.stringify(man.rock), libMd5);
  const make = () => {
    const toF = (b, scale) => { const h = new Float32Array(b.length / 2); for (let i = 0; i < h.length; i++) h[i] = b.readInt16LE(2 * i) * scale; return h; };
    const isl = { nx: L.n, nz: L.n, cell: L.cell, x0: -L.n * L.cell / 2 + L.cell / 2, z0: -L.n * L.cell / 2 + L.cell / 2, h: toF(islandBytes, 0.01) };
    const c = F.cell, fl = { nx: F.nx, nz: F.ny, cell: c, x0: F.x0 + c / 2, z0: -F.y0 - c / 2 - (F.ny - 1) * c, h: toF(flankBytes, 0.1) };
    const W = WH.make(isl, fl), r = RW.grow(W, man.rock.wall), rc = RW.recess(r, WH, isl, fl, 0.3);
    const island = Buffer.from(islandBytes);   // only the recessed cells are rewritten: every other byte stays
    for (const k of rc.cells) island.writeInt16LE(Math.round(rc.h[k] * 100), 2 * k);
    // R18 place rock: ported Unreal-era place builders (rock.places [{kind: "arch", opts}]) grown on the drawn ground (after the
    // Wall's recess), joined like the Wall (lib/places/place_rock.js) and recessed in turn; their pieces go in the same file
    const placeR = [], placeMeas = [];
    for (const pl of (man.rock.places || [])) {
      const Wp = WH.make({ ...isl, h: toF(island, 0.01) }, fl), gzp = (x, y) => Wp.drawn(x, -y, 2, Wp.LIVE_OX, Wp.LIVE_OZ);
      if (pl.kind !== "arch") throw new Error("rock.places: unknown kind " + pl.kind);
      const A = require("./lib/places/arch.js"), AM = require("./lib/places/arch_checks.js"), PR = require("./lib/places/place_rock.js");
      const res = A.grow(gzp, pl.opts || {}), m = AM.measure(res, gzp), pr = PR.wrap(res, gzp, pl.join);
      const rcp = RW.recess(pr, WH, { ...isl, h: toF(island, 0.01) }, fl, 0.3);
      for (const k of rcp.cells) island.writeInt16LE(Math.round(rcp.h[k] * 100), 2 * k);
      placeR.push(pr); placeMeas.push({ kind: pl.kind, name: pl.name || pl.kind, builder: m, changed_cells: pr.changed, recess_cells: rcp.cells.length }); }
    const W2 = WH.make({ ...isl, h: toF(island, 0.01) }, fl), gz = (x, y) => W2.drawn(x, -y, 2, W2.LIVE_OX, W2.LIVE_OZ);
    // all pieces in ONE file (one store entry, one stamp line): 'AORP', u32 piece count, then per piece i32 lod, tx, ty,
    // u32 vertex count, u32 triangle count, f32 positions, f32 normals, u32 indices, u8 sky (padded to 4)
    const pieces = [], tile = 64, parts = [];
    const rc1 = Object.assign(RW.coarsen(r), { wall: true });
    for (const [lod, field] of [[0, r], [1, rc1]].concat(...placeR.map((pr, q) => [[0, Object.assign(pr, { place: placeMeas[q].name })], [1, Object.assign(RW.coarsen(pr), { place: placeMeas[q].name })]]))) {
      const m0 = RW.mesh(field, gz, 1.0), wc = man.rock.wall, m = field.place ? m0 : RW.fit(m0, lod === 0 ? wc.cap_l0 : wc.cap_l1);   // R21: wall caps (off when unset = today's bytes)
      for (const pc of RW.split(m, tile)) { const nv = pc.pos.length / 3, nt = pc.idx.length / 3, pad = (4 - nv % 4) % 4, b = Buffer.alloc(20 + nv * 24 + nt * 12 + nv + pad);
        b.writeInt32LE(lod, 0); b.writeInt32LE(pc.tx, 4); b.writeInt32LE(pc.ty, 8); b.writeUInt32LE(nv, 12); b.writeUInt32LE(nt, 16); let o = 20;
        for (let i = 0; i < nv * 3; i++, o += 4) b.writeFloatLE(pc.pos[i], o); for (let i = 0; i < nv * 3; i++, o += 4) b.writeFloatLE(pc.nor[i], o); for (let i = 0; i < nt * 3; i++, o += 4) b.writeUInt32LE(pc.idx[i], o);
        // sky per vertex (u8 0/255): nothing solid straight above (from 0.6 m up): the paint's ledge-top test, done here where the field is
        // /3 (R22): an open vertex carries its POND share 128 + 127 x pond (sediment settles where the rock is up-facing AND hollow or
        // sheltered: ledge backs, saddles, chute floors; a convex crown sheds it), 0 = rock overhead
        for (let v = 0; v < nv; v++, o++) { const x = pc.pos[3 * v], y = pc.pos[3 * v + 1]; let open = true; for (let z = pc.pos[3 * v + 2] + 0.6; z < field.grid.z0 + field.grid.nz * field.grid.cs; z += field.grid.cs * 0.5) if (RW.solidAt(field, x, y, z)) { open = false; break; }
          b.writeUInt8(open ? 128 + Math.round(127 * RW.pond(field, x, y, pc.pos[3 * v + 2])) : 0, o); }
        parts.push(b); pieces.push({ lod, tx: pc.tx, ty: pc.ty, tris: nt, part: field === r || field.wall ? undefined : (field.place || undefined) }); } }
    const head = Buffer.alloc(8); head.write("AORP", 0); head.writeUInt32LE(parts.length, 4);
    const file = { name: "rock_wall.bin", bytes: Buffer.concat([head, ...parts]) };
    const meas = RW.measure(r, W2); meas.tris_l1 = pieces.filter(p => p.lod === 1 && !p.part).reduce((a, p) => a + p.tris, 0); meas.tris_l0 = pieces.filter(p => p.lod === 0 && !p.part).reduce((a, p) => a + p.tris, 0);   // as written (after any R21 cap)
    for (let q = 0; q < placeR.length; q++) { const k3 = RW.seam(placeR[q], W2), nm = placeMeas[q].name; Object.assign(placeMeas[q], { seam_outside: k3.outside, trench: k3.trench, tris_l0: pieces.filter(p => p.lod === 0 && p.part === nm).reduce((a, p) => a + p.tris, 0), tris_l1: pieces.filter(p => p.lod === 1 && p.part === nm).reduce((a, p) => a + p.tris, 0) }); }
    if (placeR.length) meas.places = placeMeas;
    return { island, pieces, file, recess: { cells: rc.cells.length, iters: rc.iters, worst_m: rc.worst }, meas, fallen: r.fallen_m3, framework: r.framework_heads ? { heads: r.framework_heads, pruned_m3: r.framework_pruned_m3 } : undefined };
  };
  const enc = v => JSON.stringify({ ...v, island: v.island.toString("base64"), file: { name: v.file.name, bytes: v.file.bytes.toString("base64") } });
  const decf = s => { const v = JSON.parse(s); v.island = Buffer.from(v.island, "base64"); v.file.bytes = Buffer.from(v.file.bytes, "base64"); return v; };
  const v = cacheDir ? cached(cacheDir, key, make, enc, decf) : make();
  const desc = { format: "alien-ocean/rock-mesh/3",   // /3 (R22): the u8 per vertex after the indices = 0 under rock, else 128 + 127 x pond; /2 (R4c, caves) = 0/255 sky
    file: v.file.name,
    note: "'AORP', u32 piece count, then per piece: i32 lod, i32 tx, i32 ty (64 m island tiles), u32 vertex count, u32 triangle count, f32 positions (island frame: x east, y north, z up, sea level 0), f32 normals, u32 indices, u8 per vertex (0 = rock overhead, else 128 + 127 x pond: the sediment share where the rock is up-facing and hollow) padded to 4 bytes; lod 0 = 0.5 m field (near), lod 1 = 1 m (far and the collision); the island grid is recessed under the rock (recess_cells), never holed",
    views: man.rock.wall.views || [],
    envelope: (man.rock.wall.grow && man.rock.wall.grow.envelope) ? true : undefined, ends: man.rock.wall.ends || undefined,   // R14: the wall's growth envelope on (checks E1/E5)
    tile_m: 64, recess_cells: v.recess.cells, recess: v.recess, fallen_m3: v.fallen, framework: v.framework, measures: v.meas,
    pieces: v.pieces };
  return { island: v.island, file: v.file, desc, libMd5 };
}

// S3 heads (0.3.0): the approved Giant Heads coral-tree forest (lib/heads = the Unreal-era builder, unchanged), grown on the build's
// own drawn ground (after the Wall's recess); its own cache entry, so a heads edit leaves the Wall cached and the Wall's bytes alone
function s3h(man, L, islandBytes, flankBytes, subBytes, F, cacheDir, manDir) {
  const WH = require("./lib/world_height.js"), RH = require("./lib/rock_heads.js"), H = man.rock.heads, lib = path.join(HERE, "lib");
  const layoutFile = path.resolve(manDir, H.layout), layoutBytes = fs.readFileSync(layoutFile);
  const feetBytes = H.feet ? fs.readFileSync(path.resolve(manDir, H.feet)) : null;
  const libFiles = ["rock_heads.js", "world_height.js", ...fs.readdirSync(path.join(lib, "heads")).sort().map(f => "heads/" + f)];
  const treeMd5 = md5(Buffer.concat(libFiles.map(f => fs.readFileSync(path.join(lib, f))))), libMd5 = md5(treeMd5 + md5(Buffer.concat(["rubble.js", "debris/debris.js"].map(f => fs.readFileSync(path.join(lib, f))))));
  const key = sha("s3h", VERSION, md5(fs.readFileSync(__filename)), md5(islandBytes), md5(flankBytes), md5(subBytes), JSON.stringify(Object.assign({}, H, { rubble: undefined })), md5(layoutBytes), feetBytes ? md5(feetBytes) : "-", treeMd5);
  const make = () => {
    const toF = (b, scale) => { const h = new Float32Array(b.length / 2); for (let i = 0; i < h.length; i++) h[i] = b.readInt16LE(2 * i) * scale; return h; };
    const isl = { nx: L.n, nz: L.n, cell: L.cell, x0: -L.n * L.cell / 2 + L.cell / 2, z0: -L.n * L.cell / 2 + L.cell / 2, h: toF(islandBytes, 0.01) };
    const c = F.cell, fl = { nx: F.nx, nz: F.ny, cell: c, x0: F.x0 + c / 2, z0: -F.y0 - c / 2 - (F.ny - 1) * c, h: toF(flankBytes, 0.1) };
    // R6: the ground under the forest from the forest's causes (platform, moat, apron), written BEFORE the trees grow on it
    const island = Buffer.from(islandBytes), sub = Buffer.from(subBytes); let gm = null;
    if (H.ground && feetBytes) { gm = RH.ground({ N: L.n, cell: L.cell, x0: isl.x0, h: isl.h, sub }, JSON.parse(layoutBytes), JSON.parse(feetBytes), H.ground);
      for (let k = 0; k < isl.h.length; k++) { const v = Math.round(isl.h[k] * 100); if (v !== island.readInt16LE(2 * k)) island.writeInt16LE(v, 2 * k); } }
    const W = WH.make(isl, fl), gz = (x, y) => W.drawn(x, -y, 2, W.LIVE_OX, W.LIVE_OZ);
    const r = RH.grow(gz, H.opts, layoutFile), m0 = RH.view(r.mesh), m1 = RH.lod1(m0, H.lod1_ratio || 0.08);
    const p = RH.pack([[0, m0], [1, m1]], H.tile_m || 32), meas = RH.measure(m0, gz, r.layout);
    meas.tris_l0 = m0.idx.length / 3; meas.tris_l1 = m1.idx.length / 3; if (gm) meas.ground = Object.assign(gm, RH.groundMeasure(gz, JSON.parse(layoutBytes), JSON.parse(feetBytes), H.ground, sub, L.n));
    return { island, sub, file: { name: "coral_heads.bin", bytes: p.bytes }, pieces: p.pieces, meas };
  };
  const enc = v => JSON.stringify({ ...v, island: v.island.toString("base64"), sub: v.sub.toString("base64"), file: { name: v.file.name, bytes: v.file.bytes.toString("base64") } });
  const decf = s => { const v = JSON.parse(s); v.island = Buffer.from(v.island, "base64"); v.sub = Buffer.from(v.sub, "base64"); v.file.bytes = Buffer.from(v.file.bytes, "base64");; return v; };
  const v = cacheDir ? cached(cacheDir, key, make, enc, decf) : make();
  // R7 rubble clasts: its own cache entry (keyed on the edited ground), so a rubble edit does not regrow the trees
  if (H.rubble && feetBytes) {
    const ck = sha("s3c", VERSION, md5(fs.readFileSync(__filename)), key, JSON.stringify(H.rubble), md5(Buffer.concat(["rubble.js", "debris/debris.js"].map(f => fs.readFileSync(path.join(lib, f))))));
    const mk = () => { const toF = (b, scale) => { const h = new Float32Array(b.length / 2); for (let i = 0; i < h.length; i++) h[i] = b.readInt16LE(2 * i) * scale; return h; };
      const isl = { nx: L.n, nz: L.n, cell: L.cell, x0: -L.n * L.cell / 2 + L.cell / 2, z0: -L.n * L.cell / 2 + L.cell / 2, h: toF(v.island, 0.01) };
      const c = F.cell, fl = { nx: F.nx, nz: F.ny, cell: c, x0: F.x0 + c / 2, z0: -F.y0 - c / 2 - (F.ny - 1) * c, h: toF(flankBytes, 0.1) };
      const W = WH.make(isl, fl), gz = (x, y) => W.drawn(x, -y, 2, W.LIVE_OX, W.LIVE_OZ), RB = require("./lib/rubble.js"), LL = JSON.parse(layoutBytes);
      const lb = RB.library(H.rubble), cl = RB.grow(gz, LL, JSON.parse(feetBytes), lb, Object.assign({ current_from_deg: (H.ground || {}).current_from_deg, sub: v.sub, N: L.n }, H.rubble));
      return { name: "clasts.bin", bytes: RB.pack(lb, cl), meas: RB.measure(cl, lb, LL, v.sub, L.n, gz) }; };
    v.clasts = cacheDir ? cached(cacheDir, ck, mk, c => JSON.stringify({ ...c, bytes: c.bytes.toString("base64") }), t => { const c = JSON.parse(t); c.bytes = Buffer.from(c.bytes, "base64"); return c; }) : mk();
    v.meas = Object.assign({}, v.meas, { clasts: v.clasts.meas });
  }
  const desc = { format: "alien-ocean/coral-mesh/1", file: v.file.name, layout: path.basename(layoutFile),
    note: "'AOCM', u32 piece count, then per piece: i32 lod, i32 tx, i32 ty (tile_m island tiles), u32 vertex count, u32 triangle count, f32 positions (island frame: x east, y north, z up, sea level 0), f32 normals, u32 indices (counter-clockwise seen from outside), u8 x4 per vertex (r, g, b = the builder's own coral colour, sRGB; age 0 young .. 255 oldest), u8 tip per vertex (pale growing tip weight) padded to 4 bytes; lod 0 = the approved builder mesh (near), lod 1 = QEM decimated (far and the collision); trunks sink under the drawn ground (no ground change)",
    source: "Giant Heads builder v56 (Gary 'Keep v56' 12 Nov 2026), lib/heads", views: H.views || [],
    trunks: JSON.parse(layoutBytes).heads.map(h => [h.id, h.x, h.y]),
    clasts: v.clasts ? { format: "alien-ocean/clast-set/1", file: v.clasts.name, note: "'AOCL', u32 piece count; per piece u32 nv, nt, f32 positions (unit diameter, resting on z 0), f32 normals, u32 indices (counter-clockwise), u8 rgb per vertex padded to 4; u32 clast count; per clast 9 f32: piece, x, y, z (base, island frame x east y north z up), yaw about the ground normal, diameter m, ground normal x y z; Debris maker reef_rock pieces shed under the crowns, rolled downslope and downstream, settled without overlap" } : undefined, tile_m: H.tile_m || 32, measures: v.meas, pieces: v.pieces };
  return { island: v.island, sub: v.sub, file: v.file, clasts: v.clasts, desc, libMd5 };
}

function placesOf(rec) {
  return (rec.pins || []).filter(p => p.place && p.place !== "spawn")
    .map(p => ({ name: p.place, x: p.x, y: p.y, r: p.r || 10, ...(p.intent ? { intent: p.intent } : {}) }));
}

// S3c caves (level design R19): the Caves thread's locked rock set (Rift, Blue Hole, skylights, Pillars chamber) ported as rock
// pieces; the island grid pushed under the sheet inside the cells it replaces. Source = project files path (rock.caves.src),
// fetched from Firebase with tools/storage/offload.py get when not in WM_CAVES_DIR / the scratch copy. Cached by ground + options.
function caveSrc(src) {
  const cands = [process.env.WM_CAVES_DIR, "/home/user/scratch/caves/" + path.basename(src)].filter(Boolean);
  for (const d of cands) if (fs.existsSync(path.join(d, "handover_erosion.json"))) return d;
  const to = "/home/user/scratch/caves", r = require("child_process").spawnSync("python3", ["tools/storage/offload.py", "get", src, "--to", to], { cwd: "/mnt/project-files", encoding: "utf8" });
  const d = path.join(to, path.basename(src)); if (!fs.existsSync(path.join(d, "handover_erosion.json"))) throw new Error("caves: source " + src + " not found (" + (r.stderr || "").slice(-300) + ")");
  return d;
}
function s3c(man, islandBytes, cacheDir) {
  const C = require("./lib/caves.js"), Cv = man.rock.caves, dir = caveSrc(Cv.src);
  const srcMd5 = md5(fs.readFileSync(path.join(dir, "handover_erosion.json"))), libMd5 = md5(Buffer.concat(["lib/caves.js"].concat((Cv.extras || []).length ? ["lib/places/pillars.js", "lib/places/pillars_layout_v1.json", "lib/places/colour.js", "lib/heads/islets.js"] : []).map(f => fs.readFileSync(path.join(HERE, f)))));
  const key = sha("s3c", VERSION, md5(islandBytes), JSON.stringify(Cv), srcMd5, libMd5);
  const make = () => { const cv = C.load(dir), isl = Buffer.from(islandBytes), tk = C.tuck(cv, isl, Cv.tuck), r = C.recess(isl, cv, Cv.recess), ex = C.extras(Cv.extras), p = C.pack(cv.meshes.concat(ex), Cv.pack);
    return { island: isl, file: { name: "cave_rock.bin", bytes: p.bytes }, pieces: p.pieces, recess_cells: r.cells.length, worst: r.worst, tucked: tk.moved, tuck_worst: tk.worst, extras: ex.map(e => ({ name: e.name, measures: e.measures })) }; };
  const enc = v => JSON.stringify({ ...v, island: v.island.toString("base64"), file: { name: v.file.name, bytes: v.file.bytes.toString("base64") } });
  const decf = s => { const v = JSON.parse(s); v.island = Buffer.from(v.island, "base64"); v.file.bytes = Buffer.from(v.file.bytes, "base64"); return v; };
  const v = cacheDir ? cached(cacheDir, key, make, enc, decf) : make();
  const desc = { format: "alien-ocean/rock-mesh/2", file: v.file.name, source: Cv.src, source_md5: srcMd5,
    note: "same layout as the rock block (rock-mesh/2, 64 m tiles, sky byte per vertex); lod 0 = the Caves thread's locked sheets and mouth solids (decimated by pack.lod0_ratio), lod 1 = QEM decimated (far and the collision); the island grid is pushed under the sheet inside the replaced cells (recess_cells), never holed",
    views: Cv.views || [], tile_m: 64, recess_cells: v.recess_cells, recess_worst_m: v.worst, tucked_verts: v.tucked, tuck_worst_m: v.tuck_worst, extras: v.extras, pieces: v.pieces };
  return { island: v.island, file: v.file, desc, libMd5 };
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
  // S2b reef flat (R12): microatolls and patch heads grown on the back reef and reef flat (lib/reef_flat.js); fast, no cache
  let reefFlat = null;
  if (man.reef_flat && !a["no-reef-flat"]) { t = Date.now(); const RF = require("./lib/reef_flat.js"), recJ = JSON.parse(rec.bytes);
    // keep-clear: each place's own radius; the spawn adds its swim-out room (no_dunes_r). Other places' no_dunes_r is a dune rule, not a reef one
    // (sargassum's 30+38 m swallowed the whole back-reef bank seen from the spawn). Passes keep their channel plus 20 m.
    const pins = (recJ.pins || []).filter(p => p.place).map(p => ({ x: p.x, y: p.y, r: (p.r || 10) + (p.place === "spawn" ? (p.no_dunes_r || 0) : 0) }))
      .concat((recJ.passes || []).map(p => ({ x: p.x, y: p.y, r: (p.r || 12) + 20 })));
    const isl = i16(Buffer.from(G.height.bytes)), before = Int16Array.from(isl), sub2 = Buffer.from(sub), sub0 = Buffer.from(sub);
    const g = RF.grow(isl, sub2, L.n, pins, man.reef_flat), m = RF.measure(isl, before, sub0, L.n, pins, man.reef_flat);
    reefFlat = { note: "level design R12: microatolls (top at low water, dished, living rim) and domed patch heads grown on the back reef and reef flat; keep-clear: the record's places, passes and the profile's boxes", ...g, ...m, lib: md5(fs.readFileSync(path.join(HERE, "lib/reef_flat.js"))) };
    files["island_1m_cm.i16"] = Buffer.from(isl.buffer, isl.byteOffset, isl.byteLength); files["substrate_1m.rgba"] = sub2; times.s2b_ms = Date.now() - t; }
  // S3 rock (0.2.0): 3-D rock grown on the drawn ground where the profile asks (rock.wall), the island grid recessed under it
  let rock = null;
  if (man.rock && man.rock.wall && !a["no-rock"]) { t = Date.now(); rock = s3(man, L, files["island_1m_cm.i16"], fo, F, cacheDir); times.s3_ms = Date.now() - t;
    files["island_1m_cm.i16"] = rock.island; files[rock.file.name] = rock.file.bytes; }
  let heads = null;
  if (man.rock && man.rock.heads && !a["no-rock"] && !a["no-heads"]) { t = Date.now(); heads = s3h(man, L, files["island_1m_cm.i16"], fo, files["substrate_1m.rgba"], F, cacheDir, manDir); times.s3h_ms = Date.now() - t;
    files["island_1m_cm.i16"] = heads.island; files["substrate_1m.rgba"] = heads.sub; files[heads.file.name] = heads.file.bytes; if (heads.clasts) files[heads.clasts.name] = heads.clasts.bytes; }
  let caves = null;
  if (man.rock && man.rock.caves && !a["no-rock"] && !a["no-caves"]) { t = Date.now(); caves = s3c(man, files["island_1m_cm.i16"], cacheDir); times.s3c_ms = Date.now() - t;
    files["island_1m_cm.i16"] = caves.island; files[caves.file.name] = caves.file.bytes; }
  const out = path.resolve(a.out || res(man.export.dir));
  fs.mkdirSync(out, { recursive: true });
  const stamp = {}; for (const [k, b] of Object.entries(files)) stamp[k] = { md5: md5(b), bytes: b.length };
  const inputs = { record: rec.md5, gen: gen.md5, bake: bake.md5, ground: G.height.md5 };
  if (rock) { inputs.rock_wall = rock.libMd5; inputs.rock_opts = md5(JSON.stringify(man.rock)); }
  if (heads) inputs.rock_heads = heads.libMd5;
  if (caves) inputs.caves = caves.libMd5;
  const world = sha(...Object.keys(stamp).sort().map(k => stamp[k].md5));
  const c = F.cell;
  const desc = { format: "alien-ocean/height-grid/1",
    note: "heights (m, up +, sea level 0) = int16 x scale, little-endian; row = +z (south), col = +x (east); x0/z0 = the corner cell's centre, metres in the island's frame (its square is -300..300); the flank's rows were flipped to match (World Sketch y is north, Godot z is south)",
    grids: [{ file: "island_1m_cm.i16", nx: L.n, nz: L.n, cell: L.cell, x0: -L.n * L.cell / 2 + L.cell / 2, z0: -L.n * L.cell / 2 + L.cell / 2, scale: 0.01 },
            { file: "flank_8m_dm.i16", nx: F.nx, nz: F.ny, cell: c, x0: F.x0 + c / 2, z0: -F.y0 - c / 2 - (F.ny - 1) * c, scale: 0.1 }],
    substrate: { file: "substrate_1m.rgba", channels: "R zone index into zones, G loose x 2/255 m, B hard x 1/255, A shelter x 1/255", zones: L.zones },
    places: placesOf(JSON.parse(rec.bytes)),
    views: man.views || [],
    reef_flat: reefFlat || undefined,   // the profile's landform cameras (island frame), e.g. the Gate pass (R9); the engine's shot tools frame them
    heads: heads ? heads.desc : (man.rock && man.rock.heads ? { off: true, note: "built without heads: the profile's heads cameras only, for before/after shots", views: man.rock.heads.views || [] } : undefined),
    caves: caves ? caves.desc : (man.rock && man.rock.caves ? { off: true, note: "built without caves: the profile's cave cameras only, for before/after shots", views: man.rock.caves.views || [] } : undefined),
    rock: rock ? rock.desc : (man.rock && man.rock.wall ? { off: true, note: "built with --no-rock: the profile's rock cameras only, for before/after shots", views: man.rock.wall.views || [] } : undefined),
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
  if (d.rock && d.rock.file && !wm.files[d.rock.file]) probs.push("rock file " + d.rock.file + " is not stamped");
  if (d.heads && d.heads.file && !wm.files[d.heads.file]) probs.push("heads file " + d.heads.file + " is not stamped");
  if (d.caves && d.caves.file && !wm.files[d.caves.file]) probs.push("caves file " + d.caves.file + " is not stamped");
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
if (require.main === module) { try { main(); } catch (e) { console.error("ERROR " + e.message); if (process.env.WM_STACK) console.error(e.stack); process.exit(3); } }
module.exports = { build, check, VERSION };
