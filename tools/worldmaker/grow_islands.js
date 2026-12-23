#!/usr/bin/env node
// Grow outer islands (22 Dec 2026, thread "Make the reef look good from anywhere"): an authored lagoon place stops at its last rock, so a
// swimmer looking OUT of it sees bare sand. Patch reefs thin out: heads stand densest beside the garden and get rarer and smaller
// with distance. This grows that field round a dress manifest from its own rock pieces and writes a new manifest.
//   node tools/worldmaker/grow_islands.js <manifest.json> <pieces dir> <out.json> [--seed 1] [--reach 24] [--yaw 53] [--view 12] [--style nemo] [--try 8000] [--opt outer]
// The process (WORLD_RULES numbers). 0.1 settled single heads: an even field of dots, no reef looks like that. Patch reefs grow as islands:
//   founds    a founder head settles with chance exp(-d / efold), d = metres outside the garden (0..reach), efold 7 m (--efold); founders keep
//             GAP 6 m (--gap) apart, so islands stand apart with open sand between them; the nearer the garden, the bigger the founder
//             (never a pinnacle: a lone tower on open sand reads as a stacked cairn, in game 22 Dec; a tower grows only as the third head or later, one an island)
//   spreads   recruits settle against a head of the same island, mostly down-current of it (manifest flow), each smaller than the head it
//             grew from (rule 4), 0.1-0.6 m off (closer than 1 m = one island, rule 1), until the island is full: 3-7 heads beside the
//             garden, 1-3 far out, and never wider than 10 m
//   covered   no head reaches nearer the water surface than 12 cm (COVER): a top just at the surface breaks it in every trough (22 Dec: two
//             of the lagoon's outer heads did). A head too tall for the water sits up to 25 cm deeper in the sand (BED; the pieces go about
//             45 cm down below their ground line), and one still too tall grows smaller. Rocks meant to stand OUT of the water are authored
//   refused   nearer than a lane (3 m, rule 1) to any other island, on a meadow or its 1 m halo (rule 8), off the drawn floor, or inside
//             the picture of an authored camera (cams, girl lane, school) in FRONT of anything it could hide or nearer than 12 m (--view);
//             behind the garden the far heads may stand as silhouettes in the haze: that is the depth those pictures lack
// --opt <name> puts the new heads in an optional group: the game draws them only with AO_DRESS_OPT=<name> (a trial on the same layout version)
"use strict";
const fs = require("fs"), path = require("path"), WR = require("./lib/world_rules.js"), RO = require("./lib/roam.js");
const args = process.argv.slice(2), flag = (n, d) => { const i = args.indexOf("--" + n); return i >= 0 ? args.splice(i, 2)[1] : d; };
const seed = +flag("seed", 1), reach = +flag("reach", 24), style = flag("style", "nemo"), tries = +flag("try", 8000), LANE = 3, HALO = 1, COVER = 0.12, BED = 0.25, EFOLD = +flag("efold", 7), VIEW = +flag("view", 12), FLOOR = 49;
const gapArg = +flag("gap", 6), yawArg = flag("yaw", 0), optArg = flag("opt", "");
const [man, pieces, out] = args, M = JSON.parse(fs.readFileSync(man, "utf8")), L = WR.fromManifest(man, pieces, style), R = RO.rng(seed);
const BIG = ["v8_head_H1", "v8_head_H2", "v8_head_H2b", "v8_head_S24a", "v8_head_S24b", "v8_head_S24c", "v8_head_S24d"], MID = ["v8_head_S18", "v8_head_S18b", "v8_head_S14", "v8_head_S14b", "v8_pinnacle_P1", "v8_pinnacle_P1b", "v8_pinnacle_P2", "v8_pinnacle_P3"], SMALL = ["v8_head_S09", "v8_head_S09b", "v8_head_N1", "v8_head_N2", "v8_head_N3"];
// the pieces as this manifest uses them (name, skirt), and each one's plan radius from its mesh; where a head stands under two names (an old
// small copy beside the new one), the one placed largest counts
const use = {}; for (const it of M.items) for (const k of [...BIG, ...MID, ...SMALL]) if (it.p.startsWith(k + "_") && (!use[k] || (it.s || 1) > use[k].s || ((it.s || 1) === use[k].s && it.with && !use[k].with))) use[k] = { p: it.p, with: it.with, s: it.s || 1 };
for (const k in use) { const f = L.forms.find(f => f.name === use[k].p), it = M.items.find(i => i.p === use[k].p); const X = it.at[0], Z = -it.at[1], pr = new Float64Array(36);
  for (let v = 0; v < f.pos.length; v += 3) if (f.pos[v + 1] > 0.05) { const x = f.pos[v] - X, z = f.pos[v + 2] - Z, b = Math.floor((Math.atan2(z, x) / Math.PI + 1) * 17.999); pr[b] = Math.max(pr[b], Math.hypot(x, z)); }
  let top = 0; for (let v = 1; v < f.pos.length; v += 3) top = Math.max(top, f.pos[v]); use[k].top = (top - (it.at[2] || 0)) / (it.s || 1);   // height over its own ground line
  use[k].r = Math.max(...pr) / (it.s || 1); use[k].lean = [...pr].sort((a, b) => a - b)[9] / (it.s || 1); }   // widest reach (keeps lanes) and the lower quarter of the outline (heads of one island touch by it)
