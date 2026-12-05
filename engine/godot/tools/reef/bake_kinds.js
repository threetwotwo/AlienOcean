// Reef life 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): bakes the colony meshes the streamed reef cells instance,
// from the colony maker AS IT IS (project files life/colony_maker/colony.js, v28: Gary's 12 Nov regrown set), never from the 6 Nov
// World Sketch library (pre-regrow, no wall kinds). A port of World Sketch's bake: every kind x tilt band x variant is GROWN on its
// seat (place.normal tilted by the band: tables cantilever off walls, fans and whips turn into the water, crusts follow the rock),
// each variant with its own seed (C.grown(kind, id)), at the maker's three detail levels:
//   l0 = DETAIL.sketch (2.5k tris), l1 = MID_TRIS (300), l2 = FAR_TRIS per kind (80-500).
// SurfGrow 'plate' = a table grown on a wall (its shelf form); 'boulder' = the maker's alias of boulder_grown.
// node bake_kinds.js <grow.json ...> --out <dir>   -> <dir>/<kind>_t<tilt>_v<n>_l<k>.glb + <dir>/library.json
const fs = require('fs'), path = require('path');
const PF = process.env.PROJECT_FILES || '/mnt/project-files';
const C = require(PF + '/life/colony_maker/colony.js');
const args = process.argv.slice(2), oi = args.indexOf('--out'), out = args[oi + 1], grows = args.filter((a, i) => i !== oi && i !== oi + 1);
const TILTS = [0, 45, 90], VARIANTS = +(process.env.VARIANTS || 2);
const MAKER = { plate: 'table', boulder: 'boulder_grown' };
// a seat typical of where SurfGrow puts the kind (shape responds to light, surge and depth); the colony's own size comes from C.grown
const SITE = { crust: [6, 0.6, 0.3], plate: [12, 0.45, 0.25], sponge: [20, 0.3, 0.2], fan: [15, 0.4, 0.35], black_coral: [40, 0.05, 0.2], cup_coral: [15, 0.15, 0.3],
  wall_whip: [25, 0.2, 0.3], ribbon_fan: [30, 0.1, 0.35], glass_lantern: [15, 0.15, 0.1], whip_forest: [12, 0.3, 0.2], coil_tower: [12, 0.4, 0.35], table: [6, 0.7, 0.3],
  brain: [8, 0.6, 0.2], boulder: [8, 0.6, 0.2], staghorn: [5, 0.8, 0.15], puffball_mat: [8, 0.5, 0.2] };
const tiltOf = nz => { const a = Math.acos(Math.max(-1, Math.min(1, nz))) * 180 / Math.PI; return TILTS.reduce((b, t) => Math.abs(t - a) < Math.abs(b - a) ? t : b, TILTS[0]); };
const need = new Set();
for (const g of grows) { const J = JSON.parse(fs.readFileSync(g)); for (const k in J.cells) for (const c of J.cells[k]) need.add(c[0] + '|' + tiltOf(c[6])); }
fs.mkdirSync(out, { recursive: true });
const libPath = path.join(out, 'library.json'), lib = fs.existsSync(libPath) ? JSON.parse(fs.readFileSync(libPath)) : { format: 'reef-library/1', maker_version: C.VERSION, tilts: TILTS, variants: VARIANTS, meshes: {} };
if (lib.maker_version !== C.VERSION) { lib.meshes = {}; lib.maker_version = C.VERSION; }     // the maker moved: every mesh is re-grown
const t0 = Date.now(); let made = 0;
for (const key of [...need].sort()) {
  const [kind, tilt] = key.split('|'), mk = MAKER[kind] || kind;
  if (!C.KINDS[mk]) { console.log('NO KIND', kind); continue; }
  for (let v = 0; v < VARIANTS; v++) {
    const name = `${kind}_t${tilt}_v${v}`; if (lib.meshes[name]) continue;
    const g = C.grown(mk, `reef_${kind}_${v}`), a = +tilt * Math.PI / 180, s = SITE[kind] || [10, 0.4, 0.25];
    const place = Object.assign({ depth: s[0], light: s[1], flow: s[2] }, g.place, { normal: [Math.sin(a), 0, Math.cos(a)] });
    const ent = { kind, maker_kind: mk, seed_id: `reef_${kind}_${v}`, tilt: +tilt, D_rec: g.rec.size.D, H_rec: g.rec.size.H, lods: [] };
    const tiers = [{ detail: 'sketch' }, { detail: 'sketch', skinOpt: { tris: C.MID_TRIS[mk] || C.MID_TRIS.default } }, { detail: 'sketch', skinOpt: { tris: C.FAR_TRIS[mk] || 80 } }];
    tiers.forEach((opt, l) => {
      const m = C.build(g.rec, place, opt);
      if (l === 0) {     // drawn width: the colony's spread across its own seat plane (SurfGrow r = half of it), and its height off the seat
        const n = place.normal; let w = 0, h = 0;
        for (let i = 0; i < m.pos.length; i += 3) { const x = m.pos[i], y = m.pos[i + 1], z = m.pos[i + 2], d = x * n[0] + y * n[1] + z * n[2]; h = Math.max(h, d); w = Math.max(w, Math.hypot(x - d * n[0], y - d * n[1], z - d * n[2])); }
        ent.D = +(2 * w).toFixed(4); ent.H = +h.toFixed(4); }
      const file = `${name}_l${l}.glb`; fs.writeFileSync(path.join(out, file), Buffer.from(C.toGLB(m, { interact: false })));
      ent.lods.push({ file, tris: m.idx.length / 3, verts: m.pos.length / 3 }); });
    lib.meshes[name] = ent; made++;
    fs.writeFileSync(libPath, JSON.stringify(lib, null, 1));
    console.log('BAKE', name, ent.lods.map(q => q.tris).join('/'), 'D', ent.D, 'H', ent.H, ((Date.now() - t0) / 1000).toFixed(0) + 's');
  }
}
console.log('REEF_BAKE made', made, 'library', Object.keys(lib.meshes).length, 'combos needed', need.size);
