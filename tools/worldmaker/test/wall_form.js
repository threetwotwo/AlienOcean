#!/usr/bin/env node
// Outer Wall FORM checks (level design R21, Fable design plans/level_design/r21/design_review.md, section 4). Measured on the
// Wall's lod 0 mesh (rock_wall.bin, pieces with x > 200; seaward = +x, along = y, up = z). Written before round 1 is built.
// Usage: node test/wall_form.js <export dir> [--json] [--base <baseline json>]   (no thresholds until the baseline is frozen: --gate applies them)
// F1 planar sheets, F2 vertical creases, F3 medium-tier outline, F6 ledges, F7 overhang, F9 one body. F4/F5 need the outline series
// (F5 reported from F3 bands), F8 needs frames (coherence shots) and lives with the A/B.
'use strict';
const fs = require('fs'), path = require('path');
const args = process.argv.slice(2), dir = args.find(a => !a.startsWith('--')), json = args.includes('--json'), gate = args.includes('--gate');
const d = JSON.parse(fs.readFileSync(path.join(dir, 'island.json'))), b = fs.readFileSync(path.join(dir, d.rock.file));
// ---- load + weld lod 0 (tiles are cut on the 64 m grid, so the same edge sits in two pieces)
const P = [], T = [], SKY = [], key = new Map();
const vid = (x, y, z) => { const k = Math.round(x * 200) + ',' + Math.round(y * 200) + ',' + Math.round(z * 200); let i = key.get(k); if (i === undefined) { i = P.length / 3; P.push(x, y, z); key.set(k, i); } return i; };
{ let o = 8; for (let p = 0, n = b.readUInt32LE(4); p < n; p++) { const lod = b.readInt32LE(o), nv = b.readUInt32LE(o + 12), nt = b.readUInt32LE(o + 16); o += 20; const PP = o; o += nv * 24; const I = o; o += nt * 12; const S = o; o += nv + ((4 - nv % 4) % 4);
  if (lod !== 0) continue; const map = new Int32Array(nv), keep = new Uint8Array(nv);
  for (let v = 0; v < nv; v++) { const x = b.readFloatLE(PP + 12 * v), y = b.readFloatLE(PP + 12 * v + 4), z = b.readFloatLE(PP + 12 * v + 8); keep[v] = x > 200 ? 1 : 0; map[v] = vid(x, y, z); SKY[map[v]] = b[S + v] / 255; }
  for (let t = 0; t < nt; t++) { const a = b.readUInt32LE(I + 12 * t), c = b.readUInt32LE(I + 12 * t + 4), e = b.readUInt32LE(I + 12 * t + 8); if (!(keep[a] && keep[c] && keep[e])) continue; const A = map[a], C = map[c], E = map[e]; if (A !== C && C !== E && A !== E) T.push(A, C, E); } } }
const nt = T.length / 3, N = new Float64Array(nt * 3), AR = new Float64Array(nt), CEN = new Float64Array(nt * 3);
for (let t = 0; t < nt; t++) { const a = 3 * T[3 * t], c = 3 * T[3 * t + 1], e = 3 * T[3 * t + 2], u = [P[c] - P[a], P[c + 1] - P[a + 1], P[c + 2] - P[a + 2]], w = [P[e] - P[a], P[e + 1] - P[a + 1], P[e + 2] - P[a + 2]];
  const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], l = Math.hypot(...n) || 1e-12; AR[t] = l / 2; for (let q = 0; q < 3; q++) { N[3 * t + q] = n[q] / l; CEN[3 * t + q] = (P[a + q] + P[c + q] + P[e + q]) / 3; } }