// what is there: plan cells (0.25 m) of the garden's forms and of its meadows
const cells = (F, lift) => { const s = new Map(); for (const f of F) for (let v = 0; v < f.pos.length; v += 3) if (f.pos[v + 1] > lift) s.set(Math.round(f.pos[v] * 4) + "," + Math.round(f.pos[v + 2] * 4), [f.pos[v], f.pos[v + 2]]); return [...s.values()]; };
const rock = cells(L.forms, 0.05), grass = cells(L.grass, 0.05), gap = (P, x, z) => { let m = 1e9; for (const p of P) { const d = (p[0] - x) ** 2 + (p[1] - z) ** 2; if (d < m) m = d; } return Math.sqrt(m); };
// layout frame -> world floor: the game turns the place about its anchor (match_sun_hour: --yaw degrees, printed by tools/floor/print_yaw.gd or
// read off roam_views' views.json); the drawn floor tiles are a square of FLOOR m each way round the world's origin
const A = M.anchor || {}, yaw = +yawArg * Math.PI / 180, onFloor = (x, z, r) => { const c = Math.cos(yaw), q = Math.sin(yaw), wx = (A.x || 0) + c * x + q * z, wz = (A.z || 0) - q * x + c * z; return Math.max(Math.abs(wx), Math.abs(wz)) + r < FLOOR; };
// in the picture of an authored camera a head may stand only BEHIND everything it could hide: farther than the farthest garden rock, school or
// girl's lane end in its own slice of the picture, and never nearer than VIEW m
const subj = [...rock, ...(M.keep_clear || []).filter(k => k.at).map(k => [k.at[0], -k.at[1]]), ...(M.girl_lane ? [M.girl_lane.from, M.girl_lane.to].map(p => [p[0], -p[1]]) : [])];
const inView = (x, z, r) => L.cams.some(c => { const f = Math.atan2(c.look[2] - c.at[2], c.look[0] - c.at[0]), wrap = a => Math.abs(Math.atan2(Math.sin(a), Math.cos(a))), dx = x - c.at[0], dz = z - c.at[2], d = Math.hypot(dx, dz); if (d < r + 1.5) return true;
  const half = Math.atan(Math.tan(c.vfov * Math.PI / 360) * 16 / 9), b = Math.atan2(dz, dx), w = Math.asin(Math.min(1, r / d)); if (wrap(b - f) > half + w) return false; if (d - r < VIEW) return true;
  return subj.some(p => { const px = p[0] - c.at[0], pz = p[1] - c.at[2]; return Math.hypot(px, pz) > d - r && wrap(Math.atan2(pz, px) - b) < w; }); });
