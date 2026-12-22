// World Maker rock checks (level design R4, design review C). Usage: node test/rock_checks.js <export dir> [<pre-rock dir>]
// Reads the descriptor's rock measures (written by S3) and holds them to the pass numbers; with a pre-rock export it regrows
// the field and re-measures the seam against the exported grid (so a planted change to the grid is caught here, not trusted).
'use strict';
const fs = require('fs'), path = require('path');
const dir = process.argv[2], pre = process.argv[3], d = JSON.parse(fs.readFileSync(path.join(dir, 'island.json'))), m = d.rock && d.rock.measures;
let rc = 0; const ok = (c, s) => { console.log((c ? 'PASS ' : 'FAIL ') + s); if (!c) rc = 1; };
if (!m) { console.log('FAIL no rock block'); process.exit(1); }
let seamOut = m.seam_outside, trench = m.trench;
if (pre) {   // regrow from the pre-rock ground, measure the seam on the exported (possibly planted) grid
  const WH = require('../lib/world_height.js'), RW = require('../lib/rock_wall.js'), prof = JSON.parse(fs.readFileSync(process.argv[4]));
  const W = WH.loadDir(pre), r = RW.grow(W, prof.rock.wall), W2 = WH.loadDir(dir); const k3 = RW.seam(r, W2); seamOut = k3.outside; trench = k3.trench;
}
// K2 closed: no open mesh edge of lod 0 above the drawn ground (tile seams excepted: pieces are cut on the 64 m grid)
{ const WH = require('../lib/world_height.js'), W = WH.loadDir(dir), b = fs.readFileSync(path.join(dir, d.rock.file)); let o = 8, open = 0;
  for (let p = 0, n = b.readUInt32LE(4); p < n; p++) { const lod = b.readInt32LE(o), nv = b.readUInt32LE(o + 12), nt = b.readUInt32LE(o + 16); o += 20; const P = o; o += nv * 24; const I = o; o += nt * 12; o += nv + (4 - nv % 4) % 4; if (lod) continue;
    const E = new Map(); for (let t = 0; t < nt; t++) for (let e = 0; e < 3; e++) { const a = b.readUInt32LE(I + 12 * t + 4 * e), c = b.readUInt32LE(I + 12 * t + 4 * ((e + 1) % 3)), k = a < c ? a * 4294967296 + c : c * 4294967296 + a; E.set(k, (E.get(k) || 0) + 1); }
    for (const [k, c] of E) { if (c !== 1) continue; const a = Math.floor(k / 4294967296), e = k % 4294967296, v = q => b.readFloatLE(P + 4 * q);
      const x = (v(3 * a) + v(3 * e)) / 2, y = (v(3 * a + 1) + v(3 * e + 1)) / 2, z = (v(3 * a + 2) + v(3 * e + 2)) / 2;
      if (Math.abs(x / 64 - Math.round(x / 64)) * 64 < 0.6 || Math.abs(y / 64 - Math.round(y / 64)) * 64 < 0.6) continue;
      if (z > W.drawn(x, -y, 2, W.LIVE_OX, W.LIVE_OZ) + 0.1) { open++; if (process.env.K2_WHERE && open < 12) console.log('open edge', x.toFixed(1), y.toFixed(1), z.toFixed(1)); } } }
  ok(open === 0, 'K2 closed: open lod 0 edges above the ground ' + open + ' (0)'); }
// E1 / E5 (level design R14, design r14/design_review.md): no level spur tops (the R4b clip at grow.top left 291 m2 of flat at
// -10 m) and no flat wall ends (the o.ends planes left 142 + 137 m2 of y-facing wall). Only when the profile turns the envelope on.
{ const b = fs.readFileSync(path.join(dir, d.rock.file)); let o = 8, flat = 0; const side = {};
  for (let p = 0, n = b.readUInt32LE(4); p < n; p++) { const lod = b.readInt32LE(o), nv = b.readUInt32LE(o + 12), nt = b.readUInt32LE(o + 16); o += 20; const P = o; o += nv * 24; const I = o; o += nt * 12; o += nv + (4 - nv % 4) % 4; if (lod) continue;
    const v = (a, q) => b.readFloatLE(P + 12 * a + 4 * q);
    for (let t = 0; t < nt; t++) { const A = [0, 1, 2].map(e => b.readUInt32LE(I + 12 * t + 4 * e)).map(a => [v(a, 0), v(a, 1), v(a, 2)]);
      const u = [0, 1, 2].map(q => A[1][q] - A[0][q]), w = [0, 1, 2].map(q => A[2][q] - A[0][q]), nn = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]];
      const l = Math.hypot(...nn) || 1, cz = (A[0][2] + A[1][2] + A[2][2]) / 3, cy = (A[0][1] + A[1][1] + A[2][1]) / 3;
      const cx = (A[0][0] + A[1][0] + A[2][0]) / 3; if (cx < 200) continue;   // the Wall only (places have their own checks)
      if (Math.abs(nn[2]) / l >= 0.97 && cz > -10.6 && cz < -9.4) flat += l / 2;
      if (Math.abs(nn[1]) / l > 0.9) { const yy = Math.round(cy / 2) * 2; side[yy] = (side[yy] || 0) + l / 2; } } }
  const env = d.rock.envelope; const ends = d.rock.ends || [-52, 88];
  const endMax = Math.max(0, ...Object.entries(side).filter(([y]) => Math.min(Math.abs(y - ends[0]), Math.abs(y - ends[1])) <= 2).map(e => e[1]));
  if (env) { ok(flat <= 30, 'E1 level spur tops at -10 m ' + Math.round(flat) + ' m2 (<= 30; was 291)'); ok(endMax <= 40, 'E5 flat wall end ' + Math.round(endMax) + ' m2 per 2 m (<= 40; was 142)'); }
  else console.log('INFO envelope off: E1 flat ' + Math.round(flat) + ' m2, E5 end ' + Math.round(endMax) + ' m2'); }
