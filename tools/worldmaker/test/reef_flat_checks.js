// World Maker reef flat checks (level design R12). Usage: node test/reef_flat_checks.js <export dir>
// Q1 relief: local relief (7 m sd) p50 over the grown zones >= 0.35 m (it was 0.13 m, a table); Q2 cover 0.10-0.40 of the eligible flat
// (patches with sand between); Q3 highest grown top <= -0.5 m (never awash); Q4 keep-clear ground untouched; Q5 enough colonies to read as a field.
'use strict';
const fs = require('fs'), path = require('path'), d = JSON.parse(fs.readFileSync(path.join(process.argv[2], 'island.json'))), m = d.reef_flat;
let rc = 0; const ok = (c, s) => { console.log((c ? 'PASS ' : 'FAIL ') + s); if (!c) rc = 1; };
if (!m) { console.log('FAIL no reef_flat block'); process.exit(1); }
ok(m.relief_p50 >= 0.35, `Q1 reef flat relief p50 ${m.relief_p50} m (>= 0.35; was 0.13)`);
ok(m.cover >= 0.10 && m.cover <= 0.40, `Q2 grown cover ${m.cover} of ${m.eligible_m2} m2 (0.10-0.40)`);
ok(m.z_max <= -0.5, `Q3 highest grown top ${m.z_max} m (<= -0.5)`);
ok(m.clear_changed === 0, `Q4 keep-clear cells changed ${m.clear_changed} (0)`);
ok(m.colonies >= 300, `Q5 colonies ${m.colonies} (>= 300), microatolls ${m.microatolls}`);
process.exit(rc);
