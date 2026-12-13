#!/usr/bin/env node
// R3 (tiers) calibration on synthetic rocks, until surfaces grows the first real tiered head (lead QG8w, 13 Dec):
// a tiered stack = rounded cylinders, ledges at 0.6 / 1.2 / 1.8 m, shelves 0.3-0.5 m wide, top above. It must PASS, also tilted 4 deg and with 3 cm surface noise;
// a smooth dome, a single step, and a stack with 1.2 m tiers must FAIL.
"use strict";
const WR = require("../lib/world_rules.js");
function lathe(profile, seg, opt) {   // profile [[r, y]...] bottom -> top; returns a closed form (Godot y-up)
  opt = opt || {}; const pos = [], idx = [], n = profile.length, tilt = (opt.tilt || 0) * Math.PI / 180, noise = opt.noise || 0;
  let s = 7; const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647 - 0.5;
  for (let i = 0; i < n; i++) for (let k = 0; k < seg; k++) { const a = 2 * Math.PI * k / seg, [r, y] = profile[i], rr = r * (1 + noise * rnd());
    let x = rr * Math.cos(a), z = rr * Math.sin(a), yy = y + noise * rnd() * 0.5; const y2 = yy * Math.cos(tilt) - x * Math.sin(tilt), x2 = x * Math.cos(tilt) + yy * Math.sin(tilt); pos.push(x2, y2, z); }
  for (let i = 0; i + 1 < n; i++) for (let k = 0; k < seg; k++) { const a = i * seg + k, b = i * seg + (k + 1) % seg, c = a + seg, d = b + seg; idx.push(a, c, b, b, c, d); }
  const top = pos.length / 3; pos.push(0, profile[n - 1][1], 0); for (let k = 0; k < seg; k++) idx.push((n - 1) * seg + k, top, (n - 1) * seg + (k + 1) % seg);
  const P = new Float32Array(pos); let t = -1e9; for (let v = 1; v < P.length; v += 3) t = Math.max(t, P[v]);
  return { name: opt.name, role: "rock", pos: P, idx: new Uint32Array(idx), top: t, base: 0 };
}
// rounded tier: wall up to h - b, 0.1 m round-over, shelf of width w to the next tier's wall
function stack(r0, levels, w, top, b) {
  const prof = [[r0, 0]]; let r = r0;
  for (const h of levels) { prof.push([r, h - b], [r - b * 0.3, h - b * 0.3], [r - b, h]); r -= w; prof.push([r + b, h], [r + b * 0.3, h + b * 0.3], [r, h + b]); }
  prof.push([r, top - b], [r - b, top - b * 0.2], [r * 0.5, top]); return prof;
}
const cases = [
  ["tiered 0.6/1.2/1.8, shelves 0.4", stack(2.0, [0.6, 1.2, 1.8], 0.4, 2.4, 0.1), {}, true],
  ["tiered, shelves 0.3", stack(1.8, [0.6, 1.2, 1.8], 0.3, 2.4, 0.1), {}, true],
  ["tiered, shelves 0.5", stack(2.2, [0.6, 1.2, 1.8], 0.5, 2.4, 0.1), {}, true],
  ["tiered, tilted 4 deg", stack(2.0, [0.6, 1.2, 1.8], 0.4, 2.4, 0.1), { tilt: 4 }, true],
  ["tiered, 3 cm noise", stack(2.0, [0.6, 1.2, 1.8], 0.4, 2.4, 0.1), { noise: 0.03 }, true],
  ["tiered with overhanging rims (soffits face down)", (() => { const q = []; for (const [r, y] of stack(2.0, [0.6, 1.2, 1.8], 0.4, 2.4, 0.1)) { q.push([r, y]); } const out = []; for (let i = 0; i < q.length; i++) { const [r, y] = q[i]; if ([0.6, 1.2, 1.8].some(h => Math.abs(y - (h - 0.1)) < 1e-6)) { out.push([r, y - 0.25], [r + 0.2, y - 0.2], [r + 0.2, y]); } else out.push([r, y]); } return out; })(), {}, true],
  ["two ledges 0.6/1.2", stack(1.8, [0.6, 1.2], 0.4, 1.8, 0.1), {}, true],
  ["smooth dome", Array.from({ length: 12 }, (_, i) => [2 * Math.cos(i / 11 * Math.PI / 2) + 0.01, 2.2 * Math.sin(i / 11 * Math.PI / 2)]), {}, false],
  ["dome with one step", [[2.2, 0], [2.2, 0.9], [2.1, 1.0], [1.6, 1.0], [1.6, 1.1]].concat(Array.from({ length: 10 }, (_, i) => [1.6 * Math.cos((i + 1) / 10 * Math.PI / 2) + 0.01, 1.1 + 0.9 * Math.sin((i + 1) / 10 * Math.PI / 2)])), {}, false],
  ["single step", stack(2.0, [1.0], 0.5, 2.0, 0.1), {}, false],
  ["tall tiers 1.2/2.4", stack(2.0, [1.2, 2.4], 0.4, 3.6, 0.1), {}, false],
];
let bad = 0;
for (const [name, prof, opt, want] of cases) { const r = WR.r3([lathe(prof, 48, Object.assign({ name }, opt))]).rocks[0], ok = r.pass === want; if (!ok) bad++;
  console.log(`${ok ? "PASS" : "FAIL"} R3cal ${name}: ${r.ledges.length} ledges [${r.ledges.join(", ")}] gaps [${r.gaps.join(", ")}] -> ${r.pass ? "tiered" : "not tiered"} (want ${want ? "tiered" : "not tiered"})`); }
console.log(bad ? `R3 calibration: ${bad} wrong` : "R3 calibration: all cases right"); process.exit(bad ? 1 : 0);
