// PINNED COPY for World Maker (level design R7, 11 Dec 2026): the Debris maker core from project files archive/ue_era/life.tar.gz
// (life/debris_maker/debris.js, 21 Nov 2026), unchanged except that colony.js is optional (World Maker uses the reef_rock source only).
// Alien Ocean - Debris maker core (browser + node, no dependencies besides colony.js).
// Gary 2026-11-02 06:57Z: "Debris maker: pieces of shells/coral at different disintegration stages to be scattered / fed into the world."
//
// One record per debris kind (data only). Two sources:
//   colony : a real Colony Maker colony (ColonyGen.build) is cut into pieces; colony.js is only read
//   shell  : two shared shell plans, coil (gastropods, Raup 1966 coiling) and valve (bivalves)
// One shared break-down pipeline for every kind, on a voxel grid so every piece comes out closed and clean:
//   source -> inside mask -> fracture (rough Voronoi cell) -> borings -> coralline crust -> rounding (morphological opening)
//   -> signed distance -> marching tetrahedra (always watertight, 2-manifold) -> smoothing onto the surface -> QEM decimation
//   -> colours from the source surface -> resting pose.
// Stages are data (STAGES): fresh, broken, colonised, encrusted, rubble, gravel; below 4 mm it is sand (the seabed sand textures).
// Units metres, z up, piece resting on z = 0 at its most stable pose.
const DebrisGen = (() => {
  "use strict";
  const SCHEMA = "alien-ocean/debris-record/1", MIX_SCHEMA = "alien-ocean/debris-mix/1", VERSION = 1;
  const CG = (typeof ColonyGen !== "undefined") ? ColonyGen : (() => { try { return require("../colony_maker/colony.js"); } catch (e) { return null; } })();

  // ---------------------------------------------------------------- small helpers
  function rng(seed) { let a = (seed >>> 0) || 1; return () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
  function hashStr(s) { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return h >>> 0; }
  const clamp = (x, a, b) => x < a ? a : x > b ? b : x, lerp = (a, b, t) => a + (b - a) * t;
  function lattice(seed) { const r = rng(seed * 7919 + 17), G = new Float32Array(4096); for (let i = 0; i < 4096; i++) G[i] = r() * 2 - 1; return G; }
  function vnoise(G, x, y, z) {
    const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z), fx = x - xi, fy = y - yi, fz = z - zi;
    const u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy), w = fz * fz * (3 - 2 * fz);
    const g = (a, b, c) => G[(((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) >>> 0) & 4095];
    const x00 = lerp(g(xi, yi, zi), g(xi + 1, yi, zi), u), x10 = lerp(g(xi, yi + 1, zi), g(xi + 1, yi + 1, zi), u);
    const x01 = lerp(g(xi, yi, zi + 1), g(xi + 1, yi, zi + 1), u), x11 = lerp(g(xi, yi + 1, zi + 1), g(xi + 1, yi + 1, zi + 1), u);
    return lerp(lerp(x00, x10, v), lerp(x01, x11, v), w);
  }
  function fbm(G, x, y, z, oct) { let s = 0, a = 0.5, f = 1; for (let o = 0; o < oct; o++) { s += a * vnoise(G, x * f, y * f, z * f); a *= 0.5; f *= 2.03; } return s; }
  function hexRGB(h) { const v = parseInt(String(h || "#888888").replace("#", ""), 16) || 0; return [((v >> 16) & 255) / 255, ((v >> 8) & 255) / 255, (v & 255) / 255]; }
  const now = () => (typeof performance !== "undefined" ? performance : Date).now();

  // ---------------------------------------------------------------- stages (shared data; no code per kind)
  // size: the piece's intermediate axis b in metres (Wentworth 1922: cobble 64-256 mm, pebble 4-64, granule 2-4; sand below 2-4 mm).
  // cut: break into pieces (0 = whole). round: rounding radius as a fraction of the piece's thickness. wear: whole-surface loss (fraction of thickness).
  // bore: borings per cm2 of surface (clionid sponges, worms, bivalves; Perry & Hepburn 2008). crust: share of the upper surface under coralline crust.
  // turf: algal turf film on the colour. bleach: colour lost to white/grey (organic pigment gone).
  const STAGES = {
    fresh:     { order: 0, name: "Fresh",     size: [0.08, 0.40], cut: 1, round: 0.00, wear: 0.00, bore: 0.00, crust: 0.0, turf: 0.0, film: 0.0, bleach: 0.92, fade: 0.0, years: "days" },
    broken:    { order: 1, name: "Broken",    size: [0.03, 0.25], cut: 1, round: 0.03, wear: 0.00, bore: 0.00, crust: 0.0, turf: 0.15, film: 0.15, bleach: 0.97, fade: 0.1, years: "weeks" },
    colonised: { order: 2, name: "Colonised", size: [0.03, 0.20], cut: 1, round: 0.08, wear: 0.01, bore: 0.15, crust: 0.0, turf: 0.7, film: 0.4, bleach: 1.0, fade: 0.25, years: "months" },
    encrusted: { order: 3, name: "Encrusted", size: [0.025, 0.16], cut: 1, round: 0.16, wear: 0.02, bore: 0.45, crust: 0.45, turf: 0.5, film: 0.6, bleach: 1.0, fade: 0.45, years: "1-5 years" },
    rubble:    { order: 4, name: "Worn rubble", size: [0.016, 0.12], cut: 1, round: 0.42, wear: 0.06, bore: 0.25, crust: 0.25, turf: 0.25, film: 0.45, bleach: 1.0, fade: 0.75, years: "5-50 years, high energy" },
    gravel:    { order: 5, name: "Gravel",    size: [0.004, 0.016], cut: 1, round: 0.45, wear: 0.05, bore: 0.0, crust: 0.0, turf: 0.0, film: 0.3, bleach: 1.0, fade: 0.85, years: "decades" },
  };
  const STAGE_KEYS = Object.keys(STAGES);
  const SAND = { name: "Sand", size: [0.00006, 0.004], textures: "seabed/tools/make_sand_textures.py -> T_SandFine_*, T_SandCoarse_* (1-15 mm debris layer)" };

  // ---------------------------------------------------------------- shell plans (ranges: [min, max, default, label])
  const PLANS = {
    coil: {   // Raup (1966): a generating curve swept round an axis, growing W per whorl, sliding T down the axis
      size: [0.01, 0.25, 0.05, "Shell height (m)"], W: [1.4, 12, 2.4, "Whorl expansion per turn (W)"], T: [0, 4, 1.6, "Translation down the axis (T)"],
      gap: [0, 0.6, 0.05, "Distance from the axis (D)"], ap: [0.5, 6, 1.2, "Aperture height / width"], tilt: [-40, 40, 0, "Aperture tilt (deg)"],
      turns: [2, 12, 6, "Turns"], thick: [0.02, 0.25, 0.08, "Wall thickness (x whorl radius)"], ribs: [0, 40, 0, "Axial ribs per turn"],
      ribH: [0, 0.25, 0, "Axial rib height"], cords: [0, 30, 0, "Spiral cords"], cordH: [0, 0.15, 0, "Spiral cord height"],
      knobs: [0, 0.3, 0, "Shoulder knobs"], shoulder: [0, 0.6, 0, "Shoulder angle"], taper: [-0.9, 0.9, 0, "Aperture wider at top (+) or base (-)"], square: [0, 1, 0, "Squared whorl section"], lip: [0, 0.3, 0.05, "Outer lip thickening"],
    },
    valve: {  // one bivalve valve: an outline swept from the umbo, domed, with radial ribs and commissure folds
      size: [0.01, 0.5, 0.05, "Valve length (m)"], width: [0.5, 1.6, 1.0, "Width / length"], dome: [0.05, 0.6, 0.3, "Convexity (height / length)"],
      umbo: [0, 0.5, 0.15, "Umbo set back from centre"], beak: [0, 0.3, 0.08, "Beak curl"], ribs: [0, 60, 26, "Radial ribs"],
      ribH: [0, 0.06, 0.012, "Rib height (x length)"], folds: [0, 8, 0, "Commissure folds"], foldH: [0, 0.2, 0, "Fold height (x length)"],
      scales: [0, 1, 0, "Fluted scales on the folds"], growth: [0, 1, 0.3, "Growth lines"], thick: [0.01, 0.12, 0.03, "Wall thickness (x length)"],
      skew: [-0.3, 0.3, 0.05, "Skew (front / back)"],
    },
  };

  // ---------------------------------------------------------------- kinds = records (data only)
  // colours: outer (living or shell outside), inner (fracture / inside: bare skeleton or nacre), pattern (shell bands or spots), crust, turf.
  const KINDS = {
    thicket:     { name: "Branching coral rubble", group: "coral", source: { type: "colony", kind: "thicket" }, seed: 201, colours: { inner: "#efeadb" } },
    crest_coral: { name: "Crest coral rubble", group: "coral", source: { type: "colony", kind: "crest_coral" }, seed: 202, colours: { inner: "#f1ecdf" } },
    table:       { name: "Table coral plate", group: "coral", source: { type: "colony", kind: "table" }, seed: 203, colours: { inner: "#ece6d6" } },
    boulder:     { name: "Boulder coral chunk", group: "coral", source: { type: "colony", kind: "boulder" }, seed: 204, colours: { inner: "#e6dfcc" } },
    brain:       { name: "Brain coral chunk", group: "coral", source: { type: "colony", kind: "brain" }, seed: 205, colours: { inner: "#e9e2cf" } },
    spiral:      { name: "Plate coral shard", group: "coral", source: { type: "colony", kind: "spiral" }, seed: 206, colours: { inner: "#efe8d6" } },
    halimeda:    { name: "Coin weed segments", group: "algae", source: { type: "colony", kind: "halimeda" }, seed: 207, colours: { inner: "#f4f2e8" } },
    cockle:      { name: "Cockle valve", group: "shell", source: { type: "shell", plan: "valve" }, seed: 211,
                   n: { size: 0.045, width: 1.02, dome: 0.36, umbo: 0.12, beak: 0.1, ribs: 26, ribH: 0.045, folds: 0, foldH: 0, scales: 0, growth: 0.4, thick: 0.035, skew: 0.06 },
                   colours: { outer: "#d9c6a4", inner: "#f3eee6", pattern: "#b58a5a" }, e: { pattern: "bands" } },
    giant_clam:  { name: "Giant clam valve", group: "shell", source: { type: "shell", plan: "valve" }, seed: 212,
                   n: { size: 0.32, width: 0.62, dome: 0.32, umbo: 0.02, beak: 0.04, ribs: 0, ribH: 0, folds: 5, foldH: 0.16, scales: 0.6, growth: 0.6, thick: 0.022, skew: 0.12 },
                   colours: { outer: "#e8e2d4", inner: "#f6f3ec", pattern: "#cfc6b2" }, e: { pattern: "none" } },
    cone:        { name: "Cone shell", group: "shell", source: { type: "shell", plan: "coil" }, seed: 213,
                   n: { size: 0.055, W: 2.6, T: 0.5, gap: 0, ap: 4.0, tilt: 0, turns: 8, thick: 0.08, ribs: 0, ribH: 0, cords: 0, cordH: 0, knobs: 0, shoulder: 0.35, taper: 0.75, lip: 0.02 },
                   colours: { outer: "#e6d6b0", inner: "#f2ebe0", pattern: "#6a4326" }, e: { pattern: "tent" } },
    top_shell:   { name: "Top shell", group: "shell", source: { type: "shell", plan: "coil" }, seed: 214,
                   n: { size: 0.05, W: 1.65, T: 2.6, gap: 0.0, ap: 0.6, tilt: -30, turns: 9, thick: 0.1, taper: 0.0, square: 0.9, ribs: 0, ribH: 0, cords: 6, cordH: 0.02, knobs: 0, shoulder: 0.2, lip: 0.04 },
                   colours: { outer: "#d8c8b8", inner: "#efe7e2", pattern: "#9a3b32" }, e: { pattern: "flames" } },
    // reef rock: a block of cemented reef framework that fell from a wall, spur front or pinnacle (rockfall after bioerosion undercut).
    // Tabular (bedding), cut by fractures, bored; the weathered outside is grey-tan, a fresh break is cream white.
    reef_rock:   { name: "Reef rock block", group: "rock", source: { type: "rock" }, seed: 221, colours: { outer: "#a59d88", inner: "#e4ddcb" } },
  };

  // creature interaction: same fields as the colony record (ColonyGen.INTERACT). Debris is dead skeleton or empty shell, so
  // flex, sting, glow and retract are 0; the record holds the base values, build() returns stage-adjusted values in mesh.interact.
  const IXF = ["hardness", "flex", "breaks", "sting", "grazed", "scent", "glow", "retract"];
  const IX = (hardness, breaks, grazed, scent) => ({ hardness, flex: 0, breaks, sting: 0, grazed, scent, glow: 0, retract: 0 });
  const KIND_IX = { thicket: IX(0.85, 0.55, 0.1, 0.05), crest_coral: IX(0.85, 0.45, 0.1, 0.05), table: IX(0.8, 0.5, 0.1, 0.05), boulder: IX(0.9, 0.1, 0.1, 0.05),
    brain: IX(0.9, 0.1, 0.1, 0.05), spiral: IX(0.8, 0.5, 0.1, 0.05), halimeda: IX(0.55, 0.6, 0.15, 0.05),
    cockle: IX(0.9, 0.3, 0.05, 0.05), giant_clam: IX(0.95, 0.1, 0.05, 0.05), cone: IX(0.95, 0.15, 0.05, 0.05), top_shell: IX(0.95, 0.15, 0.05, 0.05),
    reef_rock: IX(1.0, 0.03, 0.1, 0.03) };
  // stage changes: fresh breaks still smell of dying tissue; turf and crust feed grazers; rounding removes the edges that snap
  function stageInteract(base, st) {
    const o = Object.assign({}, base);
    o.scent = clamp(base.scent + (st.order === 0 ? 0.3 : st.order === 1 ? 0.1 : 0) + 0.2 * st.turf, 0, 1);
    o.grazed = clamp(Math.max(base.grazed, 0.85 * st.turf + 0.3 * st.crust), 0, 1);
    o.breaks = clamp(base.breaks * (1 - 1.6 * st.round) * (1 - 0.5 * st.bore) + 0.25 * st.bore, 0, 1);
    o.hardness = clamp(base.hardness * (1 - 0.35 * st.bore) + 0.05 * st.crust, 0, 1);
    for (const f of IXF) o[f] = Math.round(o[f] * 100) / 100;
    return o;
  }
  function record(kind) {
    const k = KINDS[kind] || KINDS.thicket, key = KINDS[kind] ? kind : "thicket";
    const rec = { schema: SCHEMA, key, kind: key, name: k.name, group: k.group, source: JSON.parse(JSON.stringify(k.source)), seed: k.seed,
      colours: Object.assign({ outer: null, inner: "#ece6d8", pattern: null, crust: "#ad6f8b", turf: "#6d6a42", bore: "#5c5348", film: "#8e8c76" }, k.colours), e: Object.assign({}, k.e || {}), n: {} };
    if (k.source.type === "shell") { const P = PLANS[k.source.plan]; for (const nm in P) rec.n[nm] = k.n && k.n[nm] != null ? k.n[nm] : P[nm][2]; }
    rec.interact = Object.assign({}, KIND_IX[key]);   // same block as the colony record's rec.interact (ColonyGen.INTERACT)
    return rec;
  }
  function check(recIn) {
    const notes = [], rec = JSON.parse(JSON.stringify(recIn || {}));
    if (rec.schema !== SCHEMA) notes.push("schema '" + rec.schema + "' is not " + SCHEMA);
    rec.source = rec.source || { type: "colony", kind: "thicket" };
    if (rec.source.type === "colony") {
      if (!CG || !CG.KINDS[rec.source.kind]) { notes.push("colony kind '" + rec.source.kind + "' unknown: thicket used"); rec.source.kind = "thicket"; }
    } else if (rec.source.type === "shell") {
      if (!PLANS[rec.source.plan]) { notes.push("shell plan '" + rec.source.plan + "' unknown: valve used"); rec.source.plan = "valve"; }
      const P = PLANS[rec.source.plan]; rec.n = rec.n || {};
      for (const nm in P) { let v = +rec.n[nm]; if (!Number.isFinite(v)) { if (rec.n[nm] != null) notes.push(nm + " not a number: default"); v = P[nm][2]; }
        if (v < P[nm][0] || v > P[nm][1]) notes.push(nm + " " + v + " outside " + P[nm][0] + "-" + P[nm][1] + ": clamped"); rec.n[nm] = clamp(v, P[nm][0], P[nm][1]); }
    } else if (rec.source.type !== "rock") { notes.push("source type '" + rec.source.type + "' unknown: colony thicket used"); rec.source = { type: "colony", kind: "thicket" }; }
    rec.colours = Object.assign({ inner: "#ece6d8", crust: "#ad6f8b", turf: "#6d6a42", bore: "#5c5348", film: "#8e8c76" }, rec.colours || {});
    rec.seed = (rec.seed >>> 0) || 1; rec.e = rec.e || {};
    const ixDef = KIND_IX[rec.key] || IX(0.85, 0.4, 0.1, 0.05), ix = rec.interact && typeof rec.interact === "object" ? rec.interact : {};
    if (rec.interact != null && typeof rec.interact !== "object") notes.push("interact not an object: defaults");
    rec.interact = {};
    for (const f of IXF) { let v = +ix[f]; if (!Number.isFinite(v)) { if (ix[f] != null) notes.push("interact." + f + " not a number: default"); v = ixDef[f]; }
      if (v < 0 || v > 1) notes.push("interact." + f + " " + v + " outside 0-1: clamped"); rec.interact[f] = clamp(v, 0, 1); }
    return { rec, notes };
  }
  function vary(recIn, seed, bold) {
    const { rec } = check(recIn), r = rng(seed * 2654435761 + 7), b = clamp(bold == null ? 0.3 : bold, 0, 1);
    rec.seed = (seed * 9973 + 11) >>> 0;
    if (rec.source.type === "shell") { const P = PLANS[rec.source.plan];
      for (const nm in P) { const [lo, hi] = P[nm], v = rec.n[nm]; if (nm === "size") continue; rec.n[nm] = clamp(v + (r() * 2 - 1) * b * 0.35 * (hi - lo), lo, hi); if (nm === "ribs" || nm === "folds" || nm === "cords" || nm === "turns") rec.n[nm] = Math.round(rec.n[nm]); } }
    return rec;
  }
  const PLACE = { energy: [0, 1, 0.35, "Wave energy (0 lagoon - 1 surf zone)"] };

  // ---------------------------------------------------------------- source meshes
  const SRC_CACHE = new Map();
  function colonySource(rec) {
    const k = "c:" + rec.source.kind + ":" + rec.seed;
    if (SRC_CACHE.has(k)) return SRC_CACHE.get(k);
    const crec = CG.record(rec.source.kind); crec.seed = (crec.seed + rec.seed * 31) >>> 0;
    const m = CG.build(crec, {}, { detail: "view", skin: false }), col = CG.colours(m);
    const out = { pos: m.pos, idx: m.idx, colour: col, kind: "solid", thick: null, rec: crec, info: m.info, branchD: m.info && m.info.diam && m.info.diam.length ? median(m.info.diam) : null };
    out.comps = components(out.pos, out.idx);
    SRC_CACHE.set(k, out); return out;
  }
  // reef rock source: a closed star-shaped blob about 1 m across (cube-sphere, radial displacement), tabular along z (bedding),
  // with a few flat bedding and joint planes and a rough outside; colour per vertex = weathered rock (outer, mottled)
  function rockSource(rec) {
    const k = "r:" + rec.seed; if (SRC_CACHE.has(k)) return SRC_CACHE.get(k);
    const G = lattice(rec.seed * 3 + 5), r = rng(rec.seed * 911 + 3), N = 24, P = [], I = [], C = [];
    const flat = 0.55 + 0.2 * r(), planes = [];
    for (let p = 0; p < 5; p++) { const a = r() * 6.283, e = (r() - 0.5) * (p < 2 ? 0.4 : 2.2); planes.push([Math.cos(a) * Math.cos(e), Math.sin(a) * Math.cos(e), Math.sin(e), 0.62 + 0.25 * r()]); }
    planes.push([0, 0, 1, 0.5 * flat + 0.05 * r()], [0, 0, -1, 0.5 * flat + 0.05 * r()]);   // bedding top and base
    const outer = hexRGB(rec.colours.outer || "#a59d88"), vid = new Map();
    const V = (x, y, z) => { const key = Math.round(x * 1e4) + "," + Math.round(y * 1e4) + "," + Math.round(z * 1e4); let v = vid.get(key); if (v !== undefined) return v;
      const l = Math.hypot(x, y, z), dx = x / l, dy = y / l, dz = z / l;
      let R = 0.5 * (1 + 0.16 * fbm(G, dx * 2.2, dy * 2.2, dz * 2.2, 3) + 0.035 * fbm(G, dx * 9 + 7, dy * 9, dz * 9, 2));
      const ez = dz / flat; R /= Math.hypot(dx, dy, ez) / 1;   // tabular: squash along z
      for (const q of planes) { const c = dx * q[0] + dy * q[1] + dz * q[2]; if (c > 1e-3) R = Math.min(R, q[3] * 0.5 / c * (1 + 0.02 * fbm(G, dx * 14, dy * 14, dz * 14, 2))); }   // flat faces
      v = P.length / 3; P.push(dx * R, dy * R, dz * R);
      const m = 0.82 + 0.25 * fbm(G, dx * 6 + 3, dy * 6, dz * 6, 3); C.push(clamp(outer[0] * m, 0, 1) * 255, clamp(outer[1] * m, 0, 1) * 255, clamp(outer[2] * m, 0, 1) * 255, 255);
      vid.set(key, v); return v; };
    // six cube faces, N x N quads, outward winding
    const F = [[0, 1, 2, 1], [0, 1, 2, -1], [1, 2, 0, 1], [1, 2, 0, -1], [2, 0, 1, 1], [2, 0, 1, -1]];
    for (const [a, b, c, sgn] of F) for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const q = (ii, jj) => { const p = [0, 0, 0]; p[a] = -1 + 2 * ii / N; p[b] = -1 + 2 * jj / N; p[c] = sgn; return V(p[0], p[1], p[2]); };
      const v00 = q(i, j), v10 = q(i + 1, j), v01 = q(i, j + 1), v11 = q(i + 1, j + 1);
      if (sgn > 0) I.push(v00, v10, v11, v00, v11, v01); else I.push(v00, v11, v10, v00, v01, v11); }
    const out = { pos: new Float32Array(P), idx: new Uint32Array(I), colour: new Uint8Array(C), kind: "solid", thick: null, rec: null, info: null, branchD: null };
    out.comps = components(out.pos, out.idx); SRC_CACHE.set(k, out); return out;
  }
  function median(a) { const s = Array.from(a).sort((x, y) => x - y); return s[s.length >> 1]; }
  // connected pieces of a mesh (by welded position), each with its bounding box and triangle list
  function components(P, I) {
    const nv = P.length / 3, key = new Map(), rem = new Int32Array(nv);
    for (let i = 0; i < nv; i++) { const s = Math.round(P[3 * i] * 2e5) + "," + Math.round(P[3 * i + 1] * 2e5) + "," + Math.round(P[3 * i + 2] * 2e5); let v = key.get(s); if (v === undefined) { v = key.size; key.set(s, v); } rem[i] = v; }
    const par = new Int32Array(key.size); for (let i = 0; i < par.length; i++) par[i] = i;
    const find = x => { while (par[x] !== x) { par[x] = par[par[x]]; x = par[x]; } return x; };
    for (let t = 0; t < I.length; t += 3) { const a = find(rem[I[t]]), b = find(rem[I[t + 1]]), c = find(rem[I[t + 2]]); par[b] = a; par[find(c)] = a; }
    const map = new Map(), comps = [];
    for (let t = 0; t < I.length; t += 3) {
      const r = find(rem[I[t]]); let c = map.get(r);
      if (!c) { c = { tris: [], box: [1e9, 1e9, 1e9, -1e9, -1e9, -1e9] }; map.set(r, c); comps.push(c); }
      c.tris.push(t);
      for (let e = 0; e < 3; e++) { const v = I[t + e] * 3; for (let a = 0; a < 3; a++) { c.box[a] = Math.min(c.box[a], P[v + a]); c.box[a + 3] = Math.max(c.box[a + 3], P[v + a]); } }
    }
    return comps;
  }

  // shell surfaces: a parametric sheet (u around, v along) with per-vertex parameters for colour; thickened later
  function shellSource(rec) {
    const k = "s:" + JSON.stringify(rec.n) + rec.source.plan + rec.seed + JSON.stringify(rec.e);
    if (SRC_CACHE.has(k)) return SRC_CACHE.get(k);
    const out = rec.source.plan === "coil" ? coilSheet(rec) : valveSheet(rec);
    out.kind = "sheet"; out.comps = null; SRC_CACHE.set(k, out); return out;
  }
  function sheet(nu, nv, fn) {   // grid sheet: fn(u, v) -> [x, y, z, thickness, colourParam]
    const P = new Float32Array(nu * nv * 3), T = new Float32Array(nu * nv), C = new Float32Array(nu * nv * 2), O = new Float32Array(nu * nv * 3), I = [];
    for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) { const q = fn(i / (nu - 1), j / (nv - 1)), o = j * nu + i; P[o * 3] = q[0]; P[o * 3 + 1] = q[1]; P[o * 3 + 2] = q[2]; T[o] = q[3]; C[o * 2] = q[4]; C[o * 2 + 1] = q[5]; O[o * 3] = q[6]; O[o * 3 + 1] = q[7]; O[o * 3 + 2] = q[8]; }
    for (let j = 0; j < nv - 1; j++) for (let i = 0; i < nu - 1; i++) { const a = j * nu + i, b = a + 1, c = a + nu, d = c + 1; I.push(a, b, d, a, d, c); }
    return { pos: P, idx: new Uint32Array(I), thickV: T, param: C, out: O };
  }
  function coilSheet(rec) {
    const n = rec.n, G = lattice(rec.seed), W = n.W, k = Math.log(W) / (2 * Math.PI), th1 = n.turns * 2 * Math.PI;
    const a0 = 1, b0 = n.ap, Rc0 = a0 * (1 + n.gap * 4), tilt = n.tilt * Math.PI / 180;
    const nu = 40, nv = Math.round(40 * n.turns);
    const raw = sheet(nu, nv, (u, v) => {
      const th = v * th1, s = Math.exp(k * (th - th1)), phi = u * 2 * Math.PI;
      const ee = 1 - 0.7 * n.square, cph = Math.cos(phi), sph = Math.sin(phi);
      let px = Math.sign(cph) * Math.pow(Math.abs(cph), ee), pz = Math.sign(sph) * Math.pow(Math.abs(sph), ee);
      px *= 1 + n.taper * pz;
      // shoulder: square the outer upper corner of the whorl (cones, tops)
      const sh = n.shoulder * Math.max(0, px) * Math.max(0, pz); px += sh * 0.6; pz += sh * 0.3;
      let bump = 1 + n.ribH * Math.pow(0.5 + 0.5 * Math.cos(th * n.ribs), 3) + n.cordH * Math.cos(phi * n.cords)
        + n.knobs * Math.pow(Math.max(0, Math.cos(th * 9)), 6) * Math.max(0, px * pz * 2);
      const lip = 1 + n.lip * Math.pow(Math.max(0, (v - 0.985) / 0.015), 2);
      px *= a0 * bump; pz *= b0 * bump;
      const rx = px * Math.cos(tilt) - pz * Math.sin(tilt), rz = px * Math.sin(tilt) + pz * Math.cos(tilt);
      const R = (Rc0 + rx) * s, z = (-n.T * Rc0 * (th - th1) / (2 * Math.PI) * 0 + rz) * s - n.T * Rc0 * s * 1.0;
      const thick = n.thick * a0 * s * lip * (1 + 0.6 * Math.max(0, 1 - th / (2 * Math.PI)));
      return [R * Math.cos(th), R * Math.sin(th), z, thick, th / (2 * Math.PI), phi, rx * Math.cos(th), rx * Math.sin(th), rz];
    });
    return fitShell(raw, n.size, "z");
  }
  function valveSheet(rec) {
    const n = rec.n, G = lattice(rec.seed), nu = 120, nv = 56;
    const raw = sheet(nu, nv, (u, v) => {
      const a = u * Math.PI * 2, rho = Math.max(0.0, v);          // a around the outline (0 at the hinge, back of the umbo), rho from the umbo out
      // outline: an egg (wider at the front) with skew, then commissure folds scallop it
      let ox = Math.sin(a) * n.width * 0.5, oy = -Math.cos(a) * 0.5;
      ox += n.skew * 0.5 * Math.cos(a) * Math.abs(Math.sin(a)); oy += 0.06 * Math.sin(a) * Math.sin(a);
      const Uy = -0.5 + n.umbo + 0.02;                             // umbo near the hinge edge
      const fold = n.folds > 0 ? Math.cos(a * n.folds) : 0, fa = Math.pow(Math.abs(Math.sin(a * 0.5)), 0.6);
      const scal = 1 + n.foldH * 0.6 * Math.max(0, fold) * fa * Math.pow(rho, 2);
      const x = lerp(0, ox * scal, rho), y = lerp(Uy, oy * scal, rho);
      // dome: highest a little in front of the umbo, falling to the rim; beak curls the umbo over the hinge
      let z = n.dome * Math.pow(1 - rho * rho, 0.75) + n.beak * Math.pow(1 - rho, 4) * 0.5;
      z += n.ribH * Math.pow(0.5 + 0.5 * Math.cos(a * n.ribs), 1.5) * Math.pow(rho, 0.7) * fa;
      z += n.foldH * fold * Math.pow(rho, 1.6) * fa;
      if (n.scales > 0 && n.folds > 0) z += n.scales * 0.02 * Math.pow(Math.max(0, fold), 4) * Math.max(0, Math.sin(rho * 36)) * rho;
      z += n.growth * 0.003 * Math.sin(rho * 70 + vnoise(G, a * 3, rho * 5, 0) * 3) * rho;
      const thick = n.thick * (0.8 + 0.6 * (1 - rho)) * (1 + 0.3 * Math.max(0, fold) * fa);
      return [x, y, z, thick, rho, a, 0, 0, 1];
    });
    // the umbo row (rho = 0) is one point: keep the grid but nothing breaks since the sheet is thickened in the voxel pass
    return fitShell(raw, n.size, "y");
  }
  function fitShell(sh, size, axis) {   // scale so the shell's length on its main axis = size; base on z = 0
    const P = sh.pos; let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
    for (let i = 0; i < P.length; i += 3) for (let a = 0; a < 3; a++) { lo[a] = Math.min(lo[a], P[i + a]); hi[a] = Math.max(hi[a], P[i + a]); }
    const ax = axis === "z" ? 2 : 1, s = size / Math.max(1e-9, hi[ax] - lo[ax]);
    for (let i = 0; i < P.length; i += 3) { P[i] = (P[i] - (lo[0] + hi[0]) / 2) * s; P[i + 1] = (P[i + 1] - (lo[1] + hi[1]) / 2) * s; P[i + 2] = (P[i + 2] - lo[2]) * s; }
    for (let i = 0; i < sh.thickV.length; i++) sh.thickV[i] *= s;
    sh.size = size; return sh;
  }

  // ---------------------------------------------------------------- grid
  function Grid(box, h, pad) {
    const g = { h, ox: box[0] - pad * h, oy: box[1] - pad * h, oz: box[2] - pad * h };
    g.nx = Math.ceil((box[3] - box[0]) / h) + 2 * pad + 1; g.ny = Math.ceil((box[4] - box[1]) / h) + 2 * pad + 1; g.nz = Math.ceil((box[5] - box[2]) / h) + 2 * pad + 1;
    g.n = g.nx * g.ny * g.nz; return g;
  }
  const IDX = (g, i, j, k) => (k * g.ny + j) * g.nx + i;

  // closest point on a triangle (Ericson), returns squared distance and barycentrics in out
  function triDist2(px, py, pz, ax, ay, az, bx, by, bz, cx, cy, cz, out) {
    const abx = bx - ax, aby = by - ay, abz = bz - az, acx = cx - ax, acy = cy - ay, acz = cz - az, apx = px - ax, apy = py - ay, apz = pz - az;
    const d1 = abx * apx + aby * apy + abz * apz, d2 = acx * apx + acy * apy + acz * apz;
    let u, v, w;
    if (d1 <= 0 && d2 <= 0) { u = 1; v = 0; w = 0; }
    else {
      const bpx = px - bx, bpy = py - by, bpz = pz - bz, d3 = abx * bpx + aby * bpy + abz * bpz, d4 = acx * bpx + acy * bpy + acz * bpz;
      if (d3 >= 0 && d4 <= d3) { u = 0; v = 1; w = 0; }
      else {
        const vc = d1 * d4 - d3 * d2;
        if (vc <= 0 && d1 >= 0 && d3 <= 0) { const t = d1 / (d1 - d3); u = 1 - t; v = t; w = 0; }
        else {
          const cpx = px - cx, cpy = py - cy, cpz = pz - cz, d5 = abx * cpx + aby * cpy + abz * cpz, d6 = acx * cpx + acy * cpy + acz * cpz;
          if (d6 >= 0 && d5 <= d6) { u = 0; v = 0; w = 1; }
          else {
            const vb = d5 * d2 - d1 * d6;
            if (vb <= 0 && d2 >= 0 && d6 <= 0) { const t = d2 / (d2 - d6); u = 1 - t; v = 0; w = t; }
            else {
              const va = d3 * d6 - d5 * d4;
              if (va <= 0 && (d4 - d3) >= 0 && (d5 - d6) >= 0) { const t = (d4 - d3) / ((d4 - d3) + (d5 - d6)); u = 0; v = 1 - t; w = t; }
              else { const den = 1 / (va + vb + vc); v = vb * den; w = vc * den; u = 1 - v - w; }
            }
          }
        }
      }
    }
    const qx = u * ax + v * bx + w * cx, qy = u * ay + v * by + w * cy, qz = u * az + v * bz + w * cz;
    out[0] = u; out[1] = v; out[2] = w;
    return (px - qx) * (px - qx) + (py - qy) * (py - qy) + (pz - qz) * (pz - qz);
  }
  // unsigned distance in a narrow band + nearest triangle (for colour lookup); tris = list of triangle starts in I
  function splat(g, P, I, tris, band0, D, NT, NB, TV) {
    const bc = [0, 0, 0], h = g.h;
    for (const t of tris) {
      const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3;
      const band = TV ? Math.max(TV[I[t]], TV[I[t + 1]], TV[I[t + 2]]) * 0.5 + 1.2 * h : band0, r = Math.ceil(band / h), band2 = (band + h) * (band + h);
      const x0 = Math.min(P[a], P[b], P[c]), x1 = Math.max(P[a], P[b], P[c]), y0 = Math.min(P[a + 1], P[b + 1], P[c + 1]), y1 = Math.max(P[a + 1], P[b + 1], P[c + 1]);
      const z0 = Math.min(P[a + 2], P[b + 2], P[c + 2]), z1 = Math.max(P[a + 2], P[b + 2], P[c + 2]);
      const i0 = Math.max(0, Math.floor((x0 - g.ox) / h) - r), i1 = Math.min(g.nx - 1, Math.ceil((x1 - g.ox) / h) + r);
      const j0 = Math.max(0, Math.floor((y0 - g.oy) / h) - r), j1 = Math.min(g.ny - 1, Math.ceil((y1 - g.oy) / h) + r);
      const k0 = Math.max(0, Math.floor((z0 - g.oz) / h) - r), k1 = Math.min(g.nz - 1, Math.ceil((z1 - g.oz) / h) + r);
      if (i0 > i1 || j0 > j1 || k0 > k1) continue;
      let pnx = (P[b + 1] - P[a + 1]) * (P[c + 2] - P[a + 2]) - (P[b + 2] - P[a + 2]) * (P[c + 1] - P[a + 1]), pny = (P[b + 2] - P[a + 2]) * (P[c] - P[a]) - (P[b] - P[a]) * (P[c + 2] - P[a + 2]), pnz = (P[b] - P[a]) * (P[c + 1] - P[a + 1]) - (P[b + 1] - P[a + 1]) * (P[c] - P[a]);
      const pl = Math.hypot(pnx, pny, pnz); if (pl < 1e-30) { pnx = pny = pnz = 0; } else { pnx /= pl; pny /= pl; pnz /= pl; }
      for (let k = k0; k <= k1; k++) { const pz = g.oz + k * h;
        for (let j = j0; j <= j1; j++) { const py = g.oy + j * h;
          for (let i = i0; i <= i1; i++) { const px = g.ox + i * h, o = IDX(g, i, j, k);
            const pd = (px - P[a]) * pnx + (py - P[a + 1]) * pny + (pz - P[a + 2]) * pnz; if (pd * pd > band2) continue;
            const d2 = triDist2(px, py, pz, P[a], P[a + 1], P[a + 2], P[b], P[b + 1], P[b + 2], P[c], P[c + 1], P[c + 2], bc);
            if (d2 < D[o]) { D[o] = d2; NT[o] = t; if (NB) { NB[o * 2] = bc[1]; NB[o * 2 + 1] = bc[2]; } } } } }
    }
  }
  // inside test for closed meshes: ray parity along x, y and z, separately for every connected piece (pieces may overlap), 2 of 3 votes
  function parityMask(g, P, I, comps, M) {
    const h = g.h, gx1 = g.ox + (g.nx - 1) * h, gy1 = g.oy + (g.ny - 1) * h, gz1 = g.oz + (g.nz - 1) * h;
    const J = [0.1234567, 0.2345671, 0.3456713];          // ray offsets off the lattice so no ray meets an edge exactly
    const vote = new Uint8Array(g.n);
    for (const c of comps) {
      const b = c.box; if (b[3] < g.ox || b[0] > gx1 || b[4] < g.oy || b[1] > gy1 || b[5] < g.oz || b[2] > gz1) continue;
      const i0 = clamp(Math.floor((b[0] - g.ox) / h), 0, g.nx - 1), i1 = clamp(Math.ceil((b[3] - g.ox) / h), 0, g.nx - 1);
      const j0 = clamp(Math.floor((b[1] - g.oy) / h), 0, g.ny - 1), j1 = clamp(Math.ceil((b[4] - g.oy) / h), 0, g.ny - 1);
      const k0 = clamp(Math.floor((b[2] - g.oz) / h), 0, g.nz - 1), k1 = clamp(Math.ceil((b[5] - g.oz) / h), 0, g.nz - 1);
      const ni = i1 - i0 + 1, nj = j1 - j0 + 1, nk = k1 - k0 + 1;
      for (let i = 0; i < ni * nj * nk; i++) vote[i] = 0;
      for (let ax = 0; ax < 3; ax++) {
        const ua = (ax + 1) % 3, va = (ax + 2) % 3, O = [g.ox, g.oy, g.oz], lo = [i0, j0, k0], cnt = [ni, nj, nk];
        const hits = new Map();
        for (const t of c.tris) {
          const A = I[t] * 3, B = I[t + 1] * 3, C = I[t + 2] * 3;
          const au = P[A + ua], av = P[A + va], bu = P[B + ua], bv = P[B + va], cu = P[C + ua], cv = P[C + va];
          const den = (bv - cv) * (au - cu) + (cu - bu) * (av - cv); if (Math.abs(den) < 1e-18) continue;
          const u0 = Math.max(lo[ua], Math.ceil((Math.min(au, bu, cu) - O[ua]) / h - J[ua])), u1 = Math.min(lo[ua] + cnt[ua] - 1, Math.floor((Math.max(au, bu, cu) - O[ua]) / h - J[ua]));
          const v0 = Math.max(lo[va], Math.ceil((Math.min(av, bv, cv) - O[va]) / h - J[va])), v1 = Math.min(lo[va] + cnt[va] - 1, Math.floor((Math.max(av, bv, cv) - O[va]) / h - J[va]));
          for (let iu = u0; iu <= u1; iu++) { const pu = O[ua] + (iu + J[ua]) * h;
            for (let iv = v0; iv <= v1; iv++) { const pv = O[va] + (iv + J[va]) * h;
              const l1 = ((bv - cv) * (pu - cu) + (cu - bu) * (pv - cv)) / den, l2 = ((cv - av) * (pu - cu) + (au - cu) * (pv - cv)) / den, l3 = 1 - l1 - l2;
              if (l1 < 0 || l2 < 0 || l3 < 0) continue;
              const pa = l1 * P[A + ax] + l2 * P[B + ax] + l3 * P[C + ax], key = iu * 100003 + iv;
              let L = hits.get(key); if (!L) { L = []; hits.set(key, L); } L.push(pa); } }
        }
        for (const [key, L] of hits) {
          if (L.length < 2) continue;
          L.sort((x, y) => x - y);
          const iu = Math.floor(key / 100003), iv = key - iu * 100003;
          let p = 0;
          for (let s = 0; s < cnt[ax]; s++) {
            const ia = lo[ax] + s, pa = O[ax] + ia * h;
            while (p < L.length && L[p] < pa) p++;
            if (((L.length - p) & 1) === 0 || p === 0) continue;   // odd crossings beyond, and at least one before = inside
            const ijk = [0, 0, 0]; ijk[ax] = ia - lo[ax]; ijk[ua] = iu - lo[ua]; ijk[va] = iv - lo[va];
            vote[(ijk[2] * nj + ijk[1]) * ni + ijk[0]]++;
          }
        }
      }
      for (let k = 0; k < nk; k++) for (let j = 0; j < nj; j++) for (let i = 0; i < ni; i++) if (vote[(k * nj + j) * ni + i] >= 2) M[IDX(g, i0 + i, j0 + j, k0 + k)] = 1;
    }
  }

  // ---------------------------------------------------------------- morphology on the grid
  // exact squared Euclidean distance transform (Felzenszwalb & Huttenlocher 2012), in cells^2; f: 0 at feature cells, INF elsewhere
  function edt1(f, n, d, v, z) {
    let k = 0; v[0] = 0; z[0] = -1e20; z[1] = 1e20;
    for (let q = 1; q < n; q++) {
      if (f[q] >= 1e19) { continue; }
      if (f[v[k]] >= 1e19) { v[k] = q; continue; }
      let s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
      while (s <= z[k]) { k--; s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]); }
      k++; v[k] = q; z[k] = s; z[k + 1] = 1e20;
    }
    if (f[v[0]] >= 1e19) { for (let q = 0; q < n; q++) d[q] = 1e20; return; }
    k = 0; for (let q = 0; q < n; q++) { while (z[k + 1] < q) k++; d[q] = (q - v[k]) * (q - v[k]) + f[v[k]]; }
  }
  function edt(g, feat) {   // feat: Uint8Array, 1 = feature; returns Float32 squared distance in cells^2
    const D = new Float64Array(g.n), m = Math.max(g.nx, g.ny, g.nz), f = new Float64Array(m), d = new Float64Array(m), v = new Int32Array(m), z = new Float64Array(m + 1);
    for (let i = 0; i < g.n; i++) D[i] = feat[i] ? 0 : 1e20;
    const pass = (n, stride, starts) => { for (const s of starts) { for (let q = 0; q < n; q++) f[q] = D[s + q * stride]; edt1(f, n, d, v, z); for (let q = 0; q < n; q++) D[s + q * stride] = d[q]; } };
    const sx = [], sy = [], sz = [];
    for (let k = 0; k < g.nz; k++) for (let j = 0; j < g.ny; j++) sx.push(IDX(g, 0, j, k));
    for (let k = 0; k < g.nz; k++) for (let i = 0; i < g.nx; i++) sy.push(IDX(g, i, 0, k));
    for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) sz.push(IDX(g, i, j, 0));
    pass(g.nx, 1, sx); pass(g.ny, g.nx, sy); pass(g.nz, g.nx * g.ny, sz);
    return D;
  }
  function erode(g, M, r) { if (r <= 0) return M; const out = new Uint8Array(g.n), inv = new Uint8Array(g.n); for (let i = 0; i < g.n; i++) inv[i] = M[i] ? 0 : 1; const D = edt(g, inv), r2 = r * r; for (let i = 0; i < g.n; i++) out[i] = M[i] && D[i] > r2 ? 1 : 0; return out; }
  function dilate(g, M, r) { if (r <= 0) return M; const out = new Uint8Array(g.n), D = edt(g, M), r2 = r * r; for (let i = 0; i < g.n; i++) out[i] = M[i] || D[i] <= r2 ? 1 : 0; return out; }
  function largest(g, M) {   // keep the largest 6-connected piece
    const lab = new Int32Array(g.n), st = new Int32Array(g.n); let best = 0, bestN = 0, L = 0;
    for (let s = 0; s < g.n; s++) {
      if (!M[s] || lab[s]) continue; L++; let sp = 0, cnt = 0; st[sp++] = s; lab[s] = L;
      while (sp) { const o = st[--sp]; cnt++; const i = o % g.nx, j = Math.floor(o / g.nx) % g.ny, k = Math.floor(o / (g.nx * g.ny));
        const nb = [i > 0 ? o - 1 : -1, i < g.nx - 1 ? o + 1 : -1, j > 0 ? o - g.nx : -1, j < g.ny - 1 ? o + g.nx : -1, k > 0 ? o - g.nx * g.ny : -1, k < g.nz - 1 ? o + g.nx * g.ny : -1];
        for (const q of nb) if (q >= 0 && M[q] && !lab[q]) { lab[q] = L; st[sp++] = q; } }
      if (cnt > bestN) { bestN = cnt; best = L; }
    }
    const out = new Uint8Array(g.n); if (best) for (let i = 0; i < g.n; i++) out[i] = lab[i] === best ? 1 : 0;
    return { M: out, count: bestN };
  }
  function signedField(g, M, passes) {   // metres, negative inside, then a light blur to remove the voxel steps
    const inv = new Uint8Array(g.n); for (let i = 0; i < g.n; i++) inv[i] = M[i] ? 0 : 1;
    const Do = edt(g, M), Di = edt(g, inv), F = new Float32Array(g.n);
    for (let i = 0; i < g.n; i++) F[i] = M[i] ? -(Math.sqrt(Di[i]) - 0.5) * g.h : (Math.sqrt(Do[i]) - 0.5) * g.h;
    blur(g, F, passes || 2); return F;
  }
  // after the blur: keep one solid (the largest 6-connected set of inside nodes) and fill closed voids, so the surface is one closed piece
  function cleanField(g, F) {
    const M = new Uint8Array(g.n); for (let i = 0; i < g.n; i++) M[i] = F[i] < 0 ? 1 : 0;
    const L1 = largest(g, M).M, out = new Uint8Array(g.n), st = new Int32Array(g.n); let sp = 0;
    for (let i = 0; i < g.n; i++) if (F[i] < 0 && !L1[i]) F[i] = 0.5 * g.h;
    // outside flood from the frame through non-solid nodes (6-connected)
    for (let k = 0; k < g.nz; k++) for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) if (i === 0 || j === 0 || k === 0 || i === g.nx - 1 || j === g.ny - 1 || k === g.nz - 1) { const o = IDX(g, i, j, k); if (!L1[o] && !out[o]) { out[o] = 1; st[sp++] = o; } }
    while (sp) { const o = st[--sp], i = o % g.nx, j = Math.floor(o / g.nx) % g.ny, k = Math.floor(o / (g.nx * g.ny));
      const nb = [i > 0 ? o - 1 : -1, i < g.nx - 1 ? o + 1 : -1, j > 0 ? o - g.nx : -1, j < g.ny - 1 ? o + g.nx : -1, k > 0 ? o - g.nx * g.ny : -1, k < g.nz - 1 ? o + g.nx * g.ny : -1];
      for (const q of nb) if (q >= 0 && !L1[q] && !out[q]) { out[q] = 1; st[sp++] = q; } }
    for (let i = 0; i < g.n; i++) if (!L1[i] && !out[i]) F[i] = -0.5 * g.h;
  }
  function gauss(g, F, sigma) {   // separable Gaussian on the grid, sigma in cells
    if (sigma < 0.3) return; const R = Math.ceil(sigma * 2.5), w = []; let sw = 0; for (let i = -R; i <= R; i++) { const v = Math.exp(-i * i / (2 * sigma * sigma)); w.push(v); sw += v; } for (let i = 0; i < w.length; i++) w[i] /= sw;
    const T = new Float32Array(g.n), strides = [1, g.nx, g.nx * g.ny], dims = [g.nx, g.ny, g.nz];
    for (let a = 0; a < 3; a++) { const st = strides[a], n = dims[a];
      for (let o = 0; o < g.n; o++) { const c = a === 0 ? o % g.nx : a === 1 ? Math.floor(o / g.nx) % g.ny : Math.floor(o / (g.nx * g.ny)); let acc = 0;
        for (let i = -R; i <= R; i++) { const cc = clamp(c + i, 0, n - 1); acc += w[i + R] * F[o + (cc - c) * st]; } T[o] = acc; }
      F.set(T); }
  }
  // abrasion as curvature flow: smooth the signed distance and keep what stays inside (rounds outlines, wears sculpture flat, keeps thin walls)
  function smoothMask(g, M, sigma) {
    if (sigma < 0.3) return M; const inv = new Uint8Array(g.n); for (let i = 0; i < g.n; i++) inv[i] = M[i] ? 0 : 1;
    const Do = edt(g, M), Di = edt(g, inv), F = new Float32Array(g.n); for (let i = 0; i < g.n; i++) F[i] = M[i] ? -(Math.sqrt(Di[i]) - 0.5) : (Math.sqrt(Do[i]) - 0.5);
    gauss(g, F, sigma); const out = new Uint8Array(g.n); for (let i = 0; i < g.n; i++) out[i] = F[i] < 0 ? 1 : 0; return out;
  }
  function blur(g, F, passes) {   // separable [1 2 1]/4 twice (about sigma 1 cell)
    const T = new Float32Array(g.n), strides = [1, g.nx, g.nx * g.ny], dims = [g.nx, g.ny, g.nz];
    for (let rep = 0; rep < passes; rep++) for (let a = 0; a < 3; a++) {
      const s = strides[a], n = dims[a];
      for (let o = 0; o < g.n; o++) { const c = a === 0 ? o % g.nx : a === 1 ? Math.floor(o / g.nx) % g.ny : Math.floor(o / (g.nx * g.ny));
        const l = c > 0 ? F[o - s] : F[o], r = c < n - 1 ? F[o + s] : F[o]; T[o] = 0.25 * l + 0.5 * F[o] + 0.25 * r; }
      F.set(T);
    }
  }

  // ---------------------------------------------------------------- marching tetrahedra (Freudenthal split: conforming, so the surface is closed and 2-manifold)
  const CORNER = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0], [0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]];
  const TETS = [[0, 1, 3, 7], [0, 1, 5, 7], [0, 2, 3, 7], [0, 2, 6, 7], [0, 4, 5, 7], [0, 4, 6, 7]];
  function contour(g, F) {
    const P = [], I = [], vmap = new Map(), h = g.h, eps = 1e-7 * h;
    for (let i = 0; i < g.n; i++) if (Math.abs(F[i]) < eps) F[i] = F[i] < 0 ? -eps : eps;      // no grid value exactly on the surface (sign kept)
    const vid = (a, b) => {
      const key = a < b ? a * g.n + b : b * g.n + a; let v = vmap.get(key); if (v !== undefined) return v;
      const fa = F[a], fb = F[b], t = fa / (fa - fb);
      const ai = a % g.nx, aj = Math.floor(a / g.nx) % g.ny, ak = Math.floor(a / (g.nx * g.ny)), bi = b % g.nx, bj = Math.floor(b / g.nx) % g.ny, bk = Math.floor(b / (g.nx * g.ny));
      P.push(g.ox + (ai + (bi - ai) * t) * h, g.oy + (aj + (bj - aj) * t) * h, g.oz + (ak + (bk - ak) * t) * h);
      v = P.length / 3 - 1; vmap.set(key, v); return v;
    };
    const cid = new Int32Array(8);
    for (let k = 0; k < g.nz - 1; k++) for (let j = 0; j < g.ny - 1; j++) for (let i = 0; i < g.nx - 1; i++) {
      let any = 0, all = 1;
      for (let c = 0; c < 8; c++) { cid[c] = IDX(g, i + CORNER[c][0], j + CORNER[c][1], k + CORNER[c][2]); const neg = F[cid[c]] < 0; any |= neg; all &= neg; }
      if (!any || all) continue;
      for (const T of TETS) {
        const v = [cid[T[0]], cid[T[1]], cid[T[2]], cid[T[3]]], ins = v.filter(x => F[x] < 0), out = v.filter(x => F[x] >= 0);
        if (ins.length === 0 || ins.length === 4) continue;
        let tris;
        if (ins.length === 1) tris = [[vid(ins[0], out[0]), vid(ins[0], out[1]), vid(ins[0], out[2])]];
        else if (ins.length === 3) tris = [[vid(out[0], ins[0]), vid(out[0], ins[1]), vid(out[0], ins[2])]];
        else { const a = vid(ins[0], out[0]), b = vid(ins[0], out[1]), c = vid(ins[1], out[1]), d = vid(ins[1], out[0]); tris = [[a, b, c], [a, c, d]]; }
        // orient: normal along the field's rise (from inside corners to outside corners)
        let cx = 0, cy = 0, cz = 0;
        for (const x of out) { cx += x % g.nx; cy += Math.floor(x / g.nx) % g.ny; cz += Math.floor(x / (g.nx * g.ny)); }
        cx /= out.length; cy /= out.length; cz /= out.length;
        let dx = 0, dy = 0, dz = 0; for (const x of ins) { dx += x % g.nx; dy += Math.floor(x / g.nx) % g.ny; dz += Math.floor(x / (g.nx * g.ny)); }
        dx = cx - dx / ins.length; dy = cy - dy / ins.length; dz = cz - dz / ins.length;
        for (const t of tris) {
          const A = t[0] * 3, B = t[1] * 3, C = t[2] * 3;
          const ux = P[B] - P[A], uy = P[B + 1] - P[A + 1], uz = P[B + 2] - P[A + 2], wx = P[C] - P[A], wy = P[C + 1] - P[A + 1], wz = P[C + 2] - P[A + 2];
          const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx;
          if (nx * dx + ny * dy + nz * dz < 0) I.push(t[0], t[2], t[1]); else I.push(t[0], t[1], t[2]);
        }
      }
    }
    return { P: new Float64Array(P), I: new Int32Array(I) };
  }
  function trilinear(g, F, x, y, z) {
    const fx = clamp((x - g.ox) / g.h, 0, g.nx - 1.001), fy = clamp((y - g.oy) / g.h, 0, g.ny - 1.001), fz = clamp((z - g.oz) / g.h, 0, g.nz - 1.001);
    const i = Math.floor(fx), j = Math.floor(fy), k = Math.floor(fz), u = fx - i, v = fy - j, w = fz - k, o = IDX(g, i, j, k), sx = 1, sy = g.nx, sz = g.nx * g.ny;
    return lerp(lerp(lerp(F[o], F[o + sx], u), lerp(F[o + sy], F[o + sy + sx], u), v), lerp(lerp(F[o + sz], F[o + sz + sx], u), lerp(F[o + sz + sy], F[o + sz + sy + sx], u), v), w);
  }
  // relax vertices toward their neighbours' centre (better triangle shapes), then pull back onto the surface
  function relax(g, F, P, I, iters) {
    const nv = P.length / 3, nb = Array.from({ length: nv }, () => new Set());
    for (let t = 0; t < I.length; t += 3) for (let e = 0; e < 3; e++) { nb[I[t + e]].add(I[t + (e + 1) % 3]); nb[I[t + e]].add(I[t + (e + 2) % 3]); }
    const Q = new Float64Array(P.length), h = g.h;
    for (let it = 0; it < iters; it++) {
      for (let v = 0; v < nv; v++) { let x = 0, y = 0, z = 0; for (const u of nb[v]) { x += P[u * 3]; y += P[u * 3 + 1]; z += P[u * 3 + 2]; } const c = nb[v].size || 1;
        Q[v * 3] = lerp(P[v * 3], x / c, 0.5); Q[v * 3 + 1] = lerp(P[v * 3 + 1], y / c, 0.5); Q[v * 3 + 2] = lerp(P[v * 3 + 2], z / c, 0.5); }
      for (let v = 0; v < nv; v++) {
        let x = Q[v * 3], y = Q[v * 3 + 1], z = Q[v * 3 + 2];
        for (let s = 0; s < 2; s++) {
          const f = trilinear(g, F, x, y, z), e = h * 0.25;
          const gx = (trilinear(g, F, x + e, y, z) - trilinear(g, F, x - e, y, z)) / (2 * e), gy = (trilinear(g, F, x, y + e, z) - trilinear(g, F, x, y - e, z)) / (2 * e), gz = (trilinear(g, F, x, y, z + e) - trilinear(g, F, x, y, z - e)) / (2 * e);
          const g2 = gx * gx + gy * gy + gz * gz; if (g2 < 1e-12) break;
          const st = clamp(f / g2, -h, h); x -= st * gx; y -= st * gy; z -= st * gz;   // gradient of a distance field has length ~1, so st is metres
        }
        // a vertex on a thin wall may slide through to the far side: keep it only if the field still faces the same way there
        const ex = h * 0.25, px = P[v * 3], py = P[v * 3 + 1], pz = P[v * 3 + 2];
        const grad = (a, b, c) => [trilinear(g, F, a + ex, b, c) - trilinear(g, F, a - ex, b, c), trilinear(g, F, a, b + ex, c) - trilinear(g, F, a, b - ex, c), trilinear(g, F, a, b, c + ex) - trilinear(g, F, a, b, c - ex)];
        const g0 = grad(px, py, pz), g1 = grad(x, y, z), d01 = g0[0] * g1[0] + g0[1] * g1[1] + g0[2] * g1[2];
        if (d01 < 0.5 * Math.hypot(...g0) * Math.hypot(...g1) || Math.hypot(x - px, y - py, z - pz) > 0.5 * h) continue;
        P[v * 3] = x; P[v * 3 + 1] = y; P[v * 3 + 2] = z;
      }
    }
  }


  // triangles that cross a non-neighbouring triangle (thin walls after smoothing); flat uniform grid, typed arrays
  function crossingTris(P, I) {
    const nt = I.length / 3; if (!nt) return [];
    let lx = 1e9, ly = 1e9, lz = 1e9, hx = -1e9, hy = -1e9, hz = -1e9, el = 0;
    const B = new Float64Array(nt * 6);
    for (let t = 0; t < nt; t++) { const a = I[3 * t] * 3, b = I[3 * t + 1] * 3, c = I[3 * t + 2] * 3;
      for (let k = 0; k < 3; k++) { const mn = Math.min(P[a + k], P[b + k], P[c + k]), mx = Math.max(P[a + k], P[b + k], P[c + k]); B[t * 6 + k] = mn; B[t * 6 + 3 + k] = mx; }
      lx = Math.min(lx, B[t * 6]); ly = Math.min(ly, B[t * 6 + 1]); lz = Math.min(lz, B[t * 6 + 2]); hx = Math.max(hx, B[t * 6 + 3]); hy = Math.max(hy, B[t * 6 + 4]); hz = Math.max(hz, B[t * 6 + 5]);
      el += Math.hypot(P[b] - P[a], P[b + 1] - P[a + 1], P[b + 2] - P[a + 2]); }
    el /= nt; const cs = el * 2, nx = Math.max(1, Math.ceil((hx - lx) / cs) + 1), ny = Math.max(1, Math.ceil((hy - ly) / cs) + 1), nz = Math.max(1, Math.ceil((hz - lz) / cs) + 1);
    const cells = new Map(); const eps = el * 1e-4;
    for (let t = 0; t < nt; t++) { const x0 = Math.floor((B[t * 6] - lx) / cs), x1 = Math.floor((B[t * 6 + 3] - lx) / cs), y0 = Math.floor((B[t * 6 + 1] - ly) / cs), y1 = Math.floor((B[t * 6 + 4] - ly) / cs), z0 = Math.floor((B[t * 6 + 2] - lz) / cs), z1 = Math.floor((B[t * 6 + 5] - lz) / cs);
      for (let z = z0; z <= z1; z++) for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { const k = (z * ny + y) * nx + x; let a = cells.get(k); if (!a) cells.set(k, a = []); a.push(t); } }
    const V = (i, o) => { o[0] = P[i * 3]; o[1] = P[i * 3 + 1]; o[2] = P[i * 3 + 2]; return o; };
    const segTri = (p, q, a, b, c) => {
      const ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], wx = c[0] - a[0], wy = c[1] - a[1], wz = c[2] - a[2];
      const n0 = uy * wz - uz * wy, n1 = uz * wx - ux * wz, n2 = ux * wy - uy * wx, nl = Math.hypot(n0, n1, n2); if (nl < 1e-24) return false;
      const dp = (n0 * (p[0] - a[0]) + n1 * (p[1] - a[1]) + n2 * (p[2] - a[2])) / nl, dq = (n0 * (q[0] - a[0]) + n1 * (q[1] - a[1]) + n2 * (q[2] - a[2])) / nl;
      if ((dp > -eps && dq > -eps) || (dp < eps && dq < eps)) return false;
      const t = dp / (dp - dq), X = p[0] + t * (q[0] - p[0]), Y = p[1] + t * (q[1] - p[1]), Z = p[2] + t * (q[2] - p[2]), e = eps * nl;
      const side = (A, Bv) => { const ex = Bv[0] - A[0], ey = Bv[1] - A[1], ez = Bv[2] - A[2], rx = X - A[0], ry = Y - A[1], rz = Z - A[2];
        return (ey * rz - ez * ry) * n0 + (ez * rx - ex * rz) * n1 + (ex * ry - ey * rx) * n2; };
      return side(a, b) > e && side(b, c) > e && side(c, a) > e; };
    const bad = new Uint8Array(nt), seen = new Set(), s0 = [0, 0, 0], s1 = [0, 0, 0], s2 = [0, 0, 0], u0 = [0, 0, 0], u1 = [0, 0, 0], u2 = [0, 0, 0];
    for (const a of cells.values()) for (let i = 0; i < a.length; i++) for (let j = i + 1; j < a.length; j++) {
      const s = a[i], u = a[j], key = s < u ? s * nt + u : u * nt + s; if (seen.has(key)) continue; seen.add(key);
      if (B[s * 6] > B[u * 6 + 3] || B[u * 6] > B[s * 6 + 3] || B[s * 6 + 1] > B[u * 6 + 4] || B[u * 6 + 1] > B[s * 6 + 4] || B[s * 6 + 2] > B[u * 6 + 5] || B[u * 6 + 2] > B[s * 6 + 5]) continue;
      const A0 = I[3 * s], A1 = I[3 * s + 1], A2 = I[3 * s + 2], C0 = I[3 * u], C1 = I[3 * u + 1], C2 = I[3 * u + 2];
      if (A0 === C0 || A0 === C1 || A0 === C2 || A1 === C0 || A1 === C1 || A1 === C2 || A2 === C0 || A2 === C1 || A2 === C2) continue;
      V(A0, s0); V(A1, s1); V(A2, s2); V(C0, u0); V(C1, u1); V(C2, u2);
      if (segTri(s0, s1, u0, u1, u2) || segTri(s1, s2, u0, u1, u2) || segTri(s2, s0, u0, u1, u2) || segTri(u0, u1, s0, s1, s2) || segTri(u1, u2, s0, s1, s2) || segTri(u2, u0, s0, s1, s2)) { bad[s] = 1; bad[u] = 1; }
    }
    const out = []; for (let t = 0; t < nt; t++) if (bad[t]) out.push(t); return out;
  }
  // put the corners (and their neighbours) of crossing triangles back where they were before a smoothing pass
  function untangle(P, I, P0, rounds) {
    const nv = P.length / 3; let left = 0;
    for (let r = 0; r < (rounds || 4); r++) {
      const bad = crossingTris(P, I); left = bad.length; if (!left) return 0;
      const mark = new Uint8Array(nv); for (const t of bad) for (let e = 0; e < 3; e++) mark[I[3 * t + e]] = 1;
      if (r > 0) { const m2 = mark.slice(); for (let t = 0; t < I.length; t += 3) if (m2[I[t]] || m2[I[t + 1]] || m2[I[t + 2]]) { mark[I[t]] = mark[I[t + 1]] = mark[I[t + 2]] = 1; } }
      for (let v = 0; v < nv; v++) if (mark[v]) { P[v * 3] = P0[v * 3]; P[v * 3 + 1] = P0[v * 3 + 1]; P[v * 3 + 2] = P0[v * 3 + 2]; }
    }
    return crossingTris(P, I).length;
  }
  // ---------------------------------------------------------------- QEM decimation (Garland & Heckbert 1997) keeping the surface closed and 2-manifold
  function decimate(P, I, target, minAngleDeg, frozen) {
    let nf = I.length / 3; if (nf <= target) return { P, I };
    P = Float64Array.from(P);
    const nv = P.length / 3, Qd = new Float64Array(nv * 10), RN = new Float64Array(nv * 3), alive = new Uint8Array(nf).fill(1), F = Int32Array.from(I), vf = Array.from({ length: nv }, () => []);
    const vAlive = new Uint8Array(nv).fill(1), stamp = new Int32Array(nv), minCos = Math.cos((minAngleDeg || 3) * Math.PI / 180);
    const fn = (f) => { const a = F[f * 3] * 3, b = F[f * 3 + 1] * 3, c = F[f * 3 + 2] * 3; const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2]; return [uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx]; };
    for (let f = 0; f < nf; f++) {
      for (let e = 0; e < 3; e++) vf[F[f * 3 + e]].push(f);
      const n = fn(f), l = Math.hypot(n[0], n[1], n[2]); if (l < 1e-30) continue;
      const a = n[0] / l, b = n[1] / l, c = n[2] / l, d = -(a * P[F[f * 3] * 3] + b * P[F[f * 3] * 3 + 1] + c * P[F[f * 3] * 3 + 2]), w = l * 0.5;
      const q = [a * a, a * b, a * c, a * d, b * b, b * c, b * d, c * c, c * d, d * d];
      for (let e = 0; e < 3; e++) { const v = F[f * 3 + e]; for (let k = 0; k < 10; k++) Qd[v * 10 + k] += q[k] * w; RN[v * 3] += n[0]; RN[v * 3 + 1] += n[1]; RN[v * 3 + 2] += n[2]; }
    }
    /* FOLD CHECK (Colony maker, 20 Nov 2026, assigned by the coordinator after Gary's 'enforce new, fix tools at root'; probe G2d): RN = each vertex's
       reference normal, the area-weighted sum of the level-0 face normals of every vertex merged into it (summed on collapse like Qd). The step test
       below only compares a face with its previous self, so small turns could add up to a face lying against the surface it stands for (QEM folds,
       1.8-8.5 % of area on coral far levels). A collapse is now refused when any surviving face would point against the mean of its corners'
       reference normals: the same test G2d makes against the stored normals. */
    const un = (x, y, z) => { const l = Math.hypot(x, y, z) || 1; return [x / l, y / l, z / l]; };
    const qerr = (v, w, x, y, z) => { let s = 0; for (const u of [v, w]) { const q = Qd.subarray(u * 10, u * 10 + 10);
      s += q[0] * x * x + 2 * q[1] * x * y + 2 * q[2] * x * z + 2 * q[3] * x + q[4] * y * y + 2 * q[5] * y * z + 2 * q[6] * y + q[7] * z * z + 2 * q[8] * z + q[9]; } return s; };
    const best = (v, w) => { let bc = 1e300, bp = null; const cand = [[P[v * 3], P[v * 3 + 1], P[v * 3 + 2]], [P[w * 3], P[w * 3 + 1], P[w * 3 + 2]], [(P[v * 3] + P[w * 3]) / 2, (P[v * 3 + 1] + P[w * 3 + 1]) / 2, (P[v * 3 + 2] + P[w * 3 + 2]) / 2]];
      for (const c of cand) { const e = qerr(v, w, c[0], c[1], c[2]); if (e < bc) { bc = e; bp = c; } } const L2 = (P[v * 3] - P[w * 3]) ** 2 + (P[v * 3 + 1] - P[w * 3 + 1]) ** 2 + (P[v * 3 + 2] - P[w * 3 + 2]) ** 2; return [bc + L2 * 1e-4, bp]; };
    // binary heap of [cost, v, w, stampv, stampw]
    const H = []; const push = (x) => { H.push(x); let i = H.length - 1; while (i > 0) { const p = (i - 1) >> 1; if (H[p][0] <= H[i][0]) break; [H[p], H[i]] = [H[i], H[p]]; i = p; } };
    const pop = () => { const top = H[0], last = H.pop(); if (H.length) { H[0] = last; let i = 0; for (;;) { const l = 2 * i + 1, r = l + 1; let m = i; if (l < H.length && H[l][0] < H[m][0]) m = l; if (r < H.length && H[r][0] < H[m][0]) m = r; if (m === i) break; [H[m], H[i]] = [H[i], H[m]]; i = m; } } return top; };
    const markA = new Int32Array(nv), markB = new Int32Array(nv); let gen = 0;
    const ringInto = (v, mark, out) => { gen++; out.length = 0; for (const f of vf[v]) if (alive[f]) for (let e = 0; e < 3; e++) { const u = F[f * 3 + e]; if (u !== v && mark[u] !== gen) { mark[u] = gen; out.push(u); } } return gen; };
    const RA = [], RB = [];
    const ring = (v) => { const o = []; ringInto(v, markA, o); return o; };
    const addEdges = (v) => { for (const u of ring(v)) { const [c] = best(v, u); push([c, v, u, stamp[v], stamp[u]]); } };
    for (let v = 0; v < nv; v++) for (const u of ring(v)) if (u > v) { const [c] = best(v, u); push([c, v, u, 0, 0]); }
    let faces = nf;
    const angOK = (a, b, c) => { const pts = [a, b, c]; for (let e = 0; e < 3; e++) { const p = pts[e], q = pts[(e + 1) % 3], r = pts[(e + 2) % 3];
      const ux = q[0] - p[0], uy = q[1] - p[1], uz = q[2] - p[2], wx = r[0] - p[0], wy = r[1] - p[1], wz = r[2] - p[2], lu = Math.hypot(ux, uy, uz), lw = Math.hypot(wx, wy, wz);
      if (lu < 1e-15 || lw < 1e-15) return false; if ((ux * wx + uy * wy + uz * wz) / (lu * lw) > minCos) return false; } return true; };
    // rejected edges leave the heap; when it runs dry above target, reseed every edge and try again (flip test loosens on later passes)
    let flipK = 0.3;
    for (let pass = 0; pass < 6 && faces > target; pass++) {
    if (pass) { H.length = 0; flipK = pass < 3 ? 0.3 : 0.05; for (let v = 0; v < nv; v++) if (vAlive[v]) for (const u of ring(v)) if (u > v && vAlive[u]) { const [c] = best(v, u); push([c, v, u, stamp[v], stamp[u]]); } }
    const f0 = faces;
    while (faces > target && H.length) {
      const [, v, w, sv, sw] = pop();
      if (!vAlive[v] || !vAlive[w] || stamp[v] !== sv || stamp[w] !== sw) continue;
      if (frozen && (frozen[v] || frozen[w])) continue;
      // link condition: the two rings share exactly the two vertices opposite the edge
      const ga = ringInto(v, markA, RA); if (markA[w] !== ga) continue;
      ringInto(w, markB, RB); let common = 0; for (const u of RB) if (markA[u] === ga) common++; if (common !== 2) continue;
      if (RA.length < 3 || RB.length < 3 || (RA.length === 3 && RB.length === 3)) continue;
      const [, p] = best(v, w);
      // no face may flip or become a sliver
      let ok = true;
      for (const x of [v, w]) for (const f of vf[x]) { if (!alive[f]) continue; const ids = [F[f * 3], F[f * 3 + 1], F[f * 3 + 2]]; if (ids.includes(v) && ids.includes(w)) continue;
        const old = fn(f), pts = ids.map(id => id === x ? p : [P[id * 3], P[id * 3 + 1], P[id * 3 + 2]]);
        const ux = pts[1][0] - pts[0][0], uy = pts[1][1] - pts[0][1], uz = pts[1][2] - pts[0][2], wx = pts[2][0] - pts[0][0], wy = pts[2][1] - pts[0][1], wz = pts[2][2] - pts[0][2];
        const nn = [uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx], lo = Math.hypot(...old), ln = Math.hypot(...nn);
        if (ln < 1e-20 || (old[0] * nn[0] + old[1] * nn[1] + old[2] * nn[2]) < flipK * lo * ln || !angOK(pts[0], pts[1], pts[2])) { ok = false; break; }
        let rx = 0, ry = 0, rz = 0; for (const id of ids) { const r = id === x ? un(RN[v * 3] + RN[w * 3], RN[v * 3 + 1] + RN[w * 3 + 1], RN[v * 3 + 2] + RN[w * 3 + 2]) : un(RN[id * 3], RN[id * 3 + 1], RN[id * 3 + 2]); rx += r[0]; ry += r[1]; rz += r[2]; }
        if (nn[0] * rx + nn[1] * ry + nn[2] * rz <= 0) { ok = false; break; } }
      if (!ok) continue;
      // collapse w into v
      for (const f of vf[w]) { if (!alive[f]) continue; const ids = [F[f * 3], F[f * 3 + 1], F[f * 3 + 2]]; if (ids.includes(v)) { alive[f] = 0; faces--; continue; } for (let e = 0; e < 3; e++) if (F[f * 3 + e] === w) F[f * 3 + e] = v; vf[v].push(f); }
      vAlive[w] = 0; P[v * 3] = p[0]; P[v * 3 + 1] = p[1]; P[v * 3 + 2] = p[2];
      for (let k = 0; k < 10; k++) Qd[v * 10 + k] += Qd[w * 10 + k]; RN[v * 3] += RN[w * 3]; RN[v * 3 + 1] += RN[w * 3 + 1]; RN[v * 3 + 2] += RN[w * 3 + 2];
      vf[v] = vf[v].filter(f => alive[f]); stamp[v]++; stamp[w]++;
      addEdges(v);
    }
    if (pass >= 2 && faces === f0) break; }
    const remap = new Int32Array(nv).fill(-1), P2 = [], I2 = [];
    for (let f = 0; f < nf; f++) if (alive[f]) for (let e = 0; e < 3; e++) { const v = F[f * 3 + e]; if (remap[v] < 0) { remap[v] = P2.length / 3; P2.push(P[v * 3], P[v * 3 + 1], P[v * 3 + 2]); } I2.push(remap[v]); }
    return { P: new Float64Array(P2), I: new Int32Array(I2) };
  }

  // ---------------------------------------------------------------- the pipeline
  const DETAIL = { mini: { cells: 30, tris: 50, gridTris: 900, relax: 2, minAngle: 0.5 }, tiny: { cells: 30, tris: 200, gridTris: 900, relax: 2, minAngle: 1 }, sketch: { cells: 30, tris: 900, relax: 2 }, view: { cells: 60, tris: 7000, relax: 3 }, hero: { cells: 140, tris: 36000, relax: 3 } };

  function surfaceSamples(src, n, r) {   // area-weighted points on the source surface
    const P = src.pos, I = src.idx, nt = I.length / 3, cum = new Float64Array(nt); let A = 0;
    for (let t = 0; t < nt; t++) { const a = I[t * 3] * 3, b = I[t * 3 + 1] * 3, c = I[t * 3 + 2] * 3;
      const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2];
      A += 0.5 * Math.hypot(uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx); cum[t] = A; }
    const out = [];
    for (let s = 0; s < n; s++) { const x = r() * A; let lo = 0, hi = nt - 1; while (lo < hi) { const m = (lo + hi) >> 1; if (cum[m] < x) lo = m + 1; else hi = m; }
      let u = r(), v = r(); if (u + v > 1) { u = 1 - u; v = 1 - v; } const a = I[lo * 3] * 3, b = I[lo * 3 + 1] * 3, c = I[lo * 3 + 2] * 3;
      out.push([P[a] + u * (P[b] - P[a]) + v * (P[c] - P[a]), P[a + 1] + u * (P[b + 1] - P[a + 1]) + v * (P[c + 1] - P[a + 1]), P[a + 2] + u * (P[b + 2] - P[a + 2]) + v * (P[c + 2] - P[a + 2])]); }
    return { pts: out, area: A };
  }
  // Poisson-ish fracture seeds over the source with spacing L (dart throwing on surface samples)
  function fractureSeeds(src, L, r) {
    const { pts } = surfaceSamples(src, 4000, r), seeds = [], cell = new Map(), key = (p) => Math.floor(p[0] / L) + "," + Math.floor(p[1] / L) + "," + Math.floor(p[2] / L);
    for (const p of pts) {
      const ci = Math.floor(p[0] / L), cj = Math.floor(p[1] / L), ck = Math.floor(p[2] / L); let ok = true;
      for (let a = -1; a <= 1 && ok; a++) for (let b = -1; b <= 1 && ok; b++) for (let c = -1; c <= 1 && ok; c++) { const L2 = cell.get((ci + a) + "," + (cj + b) + "," + (ck + c)); if (L2) for (const q of L2) if ((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2 < L * L) { ok = false; break; } }
      if (!ok) continue; seeds.push(p); const k = key(p); if (!cell.has(k)) cell.set(k, []); cell.get(k).push(p);
    }
    return seeds;
  }

  // a cut can miss the source (a cell of fracture roughness with no material, or a piece too small for the grid): try the next cut, deterministically
  function build(recIn, stageKey, opt) {
    opt = Object.assign({}, opt || {}); const s0 = opt.seed == null ? 1 : opt.seed;
    for (let t = 0; t < 6; t++) { try { const m = buildOnce(recIn, stageKey, Object.assign({}, opt, { seed: s0, cutTry: t })); m.seed = s0; if (t) m.notes.push("cut " + (t + 1) + " used (earlier cuts empty)"); return m; } catch (e) { if (String(e.message).indexOf("EMPTY") < 0) throw e; } }
    throw new Error("no piece could be cut from this source");
  }
  function buildOnce(recIn, stageKey, opt) {
    const t0 = now(), { rec, notes } = check(recIn), st = STAGES[stageKey] || STAGES.broken, stage = STAGES[stageKey] ? stageKey : "broken";
    const det = DETAIL[opt.detail || "view"] || DETAIL.view, energy = clamp(opt.energy == null ? PLACE.energy[2] : +opt.energy, 0, 1);
    // opt.cutAs: cut the same fragment another stage would (to watch one piece wear through the stages)
    const stC = STAGES[opt.cutAs] || st, cutKey = STAGES[opt.cutAs] ? opt.cutAs : stage;
    const pieceSeed = ((opt.seed == null ? 1 : opt.seed) >>> 0), r = rng(hashStr(rec.key + cutKey) ^ (rec.seed * 7) ^ (pieceSeed * 2654435761) ^ ((opt.cutTry || 0) * 40503));
    const G = lattice(rec.seed + pieceSeed * 13 + stC.order);
    const TM = [['start', now()]]; let mesh0Tris = 0;
    // shells wear their sculpture first (ribs, cords, knobs and scales flatten; the wall thins), before the voxel pass
    const abr0 = clamp(0.35 + 1.3 * energy, 0.2, 1.6), shellWear = rec.source.type === "shell" ? clamp(st.round * abr0 * 1.6, 0, 0.95) : 0;
    let srec = rec;
    if (shellWear > 0) { srec = JSON.parse(JSON.stringify(rec)); const n = srec.n, k = 1 - shellWear;
      for (const f of ["ribH", "cordH", "knobs", "scales", "growth", "lip"]) if (n[f] != null) n[f] *= k;
      if (n.foldH != null) n.foldH *= 1 - 0.35 * shellWear; n.thick *= 1 - 0.1 * shellWear; }
    const src = rec.source.type === "colony" ? colonySource(rec) : rec.source.type === "rock" ? rockSource(rec) : shellSource(srec);
    // 1. the fragment: a rough Voronoi cell of seeds spaced L over the source (fresh shells stay whole)
    let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
    for (let i = 0; i < src.pos.length; i += 3) for (let a = 0; a < 3; a++) { lo[a] = Math.min(lo[a], src.pos[i + a]); hi[a] = Math.max(hi[a], src.pos[i + a]); }
    const srcSize = Math.max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]);
    const whole = rec.source.type === "shell" && stage === "fresh";
    // fragment spacing: a size drawn in the stage's band (log-uniform), never more than the source
    const sz = Math.exp(lerp(Math.log(stC.size[0]), Math.log(stC.size[1]), r())), L = (opt.block || rec.source.type === "rock") ? srcSize * 0.6 : Math.min(sz * 0.75, srcSize * 0.9);   // a block is a large share of its rock or head
    let seeds = null, me = 0, warpA = 0;
    let box;
    if (!whole) {
      seeds = fractureSeeds(src, L, rng(hashStr(rec.key) + pieceSeed * 101 + stC.order * 7));
      if (seeds.length < 2) seeds.push([lo[0], lo[1], lo[2]], [hi[0], hi[1], hi[2]]);
      me = Math.floor(r() * seeds.length); warpA = L * 0.18;
      // the piece's box: its ball (0.75 L) plus the fracture roughness, clipped to the source
      const s0 = seeds[me], R0 = L * 0.75 + warpA * 0.6 + 2e-3;
      box = [s0[0] - R0, s0[1] - R0, s0[2] - R0, s0[0] + R0, s0[1] + R0, s0[2] + R0]; const pad = 2e-3;
      for (let a = 0; a < 3; a++) { box[a] = Math.max(box[a] - pad, lo[a] - pad); box[a + 3] = Math.min(box[a + 3] + pad, hi[a] + pad); }
    } else box = [lo[0] - 0.002, lo[1] - 0.002, lo[2] - 0.002, hi[0] + 0.002, hi[1] + 0.002, hi[2] + 0.002];
    const ext = Math.max(box[3] - box[0], box[4] - box[1], box[5] - box[2]);
    // grid step: fine enough for the piece's shape (cells across), but no finer than the triangle budget needs
    // (marching tetrahedra gives about 9 triangles per h^2 of surface; aim at 6x the budget, then decimate)
    let Aest = 0;
    { const P = src.pos, I = src.idx, m0 = whole ? null : seeds[me];
      const nearS = whole ? [] : seeds.filter(s => (s[0] - m0[0]) ** 2 + (s[1] - m0[1]) ** 2 + (s[2] - m0[2]) ** 2 < (L * 4) ** 2);
      for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3, cx = (P[a] + P[b] + P[c]) / 3, cy = (P[a + 1] + P[b + 1] + P[c + 1]) / 3, cz = (P[a + 2] + P[b + 2] + P[c + 2]) / 3;
        if (!whole) { const dm = (cx - m0[0]) ** 2 + (cy - m0[1]) ** 2 + (cz - m0[2]) ** 2; if (dm > (L * 0.75) ** 2) continue; let mine = true; for (const s2 of nearS) if ((cx - s2[0]) ** 2 + (cy - s2[1]) ** 2 + (cz - s2[2]) ** 2 < dm) { mine = false; break; } if (!mine) continue; }
        const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2];
        Aest += 0.5 * Math.hypot(uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx); }
      if (src.kind === "sheet") Aest *= 2; }
    // low details (sketch, tiny, mini) are cut and voxelized exactly like view, then QEM-decimated: same piece, same sticks and plates
    // (a coarse grid of their own fused branches and changed the cut, so far LODs did not match the near piece)
    const gdet = det.tris < DETAIL.view.tris && src.kind !== "sheet" ? DETAIL.view : det;   // shells keep their own coarse grid: thin walls are thickened there, and at view grid they cannot simplify without walls crossing
    const gridTris = gdet.gridTris || gdet.tris;   // the grid is sized for this budget; QEM then takes it down to det.tris
    let h = Math.max(ext / gdet.cells, Math.sqrt(1.5 * Aest / gridTris));
    // a shell wall must be at least ~2 cells thick: thicken it at coarse detail rather than lose it
    const g = Grid(box, h, 3);
    if (g.n > 6e6) throw new Error("grid too large " + g.n);
    TM.push(['mask0', now()]);
    // 2. inside mask + nearest source triangle (for colours)
    let M = new Uint8Array(g.n);
    const D2 = new Float32Array(g.n).fill(1e30), NT = new Int32Array(g.n).fill(-1), NB = new Float32Array(g.n * 2);
    let tris = []; for (let t = 0; t < src.idx.length; t += 3) tris.push(t);
    if (src.kind === "sheet") {
      splat(g, src.pos, src.idx, tris, 0, D2, NT, NB, src.thickV);
      for (let o = 0; o < g.n; o++) { const t = NT[o]; if (t < 0) continue; const I = src.idx, bu = NB[o * 2], bw = NB[o * 2 + 1];
        const th = (1 - bu - bw) * src.thickV[I[t]] + bu * src.thickV[I[t + 1]] + bw * src.thickV[I[t + 2]], half = Math.max(th * 0.5, h * 1.05);
        if (D2[o] <= half * half) M[o] = 1; }
    } else {
      parityMask(g, src.pos, src.idx, src.comps, M);
      TM.push(['parity', now()]);
      splat(g, src.pos, src.idx, tris, 2 * h, D2, NT, NB);
      const th2 = (0.6 * h) * (0.6 * h); for (let o = 0; o < g.n; o++) if (D2[o] < th2) M[o] = 1;
    }
    TM.push(['mask', now()]);
    // 3. fracture: keep my rough cell
    if (!whole) {
      const sx = new Float32Array(seeds.length * 3); seeds.forEach((s, i) => { sx[i * 3] = s[0]; sx[i * 3 + 1] = s[1]; sx[i * 3 + 2] = s[2]; });
      const near = []; const m0 = seeds[me]; for (let i = 0; i < seeds.length; i++) { const s = seeds[i]; if ((s[0] - m0[0]) ** 2 + (s[1] - m0[1]) ** 2 + (s[2] - m0[2]) ** 2 < (L * 4) ** 2) near.push(i); }
      const fq = 1 / (L * 0.45), ballR2 = (L * 0.75) ** 2;
      for (let k = 0; k < g.nz; k++) for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) {
        const o = IDX(g, i, j, k); if (!M[o]) continue;
        let x = g.ox + i * h, y = g.oy + j * h, z = g.oz + k * h;
        x += warpA * fbm(G, x * fq, y * fq, z * fq, 3); y += warpA * fbm(G, x * fq + 31, y * fq, z * fq, 3); z += warpA * fbm(G, x * fq, y * fq + 57, z * fq, 3);
        let bi = -1, bd = 1e30; for (const n of near) { const d = (x - sx[n * 3]) ** 2 + (y - sx[n * 3 + 1]) ** 2 + (z - sx[n * 3 + 2]) ** 2; if (d < bd) { bd = d; bi = n; } }
        if (bi !== me || bd > ballR2) M[o] = 0;
      }
    }
    TM.push(['cut', now()]);
    let lg = largest(g, M); M = lg.M;
    if (lg.count < 30) throw new Error("EMPTY cut");
    // thickness of the piece (cells): twice the deepest inside distance, used to scale rounding and wear
    const inv0 = new Uint8Array(g.n); for (let i = 0; i < g.n; i++) inv0[i] = M[i] ? 0 : 1;
    const Din = edt(g, inv0); let maxIn = 0; for (let i = 0; i < g.n; i++) if (M[i] && Din[i] > maxIn) maxIn = Din[i];
    const thickC = 2 * Math.sqrt(maxIn);                                   // cells
    const abr = clamp(0.35 + 1.3 * energy, 0.2, 1.6);                      // wave energy speeds rounding and wear
    TM.push(['edt', now()]);
    // 4. borings: pits and short tunnels where boring sponges and worms ate in (removed volume)
    const boreMask = new Uint8Array(g.n);
    if (st.bore > 0 && thickC > 6 && !opt.abrasionOnly) {
      let surf = 0; for (let i = 0; i < g.n; i++) if (M[i] && Din[i] <= 1) surf++;
      const areaCm2 = surf * h * h * 1e4, nb = Math.min(400, Math.round(areaCm2 * st.bore * (0.6 + 0.8 * r())));
      const surfIdx = []; for (let i = 0; i < g.n; i++) if (M[i] && Din[i] <= 1) surfIdx.push(i);
      for (let b = 0; b < nb && surfIdx.length; b++) {
        const o = surfIdx[Math.floor(r() * surfIdx.length)], ci = o % g.nx, cj = Math.floor(o / g.nx) % g.ny, ck = Math.floor(o / (g.nx * g.ny));
        const rad = clamp((0.0006 + 0.0012 * r()) / h, 0.9, thickC * 0.18), depth = rad * (1.5 + 3 * r());
        // tunnel inward: step along the inside direction (toward the deeper interior)
        let px = ci, py = cj, pz = ck; const dir = [0, 0, 0];
        for (let s = 0; s < depth; s += 0.7) {
          const R = Math.ceil(rad);
          for (let a = -R; a <= R; a++) for (let bb = -R; bb <= R; bb++) for (let c = -R; c <= R; c++) { if (a * a + bb * bb + c * c > rad * rad) continue;
            const ii = Math.round(px) + a, jj = Math.round(py) + bb, kk = Math.round(pz) + c; if (ii < 1 || jj < 1 || kk < 1 || ii >= g.nx - 1 || jj >= g.ny - 1 || kk >= g.nz - 1) continue; const q = IDX(g, ii, jj, kk); if (M[q]) { M[q] = 0; boreMask[q] = 1; } }
          // move toward increasing inside distance
          let best = -1, bx = 0, by = 0, bz = 0;
          for (const [a, bb, c] of [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]]) { const ii = Math.round(px) + a, jj = Math.round(py) + bb, kk = Math.round(pz) + c; if (ii < 0 || jj < 0 || kk < 0 || ii >= g.nx || jj >= g.ny || kk >= g.nz) continue; const dd = Din[IDX(g, ii, jj, kk)]; if (dd > best) { best = dd; bx = a; by = bb; bz = c; } }
          dir[0] = lerp(dir[0], bx, 0.5) + (r() - 0.5) * 0.4; dir[1] = lerp(dir[1], by, 0.5) + (r() - 0.5) * 0.4; dir[2] = lerp(dir[2], bz, 0.5) + (r() - 0.5) * 0.4;
          const l = Math.hypot(dir[0], dir[1], dir[2]) || 1; px += dir[0] / l * 0.7; py += dir[1] / l * 0.7; pz += dir[2] / l * 0.7;
        }
      }
    }
    TM.push(['bore', now()]);
    // 5. rounding (morphological opening: removes what is thinner than 2r, rounds every edge) and whole-surface wear
    const rr = st.round * abr * thickC * 0.5, wear = st.wear * abr * thickC;
    if (src.kind !== "sheet") { if (rr >= 0.6) M = dilate(g, erode(g, M, rr), rr); if (wear >= 0.5) M = erode(g, M, wear); }
    // smoothing wear for every piece, sized by the piece (thin shell walls survive: capped at 0.55 of the thickness)
    { const sig = Math.min(st.round * abr * (L / h) * 0.07, src.kind === "sheet" ? Math.min(0.4 * thickC, 0.9) : 0.3 * thickC); if (sig >= 0.4) { const Ms = smoothMask(g, M, sig); let n = 0; for (let i = 0; i < g.n; i++) n += Ms[i]; if (n > 30) M = Ms; } }
    TM.push(['round', now()]);
    // 6. coralline crust: a skin added on the upper, open faces in patches (Rasser & Riegl 2002: crusts bind and armour rubble)
    const crustMask = new Uint8Array(g.n);
    if (st.crust > 0 && !opt.abrasionOnly) {
      // Dout is squared cells: with ct below 1 cell no voxel qualified, so coarse pieces (branches, rock) never got crust
      const ct = clamp(0.0012 / h, 1.2, 3), Dout = edt(g, M), fq = 1 / Math.max(0.006, L * 0.12);   // patches a few per piece, so every encrusted piece shows some
      for (let k = 1; k < g.nz - 1; k++) for (let j = 1; j < g.ny - 1; j++) for (let i = 1; i < g.nx - 1; i++) {
        const o = IDX(g, i, j, k); if (M[o] || Dout[o] > ct * ct) continue;
        const x = g.ox + i * h, y = g.oy + j * h, z = g.oz + k * h, below = M[o - g.nx * g.ny] || (k > 1 && M[o - 2 * g.nx * g.ny]);
        const pat = fbm(G, x * fq + 7, y * fq, z * fq, 3) * 0.5 + 0.5, up = below ? 0.25 : 0;
        if (pat + up * 0.6 > 1 - st.crust * 0.75) { crustMask[o] = 1; }   // ~15 % of sides, ~45 % of upper faces at Encrusted
      }
      for (let i = 0; i < g.n; i++) if (crustMask[i]) M[i] = 1;
      if (rr >= 0.6) M = dilate(g, erode(g, M, Math.min(rr, 1.2)), Math.min(rr, 1.2));
    }
    TM.push(['crust', now()]);
    lg = largest(g, M); M = lg.M;
    // clear the outer frame so the surface closes inside the grid
    for (let k = 0; k < g.nz; k++) for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) if (i < 2 || j < 2 || k < 2 || i >= g.nx - 2 || j >= g.ny - 2 || k >= g.nz - 2) M[IDX(g, i, j, k)] = 0;
    lg = largest(g, M); M = lg.M;
    TM.push(['frame', now()]);
    // angularity (tests): share of the volume an opening of a quarter of the piece's thickness removes; a rounded piece loses little
    let openLoss = null;
    if (opt.measure) { const iv = new Uint8Array(g.n); let n0 = 0; const Mf = M.slice(); for (let i = 0; i < g.n; i++) if (boreMask[i]) Mf[i] = 1; for (let i = 0; i < g.n; i++) { iv[i] = Mf[i] ? 0 : 1; n0 += Mf[i]; }
      const Dm = edt(g, iv); let mx = 0; for (let i = 0; i < g.n; i++) if (M[i] && Dm[i] > mx) mx = Dm[i];
      const ro = Math.max(0.8, 0.5 * Math.sqrt(mx)), O = dilate(g, erode(g, Mf, ro), ro); let n1 = 0; for (let i = 0; i < g.n; i++) n1 += O[i] & Mf[i]; openLoss = 1 - n1 / Math.max(1, n0); }
    // 7. surface
    const F = signedField(g, M, src.kind === "sheet" ? 1 : 2);
    cleanField(g, F);
    TM.push(['sdf', now()]);
    // too fine for the triangle budget (marching tetrahedra makes ~9 triangles per surface cell)? resample the field coarser first
    let gC = g, FC = F;
    { let S = 0; for (let k = 0; k < g.nz - 1; k++) for (let j = 0; j < g.ny - 1; j++) for (let i = 0; i < g.nx - 1; i++) { const o = IDX(g, i, j, k); const a = F[o] < 0; if (a !== (F[o + 1] < 0) || a !== (F[o + g.nx] < 0) || a !== (F[o + g.nx * g.ny] < 0)) S++; }
      const est = S * 9, want = gridTris * 3;
      if (est > want * 1.2) { const f = Math.sqrt(est / want), h2 = h * f;
        gC = { h: h2, ox: g.ox, oy: g.oy, oz: g.oz, nx: Math.max(4, Math.floor((g.nx - 1) * h / h2) + 1), ny: Math.max(4, Math.floor((g.ny - 1) * h / h2) + 1), nz: Math.max(4, Math.floor((g.nz - 1) * h / h2) + 1) };
        gC.n = gC.nx * gC.ny * gC.nz; FC = new Float32Array(gC.n);
        for (let k = 0; k < gC.nz; k++) for (let j = 0; j < gC.ny; j++) for (let i = 0; i < gC.nx; i++) FC[IDX(gC, i, j, k)] = trilinear(g, F, gC.ox + i * h2, gC.oy + j * h2, gC.oz + k * h2);
        for (let k = 0; k < gC.nz; k++) for (let j = 0; j < gC.ny; j++) for (let i = 0; i < gC.nx; i++) if (i === 0 || j === 0 || k === 0 || i === gC.nx - 1 || j === gC.ny - 1 || k === gC.nz - 1) FC[IDX(gC, i, j, k)] = Math.max(FC[IDX(gC, i, j, k)], 0.5 * h2);
        cleanField(gC, FC); } }
    let { P, I } = contour(gC, FC);
    if (I.length < 24) throw new Error("EMPTY surface");
    TM.push(['contour', now()]);
    const P0 = Float64Array.from(P);
    if (!opt._skip || !opt._skip.includes('relax')) relax(gC, FC, P, I, gdet.relax);
    const tang1 = untangle(P, I, P0);
    TM.push(['relax', now()]);
    mesh0Tris = I.length / 3;
    if (opt._stop === 'decim') return { pos: P, idx: I };
    // decimate; where a collapse made two walls cross, freeze the original vertices there and decimate again
    let frozen = null, D0 = decimate(P, I, det.tris, det.minAngle || 4), tangR = 0;
    for (let r = 0; r < 6; r++) {
      const bad = crossingTris(D0.P, D0.I); if (!bad.length) break; tangR = r + 1;
      const nvO = P.length / 3; frozen = frozen || new Uint8Array(nvO);
      let el = 0; for (let t = 0; t < D0.I.length; t += 3) el += Math.hypot(D0.P[D0.I[t] * 3] - D0.P[D0.I[t + 1] * 3], D0.P[D0.I[t] * 3 + 1] - D0.P[D0.I[t + 1] * 3 + 1], D0.P[D0.I[t] * 3 + 2] - D0.P[D0.I[t + 1] * 3 + 2]);
      let bx0 = 1e9, bx1 = -1e9; for (let v = 0; v < P.length; v += 3) { bx0 = Math.min(bx0, P[v]); bx1 = Math.max(bx1, P[v]); }
      const rad = Math.min(3 * el / (D0.I.length / 3) * (r + 1), 0.08 * (bx1 - bx0) * (r + 1)), r2 = rad * rad;   // at low budgets a long edge would freeze the whole piece
      const cen = bad.map(t => [0, 1, 2].map(k => (D0.P[D0.I[t * 3] * 3 + k] + D0.P[D0.I[t * 3 + 1] * 3 + k] + D0.P[D0.I[t * 3 + 2] * 3 + k]) / 3));
      for (let v = 0; v < nvO; v++) for (const c of cen) { const dx = P[v * 3] - c[0], dy = P[v * 3 + 1] - c[1], dz = P[v * 3 + 2] - c[2]; if (dx * dx + dy * dy + dz * dz < r2) { frozen[v] = 1; break; } }
      D0 = decimate(P, I, det.tris, det.minAngle || 4, frozen);
    }
    ({ P, I } = D0);
    if (opt._stop === 'relax2') return { pos: P, idx: I };
    TM.push(['decim', now()]);
    const tangD = crossingTris(P, I).length, P1 = Float64Array.from(P);
    relax(g, F, P, I, 1);
    const tang2 = untangle(P, I, P1);
    TM.push(['relax2', now()]);
    // 8. colours from the source surface, the inside (fracture), crust, turf, borings
    const col = colourPiece(rec, st, src, g, P, D2, NT, NB, crustMask, boreMask, G, h);
    TM.push(['colour', now()]);
    // 9. resting pose
    const rest = restPose(P, I, rec, energy, r);
    TM.push(['rest', now()]);
    const mesh = { pos: new Float32Array(rest.P), idx: new Uint32Array(I), col, rec, stage, seed: pieceSeed, energy, notes };
    mesh.nrm = normals(mesh.pos, mesh.idx);
    mesh.stats = stats(mesh); mesh.stats.ms = now() - t0; mesh.stats.h = h; mesh.stats.cells = [g.nx, g.ny, g.nz]; mesh.stats.thickMm = thickC * h * 1000;
    mesh.interact = stageInteract(rec.interact, st); mesh.stats.tangle = [tang1, tangD, tang2, tangR];
    mesh.stats.upDot = rest.upDot; mesh.stats.openLoss = openLoss; mesh.stats.mtTris = mesh0Tris; mesh.stats.tm = TM.map((x, i) => i ? x[0] + ' ' + (x[1] - TM[i - 1][1]).toFixed(0) : '').join(' '); mesh.stats.L = L;
    return mesh;
  }

  function colourPiece(rec, st, src, g, P, D2, NT, NB, crustMask, boreMask, G, h) {
    const nv = P.length / 3, out = new Uint8Array(nv * 4), C = rec.colours;
    const inner = hexRGB(C.inner), crust = hexRGB(C.crust), turf = hexRGB(C.turf), film = hexRGB(C.film || "#8e8c76"), bore = hexRGB(C.bore), outerDef = hexRGB(C.outer || C.inner), pat = C.pattern ? hexRGB(C.pattern) : null;
    const dead = src.rec && src.rec.colours && src.rec.colours.dead ? hexRGB(src.rec.colours.dead) : inner;
    for (let v = 0; v < nv; v++) {
      const x = P[v * 3], y = P[v * 3 + 1], z = P[v * 3 + 2];
      const ci = clamp(Math.round((x - g.ox) / h), 0, g.nx - 1), cj = clamp(Math.round((y - g.oy) / h), 0, g.ny - 1), ck = clamp(Math.round((z - g.oz) / h), 0, g.nz - 1), o = IDX(g, ci, cj, ck);
      // was this point on the source's own surface, or is it a fresh fracture face inside it?
      let best = 1e30, bo = -1; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let c = -1; c <= 1; c++) { const ii = ci + a, jj = cj + b, kk = ck + c; if (ii < 0 || jj < 0 || kk < 0 || ii >= g.nx || jj >= g.ny || kk >= g.nz) continue; const q = IDX(g, ii, jj, kk); if (D2[q] < best) { best = D2[q]; bo = q; } }
      const dSurf = Math.sqrt(best), onSurf = clamp(1 - (dSurf - 1.2 * h) / (1.5 * h), 0, 1) * (src.kind === "sheet" ? 0 : 1);
      let base = inner;
      if (src.kind === "sheet") {
        // shells: outside colour with its pattern on the convex side, inner (nacre/porcelain) colour on the inside
        const t = NT[bo];
        let sideOut = 1;
        if (t >= 0) { const I = src.idx, A = I[t] * 3, B = I[t + 1] * 3, Cc = I[t + 2] * 3, Pp = src.pos;
          const ux = Pp[B] - Pp[A], uy = Pp[B + 1] - Pp[A + 1], uz = Pp[B + 2] - Pp[A + 2], wx = Pp[Cc] - Pp[A], wy = Pp[Cc + 1] - Pp[A + 1], wz = Pp[Cc + 2] - Pp[A + 2];
          const bu0 = NB[bo * 2], bw0 = NB[bo * 2 + 1], O = src.out, ia = I[t] * 3, ib = I[t + 1] * 3, ic = I[t + 2] * 3;
          const ox = (1 - bu0 - bw0) * O[ia] + bu0 * O[ib] + bw0 * O[ic], oy = (1 - bu0 - bw0) * O[ia + 1] + bu0 * O[ib + 1] + bw0 * O[ic + 1], oz = (1 - bu0 - bw0) * O[ia + 2] + bu0 * O[ib + 2] + bw0 * O[ic + 2];
          const qx = (1 - bu0 - bw0) * Pp[ia] + bu0 * Pp[ib] + bw0 * Pp[ic], qy = (1 - bu0 - bw0) * Pp[ia + 1] + bu0 * Pp[ib + 1] + bw0 * Pp[ic + 1], qz = (1 - bu0 - bw0) * Pp[ia + 2] + bu0 * Pp[ib + 2] + bw0 * Pp[ic + 2];
          sideOut = clamp(0.5 + ((x - qx) * ox + (y - qy) * oy + (z - qz) * oz) / (0.5 * h), 0, 1);
          const bu = NB[bo * 2], bw = NB[bo * 2 + 1], pu = (1 - bu - bw) * src.param[I[t] * 2] + bu * src.param[I[t + 1] * 2] + bw * src.param[I[t + 2] * 2], pv = (1 - bu - bw) * src.param[I[t] * 2 + 1] + bu * src.param[I[t + 1] * 2 + 1] + bw * src.param[I[t + 2] * 2 + 1];
          let c = outerDef.slice();
          if (pat) { let m = 0; const e = rec.e.pattern;
            if (e === "bands") m = Math.pow(0.5 + 0.5 * Math.sin(pu * 38 + vnoise(G, pv * 2, pu * 4, 1) * 2), 6) * 0.7;
            else if (e === "tent") { const q = Math.sin(pu * 40 + pv * 6) * Math.sin(pv * 18 - pu * 25); m = q > 0.45 ? 0.95 : (Math.sin(pv * 3 + pu * 9) > 0.6 ? 0.6 : 0); }
            else if (e === "flames") m = Math.max(0, Math.sin(pu * 2 * Math.PI * 1 + pv * 3 + Math.sin(pu * 20) * 0.6)) > 0.75 ? 0.85 : 0;
            c = c.map((x, i) => lerp(x, pat[i], m)); }
          base = c.map((x2, i) => lerp(inner[i], x2, sideOut));
        }
      } else if (onSurf > 0 && NT[bo] >= 0) {
        const t = NT[bo], I = src.idx, vi = I[t], k = vi * 4; const live = [src.colour[k] / 255, src.colour[k + 1] / 255, src.colour[k + 2] / 255];
        base = live.map((x, i) => lerp(inner[i], x, onSurf));
      }
      // dead skeleton loses the tissue's pigment: drift to the dead / bone colour
      const fadeK = src.kind === "sheet" ? st.fade : rec.source.type === "rock" ? 0 : st.bleach;   // rock has no tissue to lose: its outside stays weathered rock, only the new break is white
      let c = base.map((x, i) => lerp(x, inner[i], fadeK * (src.kind === "sheet" ? 0.9 : 1.0)));
      // film: within months bare skeleton greys over with microbial film and boring (endolithic) algae; only fresh breaks stay white
      if (st.film > 0) { const n = fbm(G, x * 40, y * 40, z * 40, 2) * 0.5 + 0.5; c = c.map((x2, i) => lerp(x2, film[i], st.film * (0.55 + 0.45 * n))); }
      // turf: green-brown film on upward faces, patchy
      const nz = 0; const up = clamp((z - g.oz) / Math.max(1e-6, (g.nz * h)), 0, 1);
      if (st.turf > 0) { const n = fbm(G, x * 60, y * 60, z * 60, 3) * 0.5 + 0.5, w = st.turf * clamp(0.8 + (n - 0.5) * 1.8, 0, 1) * (0.3 + 0.7 * up); c = c.map((x2, i) => lerp(x2, turf[i], clamp(w * 1.15, 0, 0.95))); }     // 21 Nov critique (lagoon rubble is mostly old: olive turf on 50-80 % of the upper faces, refs 03 10 11 12): turf follows exposure, stronger
      if (st.order >= 2) { const sh = 0.62 + 0.38 * up; c = c.map(x2 => x2 * sh); }     // undersides and the shaded lower half of an old piece are darker (refs 02 09 14: 30-40 % darker below)
      // crust: pink coralline where the crust was laid
      let cr = 0; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let cc = -1; cc <= 1; cc++) { const ii = ci + a, jj = cj + b, kk = ck + cc; if (ii < 0 || jj < 0 || kk < 0 || ii >= g.nx || jj >= g.ny || kk >= g.nz) continue; if (crustMask[IDX(g, ii, jj, kk)]) cr++; }
      if (cr) { const n = fbm(G, x * 300, y * 300, z * 300, 2) * 0.15; c = c.map((x2, i) => lerp(x2, crust[i] * (0.94 + n), clamp(cr / 5, 0, 0.9))); }
      let bo2 = 0; for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let cc = -1; cc <= 1; cc++) { const ii = ci + a, jj = cj + b, kk = ck + cc; if (ii < 0 || jj < 0 || kk < 0 || ii >= g.nx || jj >= g.ny || kk >= g.nz) continue; if (boreMask[IDX(g, ii, jj, kk)]) bo2++; }
      if (bo2 > 2) c = c.map((x2, i) => lerp(x2, bore[i], clamp((bo2 - 2) / 10, 0, 0.6)));
      // fine grain: a little brightness variation so large faces are not flat colour
      const gr = 1 + 0.06 * fbm(G, x * 900, y * 900, z * 900, 2);
      out[v * 4] = clamp(c[0] * gr, 0, 1) * 255; out[v * 4 + 1] = clamp(c[1] * gr, 0, 1) * 255; out[v * 4 + 2] = clamp(c[2] * gr, 0, 1) * 255; out[v * 4 + 3] = 255;
    }
    return out;
  }

  // ---------------------------------------------------------------- resting pose: lowest centre of mass over 96 orientations
  function restPose(Pin, I, rec, energy, r) {
    const nv = Pin.length / 3; let cx = 0, cy = 0, cz = 0, V = 0;
    for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3;
      const v = (Pin[a] * (Pin[b + 1] * Pin[c + 2] - Pin[b + 2] * Pin[c + 1]) - Pin[a + 1] * (Pin[b] * Pin[c + 2] - Pin[b + 2] * Pin[c]) + Pin[a + 2] * (Pin[b] * Pin[c + 1] - Pin[b + 1] * Pin[c])) / 6;
      V += v; cx += v * (Pin[a] + Pin[b] + Pin[c]) / 4; cy += v * (Pin[a + 1] + Pin[b + 1] + Pin[c + 1]) / 4; cz += v * (Pin[a + 2] + Pin[b + 2] + Pin[c + 2]) / 4; }
    if (Math.abs(V) > 1e-15) { cx /= V; cy /= V; cz /= V; }
    const cand = [];
    const N = 96, ga = Math.PI * (3 - Math.sqrt(5));
    for (let s = 0; s < N; s++) {
      const zz = 1 - (s + 0.5) / N * 2, rad = Math.sqrt(1 - zz * zz), th = ga * s, d = [Math.cos(th) * rad, Math.sin(th) * rad, zz];   // d = the piece's direction that points down
      let mn = 1e30; for (let i = 0; i < nv; i++) { const p = (Pin[i * 3] - cx) * d[0] + (Pin[i * 3 + 1] - cy) * d[1] + (Pin[i * 3 + 2] - cz) * d[2]; if (p < mn) mn = p; }
      cand.push({ d, h: -mn, upDot: -d[2] });   // h: height of the centre of mass above the ground; upDot: the source's up axis against world up
    }
    cand.sort((a, b) => a.h - b.h);
    let pick = cand[0];
    // valves in moving water settle convex-up (the stable way under flow); pick the lowest such pose within 30 % of the best
    if (rec.source.type === "shell" && rec.source.plan === "valve" && energy > 0.15) { const alt = cand.find(c => c.upDot > 0.3 && c.h <= cand[0].h * 1.6); if (alt) pick = alt; }
    // rotate so -pick.d becomes +z, then a random yaw
    const dn = pick.d, zA = [-dn[0], -dn[1], -dn[2]], tmp = Math.abs(zA[2]) < 0.9 ? [0, 0, 1] : [1, 0, 0];
    let xA = [tmp[1] * zA[2] - tmp[2] * zA[1], tmp[2] * zA[0] - tmp[0] * zA[2], tmp[0] * zA[1] - tmp[1] * zA[0]]; const lx = Math.hypot(...xA); xA = xA.map(x => x / lx);
    const yA = [zA[1] * xA[2] - zA[2] * xA[1], zA[2] * xA[0] - zA[0] * xA[2], zA[0] * xA[1] - zA[1] * xA[0]];
    const yaw = r() * Math.PI * 2, cs = Math.cos(yaw), sn = Math.sin(yaw);
    const P = new Float64Array(Pin.length); let mz = 1e30;
    for (let i = 0; i < nv; i++) { const x = Pin[i * 3] - cx, y = Pin[i * 3 + 1] - cy, z = Pin[i * 3 + 2] - cz;
      const a = x * xA[0] + y * xA[1] + z * xA[2], b = x * yA[0] + y * yA[1] + z * yA[2], c = x * zA[0] + y * zA[1] + z * zA[2];
      P[i * 3] = a * cs - b * sn; P[i * 3 + 1] = a * sn + b * cs; P[i * 3 + 2] = c; if (c < mz) mz = c; }
    for (let i = 0; i < nv; i++) P[i * 3 + 2] -= mz;
    return { P, upDot: pick.upDot, comH: pick.h };
  }

  function normals(P, I) {
    const N = new Float32Array(P.length);
    for (let k = 0; k < I.length; k += 3) { const a = I[k] * 3, b = I[k + 1] * 3, c = I[k + 2] * 3;
      const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], vx = P[c] - P[a], vy = P[c + 1] - P[a + 1], vz = P[c + 2] - P[a + 2];
      const cx = uy * vz - uz * vy, cy = uz * vx - ux * vz, cz = ux * vy - uy * vx; for (const o of [a, b, c]) { N[o] += cx; N[o + 1] += cy; N[o + 2] += cz; } }
    for (let i = 0; i < N.length; i += 3) { const l = Math.hypot(N[i], N[i + 1], N[i + 2]) || 1; N[i] /= l; N[i + 1] /= l; N[i + 2] /= l; }
    return N;
  }
  // size axes (a >= b >= c from the principal axes), volume, area, sphericity
  function stats(mesh) {
    const P = mesh.pos, I = mesh.idx, nv = P.length / 3; let cx = 0, cy = 0, cz = 0;
    for (let i = 0; i < nv; i++) { cx += P[i * 3]; cy += P[i * 3 + 1]; cz += P[i * 3 + 2]; } cx /= nv; cy /= nv; cz /= nv;
    const C = [0, 0, 0, 0, 0, 0]; for (let i = 0; i < nv; i++) { const x = P[i * 3] - cx, y = P[i * 3 + 1] - cy, z = P[i * 3 + 2] - cz; C[0] += x * x; C[1] += x * y; C[2] += x * z; C[3] += y * y; C[4] += y * z; C[5] += z * z; }
    const axes = jacobi3([[C[0], C[1], C[2]], [C[1], C[3], C[4]], [C[2], C[4], C[5]]]);
    const ext = axes.map(ax => { let lo = 1e30, hi = -1e30; for (let i = 0; i < nv; i++) { const p = P[i * 3] * ax[0] + P[i * 3 + 1] * ax[1] + P[i * 3 + 2] * ax[2]; lo = Math.min(lo, p); hi = Math.max(hi, p); } return hi - lo; }).sort((a, b) => b - a);
    let V = 0, A = 0;
    for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3;
      V += (P[a] * (P[b + 1] * P[c + 2] - P[b + 2] * P[c + 1]) - P[a + 1] * (P[b] * P[c + 2] - P[b + 2] * P[c]) + P[a + 2] * (P[b] * P[c + 1] - P[b + 1] * P[c])) / 6;
      const ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2];
      A += 0.5 * Math.hypot(uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx); }
    let h = 2166136261; for (let i = 0; i < P.length; i += 5) { h ^= Math.round(P[i] * 1e6); h = Math.imul(h, 16777619); } h ^= I.length; h = Math.imul(h, 16777619);
    let zmax = 0; for (let i = 0; i < nv; i++) zmax = Math.max(zmax, P[i * 3 + 2]);
    return { verts: nv, tris: I.length / 3, a: ext[0], b: ext[1], c: ext[2], volume: V, area: A, sphericity: Math.cbrt(Math.PI) * Math.pow(6 * Math.abs(V), 2 / 3) / Math.max(1e-12, A), height: zmax, hash: h | 0 };
  }
  function jacobi3(A) {   // eigenvectors of a symmetric 3x3
    const a = A.map(r => r.slice()), v = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
    for (let sweep = 0; sweep < 20; sweep++) for (const [p, q] of [[0, 1], [0, 2], [1, 2]]) {
      if (Math.abs(a[p][q]) < 1e-30) continue; const th = (a[q][q] - a[p][p]) / (2 * a[p][q]), t = Math.sign(th || 1) / (Math.abs(th) + Math.sqrt(th * th + 1)), c = 1 / Math.sqrt(t * t + 1), s = t * c;
      for (let k = 0; k < 3; k++) { const akp = a[k][p], akq = a[k][q]; a[k][p] = c * akp - s * akq; a[k][q] = s * akp + c * akq; }
      for (let k = 0; k < 3; k++) { const apk = a[p][k], aqk = a[q][k]; a[p][k] = c * apk - s * aqk; a[q][k] = s * apk + c * aqk; }
      for (let k = 0; k < 3; k++) { const vkp = v[k][p], vkq = v[k][q]; v[k][p] = c * vkp - s * vkq; v[k][q] = s * vkp + c * vkq; }
    }
    return [0, 1, 2].map(i => [v[0][i], v[1][i], v[2][i]]);
  }

  // ---------------------------------------------------------------- mesh checks (shared by tests and the page)
  function meshCheck(mesh, samples) {
    const P = mesh.pos, I = mesh.idx, E = new Map();
    for (let t = 0; t < I.length; t += 3) for (let e = 0; e < 3; e++) { const a = I[t + e], b = I[t + (e + 1) % 3], k = a < b ? a * 4294967296 + b : b * 4294967296 + a; E.set(k, (E.get(k) || 0) + 1); }
    let open = 0, nonman = 0, sharp = 0, edges = 0; for (const v of E.values()) { if (v === 1) open++; if (v > 2) nonman++; }
    // components
    const par = new Int32Array(P.length / 3); for (let i = 0; i < par.length; i++) par[i] = i; const find = x => { while (par[x] !== x) { par[x] = par[par[x]]; x = par[x]; } return x; };
    for (let t = 0; t < I.length; t += 3) { par[find(I[t + 1])] = find(I[t]); par[find(I[t + 2])] = find(I[t]); }
    const roots = new Set(); for (let t = 0; t < I.length; t += 3) roots.add(find(I[t]));
    // slivers
    let sliv = 0; const lim = Math.cos(179 * Math.PI / 180), minA = Math.sin(1 * Math.PI / 180);
    const fN = new Float64Array(I.length);
    for (let t = 0; t < I.length; t += 3) { const p = [I[t], I[t + 1], I[t + 2]].map(i => [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]]); let mn = 1;
      for (let e = 0; e < 3; e++) { const a = p[e], b = p[(e + 1) % 3], c = p[(e + 2) % 3], u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], w = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
        const cr = Math.hypot(u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]), s = cr / Math.max(1e-30, Math.hypot(...u) * Math.hypot(...w)); mn = Math.min(mn, s);
        if (e === 0) { const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], l = Math.hypot(...n) || 1; fN[t] = n[0] / l; fN[t + 1] = n[1] / l; fN[t + 2] = n[2] / l; } }
      if (mn < minA) sliv++; }
    // sharp edges: dihedral over 40 degrees (a measure of how angular the piece is)
    const EF = new Map(); for (let t = 0; t < I.length; t += 3) for (let e = 0; e < 3; e++) { const a = I[t + e], b = I[t + (e + 1) % 3], k = a < b ? a * 4294967296 + b : b * 4294967296 + a; const L = EF.get(k); if (L) L.push(t); else EF.set(k, [t]); }
    for (const L of EF.values()) if (L.length === 2) { edges++; const d = fN[L[0]] * fN[L[1]] + fN[L[0] + 1] * fN[L[1] + 1] + fN[L[0] + 2] * fN[L[1] + 2]; if (d < Math.cos(40 * Math.PI / 180)) sharp++; }
    // flipped faces: ray from each sampled triangle's centre along its normal must cross the mesh an even number of times
    const nt = I.length / 3, ns = Math.min(samples || 2000, nt), r = rng(7); let flipped = 0;
    for (let s = 0; s < ns; s++) {
      const t = Math.floor(r() * nt) * 3, o = [(P[I[t] * 3] + P[I[t + 1] * 3] + P[I[t + 2] * 3]) / 3, (P[I[t] * 3 + 1] + P[I[t + 1] * 3 + 1] + P[I[t + 2] * 3 + 1]) / 3, (P[I[t] * 3 + 2] + P[I[t + 1] * 3 + 2] + P[I[t + 2] * 3 + 2]) / 3];
      const d = [fN[t] + 1e-4, fN[t + 1] - 2e-4, fN[t + 2] + 3e-4]; let hits = 0;
      for (let q = 0; q < I.length; q += 3) { if (q === t) continue; if (rayTri(o, d, P, I[q], I[q + 1], I[q + 2])) hits++; }
      if (hits & 1) flipped++;
    }
    return { open, nonman, parts: roots.size, slivers: sliv / nt, sharp: sharp / Math.max(1, edges), flipped: flipped / Math.max(1, ns) };
  }
  function rayTri(o, d, P, ia, ib, ic) {
    const a = ia * 3, b = ib * 3, c = ic * 3, e1 = [P[b] - P[a], P[b + 1] - P[a + 1], P[b + 2] - P[a + 2]], e2 = [P[c] - P[a], P[c + 1] - P[a + 1], P[c + 2] - P[a + 2]];
    const p = [d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0]], det = e1[0] * p[0] + e1[1] * p[1] + e1[2] * p[2]; if (Math.abs(det) < 1e-20) return false;
    const inv = 1 / det, tv = [o[0] - P[a], o[1] - P[a + 1], o[2] - P[a + 2]], u = (tv[0] * p[0] + tv[1] * p[1] + tv[2] * p[2]) * inv; if (u < 0 || u > 1) return false;
    const q = [tv[1] * e1[2] - tv[2] * e1[1], tv[2] * e1[0] - tv[0] * e1[2], tv[0] * e1[1] - tv[1] * e1[0]], v = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) * inv; if (v < 0 || u + v > 1) return false;
    return (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) * inv > 1e-9;
  }

  // ---------------------------------------------------------------- scatter mixes (data): what lies where; read by the World Sketch substrate field
  // cover: share of the ground the pieces cover. stages / kinds: shares. energy: wave energy there (sets rounding and valve pose).
  const MIXES = {
    talus:  { name: "Talus rubble band (below steep faces)", cover: 0.55, energy: 0.6, size: 1.0,
              stages: { broken: 0.2, colonised: 0.2, encrusted: 0.3, rubble: 0.3 }, kinds: { thicket: 0.35, crest_coral: 0.15, table: 0.15, boulder: 0.15, brain: 0.1, spiral: 0.1 } },
    groove: { name: "Groove floor (spur and groove)", cover: 0.4, energy: 0.85, size: 0.8,
              stages: { encrusted: 0.2, rubble: 0.55, gravel: 0.25 }, kinds: { thicket: 0.4, crest_coral: 0.2, boulder: 0.15, brain: 0.1, top_shell: 0.05, cockle: 0.1 } },
    flat:   { name: "Reef-flat rubble", cover: 0.3, energy: 0.7, size: 0.8,
              stages: { colonised: 0.2, encrusted: 0.45, rubble: 0.35 }, kinds: { thicket: 0.45, crest_coral: 0.25, table: 0.1, giant_clam: 0.05, top_shell: 0.05, cockle: 0.1 } },
    lagoon: { name: "Lagoon sand (sparse shells and bits)", cover: 0.05, energy: 0.15, size: 0.7,
              stages: { fresh: 0.2, broken: 0.3, colonised: 0.3, gravel: 0.2 }, kinds: { cockle: 0.3, cone: 0.15, top_shell: 0.15, halimeda: 0.2, thicket: 0.15, giant_clam: 0.05 } },
  };
  function mixRecord(key) { const m = MIXES[key] || MIXES.talus; return Object.assign({ schema: MIX_SCHEMA, key: MIXES[key] ? key : "talus" }, JSON.parse(JSON.stringify(m))); }
  function pickW(obj, r) { let s = 0; for (const k in obj) s += obj[k]; let x = r() * s; for (const k in obj) { x -= obj[k]; if (x <= 0) return k; } return Object.keys(obj)[0]; }
  // places pieces over a w x d metre patch. sizeOf(kind, stage) -> footprint diameter of the variant (from built pieces, or the stage band)
  function scatter(mixIn, w, d, seed, sizeOf) {
    const mix = mixIn.schema ? mixIn : mixRecord(mixIn), r = rng((seed >>> 0) * 31 + 5), out = [], grid = new Map(), cs = 0.25;
    const target = mix.cover * w * d; let covered = 0, tries = 0;
    while (covered < target && tries < 200000) {
      tries++;
      const kind = pickW(mix.kinds, r), stage = pickW(mix.stages, r), st = STAGES[stage];
      const dia = (sizeOf ? sizeOf(kind, stage) : Math.exp(lerp(Math.log(st.size[0]), Math.log(st.size[1]), r())) * 1.4) * mix.size * (0.75 + 0.5 * r());
      const rad = dia / 2; let x = 0, y = 0, ok = false, gi = 0, gj = 0;
      for (let tr = 0; tr < 60 && !ok; tr++) { x = r() * w; y = r() * d; ok = true; gi = Math.floor(x / cs); gj = Math.floor(y / cs); const R = Math.ceil((rad + 0.3) / cs);
        for (let a = -R; a <= R && ok; a++) for (let b = -R; b <= R && ok; b++) { const L = grid.get((gi + a) + "," + (gj + b)); if (L) for (const q of L) { const dd = Math.hypot(q.x - x, q.y - y), ov = q.r + rad - dd; if (ov > 0.2 * Math.min(q.r, rad) * 2) { ok = false; break; } } } }
      if (!ok) continue;
      const p = { kind, stage, x, y, r: rad, yaw: r() * Math.PI * 2, variant: Math.floor(r() * 4) };
      out.push(p); const k = gi + "," + gj; if (!grid.has(k)) grid.set(k, []); grid.get(k).push(p); covered += Math.PI * rad * rad;
    }
    return { mix, pieces: out, cover: covered / (w * d), tries };
  }

  // ---------------------------------------------------------------- GLB (Unreal imports glTF; y up, metres)
  function toGLB(mesh) {
    const nv = mesh.pos.length / 3, pos = new Float32Array(nv * 3), nrm = new Float32Array(nv * 3), col = new Uint16Array(nv * 4);     // 21 Nov: glTF COLOR_0 is LINEAR; mesh.col holds sRGB bytes, so decode to linear u16 (before, every viewer showed the rubble washed out, near white)
    for (let i = 0; i < nv * 4; i++) { const c = mesh.col[i] / 255; col[i] = (i & 3) === 3 ? Math.round(65535 * c) : Math.round(65535 * (c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4))); }
    const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
    for (let i = 0; i < nv; i++) { const x = mesh.pos[i * 3], y = mesh.pos[i * 3 + 1], z = mesh.pos[i * 3 + 2];
      pos[i * 3] = x; pos[i * 3 + 1] = z; pos[i * 3 + 2] = -y; nrm[i * 3] = mesh.nrm[i * 3]; nrm[i * 3 + 1] = mesh.nrm[i * 3 + 2]; nrm[i * 3 + 2] = -mesh.nrm[i * 3 + 1];
      for (let k = 0; k < 3; k++) { mn[k] = Math.min(mn[k], pos[i * 3 + k]); mx[k] = Math.max(mx[k], pos[i * 3 + k]); } }
    const bufs = [pos, nrm, col, mesh.idx], lens = bufs.map(b => b.byteLength), offs = []; let o = 0; for (const l of lens) { offs.push(o); o += Math.ceil(l / 4) * 4; }
    const name = (mesh.rec.key || "debris") + "_" + mesh.stage + "_" + mesh.seed;
    const gltf = { asset: { version: "2.0", generator: "Alien Ocean debris maker v" + VERSION }, scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0, name }],
      meshes: [{ name, primitives: [{ attributes: { POSITION: 0, NORMAL: 1, COLOR_0: 2 }, indices: 3, material: 0 }] }],
      materials: [{ name: "M_" + name, pbrMetallicRoughness: { baseColorFactor: [1, 1, 1, 1], metallicFactor: 0, roughnessFactor: 0.85 } }],
      buffers: [{ byteLength: o }], bufferViews: bufs.map((b, i) => ({ buffer: 0, byteOffset: offs[i], byteLength: lens[i], target: i === 3 ? 34963 : 34962 })),
      accessors: [{ bufferView: 0, componentType: 5126, count: nv, type: "VEC3", min: mn, max: mx }, { bufferView: 1, componentType: 5126, count: nv, type: "VEC3" },
        { bufferView: 2, componentType: 5123, normalized: true, count: nv, type: "VEC4" }, { bufferView: 3, componentType: 5125, count: mesh.idx.length, type: "SCALAR" }],
      extras: { record: mesh.rec, stage: mesh.stage, seed: mesh.seed, energy: mesh.energy, interact: mesh.interact || null } };
    const json = new TextEncoder().encode(JSON.stringify(gltf)), jl = Math.ceil(json.length / 4) * 4, out = new Uint8Array(28 + jl + o), dv = new DataView(out.buffer);
    dv.setUint32(0, 0x46546C67, true); dv.setUint32(4, 2, true); dv.setUint32(8, out.length, true); dv.setUint32(12, jl, true); dv.setUint32(16, 0x4E4F534A, true);
    out.set(json, 20); for (let i = json.length; i < jl; i++) out[20 + i] = 0x20; dv.setUint32(20 + jl, o, true); dv.setUint32(24 + jl, 0x004E4942, true);
    bufs.forEach((b, i) => out.set(new Uint8Array(b.buffer, b.byteOffset, b.byteLength), 28 + jl + offs[i]));
    return out;
  }

  return { SCHEMA, MIX_SCHEMA, VERSION, STAGES, STAGE_KEYS, SAND, PLANS, KINDS, PLACE, MIXES, DETAIL, record, check, vary, build, KIND_IX, stageInteract, meshCheck, scatter, mixRecord, toGLB, shellSource, colonySource, hashStr };
})();
if (typeof module !== "undefined") module.exports = DebrisGen;
