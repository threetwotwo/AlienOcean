#!/usr/bin/env node
// World rules checker (v8 WORLD_RULES, level design): node tools/worldmaker/rules.js <dress manifest .json> [pieces dir] [--depth 2.4] [--rules v0.1|v0.2 (default v0.2 = WORLD_RULES v0.2)] [--style nemo|none] [--roam seed:zone:n[,...] [--zone_of <base manifest>] [--meadows <grow_meadows.js out>]]
// Prints one PASS/FAIL line per rule (R1 islands in sand, R2 column fill, R3 tiers, R8 halo, R9 four layers, R12 quiet, R13 one line: geometry half) and a JSON summary on the last line.
"use strict";
const path = require("path"), WR = require("./lib/world_rules.js");
const args = process.argv.slice(2), flag = (n, d) => { const i = args.indexOf("--" + n); return i >= 0 ? args.splice(i, 2)[1] : d; };
const depthArg = flag("depth", null), rulesV = flag("rules", "v0.2"), style = flag("style", "nemo"), json = args.includes("--json"); const roam = flag("roam", null), zoneMan = flag("zone_of", null), meadows = flag("meadows", null); const pos = args.filter(a => !a.startsWith("--"));
const man = path.resolve(pos[0] || path.join(__dirname, "../../engine/godot/world_dress/lagoon_keyframe.json"));
const pieces = path.resolve(pos[1] || path.join(__dirname, "../../engine/godot/assets/world/lagoon_keyframe"));
const L = WR.fromManifest(man, pieces, style === "none" ? "" : style);
if (roam) {   // --roam <seed>:<zone garden|islands|flats>:<n>[,...]: the layout from random swimmer views instead of the rules (lib/roam.js)
  if (meadows) L.grass.push(require("./lib/roam.js").standIn(JSON.parse(require("fs").readFileSync(meadows, "utf8"))));
  const RO = require("./lib/roam.js"), pc = (a, q) => { const b = a.slice().sort((x, y) => x - y); return (100 * b[Math.min(b.length - 1, Math.floor(q * b.length))]).toFixed(1); }; let all = []; const Z = zoneMan ? WR.fromManifest(path.resolve(zoneMan), pieces, style === "none" ? "" : style) : L;
  for (const r of roam.split(",")) { const [seed, zone, n] = r.split(":"), v = RO.judge(L, RO.cams(L, { zoneOf: Z, seed: +seed, zone, n: +n })), sh = k => (100 * v.filter(x => x.faults.includes(k)).length / v.length).toFixed(0); all = all.concat(v);
    console.log(`ROAM ${zone} seed ${seed}: ${v.length} views, EMPTY ${sh("EMPTY")} %, FLAT ${sh("FLAT")} %, clean ${(100 * v.filter(x => !x.faults.length).length / v.length).toFixed(0)} % | ` + ["forms", "near", "mid", "far", "sand"].map(k => `${k} p10/50/90 ${[0.1, 0.5, 0.9].map(q => pc(v.map(x => x[k]), q)).join("/")}`).join(", ")); }
  if (json) console.log(JSON.stringify(all)); process.exit(0); }
const out = [WR.r1(L.forms, { rules: rulesV }), WR.r2(L.forms, L.cams, { depth: depthArg !== null ? +depthArg : L.depth }), WR.r3(L.forms), WR.r8(L.forms, L.grass)].concat(WR.r9r12(L.forms.concat(L.grass), L.cams), [WR.r13(L.forms, L.cams)]);
for (const r of out) console.log((r.pass ? "PASS " : "FAIL ") + r.id + " " + r.msg);
if (json) console.log(JSON.stringify({ manifest: man, forms: L.forms.length, rules: out.map(r => ({ id: r.id, pass: r.pass })) }));
process.exit(out.every(r => r.pass) ? 0 : 1);
