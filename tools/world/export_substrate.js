// Export the World Sketch substrate record for the Godot open world (open world streaming thread, all-angles look r3, 5 Dec 2026).
// PORT, not new work: zones come from the World Sketch generator (world/sketch/gen.js + rec500.json, ZONES = lagoon, back reef,
// reef flat, fore reef, wall and talus, deep, pass, land, pinned) and the cover from the erosion bake (world/erosion/handover/
// island_erosion_1m.json: loose 0..2 m, hard 0..1, shelter 0..1, mask). The island height grid the game reads (assets/world/island/
// island_1m_cm.i16) IS gen.js depth + the bake's dz (checked here: mean |diff| must stay under 2 cm), so the two records line up.
// Output: substrate_1m.rgba (600 x 600 x 4 bytes, rows = +z south like island_1m_cm.i16): R zone index, G loose (x 2/255 m),
// B hard (x 1/255), A shelter (x 1/255). Per the bake's note, loose and hard count only where mask > 0 (elsewhere 0 here, and the
// zone decides the substrate).
// Usage: node tools/world/export_substrate.js <project files root> <out dir>
"use strict";
const fs = require("fs"), path = require("path"), zlib = require("zlib");
const root = process.argv[2] || "/mnt/project-files", out = process.argv[3] || "engine/godot/assets/world/island";
const WG = require(path.join(root, "world/sketch/gen.js"));
const rec = JSON.parse(fs.readFileSync(path.join(root, "world/sketch/rec500.json")));
const g = WG.generate(rec, 1.0);
if (g.n !== 600 || g.cell !== 1) throw new Error("want a 600 x 600 grid at 1 m, got " + g.n + " at " + g.cell);
const bake = JSON.parse(fs.readFileSync(path.join(root, "world/erosion/handover/island_erosion_1m.json")));
function dec(s) { let b = Buffer.from(s, "base64"); try { b = zlib.gunzipSync(b); } catch (e) {} return b; }
const isl = bake.island;
const dz = new Int16Array(dec(isl.dz_cm).buffer.slice(0)), loose = dec(isl.loose_u8), hard = dec(isl.hard_u8),
      shelter = dec(isl.shelter_u8), mask = dec(isl.mask_u8);
const N = 600, res = Buffer.alloc(N * N * 4);
// gen.js rows run y from south (north up the page = +y); the game's grids run row = +z (south): flip rows
const hgame = fs.readFileSync(path.join(out, "island_1m_cm.i16"));
let diff = 0;
for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
  const s = r * N + c, d = (N - 1 - r) * N + c;
  const h = -g.D[s] + dz[s] / 100;
  diff += Math.abs(h - hgame.readInt16LE(d * 2) / 100);
  const m = mask[s] > 0;
  res[d * 4] = g.Z[s]; res[d * 4 + 1] = m ? loose[s] : 0; res[d * 4 + 2] = m ? hard[s] : 0; res[d * 4 + 3] = shelter[s];
}
diff /= N * N;
console.log("height check vs island_1m_cm.i16: mean |diff| " + diff.toFixed(4) + " m");
if (diff > 0.02) throw new Error("the generator and the game's height grid disagree: not the same ground");
fs.writeFileSync(path.join(out, "substrate_1m.rgba"), res);
const counts = new Array(WG.ZONES.length).fill(0); for (let k = 0; k < N * N; k++) counts[res[k * 4]]++;
console.log("zones:", WG.ZONES.map((z, i) => z + " " + counts[i]).join(", "));
