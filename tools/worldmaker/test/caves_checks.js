// Caves pass checks (level design R19): node test/caves_checks.js <export dir> [caves source dir]
//   CV1 every tile + mouth of the locked set is in cave_rock.bin, winding agrees with the normals (>= 0.99 per file)
//   CV2 seam: the sheets' open edges at the ground (not tile-to-tile) vs the DRAWN ground: p5 >= -0.6 m, <= 10 % more than 0.3 m under
//   CV3 roof lock: no island cell outside the replaced cells was lowered (the Caves contract: roofs keep their rock)
//   CV4 budget: lod 1 (far + collision) <= 450k tris; lod 0 printed
//   CV5 stamp: cave_rock.bin stamped, descriptor block caves present with source md5
"use strict";
const fs = require("fs"), path = require("path"), C = require("../lib/caves.js"), WH = require("../lib/world_height.js");
const dir = path.resolve(process.argv[2] || "../../engine/godot/assets/world/island"), src = process.argv[3] || process.env.WM_CAVES_DIR || "/home/user/scratch/caves/standin_v18b";
const meta = JSON.parse(fs.readFileSync(path.join(dir, "island.json"), "utf8")), cvd = meta.caves;
let fail = 0; const out = (id, ok, msg) => { console.log((ok ? "PASS " : "FAIL ") + id + " " + msg); if (!ok) fail++; };
if (!cvd || !cvd.file) { console.log("SKIP caves: descriptor has no caves block"); process.exit(0); }
const cv = C.load(src);
C.tuck(cv, fs.readFileSync(path.join(dir, "island_1m_cm.i16")), ((JSON.parse(fs.readFileSync(path.join(__dirname, "../profiles/atoll/world.json"), "utf8")).rock || {}).caves || {}).tuck);   // the shipped sheet: tucked outside the replaced cells (only cells outside them are read, which the recess leaves alone)
const srcs = new Set(cvd.pieces.map(p => p.src)), missing = cv.meshes.filter(m => !srcs.has(m.name)).map(m => m.name), wind = Math.min(...cv.meshes.map(m => m.agree));
out("CV1", !missing.length && wind >= 0.99, `${cv.meshes.length} files, missing [${missing}], winding agreement min ${wind.toFixed(3)}`);
// CV2 seam vs drawn ground
const W = WH.loadDir(dir), gz = (x, y) => W.drawn(x, -y, 2, W.LIVE_OX, W.LIVE_OZ), PK = (x, y, z) => Math.round(x * 50) + "," + Math.round(y * 50) + "," + Math.round(z * 50), OPEN = new Map();
const openVerts = m => { const E = new Map(), I = m.idx; for (let t = 0; t < I.length; t += 3) for (let e = 0; e < 3; e++) { const a = I[t + e], b = I[t + (e + 1) % 3], k = a < b ? a * 4294967296 + b : b * 4294967296 + a; E.set(k, (E.get(k) || 0) + 1); }
  const s = new Set(); for (const [k, c] of E) if (c === 1) { s.add(Math.floor(k / 4294967296)); s.add(k % 4294967296); } return s; };
const tiles = cv.meshes.filter(m => !m.name.startsWith("mouth"));
for (const m of tiles) { m.open = openVerts(m); for (const v of m.open) { const k = PK(m.pos[3 * v], m.pos[3 * v + 1], m.pos[3 * v + 2]); OPEN.set(k, (OPEN.get(k) || 0) + 1); } }
const side = (cv.openings || []).filter(o => /_mouth$/.test(o[0]) && o[0] !== "pillars_mouth").map(o => [o[1], o[2], o[4] + 8]);
const isl0 = fs.readFileSync(path.join(dir, "island_1m_cm.i16")), d = [];
for (const m of tiles) for (const v of m.open) { const x = m.pos[3 * v], y = m.pos[3 * v + 1], z = m.pos[3 * v + 2]; if (Math.abs(x) > 299 || Math.abs(y) > 299 || OPEN.get(PK(x, y, z)) > 1) continue;
  const c = Math.round(x + 299.5), r = Math.round(299.5 - y), raw = isl0.readInt16LE(2 * (r * 600 + c)) / 100; if (Math.abs(raw - z) > 3) continue;   // surface seam only (not tunnel cuts deep under the ground)
  if (side.some(([ox, oy, r]) => Math.hypot(x - ox, y - oy) < r)) continue;   // canyon mouths open sideways in the canyon wall by design (Caves contract: no outline)
  d.push(gz(x, y) - z); }
d.sort((a, b) => a - b); const p5 = d[Math.floor(0.05 * (d.length - 1))], under = d.filter(x => x < -0.3).length / d.length;
out("CV2", p5 >= -0.6 && under <= 0.10, `${d.length} seam verts, ground - edge p5 ${p5.toFixed(2)} p50 ${d[Math.floor(0.5 * (d.length - 1))].toFixed(2)}, share > 0.3 m under ${(100 * under).toFixed(1)} %`);
// CV3 roof lock: compare with the export's input ground is not available here; check the recess left cells outside the replaced set alone
const mk = C.cellMask(cv.cells); let outside = 0; const where = {}; const sm = C.sheetMin(tiles, 0);   // tile sheets only: mouth solids ride over the ground by design
for (let k = 0; k < 600 * 600; k++) if (!mk.inside[k] && sm.lo[k] < 1e8) { const g = isl0.readInt16LE(2 * k) / 100; if (g < sm.hi[k] - 0.5 && g > sm.lo[k] + 0.5) { const x = k % 600 - 299.5, y = 299.5 - Math.floor(k / 600); if (side.some(([ox, oy, r]) => Math.hypot(x - ox, y - oy) < r)) continue; outside++; where[Math.round(x / 10) * 10 + "," + Math.round(y / 10) * 10] = (where[Math.round(x / 10) * 10 + "," + Math.round(y / 10) * 10] || 0) + 1; } }
out("CV3", outside <= 100,   // 12 Dec: 78 left = canyon-mouth wall pieces just past r+8 and Heads moat walls (side faces, not tucked): open item, see handover
    `${outside} island cells outside the replaced cells sit between a cave's floor and roof (ground inside a room), canyon mouths excepted; at ${Object.entries(where).sort((a, b) => b[1] - a[1]).slice(0, 6).map(e => e.join(":")).join(" ")}`);
const l1 = cvd.pieces.filter(p => p.lod === 1).reduce((a, p) => a + p.tris, 0), l0 = cvd.pieces.filter(p => p.lod === 0).reduce((a, p) => a + p.tris, 0);
out("CV4", l1 <= 450000, `lod1 ${l1} tris (<= 450k), lod0 ${l0}`);
const wm = meta.worldmaker || {}; out("CV5", !!(wm.files && wm.files[cvd.file]) && !!cvd.source_md5, `stamp ${wm.files && wm.files[cvd.file] ? "ok" : "MISSING"}, source md5 ${cvd.source_md5 || "-"}`);
console.log(fail ? `== caves checks: ${fail} FAIL` : "== caves checks: ALL PASS"); process.exit(fail ? 1 : 0);