ok(seamOut === 0, 'K3 seam: drawn ground samples outside rock ' + seamOut + ' (0)');
ok(trench === 0, 'K3b no trench: ground lowered > 0.1 m within 2 m outside the rock ' + trench + ' (0; was 1,749 before the 7 m skirt, reef life R1 11 Dec)');
// K4 roofs: the R4 notch roofs 600-1200 m2; a framework wall (R21) also roofs every plate shelf and head belly the critics asked for
// (round 2 blind win: plates tie the lobes into one wall), so its bound is 600-2600 m2 with the overhang share F7 (wall_form.js) 0.12-0.30
{ const hi = d.rock.framework ? 2600 : 1200; ok(m.roof_m2 >= 600 && m.roof_m2 <= hi, 'K4 roofs ' + m.roof_m2 + ' m2 (600-' + hi + (d.rock.framework ? ', framework wall' : '') + ')'); }
const lv = (m.roof_levels || []).map(x => x[0]); const near = z => lv.some(v => Math.abs(v - z) <= 2.5);
ok([-22, -37, -52].filter(near).length === 3, 'K4 roof levels at the three stillstands: ' + JSON.stringify(lv));
ok(m.lit_tops_m2 >= 250, 'K5 lit ledge tops ' + m.lit_tops_m2 + ' m2 (>= 250)');
const bt = (m.buttresses || []).length; ok(bt >= 4, 'K6 buttresses ' + bt + ' (>= 4 this round; target 5-9)');
// R18 places (ported Unreal-era builders, lib/places): the builder's own pass checks on the game's ground + the Wall's join checks
for (const p of (m.places || [])) { const B = p.builder || {}, H = B.hero || {}, n = p.name;
  ok(B.swim === true, n + ' A1 swim-through (3 m sphere, slot to fore reef) ' + B.swim);
  ok(B.bridge_len >= 5 && B.bridge_len <= 12, n + ' A2 bridge length ' + B.bridge_len + ' m (5-12)');
  ok(B.floor >= -18 && B.floor <= -15, n + ' A3 hero floor ' + B.floor + ' m (-16.5 +- 1.5)');
  ok(B.open_w >= 10 && B.open_h >= 10, n + ' H1 portal ' + B.open_w + ' x ' + B.open_h + ' m (>= 10 x 10)');
  ok(B.light >= 0.3, n + ' A5 light ' + B.light + ' (>= 0.3)');
  ok(Math.max(H.spur_E || 0, H.spur_W || 0) >= 8 && Math.min(H.spur_E || 0, H.spur_W || 0) >= 3, n + ' H4 spurs ' + H.spur_E + ' / ' + H.spur_W + ' m (one >= 8, other >= 3)');
  ok(p.seam_outside === 0, n + ' K3 seam ' + p.seam_outside + ' (0)');
  ok(p.trench <= 5, n + ' K3b trench samples ' + p.trench + ' (<= 5; the Wall holds 0)');
  ok(p.tris_l0 <= 60000 && p.tris_l1 <= 16000, n + ' budget lod0 ' + p.tris_l0 + ' / lod1 ' + p.tris_l1 + ' (<= 60k / 16k; never in one view with the Wall)');
  if (B.bridge_thick < 2) console.log('INFO ' + n + ' A2 bridge thickness ' + B.bridge_thick + ' m (old spec 2-5)'); if ((H.face_h || 0) < 12) console.log('INFO ' + n + ' H2 face ' + H.face_h + ' m (old spec >= 12)'); }
ok(m.tris_l0 <= 215000, 'K9 lod 0 ' + m.tris_l0 + ' tris (<= 215k: 200k + the 7 m skirt over the reef top, 11 Dec)');
ok(m.tris_l1 <= 50000, 'K9 lod 1 / collision ' + m.tris_l1 + ' tris (<= 50k)');
console.log('INFO overhang share ' + m.overhang_share + ' (K7 target 0.05-0.12; measured on every down-facing triangle, stricter than K7)');
process.exit(rc);
