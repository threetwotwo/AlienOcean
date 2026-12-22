#!/usr/bin/env node
// Grow outer islands (22 Dec 2026, thread "Make the reef look good from anywhere"): an authored lagoon place stops at its last rock, so a
// swimmer looking OUT of it sees bare sand. Patch reefs thin out: heads stand densest beside the garden and get rarer and smaller
// with distance. This grows that field round a dress manifest from its own rock pieces and writes a new manifest.
//   node tools/worldmaker/grow_islands.js <manifest.json> <pieces dir> <out.json> [--seed 1] [--reach 24] [--yaw 53] [--style nemo] [--try 900]
// The process, per recruit (a larva cloud over the field, WORLD_RULES numbers):
//   settles   with chance exp(-d / efold), d = metres outside the garden's edge (0..reach); efold 9 m
//   size      big heads near the garden, small ones far out: the piece is drawn from the size class of 1 : 4 : 16 (rule 4) by d
//   refused   nearer than a lane (3 m, rule 1) to any island, on a meadow or its 1 m halo (rule 8), off the drawn floor, or inside the
//             picture of an authored camera (cams, girl lane, school) up to 45 m: the approved views keep their composition
//   clumps    a settled head gets 0-2 small heads against it (closer than 1 m = the same island, rule 1), down-current (manifest flow)
"use strict";
const fs = require("fs"), path = require("path"), WR = require("./lib/world_rules.js"), RO = require("./lib/roam.js");
const args = process.argv.slice(2), flag = (n, d) => { const i = args.indexOf("--" + n); return i >= 0 ? args.splice(i, 2)[1] : d; };
const seed = +flag("seed", 1), reach = +flag("reach", 24), style = flag("style", "nemo"), tries = +flag("try", 900), LANE = 3, HALO = 1, EFOLD = 9, VIEW = 45, FLOOR = 49;
const yawArg = flag("yaw", 0);
const [man, pieces, out] = args, M = JSON.parse(fs.readFileSync(man, "utf8")), L = WR.fromManifest(man, pieces, style), R = RO.rng(seed);
const BIG = ["v8_head_H1", "v8_head_H2", "v8_head_S24a", "v8_head_S24b"], MID = ["v8_head_S18", "v8_head_S14", "v8_pinnacle_P1", "v8_pinnacle_P2"], SMALL = ["v8_head_S09", "v8_head_N1"];
// the pieces as this manifest uses them (name, skirt), and each one's plan radius from its mesh
const use = {}; for (const it of M.items) for (const k of [...BIG, ...MID, ...SMALL]) if (it.p.startsWith(k + "_") && (!use[k] || (it.with && !use[k].with))) use[k] = { p: it.p, with: it.with };
for (const k in use) { const f = L.forms.find(f => f.name === use[k].p), it = M.items.find(i => i.p === use[k].p); let r = 0; const X = it.at[0], Z = -it.at[1]; for (let v = 0; v < f.pos.length; v += 3) if (f.pos[v + 1] > 0.05) r = Math.max(r, Math.hypot(f.pos[v] - X, f.pos[v + 2] - Z)); use[k].r = r / (it.s || 1); }
// what is there: plan cells (0.25 m) of the garden's forms and of its meadows
const cells = (F, lift) => { const s = new Map(); for (const f of F) for (let v = 0; v < f.pos.length; v += 3) if (f.pos[v + 1] > lift) s.set(Math.round(f.pos[v] * 4) + "," + Math.round(f.pos[v + 2] * 4), [f.pos[v], f.pos[v + 2]]); return [...s.values()]; };
const rock = cells(L.forms, 0.05), grass = cells(L.grass, 0.05), gap = (P, x, z) => { let m = 1e9; for (const p of P) { const d = (p[0] - x) ** 2 + (p[1] - z) ** 2; if (d < m) m = d; } return Math.sqrt(m); };
// layout frame -> world floor: the game turns the place about its anchor (match_sun_hour: --yaw degrees, printed by tools/floor/print_yaw.gd or
// read off roam_views' views.json); the drawn floor tiles are a square of FLOOR m each way round the world's origin
const A = M.anchor || {}, yaw = +yawArg * Math.PI / 180, onFloor = (x, z, r) => { const c = Math.cos(yaw), q = Math.sin(yaw), wx = (A.x || 0) + c * x + q * z, wz = (A.z || 0) - q * x + c * z; return Math.max(Math.abs(wx), Math.abs(wz)) + r < FLOOR; };
const inView = (x, z, r) => L.cams.some(c => { const fx = c.look[0] - c.at[0], fz = c.look[2] - c.at[2], fl = Math.hypot(fx, fz), dx = x - c.at[0], dz = z - c.at[2], d = Math.hypot(dx, dz); if (d - r > VIEW) return false; if (d < r + 1.5) return true;
  const half = Math.atan(Math.tan(c.vfov * Math.PI / 360) * 16 / 9), a = Math.acos(Math.max(-1, Math.min(1, (dx * fx + dz * fz) / d / fl))); return a < half + Math.asin(Math.min(1, r / d)); });
