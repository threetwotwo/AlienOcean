// Reef life 0.1.1 (Grow reef life across the atoll thread, 5 Dec 2026): each reef kind's detail chain, by Horizon LOD
// (project files world/lod/lodkit.js, the project's LOD system). A PORT of its rule, not a new one:
//   - candidate levels = the colony maker's own cuts (L8: Colony tiers are reused where they pass): sketch 2500, then the same
//     sketch cut to 1200 / 600 / MID_TRIS / 150 / FAR_TRIS triangles;
//   - each level's switch = lodkit.switchDistance (surface deviation p99 vs the maker's full "view" detail <= 1 px through the
//     water's fog, raw <= 4 px) AND lodkit.gateSwitch (the gate's facet row);
//   - the chain = run_lod.js's selection (a level must switch later than the one above; a level as early with fewer triangles
//     replaces it; at most 5 levels, L6);
//   - cull = the same 1 px rule on the whole colony (its width x pixels per metre x the contrast the water leaves).
// The first pilot guessed one K x r rule and put 40 cm colonies on their 80-tri far form at 5 m (turnaround 5 Dec); with only the
// maker's 3 cuts the measured distances cost 2.3M triangles, so the in-between levels Horizon LOD's cost check (L5) expects are made.
// View: the game's render rows and fov (below). Fog: the GAME's water (fog distance = 2 % contrast, the streaming thread's S3: 64.8 m), not lodkit's 35 m Unreal-era default.
// Variants of one kind and tilt share a chain (the far levels use variant 0 for both): switches are the later of the two.
// Writes <lib>/<kind>_t<tilt>_v<n>_c<k>.glb and, per mesh in library.json, chain = [{tris, from_m}] + cull_m, at the baked width D
// (error scales with size: a colony drawn s times larger switches s times further).
// MEASURED AT THE DRAWN SIZE (5 Dec): the gate's 3 m floor is in metres, so measuring a 9 cm baked cup coral and scaling its
// switches to a 47 cm drawn one stretched the floor to 79 x r (cup corals at full detail out to 16 m, 592k triangles at one eye).
// Each kind is measured scaled to its median drawn width in the grow files (ref_w); windows scale from there.
// node measure_tiers.js <lib dir> --grow <grow.json>[,<grow.json>...] [kind ...]
const fs = require('fs'), path = require('path');
const PF = process.env.PROJECT_FILES || '/mnt/project-files';
const C = require(process.env.COLONY_JS || PF + '/life/colony_maker/colony.js'), L = require(PF + '/world/lod/lodkit.js');
const A = process.argv.slice(2), gi = A.indexOf('--grow'), GROWS = gi >= 0 ? A[gi + 1].split(',') : [];
if (gi >= 0) A.splice(gi, 2);
const dir = A[0], only = A.slice(1), libPath = path.join(dir, 'library.json'), lib = JSON.parse(fs.readFileSync(libPath));
const SITE = require('./bake_kinds_site.json');
const VIS_M = +(process.env.VIS_M || 64.8), MAX_LEVELS = 5, MIN_GAP_M = 0.5;
// DENSITY ROW (5 Dec, from the independent critique of the pilot's 1M-triangle overshoot): a level may show only while each visible
// triangle covers >= DENS_PX pixels; past that the next level takes over even if the 1 px shape rule wants more. Not yet in lodkit
// (owner: Optimise): proposed to its owner as a diff; this is its labelled local copy until then. RESELECT=1 re-chains from the
// stored measurements without measuring again.
const DENS_PX = +(process.env.DENS_PX || 4), RESELECT = process.env.RESELECT === '1';
L.VIEW.visM = VIS_M; L.VIEW.c = 3.912 / VIS_M;      // lodkit reads VIEW at each call
// the GAME's pixels, not lodkit's Unreal-era 1080p/90 deg: Gary's Mac renders 1696 rows at half scale (848, upscaled by FSR 1:
// upscaling adds no geometry) through the no-cut camera's 74 deg vertical fov (core/m03_camera/nocut_camera.gd)
L.VIEW.H = +(process.env.VIEW_ROWS || 848); L.VIEW.vfov = (+(process.env.VIEW_VFOV || 74)) * Math.PI / 180;
const cullOf = (D) => { for (let d = 0.5; d <= 400; d += 0.25) if (D * L.ppm(d) * L.contrast(d) < 1) return d; return 400; };
const t0 = Date.now();
const DRAW = 1.17, rs = {};
for (const gf of GROWS) { const J = JSON.parse(fs.readFileSync(gf)); for (const k in J.cells) for (const c of J.cells[k]) (rs[c[0]] = rs[c[0]] || []).push(c[7]); }
const refW = (kind) => { const a = (rs[kind] || []).sort((x, y) => x - y); return a.length ? 2 * DRAW * a[a.length >> 1] : null; };
const scaled = (m, k) => Object.assign({}, m, { pos: Float32Array.from(m.pos, v => v * k) });
const groups = {};
for (const name of Object.keys(lib.meshes)) { const k = name.replace(/_v\d+$/, ''); (groups[k] = groups[k] || []).push(name); }
for (const gk of Object.keys(groups).sort()) {
  if (only.length && !only.some(o => gk.startsWith(o))) continue;
  const names = groups[gk].sort(), e0 = lib.meshes[names[0]], mk = e0.maker_kind;
  // round 3 close levels (critique r2: close corals read as pillows at the 2,500-triangle sketch): the maker's 'view' detail cut to CLOSE tris lead the
  // candidates; level 0 is the first (20k), which meets the maker's CLOSE_MIN (colony.js buildFor: tables' branchlet field melts under 20k). The chain rule
  // (shape switch vs the full view, density row) then keeps a lower cut only from where it pays.
  const POP = process.env.POP === '1', POPDIRS = [[0.9, -0.7, 0.55], [-0.8, 0.5, 0.3]], POP_ALB = [170, 130, 95];     // pop gate (see per-level switch below)
const CLOSE = (process.env.CLOSE || '20000,10000,5000').split(',').filter(Boolean).map(Number);
  const budgets = [...CLOSE.map(t => 'v' + t), null, 1200, 600, C.MID_TRIS[mk] || C.MID_TRIS.default, 150, C.FAR_TRIS[mk] || 80];
  const cut = b => typeof b === 'string' ? { detail: 'view', skinOpt: { tris: +b.slice(1) } } : b ? { detail: 'sketch', skinOpt: { tris: b } } : { detail: 'sketch' };
  const per = names.map(name => {
    const e = lib.meshes[name], g = C.grown(mk, e.seed_id), a = e.tilt * Math.PI / 180, s = SITE[e.kind] || [10, 0.4, 0.25];
    const place = Object.assign({ depth: s[0], light: s[1], flow: s[2] }, g.place, { normal: [Math.sin(a), 0, Math.cos(a)] }, e.age != null ? { age: e.age } : {});
    // library 2 (size classes): each mesh is grown at its own class's size, so it is measured as it is (W = its own width);
    // library 1: measured at the kind's median drawn width
    const W = e.W_cls != null ? e.D : (refW(e.kind) || e.D), k = W / e.D;
    const measure = e.W_cls == null || /_v0$/.test(name);     // a class's seeds share the chain its first seed measured
    const raw = budgets.map(b => C.build(g.rec, place, cut(b)));
    const lv = raw.map(m => scaled(m, k));
    // density row: how far a level's triangles still pay, at most one visible triangle (half of them) per DENS_PX covered pixels;
    // covered pixels from the mean projected area = surface area / 4 (Cauchy; an upper bound for branching forms)
    const dens = lv.map(m => L.ppm(1) * Math.sqrt((L.area(m) / 4) / (DENS_PX * m.idx.length / 6)));
    const W_ = W;
    if (!measure) return { name, e, lv: raw, W, dens, sw: null, tris: lv.map(m => m.idx.length / 3) };
    if (RESELECT && e.sw_all && e.ref_w) return { name, e, lv: raw, W, dens, sw: e.sw_all.map(q => q.from_m * W_ / e.ref_w), tris: lv.map(m => m.idx.length / 3) };
    const view = scaled(C.build(g.rec, place, { detail: 'view' }), k);
    let shape = lv.map(m => L.switchDistance(L.deviation(view, m, 8000, 11).p99, 1, 4));
    // POP GATE (reef life 12 Dec; port of world/lod run_lod.js v5 rule, GAPS G7/G10): the deviation switch is positional, so a level that keeps the
    // outline but loses the surface relief (brain grooves, boulder lobes) passed at 4 m and read as a smooth pebble (Fable r11-r12). Push each
    // switch out until the Probes L1 pop bar holds: <= 0.5 % of pixels past dE 5 and mean dE <= 1, worst of two views, fog on. POP=1 = on (off by default: 12 Dec test on brains, the density row forces the switch anyway; root = grooves need a normal map on low levels, HARD_PROBLEMS reef-grooves).
    if (POP) shape = shape.map((d, i) => { if (i === 0) return d; let x = Math.max(d, 0.3); for (let gg = 0; gg < 30 && x < VIS_M; gg++) { const pp = L.popAt(view, lv[i], x, POPDIRS, POP_ALB, null, false); if (pp.jumpShare <= 0.005 && pp.meanDE <= 1) break; x = +(x * 1.12).toFixed(3); } return x; });
    const G = L.gateSwitch(lv.map((m, i) => ({ mesh: m, shapeM: shape[i] })));
    return { name, e, lv: raw, W, dens, sw: G.map(q => q.switchM), tris: lv.map(m => m.idx.length / 3) };
  });
  // the chain, chosen once for the kind and tilt (run_lod.js selection), on the later switch of the variants, in metres per metre of D
  const meas = per.filter(p => p.sw);
  const cand = budgets.map((b, i) => ({ i, k: i === 0 ? 0 : Math.max(...meas.map(p => p.sw[i] / p.W)), dk: Math.min(...per.map(p => p.dens[i] / p.W)), tris: Math.max(...per.map(p => p.tris[i])) }))   // level 0 shows from 0 (run_lod.js: LOD0 switchM 0)
    .filter((c, i) => i === 0 || (c.tris < per[0].tris[0] && per.every(p => p.tris[i] >= 4)));     // a cut the maker could not make for every seed (0 triangles: tiny boulders) is no level
  if (process.env.DEBUG) console.log(JSON.stringify(cand));
  let chain = [cand[0]];
  for (const c of cand.slice(1)) {
    const last = chain[chain.length - 1];
    if (c.tris >= last.tris) continue;
    let forced = false;
    if (c.k > last.dk) { c.k = Math.max(last.dk, last.k + 1e-3); forced = true; }     // density row: the level above stops paying here (also when the shape rule never lets it go)
    if (!isFinite(c.k)) break;
    const gapOk = (c.k - last.k) * per[0].W >= MIN_GAP_M * Math.min(1, per[0].W);
    if (chain.length > 1 && (c.k <= last.k || (forced && !gapOk))) { if (c.k > chain[chain.length - 2].k) chain[chain.length - 1] = c; else if (forced) chain[chain.length - 1] = Object.assign({}, c, { k: last.k }); }
    else if (gapOk || forced) chain.push(c);
  }
  if (chain.length > MAX_LEVELS) { const keep = [chain[0]], step = (chain.length - 1) / (MAX_LEVELS - 1); for (let k = 1; k < MAX_LEVELS; k++) keep.push(chain[Math.round(k * step)]); chain = keep; }
  for (const p of per) {
    for (const f of fs.readdirSync(dir)) if (f.startsWith(p.name + '_c') && f.endsWith('.glb')) fs.unlinkSync(path.join(dir, f));
    p.e.chain = chain.map((c, k) => { const file = `${p.name}_c${k}.glb`; fs.writeFileSync(path.join(dir, file), Buffer.from(C.toGLB(p.lv[c.i], { interact: false })));
      return { file, tris: p.tris[c.i], budget: budgets[c.i], from_m: k === 0 ? 0 : +(c.k * p.W).toFixed(3) }; });
    p.e.ref_w = +p.W.toFixed(4);     // from_m and cull_m are for a colony drawn this wide
    p.e.cull_m = +Math.max(cullOf(p.W), chain[chain.length - 1].k * p.W + 1).toFixed(2);
    if (p.sw) p.e.sw_all = budgets.map((b, i) => ({ budget: b, tris: p.tris[i], from_m: +p.sw[i].toFixed(2) }));
    delete p.e.sw; delete p.e.sw_note; delete p.e.view_sw;
    console.log('CHAIN', p.name, 'D', p.e.D, 'W', p.e.ref_w, p.e.chain.map(c => c.tris + '@' + c.from_m).join(' '), 'cull', p.e.cull_m, ((Date.now() - t0) / 1000).toFixed(0) + 's');
  }
  fs.writeFileSync(libPath, JSON.stringify(lib, null, 1));
}
lib.switch_rule = { by: 'world/lod lodkit.switchDistance (p99 vs maker view, 1 px fog-weighted, 4 px raw) + gateSwitch; run_lod.js chain selection', vis_m: VIS_M, view: L.VIEW, max_levels: MAX_LEVELS, measured: new Date().toISOString() };
fs.writeFileSync(libPath, JSON.stringify(lib, null, 1));
console.log('REEF_CHAIN done');
