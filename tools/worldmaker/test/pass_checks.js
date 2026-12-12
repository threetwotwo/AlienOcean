// World Maker pass checks (level design R9, plans/level_design/r9/design_review.md): the Gate's channel through the back reef
// and its flood-tide fan. Usage: node test/pass_checks.js <export dir> <reference export dir (same world without passes[0].inner)>
// P2 footprint, P3 sill (thalweg), P4 width, P5 fan, P6 places unchanged. P1 (identity without inner) is run_tests.sh's W2b.
'use strict';
const fs = require('fs'), path = require('path');
const [dir, ref] = process.argv.slice(2), N = 600;
const rd = d => { const b = fs.readFileSync(path.join(d, 'island_1m_cm.i16')); return new Int16Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); };
const A = rd(dir), B = rd(ref), idx = (x, y) => Math.round(-y + 299.5) * N + Math.round(x + 299.5);
const za = (x, y) => A[idx(x, y)] / 100, zb = (x, y) => B[idx(x, y)] / 100;
let rc = 0; const ok = (c, s) => { console.log((c ? 'PASS ' : 'FAIL ') + s); if (!c) rc = 1; };
// P2 footprint
let ch = 0, outside = 0; const box = [-210, -115, 0, 85];
for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) { const k = r * N + c; if (A[k] === B[k]) continue; ch++; const x = c - 299.5, y = 299.5 - r;
  if (x < box[0] || x > box[1] || y < box[2] || y > box[3]) outside++; }
ok(ch > 0 && ch <= 4000 && outside === 0, `P2 footprint: ${ch} cells changed (<= 4,000), ${outside} outside x ${box[0]}..${box[1]} y ${box[2]}..${box[3]} (0)`);
const fl = f => fs.readFileSync(path.join(f, 'flank_8m_dm.i16'));
ok(Buffer.compare(fl(dir), fl(ref)) === 0, 'P2 flank file unchanged');
// P3 sill: stations every 2 m along x from the rim crest to the apron back; across y 10..90. P4 width: the new inner reach
// (x -198..-168; the Gate's own meander through the rim crosses an x station twice, so it is checked by P4b instead)
let worstT = -99, worstAt = 0, wmin = 99, wmax = 0;
for (let x = -232; x <= -168; x += 2) { if (x < -198) { let b = 99; for (let y = 10; y <= 90; y++) b = Math.min(b, za(x, y)); if (b > worstT) { worstT = b; worstAt = x; } continue; } let b = 99, by = 0; for (let y = 10; y <= 90; y++) { const v = za(x, y); if (v < b) { b = v; by = y; } }
  if (b > worstT) { worstT = b; worstAt = x; }
  let w = 0; for (let y = by; y <= 90 && za(x, y) < -6; y++) w++; for (let y = by - 1; y >= 10 && za(x, y) < -6; y--) w++;
  wmin = Math.min(wmin, w); wmax = Math.max(wmax, w); }
ok(worstT <= -6.0, `P3 sill: shallowest thalweg ${worstT.toFixed(2)} m at x ${worstAt} (<= -6.0; crest to apron back)`);
ok(wmin >= 12 && wmax <= 40, `P4 width at -6 m over the inner reach: ${wmin}-${wmax} m (12-40; R11 throat at the rim may pinch below the R9 15 m, P4b keeps a 7 m swimmer route)`);
// P4b a swimmer's route: the -6 m region shrunk by a 7 m disc still links the open sea at the Gate (-256, 48) to the apron back
{ const deep = new Uint8Array(N * N), R = 3.5; for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) deep[r * N + c] = A[r * N + c] < -600 ? 1 : 0;
  const core = new Uint8Array(N * N); for (let r = 4; r < N - 4; r++) for (let c = 4; c < N - 4; c++) { let all = 1; for (let b = -4; b <= 4 && all; b++) for (let a = -4; a <= 4; a++) if (a * a + b * b <= R * R && !deep[(r + b) * N + c + a]) { all = 0; break; } core[r * N + c] = all; }
  const st = [idx(-256, 48)], seen = new Uint8Array(N * N); let far = -999; if (core[st[0]]) seen[st[0]] = 1; else st.pop();
  while (st.length) { const k = st.pop(), x = k % N - 299.5, y = 299.5 - Math.floor(k / N); if (y >= 0 && y <= 90) far = Math.max(far, x); if (x < -262 || x > -150 || y < 0 || y > 95) continue;
    for (const d of [1, -1, N, -N]) { const q = k + d; if (!seen[q] && core[q]) { seen[q] = 1; st.push(q); } } }
  ok(far >= -170, `P4b route: a 7 m disc swims at -6 m from the Gate to x ${far.toFixed(1)} (>= -170, the apron back)`); }
