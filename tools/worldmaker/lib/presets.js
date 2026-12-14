// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// Terrain presets for the erosion generator (erosion/1). Browser + node, no dependencies.
// Gary 8 Nov: "Will use it for other islands/terrain/levels". Every island-specific setting lives here, nothing in the bake.
// A preset = erosion options (merged over Erosion.DEF) + where erosion works (mask) + what the ground around it is.
//   erosion : options for Erosion.run (sea = the ice-age sea level the rain runs down to; terraces = old shorelines)
//   mask    : "outerSlope" (world record only: fore reef, wall and deep, gen.js zones) | "all" | { below: z } | { above: z }
//             (heights in m, up +). The mask is feathered to 0 over `edge` m at the grid border, so a tile's edges stay where
//             they were and neighbouring tiles still meet.
//   flush   : "chasms" (world record canyons) | "flow" (auto: valley floors with a big catchment carry loose fill on) | null
//   flank   : { cell, erosion } = also bake the sunken volcano around an atoll record (flank.js), with these options
//   tint    : rock colour multiplier for the lab's view (basalt dark, sandstone red); shading only
//   wind    : bearing (deg, the direction the swell comes FROM) for windward/lee; record runs use gen.js exposure instead
// Use: node bake.js --preset <name> ...   or in the lab's Preset menu.
const TerrainPresets = (() => {
  const P = {
    "atoll-maldives": {
      about: "Atoll on a sunken volcano (our first island). Bedded reef limestone, rain at the -120 m lowstand, old shorelines cut at Maldives depths, outer slope only.",
      erosion: {},   // = Erosion.DEF exactly (bake 2 of the island is this preset)
      mask: "outerSlope", flush: "chasms", edge: 0, tint: [1, 1, 1],
      flank: { cell: 8, size: 3200, erosion: { sea: -600, hydraulic: { model: "valleys" }, strata: { on: false } } },   // 3.2 km: the engine's outward views (was 1.6 km to bake 3)
    },
    "volcanic-high": {
      about: "High volcanic island (Hawaii, Tahiti, Réunion). Stacked basalt flows, rain cuts deep amphitheatre valleys (stream power), columnar joints, little dissolves, a few young shorelines.",
      erosion: {
        sea: -120,
        hydraulic: { model: "valleys", vK: 6e-3, vM: 0.5, vIters: 6, fanSlope: 0.1 },
        thermal: { repose: 37, rockSoft: 55, rockHard: 82, settle: 400 },
        strata: { thick: 5, vary: 0.5, hardFrac: 0.6, dipDeg: 0, warp: 1.5, warpScale: 120, drape: 1, drapeR: 30, weather: 0.25, dissolve: 0.15, soil: 1.2, joints: 0.35, jointSpacing: 9, sharp: 0.6 },
        terraces: { levels: [[-20, 8], [-60, 10], [-120, 14]], widthScale: 0.8 },
      },
      mask: "all", flush: "flow", flank: false, edge: 16, wind: 60, tint: [0.5, 0.48, 0.47],
    },
    "limestone-coast": {
      about: "Limestone coast and cliffs (Mediterranean, Thai karst). Thin hard/soft beds, strong dissolution, stepped cliffs, shorelines from the last sea-level rise, a modern notch zone.",
      erosion: {
        sea: -120,
        thermal: { settle: 400 },
        strata: { thick: 2.4, vary: 0.6, hardFrac: 0.5, dipDeg: 2.5, weather: 0.4, dissolve: 0.9, joints: 0.65, jointSpacing: 6, sharp: 0.9 },
        terraces: { levels: [[-2, 4], [-10, 8], [-20, 10], [-40, 12], [-60, 12], [-80, 10], [-120, 16]], widthScale: 1, maxCliff: 18 },
      },
      mask: "all", flush: "flow", flank: false, edge: 16, wind: 270, tint: [1, 0.98, 0.94],
    },
    "deep-canyon": {
      about: "Deep canyon (submarine or dry): a plateau cut by stream power, thick tilted beds give stepped walls, scree aprons, valley floors flushed clean. No shorelines.",
      erosion: {
        sea: -100000,
        hydraulic: { model: "valleys", vK: 8e-3, vM: 0.5, vIters: 7, fanSlope: 0.08, fanDrop: 0.7 },
        thermal: { repose: 35, rockSoft: 50, rockHard: 80, settle: 400 },
        strata: { thick: 5, vary: 0.7, hardFrac: 0.5, dipDeg: 3, warp: 2.5, weather: 0.35, dissolve: 0.6, joints: 0.6, jointSpacing: 8, sharp: 0.9 },
        terraces: { on: false },
      },
      mask: "all", flush: "flow", flank: false, edge: 16, tint: [1.0, 0.82, 0.68],
    },
    "mountain-land": {
      about: "Dry-land mountains and hills for a land level: rain runs off the edges, mixed beds, scree slopes, no sea at all.",
      erosion: {
        sea: -100000,
        hydraulic: { model: "valleys", vK: 5e-3, vM: 0.45, vIters: 5 },
        thermal: { settle: 400 },
        strata: { thick: 4, vary: 0.6, hardFrac: 0.55, dipDeg: 8, warp: 4, warpScale: 150, weather: 0.3, dissolve: 0.3, joints: 0.5, jointSpacing: 6 },
        terraces: { on: false },
      },
      mask: "all", flush: "flow", flank: false, edge: 16, tint: [0.8, 0.8, 0.8],
    },
  };
  const names = Object.keys(P);
  function get(name) { const p = P[name]; if (!p) throw new Error("unknown preset '" + name + "' (have: " + names.join(", ") + ")"); return JSON.parse(JSON.stringify(p)); }
  // erosion options: preset over DEF, then any per-run overrides over that (deep merge of the four process groups)
  function options(name, over) {
    const p = get(name).erosion, o = over || {}, r = { ...p, ...o };
    for (const k of ["hydraulic", "thermal", "strata", "terraces"]) if (p[k] || o[k]) r[k] = { ...(p[k] || {}), ...(o[k] || {}) };
    return r;
  }
  // features measured in metres must span enough cells, or they alias into hatching on a coarse grid (seen 8 Nov: 4 m beds
  // and 7 m cracks on 2 m cells). Raises them to a minimum number of cells; at 1 m cells every preset stays as written.
  const MINCELLS = { thick: 3, jointSpacing: 5, roughScale: 3, sharpR: 1.5 };
  function forCell(opts, cell) {
    const D = (typeof Erosion !== "undefined" ? Erosion : require("./erosion.js")).DEF.strata, st = { ...(opts.strata || {}) }, raised = {};
    for (const k in MINCELLS) { const v = st[k] != null ? st[k] : D[k], m = MINCELLS[k] * cell; if (v < m) { st[k] = m; raised[k] = [v, m]; } }
    return { opts: { ...opts, strata: st }, raised };
  }
  // ---- inputs a height map does not carry (a world record gives these from gen.js) ----
  const smooth = t => { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); };

  // D8 catchment area (m2) on a height grid: valley floors with a big catchment get flush (loose fill carried on)
  function flowFlush(g, Amin) {
    const n = g.nx, m = g.ny, N = n * m, cs = g.cell, A = new Float32Array(N).fill(cs * cs), to = new Int32Array(N).fill(-1), ord = new Int32Array(N);
    for (let c = 0; c < N; c++) ord[c] = c; ord.sort((a, b) => g.h[b] - g.h[a]);
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const c = j * n + i; let best = 0, bc = -1;
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) { if (!di && !dj) continue; const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= n || jj >= m) continue; const s = (g.h[c] - g.h[jj * n + ii]) / (cs * Math.hypot(di, dj)); if (s > best) { best = s; bc = jj * n + ii; } }
      to[c] = bc; }
    for (const c of ord) if (to[c] >= 0) A[to[c]] += A[c];
    const f = new Float32Array(N); for (let c = 0; c < N; c++) f[c] = smooth(Math.log2(A[c] / Amin) / 3);
    return f;
  }
  // windward exposure 0 (lee) .. 1 (facing the swell) from the broad slope direction (24 m blur)
  function windExposure(g, bearing) {
    const n = g.nx, m = g.ny, N = n * m, r = Math.max(1, Math.round(12 / g.cell)), b = new Float32Array(N), t = new Float32Array(N);
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { let s = 0, k = 0; for (let d = -r; d <= r; d++) { const ii = Math.min(n - 1, Math.max(0, i + d)); s += g.h[j * n + ii]; k++; } t[j * n + i] = s / k; }
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { let s = 0, k = 0; for (let d = -r; d <= r; d++) { const jj = Math.min(m - 1, Math.max(0, j + d)); s += t[jj * n + i]; k++; } b[j * n + i] = s / k; }
    const sx = Math.sin(bearing * Math.PI / 180), sy = Math.cos(bearing * Math.PI / 180), e = new Float32Array(N);
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const c = j * n + i, gx = b[j * n + Math.min(n - 1, i + 1)] - b[j * n + Math.max(0, i - 1)], gy = b[Math.min(m - 1, j + 1) * n + i] - b[Math.max(0, j - 1) * n + i], L = Math.hypot(gx, gy);
      e[c] = L < 1e-6 ? 0.5 : Math.max(0, Math.min(1, -(gx * sx + gy * sy) / L)); }
    return e;
  }
  // where erosion works on a plain height map (preset.mask "all" | { below } | { above }), and the edge feather
  function maskFor(g, P) { const N = g.nx * g.ny, m = new Float32Array(N); for (let c = 0; c < N; c++) { const z = g.h[c]; m[c] = P.mask === "all" || P.mask === "outerSlope" ? 1 : P.mask.below != null ? (z < P.mask.below ? 1 : 0) : (z > P.mask.above ? 1 : 0); } return m; }
  function featherEdge(g, mask, edge) { const n = g.nx, m = g.ny; for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const d = Math.min(i, j, n - 1 - i, m - 1 - j) * g.cell; mask[j * n + i] *= smooth(d / edge); } return mask; }
  return { presets: P, names, get, options, forCell, MINCELLS, smooth, flowFlush, windExposure, maskFor, featherEdge };
})();
if (typeof module !== "undefined") module.exports = TerrainPresets;
