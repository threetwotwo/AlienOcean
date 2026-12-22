#!/usr/bin/env node
// Grow the ground outer meadows cover (22 Dec 2026, thread "Make the reef look good from anywhere"): islands on bare sand still leave four of ten
// swimmer views among them empty. In a real lagoon the sand between patch reefs carries seagrass, up to a bare ring round every reef that the
// grazers keep. This grows WHERE the meadows stand; the leaves are grown on it by the seagrass maker (tools/lagoon_dress/grow_meadow.py).
//   node tools/worldmaker/grow_meadows.js <manifest.json> <pieces dir> <out.json> [--seed 1] [--share 0.27] [--reach 14] [--style nemo]
//   habitat   sand within REACH m of a rock, more than HALO m from every rock (WORLD_RULES 8), more than GARDEN m from the garden's own rocks,
//             with no meadow of the garden within 2 m
//   patches   one slow field, 7 m across the current and 11 m along it, with a 2.5 m field on its front; the best SHARE of the habitat is grass,
//             and the field sinks over the last third of the reach, so the beds thin out and leave no edge
//   refused   patches under 6 m2 (a tuft on its own reads as a tick on the sand)
// Out: one grid in the layout frame (Godot x, z; the sand is the level's): {"origin": [x, z], "cell": 0.25, "nx", "nz", "full": [nz strings of nx digits
// 0..9]}: how full the bed stands there, 0 = bare sand, 9 = the middle of a bed; it rises over SOFT m from the front (the maker turns it into height
// and density).   node rules.js ... --roam <seed>:islands:<n> --meadows <out.json> judges the layout with stand-in grass.
"use strict";
const fs = require("fs"), WR = require("./lib/world_rules.js"), RO = require("./lib/roam.js");
const args = process.argv.slice(2), flag = (n, d) => { const i = args.indexOf("--" + n); return i >= 0 ? args.splice(i, 2)[1] : d; };
const seed = +flag("seed", 1), share = +flag("share", 0.27), REACH = +flag("reach", 14), style = flag("style", "nemo"), HALO = 1.2, GARDEN = 5, CS = 0.25, SOFT = 1.5, MIN = 6;
const [man, pieces, out] = args, M = JSON.parse(fs.readFileSync(man, "utf8")), L = WR.fromManifest(man, pieces, style === "none" ? "" : style), R = RO.rng(seed);
let x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9; for (const f of L.forms) for (let v = 0; v < f.pos.length; v += 3) { x0 = Math.min(x0, f.pos[v]); x1 = Math.max(x1, f.pos[v]); z0 = Math.min(z0, f.pos[v + 2]); z1 = Math.max(z1, f.pos[v + 2]); }
x0 -= REACH; x1 += REACH; z0 -= REACH; z1 += REACH; const nx = Math.ceil((x1 - x0) / CS), nz = Math.ceil((z1 - z0) / CS), at = (x, z) => Math.floor((x - x0) / CS) + nx * Math.floor((z - z0) / CS);
// metres to the nearest marked cell (two-pass chamfer, a few % off: enough for a ring of sand)
const dist = mark => { const D = new Float32Array(nx * nz).fill(1e6), a = CS, b = CS * Math.SQRT2; for (let k = 0; k < D.length; k++) if (mark[k]) D[k] = 0;
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const k = i + nx * j; let d = D[k]; if (i) d = Math.min(d, D[k - 1] + a); if (j) { d = Math.min(d, D[k - nx] + a); if (i) d = Math.min(d, D[k - nx - 1] + b); if (i < nx - 1) d = Math.min(d, D[k - nx + 1] + b); } D[k] = d; }
  for (let j = nz - 1; j >= 0; j--) for (let i = nx - 1; i >= 0; i--) { const k = i + nx * j; let d = D[k]; if (i < nx - 1) d = Math.min(d, D[k + 1] + a); if (j < nz - 1) { d = Math.min(d, D[k + nx] + a); if (i) d = Math.min(d, D[k + nx - 1] + b); if (i < nx - 1) d = Math.min(d, D[k + nx + 1] + b); } D[k] = d; }
  return D; };