// P5 fan: cells raised >= 0.5 m against the reference, lagoon side of the apron (x > -175)
let fan = 0, top = -99, land = 0, steep = 0, face = 0, smax = 0;
for (let r = 1; r < N - 1; r++) for (let c = 1; c < N - 1; c++) { const k = r * N + c, x = c - 299.5; if (A[k] > 0 && B[k] <= 0) land++;
  if (x < -175 || (A[k] - B[k]) < 50) continue; fan++; top = Math.max(top, A[k] / 100);
  const gx = (A[k + 1] - A[k - 1]) / 200, gy = (A[k + N] - A[k - N]) / 200; const sd = Math.atan(Math.hypot(gx, gy)) * 180 / Math.PI; smax = Math.max(smax, sd); if (sd > 35) steep++; if (sd >= 20) face++; }
{ let sx = 0, sy = 0, n = 0; const fc = []; for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) { const k = r * N + c, x = c - 299.5; if (x < -175 || (A[k] - B[k]) < 50) continue; const y = 299.5 - r; fc.push([x, y]); sx += x; sy += y; n++; }
  if (n) { const cx = sx / n, cy = sy / n, rb = new Array(36).fill(0); for (const [x, y] of fc) { const b = Math.floor((Math.atan2(y - cy, x - cx) + Math.PI) / (2 * Math.PI) * 36) % 36; rb[b] = Math.max(rb[b], Math.hypot(x - cx, y - cy)); }
    const v = rb.filter(q => q > 0), m = v.reduce((a, q) => a + q, 0) / v.length, sd = Math.sqrt(v.reduce((a, q) => a + (q - m) * (q - m), 0) / v.length);
    ok(sd / m >= 0.15, `P5 fan outline lobate: radial sd/mean ${(sd / m).toFixed(2)} (>= 0.15; a smooth arc reads as drawn)`); } }
ok(fan >= 300 && fan <= 1500, `P5 fan: ${fan} m2 raised >= 0.5 m (300-1,500)`);
ok(top >= -2.0 && top <= -1.0, `P5 shoal crest ${top.toFixed(2)} m (-2.0..-1.0: breaks the lagoon horizon from a swimmer's eye, never awash; critic r9)`);
ok(face >= 40, `P5 slip face: ${face} m2 at 20 deg or more (>= 40; a flood shoal ends in an avalanche face)`);
ok(land === 0, `P5 new cells above sea level: ${land} (0)`);
ok(steep === 0, `P5 shoal sand at or under 35 deg (carbonate sand repose): ${steep} steeper cells (0), max ${smax.toFixed(0)} deg`);
// P6 places: unchanged within 14 m of the Gate pin and 12 m of the spawn
let p6 = 0; for (const [px, py, pr] of [[-222, 48, 14], [-160, 0, 12]]) for (let y = py - pr; y <= py + pr; y++) for (let x = px - pr; x <= px + pr; x++)
  if (Math.hypot(x - px, y - py) <= pr && A[idx(x, y)] !== B[idx(x, y)]) p6++;
ok(p6 === 0, `P6 Gate and spawn ground unchanged: ${p6} cells differ (0)`);
process.exit(rc);
