#!/usr/bin/env node
// One ledge measure for every thread (WORLD_RULES R3): node tools/worldmaker/ledges.js <piece.glb> [--s 0.92] [--z 0] [--json]
// Measures the piece AS A MANIFEST PLACES IT (scale s, lifted by z, y up, floor y = 0) with the same code rules.js runs (lib/world_rules.js r3):
// up-faces (normal y >= 0.85) above the 0.3 m foot and below top - 0.3 m, 0.05 m bins, peaks merged within 0.25 m, a ledge >= 0.25 m2 and >= 20 % of the biggest;
// pass = 2-3 ledges, every gap 0.4-0.85 m. Prints the histogram so two measures can be compared band by band.
"use strict";
const G = require("./lib/glb.js"), WR = require("./lib/world_rules.js");
const a = process.argv.slice(2), flag = (n, d) => { const i = a.indexOf("--" + n); return i >= 0 ? +a.splice(i, 2)[1] : d; };
const s = flag("s", 1), z = flag("z", 0), json = a.includes("--json"), file = a.find(x => !x.startsWith("--"));
const g = G.read(file), P = new Float32Array(g.pos.length); let top = -1e9;
for (let v = 0; v < P.length; v += 3) { P[v] = g.pos[v] * s; P[v + 1] = g.pos[v + 1] * s + z; P[v + 2] = g.pos[v + 2] * s; top = Math.max(top, P[v + 1]); }
const f = { name: require("path").basename(file, ".glb"), role: "rock", pos: P, idx: g.idx, top, base: 0 }, r = WR.r3([f], { minTop: 0 }).rocks[0];
const H = {}; for (let t = 0; t < g.idx.length; t += 3) { const A = 3 * g.idx[t], B = 3 * g.idx[t + 1], C = 3 * g.idx[t + 2], ux = P[B] - P[A], uy = P[B + 1] - P[A + 1], uz = P[B + 2] - P[A + 2], wx = P[C] - P[A], wy = P[C + 1] - P[A + 1], wz = P[C + 2] - P[A + 2];
  const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx, l = Math.hypot(nx, ny, nz); if (!l || ny / l < 0.85) continue; const k = Math.round((P[A + 1] + P[B + 1] + P[C + 1]) / 3 / 0.05); H[k] = (H[k] || 0) + l / 2; }
const hist = Object.keys(H).map(Number).sort((x, y) => x - y).filter(k => H[k] >= 0.05).map(k => [+(k * 0.05).toFixed(2), +H[k].toFixed(2)]);
if (json) console.log(JSON.stringify({ piece: f.name, s, z, top: +top.toFixed(2), ledges: r.ledges, gaps: r.gaps, pass: r.pass, hist }));
else { console.log(`${r.pass ? "PASS" : "FAIL"} R3 ${f.name} (s ${s}, z ${z}) top ${top.toFixed(2)} m: ledges [${r.ledges.join(", ")}] gaps [${r.gaps.join(", ")}]`); console.log("up-face m2 per 0.05 m: " + hist.map(([y, m]) => y + ":" + m).join(" ")); }
process.exit(r.pass ? 0 : 1);
