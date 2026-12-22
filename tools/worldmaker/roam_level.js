#!/usr/bin/env node
// Roam a grey level (22 Dec 2026, thread "Make the reef look good from anywhere"): is there something to see from every place a swimmer can be, in EVERY
// direction? Reads the export of tools/blockout/export_layout.gd (layout.json + one .glb a block + ground.glb), no game needed, about a minute.
//   node tools/worldmaker/roam_level.js <layout dir> [--seed 1] [--n 60] [--margin 25] [--see 25] [--json out.json]
//   places    drawn, never chosen: n in all, shared over the zones by area; 0.5 m over the ground to 0.35 m under the surface (or 8 m over the ground: a
//             swimmer with nothing under them for longer than that is in open water), 0.3 m clear of every block, margin m inside the ground's edge
//   views     8 headings 45 deg apart from each place, 74 deg lens, 6 deg down
//   forms     blocks, and ground steeper than 35 deg (a cliff is something to look at), nearer than --see m
//   EMPTY     forms < 5 % of the picture      LIFELESS  forms, but coral < 2 %      FLAT  fewer than 2 of the layers < 5, 5-12, 12-25 m hold 2 %, and no near form a quarter
// Prints shares by zone, how many of the 8 headings are empty a place, and the spots empty views look out over (where to grow something).
"use strict";
const fs = require("fs"), path = require("path"), G = require("./lib/glb.js"), WR = require("./lib/world_rules.js"), RO = require("./lib/roam.js");
const args = process.argv.slice(2), flag = (n, d) => { const i = args.indexOf("--" + n); return i >= 0 ? args.splice(i, 2)[1] : d; };
const seed = +flag("seed", 1), N = +flag("n", 60), MARGIN = +flag("margin", 25), SEE = +flag("see", 25), json = flag("json", null), dir = args[0], M = JSON.parse(fs.readFileSync(path.join(dir, "layout.json"), "utf8")), R = RO.rng(seed);
const read = p => G.read(path.join(dir, p + ".glb")), sea = M.water_z || 0;
// blocks, placed (Godot frame x, up, -y)
const forms = M.items.map(it => { const g = read(it.p), a = (it.rot || 0) * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), pos = new Float32Array(g.pos.length); let r = 0;
  for (let v = 0; v < g.pos.length; v += 3) { const x = g.pos[v], z = g.pos[v + 2]; pos[v] = c * x + s * z + it.at[0]; pos[v + 1] = g.pos[v + 1] + it.at[2]; pos[v + 2] = -s * x + c * z - it.at[1]; r = Math.max(r, Math.hypot(x, g.pos[v + 1], z)); }
  return { name: it.p, kind: it.class === "coral" ? "coral" : it.class === "sand" ? "ground" : "rock", pos, idx: g.idx, r, at: [it.at[0], it.at[2], -it.at[1]] }; });
// the ground in 10 m squares, flat and steep apart
const g = read("ground"), sq = new Map(), P = g.pos, bx = [1e9, 1e9, -1e9, -1e9], high = new Map();
for (let v = 0; v < P.length; v += 3) { bx[0] = Math.min(bx[0], P[v]); bx[1] = Math.min(bx[1], P[v + 2]); bx[2] = Math.max(bx[2], P[v]); bx[3] = Math.max(bx[3], P[v + 2]); high.set(Math.round(P[v]) + "," + Math.round(P[v + 2]), P[v + 1]); }
for (let t = 0; t < g.idx.length; t += 3) { const [a, b, c] = [0, 1, 2].map(k => 3 * g.idx[t + k]), u = [P[b] - P[a], P[b + 1] - P[a + 1], P[b + 2] - P[a + 2]], w = [P[c] - P[a], P[c + 1] - P[a + 1], P[c + 2] - P[a + 2]];
  const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], up = Math.abs(n[1]) / (Math.hypot(...n) || 1), kind = up < Math.cos(35 * Math.PI / 180) ? "cliff" : "ground";
  const i = Math.floor(P[a] / 10), j = Math.floor(P[a + 2] / 10), k = kind + i + "," + j; if (!sq.has(k)) sq.set(k, { name: k, kind, idx: [], r: 9, at: [i * 10 + 5, 0, j * 10 + 5], low: 1e9, top: -1e9 }); const q = sq.get(k); q.idx.push(g.idx[t], g.idx[t + 1], g.idx[t + 2]); q.low = Math.min(q.low, P[a + 1]); q.top = Math.max(q.top, P[a + 1]); }