// winding: outward if the signed volume is positive
let vol = 0; for (let t = 0; t < nt; t++) { const a = 3 * T[3 * t], c = 3 * T[3 * t + 1], e = 3 * T[3 * t + 2]; vol += P[a] * (P[c + 1] * P[e + 2] - P[c + 2] * P[e + 1]) - P[a + 1] * (P[c] * P[e + 2] - P[c + 2] * P[e]) + P[a + 2] * (P[c] * P[e + 1] - P[c + 1] * P[e]); }
const sg = vol < 0 ? -1 : 1; for (let i = 0; i < N.length; i++) N[i] *= sg;
// edges -> the two faces
const EF = new Map(); for (let t = 0; t < nt; t++) for (let k = 0; k < 3; k++) { const a = T[3 * t + k], c = T[3 * t + (k + 1) % 3], kk = a < c ? a * 1e7 + c : c * 1e7 + a; const L = EF.get(kk); if (L) L.push(t); else EF.set(kk, [t]); }
const nbr = Array.from({ length: nt }, () => []); for (const L of EF.values()) if (L.length === 2) { nbr[L[0]].push(L[1]); nbr[L[1]].push(L[0]); }
const total = AR.reduce((s, x) => s + x, 0), [ymin, ymax] = T.reduce((m, v) => [Math.min(m[0], P[3 * v + 1]), Math.max(m[1], P[3 * v + 1])], [1e9, -1e9]), along = ymax - ymin;
if (process.env.WF_DIHEDRAL) { const h = new Array(10).fill(0), hc = new Array(10).fill(0); for (const L of EF.values()) { if (L.length !== 2) continue; const [t1, t2] = L, c = N[3 * t1] * N[3 * t2] + N[3 * t1 + 1] * N[3 * t2 + 1] + N[3 * t1 + 2] * N[3 * t2 + 2], k = Math.min(9, Math.floor(Math.acos(Math.max(-1, Math.min(1, c))) * 18 / Math.PI)); h[k]++;
  if (N[3 * t1] * (CEN[3 * t2] - CEN[3 * t1]) + N[3 * t1 + 1] * (CEN[3 * t2 + 1] - CEN[3 * t1 + 1]) + N[3 * t1 + 2] * (CEN[3 * t2 + 2] - CEN[3 * t1 + 2]) > 0) hc[k]++; } console.log('dihedral per 10 deg', h.join(' '), '| concave', hc.join(' ')); }
const out = { tris: nt, area_m2: Math.round(total), along_m: +along.toFixed(1) };
// F1 planar sheets: region-grow within 12 deg of the seed normal and 0.3 m of its plane; share of area in patches > 40 m2 (steep faces only: |nz| < 0.7)
{ const seen = new Uint8Array(nt), cos12 = Math.cos(12 * Math.PI / 180); let big = 0, maxP = 0, steep = 0; const order = [...Array(nt).keys()].sort((a, c) => AR[c] - AR[a]);
  for (let t = 0; t < nt; t++) if (Math.abs(N[3 * t + 2]) < 0.7) steep += AR[t];
  for (const s of order) { if (seen[s] || Math.abs(N[3 * s + 2]) >= 0.7) continue; const n0 = [N[3 * s], N[3 * s + 1], N[3 * s + 2]], d0 = n0[0] * CEN[3 * s] + n0[1] * CEN[3 * s + 1] + n0[2] * CEN[3 * s + 2]; let a = 0; const st = [s]; seen[s] = 1;
    while (st.length) { const t = st.pop(); a += AR[t]; for (const q of nbr[t]) { if (seen[q]) continue; const c = N[3 * q] * n0[0] + N[3 * q + 1] * n0[1] + N[3 * q + 2] * n0[2]; if (c < cos12) continue; const dd = Math.abs(n0[0] * CEN[3 * q] + n0[1] * CEN[3 * q + 1] + n0[2] * CEN[3 * q + 2] - d0); if (dd > 0.3) continue; seen[q] = 1; st.push(q); } }
    if (a > 40) big += a; maxP = Math.max(maxP, a); }
  out.F1 = { sheet_share: +(big / steep).toFixed(3), largest_m2: Math.round(maxP), steep_m2: Math.round(steep) }; }
// F2 creases: concave edges with dihedral > 50 deg, within 20 deg of vertical, chained through shared vertices; chains rising > 8 m within ~20 deg of vertical
{ const ed = []; for (const [kk, L] of EF) { if (L.length !== 2) continue; const [t1, t2] = L, c = N[3 * t1] * N[3 * t2] + N[3 * t1 + 1] * N[3 * t2 + 1] + N[3 * t1 + 2] * N[3 * t2 + 2]; if (c > Math.cos(50 * Math.PI / 180)) continue;
    const a = Math.floor(kk / 1e7), e = kk % 1e7, dv = [P[3 * e] - P[3 * a], P[3 * e + 1] - P[3 * a + 1], P[3 * e + 2] - P[3 * a + 2]], len = Math.hypot(...dv); if (!len || Math.abs(dv[2]) / len < Math.cos(20 * Math.PI / 180)) continue;
    // concave: the other face's centroid lies in front of this face's plane
    const fr = N[3 * t1] * (CEN[3 * t2] - CEN[3 * t1]) + N[3 * t1 + 1] * (CEN[3 * t2 + 1] - CEN[3 * t1 + 1]) + N[3 * t1 + 2] * (CEN[3 * t2 + 2] - CEN[3 * t1 + 2]); if (fr <= 0) continue; ed.push([a, e, len]); }
  const par = new Map(), f = x => { while (par.get(x) !== x) { par.set(x, par.get(par.get(x))); x = par.get(x); } return x; };
  for (const [a, e] of ed) { if (!par.has(a)) par.set(a, a); if (!par.has(e)) par.set(e, e); const ra = f(a), re = f(e); if (ra !== re) par.set(ra, re); }
  const B = new Map(); for (const [a, e] of ed) { const r = f(a); let q = B.get(r); if (!q) B.set(r, q = [1e9, -1e9, 1e9, -1e9, 1e9, -1e9]); for (const v of [a, e]) for (let k = 0; k < 3; k++) { q[2 * k] = Math.min(q[2 * k], P[3 * v + k]); q[2 * k + 1] = Math.max(q[2 * k + 1], P[3 * v + k]); } }
  // a chain runs within ~20 deg of vertical when its height is >= 2.7x its plan extent; its length = its height
  const ch = [...B.values()].map(q => ({ h: q[5] - q[4], w: Math.hypot(q[1] - q[0], q[3] - q[2]) })).filter(c => c.h >= 2.7 * c.w && c.h > 8).map(c => c.h); out.F2 = { crease_m: Math.round(ch.reduce((s, x) => s + x, 0)), chains_over_8m: ch.length, longest_m: +Math.max(0, ...ch).toFixed(1) }; }
