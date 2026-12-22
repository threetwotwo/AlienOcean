// Reef life 0.2.0 (Grow reef life across the atoll thread, 5 Dec 2026): the colony library the streamed reef cells instance, from
// the colony maker AS IT IS (project files life/colony_maker/colony.js, v28: Gary's 12 Nov regrown set).
// Every kind x tilt band x SIZE CLASS x seed is GROWN on its seat (place.normal tilted by the band) at the AGE that gives the class's
// drawn width: the maker's own size rule (colony.js patch(): age = (2r / D)^(4/3); scale = age^0.75, old colonies add a branch
// generation, young ones lose one and stand on shorter stalks), so a big colony is an older colony, not a stretched small one.
// Round 1 (5 Dec) grew 2 adult forms per kind and stretched them 0.15-8x to every colony: cups and branches changed size with the
// colony and whole faces repeated one coral (independent critique fault 1; Gary 11 Nov: no two corals alike).
// Classes: geometric bins of the kind's drawn widths in the grow files, ratio CLASS_Q (each colony drawn within ~0.8-1.25x of its
// class), at most MAX_CLASSES; seeds per class: 4 (>= 12 colonies), 2 (>= 3), else 1, each with its own seed id.
// Meshes themselves (the detail chain, GLBs) are cut and measured by measure_tiers.js; this writes library.json entries only:
//   <kind>_t<tilt>_c<j>_v<n>: { kind, maker_kind, seed_id, tilt, cls, W_cls (class drawn width m), age, D (drawn width of the grown
//   sketch mesh across its seat plane), H (height off the seat), D_rec, H_rec }
// SurfGrow 'plate' = a table grown on a wall (its shelf form); 'boulder' = the maker's alias of boulder_grown.
// node bake_kinds.js <grow.json ...> --out <dir>
const fs = require('fs'), path = require('path');
const PF = process.env.PROJECT_FILES || '/mnt/project-files';
const C = require(process.env.COLONY_JS || PF + '/life/colony_maker/colony.js');     // COLONY_JS: bake from a candidate (plans/coral_shapes/candidates/colony_vN.js, gap plan rule 13 Dec: candidates bake under their versioned names into their own lib, live colony.js untouched)
const args = process.argv.slice(2), oi = args.indexOf('--out'), out = args[oi + 1], grows = args.filter((a, i) => i !== oi && i !== oi + 1);
const AGE_MAX = +(process.env.AGE_MAX || 2.2);     // past this the maker's colonies stop widening (bake 5 Dec: D/W fell to 0.2-0.7 at age 2.8-20)
const TILTS = [0, 45, 90], DRAW = 1.17, CLASS_Q = +(process.env.CLASS_Q || 1.56), MAX_CLASSES = +(process.env.MAX_CLASSES || 5);
const MAKER = { plate: 'table', boulder: 'boulder_grown', pillar: 'cathedral_spire' };     // pillar (22 Dec) = the maker's tapered cathedral_spire record (v86+), under its own name so the lagoon's placed cathedral_spire (v85) meshes stay as they are
const SITE = require('./bake_kinds_site.json');    // [depth m, light, flow] per kind (shared with measure_tiers.js)
const tiltOf = nz => { const a = Math.acos(Math.max(-1, Math.min(1, nz))) * 180 / Math.PI; return TILTS.reduce((b, t) => Math.abs(t - a) < Math.abs(b - a) ? t : b, TILTS[0]); };
const widths = {};
for (const g of grows) { const J = JSON.parse(fs.readFileSync(g)); for (const k in J.cells) for (const c of J.cells[k]) { const key = c[0] + '|' + tiltOf(c[6]); (widths[key] = widths[key] || []).push(2 * DRAW * c[7]); } }
fs.mkdirSync(out, { recursive: true });
const libPath = path.join(out, 'library.json');
const lib = { format: 'reef-library/2', maker_version: C.VERSION, tilts: TILTS, draw: DRAW, class_q: CLASS_Q, meshes: {}, classes: {} };
const t0 = Date.now(); let made = 0; const calAge = {}, CAL_STEPS = +(process.env.CAL_STEPS || 3);
const ONLY = (process.env.ONLY || '').split(',').filter(Boolean);     // shard by kind (merge the libraries after)
for (const key of Object.keys(widths).sort()) {
  const [kind, tilt] = key.split('|'), mk = MAKER[kind] || kind;
  if (ONLY.length && !ONLY.includes(kind)) continue;
  if (!C.KINDS[mk]) { console.log('NO KIND', kind); continue; }
  const w = widths[key].sort((a, b) => a - b), lo = w[Math.floor(0.02 * (w.length - 1))], hi = Math.max(w[Math.ceil(0.98 * (w.length - 1))], lo * 1.01);
  const nc = Math.max(1, Math.min(MAX_CLASSES, Math.ceil(Math.log(hi / lo) / Math.log(CLASS_Q))));
  const q = Math.pow(hi / lo, 1 / nc), cls = [];
  for (let j = 0; j < nc; j++) { const a = lo * Math.pow(q, j), b = a * q, n = w.filter(x => (j === 0 || x >= a) && (j === nc - 1 || x < b)).length; cls.push({ W: Math.sqrt(a * b), n }); }
  const ck = `${kind}_t${tilt}`;
  lib.classes[ck] = cls.map(c => ({ W: +c.W.toFixed(4), n: c.n, seeds: c.n >= 12 ? 4 : c.n >= 3 ? 2 : 1 }));
  cls.forEach((c, j) => {
    for (let v = 0; v < lib.classes[ck][j].seeds; v++) {
      const name = `${ck}_c${j}_v${v}`, id = `reef_${kind}_c${j}_${v}`;
      const g = C.grown(mk, id), a = +tilt * Math.PI / 180, s = SITE[kind] || [10, 0.4, 0.25];
      // STAND-IN (labelled): a class wider than one maker colony grows (age > AGE_MAX: cup coral stands, the widest tables, fans and
      // sponges) is drawn by stretching the oldest colony. Root: SurfGrow's clonal 'colony' is a stand of many maker colonies (cup
      // coral: SurfGrow max r 0.35 m vs maker cup clusters 4-13 cm); the root fix grows the stand (colony maker patch, too slow as
      // is: 158 s for one 0.5 m cup stand). Logged in HARD_PROBLEMS.md; build_cells reports the stretched share.
      // AGE BY MEASUREMENT (round 3: the law age = (W/D)^(4/3) left grown widths 0.62-1.18 of the class width, wall whips drawn 1.6x): the class's first
      // seed is grown, its width measured on the seat, and its age corrected by the same law from what it actually grew (CAL_STEPS times); the other seeds
      // of the class start from that age and take up to 2 corrections of their own (seeds differ by +-20 % at one age).
      const n = [Math.sin(a), 0, Math.cos(a)];
      const grow = age => { const place = Object.assign({ depth: s[0], light: s[1], flow: s[2] }, g.place, { normal: n, age }); const m = C.build(g.rec, place, { detail: 'sketch' });
        let ww = 0, h = 0; for (let i = 0; i < m.pos.length; i += 3) { const x = m.pos[i], y = m.pos[i + 1], z = m.pos[i + 2], d = x * n[0] + y * n[1] + z * n[2]; h = Math.max(h, d); ww = Math.max(ww, Math.hypot(x - d * n[0], y - d * n[1], z - d * n[2])); } return { ww, h, m }; };
      let age = v > 0 && calAge[ck + j] != null ? calAge[ck + j] : Math.min(AGE_MAX, Math.max(0.15, Math.pow(c.W / g.rec.size.D, 4 / 3))), gr = grow(age);
      { for (let it = 0; it < (v === 0 ? CAL_STEPS : 2); it++) { const r = c.W / Math.max(1e-4, 2 * gr.ww); if (Math.abs(Math.log(r)) < Math.log(1.08)) break; const a2 = Math.min(AGE_MAX, Math.max(0.15, age * Math.pow(r, 4 / 3))); if (Math.abs(a2 - age) < 1e-3) break; const g2 = grow(a2);
        if (Math.abs(Math.log(c.W / (2 * g2.ww))) < Math.abs(Math.log(r))) { age = a2; gr = g2; } else break; } if (v === 0) calAge[ck + j] = age; }
      const ww = gr.ww, h = gr.h;
      // OUTLINE (round 4, critique r3: 'seat by mesh outline, not a disc moat'): the colony's room, in its seat frame (up = seat normal n, t1 = the
      // down-slope tangent (cos a, 0, -sin a), t2 = +y): NB height bands x NA directions, each the farthest skin point from the axis / D. build_cells
      // lets two colonies come as close as their outlines allow band by band, so a fan can stand in a plate's notch and a branching head can nest.
      const NB = 6, NA = 12, t1 = [Math.cos(a), 0, -Math.sin(a)], OL = new Array(NB * NA).fill(0), P = gr.m.pos;
      for (let i = 0; i < P.length; i += 3) { const x = P[i], y = P[i + 1], z = P[i + 2], d = x * n[0] + y * n[1] + z * n[2], u = x * t1[0] + z * t1[2], w2 = y; const b = Math.min(NB - 1, Math.max(0, Math.floor(d / Math.max(h, 1e-6) * NB)));
        let an = Math.atan2(w2, u) / (2 * Math.PI); if (an < 0) an += 1; const k = b * NA + Math.min(NA - 1, Math.floor(an * NA)); OL[k] = Math.max(OL[k], Math.hypot(u, w2)); }
      const Dm = Math.max(2 * ww, 1e-6), outline = OL.map(v => +(v / Dm).toFixed(3));
      lib.meshes[name] = { kind, maker_kind: mk, seed_id: id, tilt: +tilt, cls: j, W_cls: +c.W.toFixed(4), age: +age.toFixed(4), D: +(2 * ww).toFixed(4), H: +h.toFixed(4), outline, D_rec: g.rec.size.D, H_rec: g.rec.size.H };
      made++;
      console.log('GROW', name, 'n', c.n, 'W', c.W.toFixed(2), 'age', age.toFixed(2), 'D', (2 * ww).toFixed(2), ((Date.now() - t0) / 1000).toFixed(0) + 's');
    }
  });
}
fs.writeFileSync(libPath, JSON.stringify(lib, null, 1));
console.log('REEF_BAKE library', made, 'meshes,', Object.keys(lib.classes).length, 'kind x tilt');