for (const q of sq.values()) { q.pos = P; q.at[1] = (q.low + q.top) / 2; q.r = Math.hypot(8, 8, (q.top - q.low) / 2); }
const all = forms.concat([...sq.values()]), ground = (x, z) => high.get(Math.round(x) + "," + Math.round(z)), step = 2;   // the zones' rows are 2 m apart
const clear = p => forms.every(f => { if (Math.hypot(f.at[0] - p[0], f.at[1] - p[1], f.at[2] - p[2]) > f.r + 0.3) return true; for (let v = 0; v < f.pos.length; v += 3) if (Math.hypot(f.pos[v] - p[0], f.pos[v + 1] - p[1], f.pos[v + 2] - p[2]) < 0.45) return false; return true; });
// places: a run is drawn by its length
const runs = M.zones.flatMap(z => z.runs.map(r => ({ z: z.name, y: r[0], a: r[1], b: r[2], l: r[2] - r[1] + 1e-3 }))), total = runs.reduce((s, r) => s + r.l, 0), places = [];
for (let t = 0; places.length < N && t < N * 200; t++) { let u = R() * total, r = runs[0]; for (const q of runs) { if (u < q.l) { r = q; break; } u -= q.l; }
  const x = r.a + R() * (r.b - r.a), z = -(r.y + (R() - 0.5) * step), h = ground(x, z); if (h === undefined || x < bx[0] + MARGIN || x > bx[2] - MARGIN || z < bx[1] + MARGIN || z > bx[3] - MARGIN) continue;
  const lo = h + 0.5, hi = Math.min(sea - 0.35, h + 8); if (hi <= lo) continue; const p = [x, lo + R() * (hi - lo), z]; if (clear(p)) places.push({ zone: r.z, at: p, over: p[1] - h, first: R() * 360 }); }
const W = 96, H = 54, views = [];
for (const [n, p] of places.entries()) { const near = all.filter(f => Math.hypot(f.at[0] - p.at[0], f.at[1] - p.at[1], f.at[2] - p.at[2]) < f.r + 40);
  p.views = [0, 1, 2, 3, 4, 5, 6, 7].map(k => { const a = (p.first + 45 * k) * Math.PI / 180, d = [Math.sin(a) * 0.9945, -0.1045, -Math.cos(a) * 0.9945], F = near.filter(f => (f.at[0] - p.at[0]) * d[0] + (f.at[1] - p.at[1]) * d[1] + (f.at[2] - p.at[2]) * d[2] > -f.r);
    const v = WR.view(F, { at: p.at, look: p.at.map((c, i) => c + d[i]), vfov: 74 }, W, H), s = { form: 0, coral: 0, b: [0, 0, 0] };
    for (let q = 0; q < v.id.length; q++) { const f = F[v.id[q]]; if (!f || f.kind === "ground" || v.zb[q] > SEE) continue; s.form++; if (f.kind === "coral") s.coral++; s.b[v.zb[q] < 5 ? 0 : v.zb[q] < 12 ? 1 : 2]++; }
    const T = W * H, faults = []; if (s.form / T < 0.05) faults.push("EMPTY"); else if (s.coral / T < 0.02) faults.push("LIFELESS"); if (s.b[0] / T < 0.25 && s.b.filter(x => x / T >= 0.02).length < 2) faults.push("FLAT");
    const o = { place: n, zone: p.zone, at: p.at.map(c => +c.toFixed(1)), compass: Math.round(p.first + 45 * k) % 360, forms: +(s.form / T).toFixed(3), coral: +(s.coral / T).toFixed(3), layers: s.b.map(x => +(x / T).toFixed(3)), faults, over: [p.at[0] + d[0] * 12, -(p.at[2] + d[2] * 12)] }; views.push(o); return o; }); }
const pc = (V, k) => Math.round(100 * V.filter(v => v.faults.includes(k)).length / V.length), line = (n, V, Q) => { const f = V.map(v => v.forms).sort((a, b) => a - b), e = Q.map(p => p.views.filter(v => v.faults.includes("EMPTY")).length);
  console.log(`${n.padEnd(9)} ${String(Q.length).padStart(3)} places  EMPTY ${pc(V, "EMPTY")} %  LIFELESS ${pc(V, "LIFELESS")} %  FLAT ${pc(V, "FLAT")} %  forms p10/50/90 ${[0.1, 0.5, 0.9].map(q => (100 * f[Math.floor(q * (f.length - 1))]).toFixed(0)).join("/")} %  something in every direction: ${e.filter(x => !x).length} of ${Q.length}, nothing in any: ${e.filter(x => x === 8).length}`); };
console.log(`ROAM LEVEL ${M.name} ${M.version} seed ${seed}: ${places.length} places x 8 headings`); line("all", views, places); for (const z of M.zones) { const Q = places.filter(p => p.zone === z.name); if (Q.length) line(z.name, Q.flatMap(p => p.views), Q); }
const spot = new Map(); for (const v of views) { const k = v.over.map(c => Math.floor(c / 15) * 15 + 7.5).join(", "), s = spot.get(k) || { n: 0, e: 0 }; s.n++; if (v.faults.includes("EMPTY")) s.e++; spot.set(k, s); }
for (const [k, s] of [...spot].filter(([, s]) => s.e >= 3 && s.e / s.n >= 0.5).sort((a, b) => b[1].e - a[1].e).slice(0, 12)) console.log(`GROW near (${k}) x east, y north: ${s.e} of ${s.n} views over it are empty`);
if (json) fs.writeFileSync(json, JSON.stringify(views));