// F3 medium tier: seaward outline x(y) at four depths, minus its 12 m running mean, 2 m smoothed; RMS + peaks of prominence >= 0.8 m per 40 m. F5 bands from the same series.
{ const dz = [-14, -20, -28, -36], bin = 0.5, nb = Math.ceil(along / bin) + 1, res = [];
  for (const z0 of dz) { const X = new Float64Array(nb).fill(NaN);
    for (let t = 0; t < nt; t++) { const v = [0, 1, 2].map(k => 3 * T[3 * t + k]), zs = v.map(i => P[i + 2]); if (Math.min(...zs) > z0 || Math.max(...zs) < z0) continue;
      for (let k = 0; k < 3; k++) { const i = v[k], j = v[(k + 1) % 3], za = P[i + 2], zb = P[j + 2]; if ((za - z0) * (zb - z0) > 0 || za === zb) continue; const s = (z0 - za) / (zb - za), x = P[i] + s * (P[j] - P[i]), y = P[i + 1] + s * (P[j + 1] - P[i + 1]); const q = Math.round((y - ymin) / bin); if (!(X[q] >= x)) X[q] = x; } }
    const idx = [...X.keys()].filter(i => !isNaN(X[i])); if (idx.length < 40) continue;
    for (let i = 0; i < nb; i++) if (isNaN(X[i])) { let a = i, c = i; while (a >= 0 && isNaN(X[a])) a--; while (c < nb && isNaN(X[c])) c++; X[i] = a < 0 ? X[c] : c >= nb ? X[a] : X[a] + (X[c] - X[a]) * (i - a) / (c - a); }
    const run = (A, w) => A.map((_, i) => { let s = 0, n = 0; for (let k = Math.max(0, i - w); k <= Math.min(A.length - 1, i + w); k++) { s += A[k]; n++; } return s / n; });
    const Xa = Array.from(X), m12 = run(Xa, Math.round(6 / bin)), r = run(Xa.map((x, i) => x - m12[i]), Math.round(1 / bin)), rms = Math.sqrt(r.reduce((s, x) => s + x * x, 0) / r.length);
    let pk = 0; for (let i = 1; i < r.length - 1; i++) { if (!(r[i] >= r[i - 1] && r[i] > r[i + 1])) continue; let lo = r[i], hi = r[i]; let a = i, c = i; while (a > 0 && r[a - 1] <= r[i]) { a--; lo = Math.min(lo, r[a]); } let lo2 = r[i]; while (c < r.length - 1 && r[c + 1] <= r[i]) { c++; lo2 = Math.min(lo2, r[c]); } if (r[i] - Math.max(lo, lo2) >= 0.8) pk++; }
    const band = (w1, w2) => { const a = run(Xa, Math.round(w1 / 2 / bin)), c = run(Xa, Math.round(w2 / 2 / bin)); return Math.sqrt(a.reduce((s, x, i) => s + (x - c[i]) ** 2, 0) / a.length); };
    res.push({ z: z0, rms: +rms.toFixed(2), peaks_per_40m: +(pk * 40 / along).toFixed(1), F5: [band(16, 32), band(4, 8), band(1, 2)].map(x => +x.toFixed(2)) }); }
  out.F3 = res; }
