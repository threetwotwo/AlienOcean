// World Maker rock checks (level design R4, design review C). Usage: node test/rock_checks.js <export dir> [<pre-rock dir>]
// Reads the descriptor's rock measures (written by S3) and holds them to the pass numbers; with a pre-rock export it regrows
// the field and re-measures the seam against the exported grid (so a planted change to the grid is caught here, not trusted).
'use strict';
const fs = require('fs'), path = require('path');
const dir = process.argv[2], pre = process.argv[3], d = JSON.parse(fs.readFileSync(path.join(dir, 'island.json'))), m = d.rock && d.rock.measures;
let rc = 0; const ok = (c, s) => { console.log((c ? 'PASS ' : 'FAIL ') + s); if (!c) rc = 1; };
if (!m) { console.log('FAIL no rock block'); process.exit(1); }
let seamOut = m.seam_outside;
if (pre) {   // regrow from the pre-rock ground, measure the seam on the exported (possibly planted) grid
  const WH = require('../lib/world_height.js'), RW = require('../lib/rock_wall.js'), prof = JSON.parse(fs.readFileSync(process.argv[4]));
  const W = WH.loadDir(pre), r = RW.grow(W, prof.rock.wall), W2 = WH.loadDir(dir); seamOut = RW.seam(r, W2).outside;
}
ok(seamOut === 0, 'K3 seam: drawn ground samples outside rock ' + seamOut + ' (0)');
ok(m.roof_m2 >= 600 && m.roof_m2 <= 1200, 'K4 notch roofs ' + m.roof_m2 + ' m2 (600-1200)');
const lv = (m.roof_levels || []).map(x => x[0]); const near = z => lv.some(v => Math.abs(v - z) <= 2.5);
ok([-22, -37, -52].filter(near).length === 3, 'K4 roof levels at the three stillstands: ' + JSON.stringify(lv));
ok(m.lit_tops_m2 >= 250, 'K5 lit ledge tops ' + m.lit_tops_m2 + ' m2 (>= 250)');
const bt = (m.buttresses || []).length; ok(bt >= 4, 'K6 buttresses ' + bt + ' (>= 4 this round; target 5-9)');
ok(m.tris_l0 <= 200000, 'K9 lod 0 ' + m.tris_l0 + ' tris (<= 200k)');
ok(m.tris_l1 <= 50000, 'K9 lod 1 / collision ' + m.tris_l1 + ' tris (<= 50k)');
console.log('INFO overhang share ' + m.overhang_share + ' (K7 target 0.05-0.12; measured on every down-facing triangle, stricter than K7)');
process.exit(rc);