const BROAD = MID.filter(k => !k.includes("pinnacle")), made = [], isl = []; const pick = a => { const b = a.filter(k => use[k]); return b[Math.floor(R() * b.length)]; };
let bx = [1e9, 1e9, -1e9, -1e9]; for (const p of rock) bx = [Math.min(bx[0], p[0]), Math.min(bx[1], p[1]), Math.max(bx[2], p[0]), Math.max(bx[3], p[1])];
const why = "grown by tools/worldmaker/grow_islands.js seed " + seed + ": outer patch reef, thins with distance from the garden (WORLD_RULES 17)";
const refused = { far: 0, floor: 0, view: 0, lane: 0, meadow: 0 };
const GAP = gapArg, WIDE = 10, fl = M.flow ? Math.atan2(-(M.flow[1] || 0), M.flow[0] || 1) : 0; let nIsl = 0;
const CLEAR = L.depth - COVER, fit = (k, s) => Math.min(s, (CLEAR + BED) / use[k].top), deep = (k, s) => { const o = use[k].top * s - CLEAR; return o > 0 ? -Math.ceil(o * 100) / 100 : 0; };
const add = (k, x, z, s, role, id) => { made.push({ p: use[k].p, at: [+x.toFixed(2), +(-z).toFixed(2), deep(k, +s.toFixed(2))], rot: +(R() * 2 * Math.PI).toFixed(2), s: +s.toFixed(2), ...(use[k].with ? { with: use[k].with } : {}), role, ...(optArg ? { opt: optArg } : {}), why }); isl.push({ tower: k.includes("pinnacle"), x, z, r: use[k].r * s, lean: use[k].lean * s, id, k }); };
const free = (x, z, r, id) => !onFloor(x, z, r) ? "floor" : inView(x, z, r) ? "view" : gap(rock, x, z) < r + LANE || isl.some(i => i.id !== id && Math.hypot(i.x - x, i.z - z) < i.r + r + LANE) ? "lane" : gap(grass, x, z) < r + HALO ? "meadow" : null;
for (let t = 0; t < tries; t++) {
  const x = bx[0] - reach + R() * (bx[2] - bx[0] + 2 * reach), z = bx[1] - reach + R() * (bx[3] - bx[1] + 2 * reach), d = gap(rock, x, z), u = R(), v = R(), w = R(), s0 = 0.8 + 0.3 * R();
  if (d > reach || u > Math.exp(-d / EFOLD)) { refused.far++; continue; }
  const near = Math.max(0, 1 - d / reach), k = pick(v < 0.9 * near ? BIG : BROAD), s = fit(k, s0), r = use[k].r * s, no = free(x, z, r, nIsl) || (isl.some(i => i.id !== nIsl && Math.hypot(i.x - x, i.z - z) < i.r + r + GAP) ? "lane" : null);
  if (no) { refused[no]++; continue; }
  add(k, x, z, s, "outer founder", nIsl); const full = Math.round(1 + near * 4 + 2 * w);
  for (let n = 0, q = 0; n < full && q < 60; q++) { const own = isl.filter(i => i.id === nIsl), h = own[Math.floor(R() * R() * own.length)], a = fl + (R() + R() - 1) * 2.2, kk = pick(h.r > 1.5 ? (R() < 0.45 ? (own.length > 1 && !own.some(i => i.tower) ? MID : BROAD) : SMALL) : SMALL), ss = fit(kk, 0.55 + 0.45 * R()), sr = use[kk].r * ss; if (sr > h.r) continue;
    const g = h.lean + use[kk].lean * ss + 0.1 + 0.5 * R(), sx = h.x + g * Math.cos(a), sz = h.z + g * Math.sin(a); if (free(sx, sz, sr, nIsl) || own.some(i => i !== h && Math.hypot(i.x - sx, i.z - sz) < i.lean + use[kk].lean * ss) || own.some(i => Math.hypot(i.x - sx, i.z - sz) + i.r + sr > WIDE)) continue;
    add(kk, sx, sz, ss, "outer recruit", nIsl); n++; }
  nIsl++; }
// the manifest's own text stays as it is, the new heads go in behind its last item
const src = fs.readFileSync(man, "utf8"); M.items = M.items.concat(made);
const cut = (() => { let d = 0, q = false, i = src.indexOf("[", src.indexOf('"items"')); for (; i < src.length; i++) { const c = src[i]; if (c === '"' && src[i - 1] !== "\\") q = !q; else if (!q && (c === "[" || c === "{")) d++; else if (!q && (c === "]" || c === "}") && --d === 0) return i; } })();
const text = src.slice(0, cut).trimEnd() + made.map(m => ",\n  {\n" + Object.entries(m).map(([k, v]) => `   ${JSON.stringify(k)}: ${JSON.stringify(v)}`).join(",\n") + "\n  }").join("") + "\n " + src.slice(cut);
if (JSON.stringify(JSON.parse(text)) !== JSON.stringify(M)) throw new Error("the written manifest differs from the grown one"); fs.writeFileSync(out, text);
const ce = (() => { const m = isl.map(i => Math.min(...isl.filter(j => j !== i).map(j => Math.hypot(i.x - j.x, i.z - j.z)))), A = (bx[2] - bx[0] + 2 * reach) * (bx[3] - bx[1] + 2 * reach); return m.reduce((a, b) => a + b, 0) / m.length / (0.5 * Math.sqrt(A / m.length)); })();
console.log(`GROW seed ${seed}: ${nIsl} islands, ${made.length} heads; nearest-neighbour index ${ce.toFixed(2)} (rule 7: < 0.8 = clumped, 1 = random); refused ${JSON.stringify(refused)}`);