// F6 ledges: lit (sky >= 0.5) up-facing (nz >= 0.85) patches >= 2 m2 on the face (z < -8: below the reef top), per 10 m of wall; longest run without one
{ const seen = new Uint8Array(nt), cy = []; for (let s = 0; s < nt; s++) { const up = t => N[3 * t + 2] >= 0.85 && CEN[3 * t + 2] < -8 && (SKY[T[3 * t]] + SKY[T[3 * t + 1]] + SKY[T[3 * t + 2]]) / 3 >= 0.5; if (seen[s] || !up(s)) continue;
    let a = 0, ys = 0; const st = [s]; seen[s] = 1; while (st.length) { const t = st.pop(); a += AR[t]; ys += AR[t] * CEN[3 * t + 1]; for (const q of nbr[t]) if (!seen[q] && up(q)) { seen[q] = 1; st.push(q); } }
    if (a >= 2) cy.push(ys / a); }
  cy.sort((x, y) => x - y); let run = 0, prev = ymin; for (const y of cy) { run = Math.max(run, y - prev); prev = y; } run = Math.max(run, ymax - prev);
  out.F6 = { ledges: cy.length, per_10m: +(cy.length * 10 / along).toFixed(2), longest_run_m: +run.toFixed(1) }; }
// F7 overhang share: area facing down (nz < -0.1) over steep + down area; roofs from the descriptor (K4)
{ let dn = 0, side = 0; for (let t = 0; t < nt; t++) { const z = N[3 * t + 2]; if (z < -0.1) dn += AR[t]; if (z < 0.7) side += AR[t]; } out.F7 = { overhang_share: +(dn / side).toFixed(3), roof_m2: d.rock.measures ? d.rock.measures.roof_m2 : null }; }
// F9 one body: largest connected surface (welded) over all
{ const seen = new Uint8Array(nt); let best = 0; for (let s = 0; s < nt; s++) { if (seen[s]) continue; let a = 0; const st = [s]; seen[s] = 1; while (st.length) { const t = st.pop(); a += AR[t]; for (const q of nbr[t]) if (!seen[q]) { seen[q] = 1; st.push(q); } } best = Math.max(best, a); } out.F9 = { largest_share: +(best / total).toFixed(4) }; }
// thresholds (design r21 table) apply only with --gate, after the baseline is frozen
const F3ok = out.F3.every(r => r.rms >= 0.8 && r.peaks_per_40m >= 4 && r.peaks_per_40m <= 8);
const checks = [['F1 sheet share <= 0.10, none > 60 m2', out.F1.sheet_share <= 0.10 && out.F1.largest_m2 <= 60], ['F2 creases <= 40 m, none > 10 m', out.F2.crease_m <= 40 && out.F2.longest_m <= 10],
  ['F3 outline RMS >= 0.8 m, 4-8 peaks / 40 m at every depth', F3ok], ['F6 2-4 ledges / 10 m, run <= 25 m', out.F6.per_10m >= 2 && out.F6.per_10m <= 4 && out.F6.longest_run_m <= 25],
  ['F7 overhang 0.12-0.30', out.F7.overhang_share >= 0.12 && out.F7.overhang_share <= 0.30], ['F9 one body >= 0.999', out.F9.largest_share >= 0.999]];
if (json) console.log(JSON.stringify(out));
else { console.log(`wall lod 0: ${out.tris} tris, ${out.area_m2} m2, ${out.along_m} m along`);
  console.log(`F1 planar sheets ${out.F1.sheet_share} of ${out.F1.steep_m2} m2 steep face, largest ${out.F1.largest_m2} m2`);
  console.log(`F2 vertical creases ${out.F2.crease_m} m in ${out.F2.chains_over_8m} chains > 8 m, longest ${out.F2.longest_m} m`);
  for (const r of out.F3) console.log(`F3 z ${r.z}: outline RMS ${r.rms} m, ${r.peaks_per_40m} peaks / 40 m; F5 bands 16-32 / 4-8 / 1-2 m = ${r.F5.join(' / ')}`);
  console.log(`F6 lit ledges ${out.F6.ledges} (${out.F6.per_10m} / 10 m), longest run ${out.F6.longest_run_m} m`);
  console.log(`F7 overhang share ${out.F7.overhang_share}, roofs ${out.F7.roof_m2} m2`);
  console.log(`F9 largest connected ${out.F9.largest_share}`);
  for (const [n, c] of checks) console.log((gate ? (c ? 'PASS ' : 'FAIL ') : 'INFO ') + n + (gate ? '' : (c ? ' (met)' : ' (not met)'))); }
process.exit(gate && !checks.every(c => c[1]) ? 1 : 0);