const plan = F => { const m = new Uint8Array(nx * nz); for (const f of F) for (let t = 0; t < f.idx.length; t += 3) { const p = [0, 1, 2].map(k => 3 * f.idx[t + k]), P = f.pos;      // triangles sampled closer than a cell
    const e = Math.max(...[[0, 1], [1, 2], [2, 0]].map(([a, b]) => Math.hypot(P[p[a]] - P[p[b]], P[p[a] + 2] - P[p[b] + 2]))), n = Math.max(1, Math.ceil(e / CS * 1.5));
    for (let a = 0; a <= n; a++) for (let b = 0; a + b <= n; b++) { const u = a / n, v = b / n, w = 1 - u - v; m[at(w * P[p[0]] + u * P[p[1]] + v * P[p[2]], w * P[p[0] + 2] + u * P[p[1] + 2] + v * P[p[2] + 2])] = 1; } } return m; };
const dG = dist(plan(L.forms.filter(f => !f.outer))), dO = dist(plan(L.forms.filter(f => f.outer))), dM = dist(plan(L.grass));
const fl = M.flow || [1, 0], fn = Math.hypot(fl[0], fl[1]) || 1, ux = fl[0] / fn, uz = -fl[1] / fn;      // the manifest's y is Godot's -z
const noise = (along, across) => { const H = new Map(), g = (i, j) => { const k = i + "," + j; if (!H.has(k)) H.set(k, R()); return H.get(k); }, s = t => t * t * (3 - 2 * t);
  return (x, z) => { const a = (x * ux + z * uz) / along, b = (-x * uz + z * ux) / across, i = Math.floor(a), j = Math.floor(b), p = s(a - i), q = s(b - j); return (g(i, j) * (1 - p) + g(i + 1, j) * p) * (1 - q) + (g(i, j + 1) * (1 - p) + g(i + 1, j + 1) * p) * q; }; };
const slow = noise(11, 7), front = noise(2.5, 2.5), V = new Float32Array(nx * nz).fill(-1), hab = [];
for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const k = i + nx * j, d = Math.min(dG[k], dO[k]); if (dG[k] < GARDEN || dO[k] < HALO || d > REACH || dM[k] < 2) continue;
  const x = x0 + (i + 0.5) * CS, z = z0 + (j + 0.5) * CS, f = Math.max(0, d / REACH - 0.67) / 0.33; V[k] = 0.75 * slow(x, z) + 0.25 * front(x, z) - 0.35 * f * f; hab.push(V[k]); }
const cut = hab.sort((a, b) => b - a)[Math.min(hab.length - 1, Math.floor(share * hab.length))], on = new Uint8Array(nx * nz), seen = new Uint8Array(nx * nz); let beds = 0, cells = 0;
for (let k0 = 0; k0 < on.length; k0++) { if (seen[k0] || V[k0] < cut || V[k0] < 0) continue; const q = [k0]; seen[k0] = 1; for (let n = 0; n < q.length; n++) for (const s of [1, -1, nx, -nx]) { const k = q[n] + s; if (k >= 0 && k < on.length && !seen[k] && V[k] >= cut && V[k] >= 0) { seen[k] = 1; q.push(k); } }
  if (q.length * CS * CS >= MIN) { beds++; cells += q.length; for (const k of q) on[k] = 1; } }
const rim = dist(on.map(v => 1 - v)), full = []; for (let j = 0; j < nz; j++) { let r = ""; for (let i = 0; i < nx; i++) { const k = i + nx * j; r += on[k] ? Math.max(1, Math.round(9 * Math.min(1, rim[k] / SOFT))) : 0; } full.push(r); }
fs.writeFileSync(out, JSON.stringify({ version: "0.1.0", seed, share, manifest: M.version, origin: [x0, z0], cell: CS, nx, nz, water: M.water_z || 2.4, full }, null, 0));
console.log(`MEADOWS seed ${seed}: ${beds} beds, ${(cells * CS * CS).toFixed(0)} m2 of ${(hab.length * CS * CS).toFixed(0)} m2 of free sand (${(100 * cells / hab.length).toFixed(0)} %) -> ${out}`);