const kinds = { big: BIG, mid: MID, small: SMALL }, made = [], isl = []; const pick = a => { const b = a.filter(k => use[k]); return b[Math.floor(R() * b.length)]; };
let bx = [1e9, 1e9, -1e9, -1e9]; for (const p of rock) bx = [Math.min(bx[0], p[0]), Math.min(bx[1], p[1]), Math.max(bx[2], p[0]), Math.max(bx[3], p[1])];
const why = "grown by tools/worldmaker/grow_islands.js seed " + seed + ": outer patch reef, thins with distance from the garden (WORLD_RULES 17)";
const refused = { far: 0, floor: 0, view: 0, lane: 0, meadow: 0 };
const add = (k, x, z, s, role) => { made.push({ p: use[k].p, at: [+x.toFixed(2), +(-z).toFixed(2), 0], rot: +(R() * 2 * Math.PI).toFixed(2), s: +s.toFixed(2), ...(use[k].with ? { with: use[k].with } : {}), role, why }); isl.push([x, z, use[k].r * s, made.length]); };
for (let t = 0; t < tries; t++) {
  const x = bx[0] - reach + R() * (bx[2] - bx[0] + 2 * reach), z = bx[1] - reach + R() * (bx[3] - bx[1] + 2 * reach), d = gap(rock, x, z), u = R(), v = R(), w = R(), s = 0.75 + 0.35 * R();
  if (d > reach || u > Math.exp(-d / EFOLD)) { refused.far++; continue; }
  const near = Math.max(0, 1 - d / reach), k = pick(kinds[v < 0.45 * near ? "big" : v < 0.45 * near + 0.45 ? "mid" : "small"]), r = use[k].r * s;
  if (!onFloor(x, z, r)) { refused.floor++; continue; } if (inView(x, z, r)) { refused.view++; continue; }
  if (d < r + LANE || isl.some(i => Math.hypot(i[0] - x, i[1] - z) < i[2] + r + LANE)) { refused.lane++; continue; }
  if (gap(grass, x, z) < r + HALO) { refused.meadow++; continue; }
  add(k, x, z, s, "outer head");
  const fl = M.flow ? Math.atan2(-(M.flow[1] || 0), M.flow[0] || 1) : 0; for (let n = 0; n < Math.floor(3 * w); n++) { const kk = pick(SMALL), ss = 0.55 + 0.4 * R(), a = fl + (R() - 0.5) * 2.4, q = (r + use[kk].r * ss) * 0.92, sx = x + q * Math.cos(a), sz = z + q * Math.sin(a), sr = use[kk].r * ss; if (!inView(sx, sz, sr) && gap(grass, sx, sz) > sr + HALO && gap(rock, sx, sz) > sr + LANE && isl.slice(0, -1).every(i => i[3] >= made.length || Math.hypot(i[0] - sx, i[1] - sz) > i[2] + sr + 1.2)) add(kk, sx, sz, ss, "outer satellite"); } }
M.items = M.items.concat(made); fs.writeFileSync(out, JSON.stringify(M, null, 1));
console.log(`GROW seed ${seed}: ${made.filter(i => i.role === "outer head").length} heads + ${made.filter(i => i.role === "outer satellite").length} satellites; refused ${JSON.stringify(refused)}; radii ${Object.entries(use).map(([k, u]) => k + " " + u.r.toFixed(1)).join(", ")}`);
