// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// Alien Ocean terrain erosion (erosion/1). Browser + node, no dependencies.
//
// What it does to a height grid, all grown by processes, nothing placed:
//   1. Hydraulic: rain droplets run downhill with the sea level lowered (ice-age lowstand, default -120 m), pick up
//      sediment where they speed up and drop it where they slow, pond or reach the old shoreline. Cuts gullies and
//      valleys, builds fans at their mouths.
//   2. Thermal: loose scree slides until it rests at its angle of repose (34 deg); rock steeper than its own strength
//      allows (soft 48 deg, hard 84 deg) breaks off and becomes scree.
//   3. Strata: the rock is bedded limestone, hard and soft beds with a gentle dip and warp. Soft beds weather and wash
//      back faster, hard beds stand as risers, their tops become ledges that catch scree: stepped walls emerge.
//
// Grid: { nx, ny, cell (m), x0, y0 (world metres of the grid's lower-left corner; cell centre i,j is at
//         x0 + (i + 0.5) * cell, y0 + (j + 0.5) * cell), h: Float32Array elevation in metres, up positive, sea level 0 }
// Erosion.fromWorldGen(out) turns a WorldGen.generate result (depth D positive down) into that grid.
//
// Determinism: every random choice is hashed from world cell indices, the seed and the round, and the work runs in a
// fixed order, so the same world grid and options give bit-identical output on any machine. Run it once over the
// island domain (the record's square) and cut tiles from that result: tiles then share their seams exactly.
// Options: exposure (gen.js E per cell; waves sweep scree off windward, sweep default 0.2), mask (0..1 where processes act), protect (cells that must not change; default mask == 0), flush (0..1, canyon
// floors where loose fill is carried away), flushLast (number 0..1 times flush, or a 0..1 field per cell: after the last settle, today's currents take this
// share of the loose fill once more, so scree that slid back in during the settle does not bury a swept floor; default 0 = off). Off: run(grid, { off: true }) (or every process off) returns grid.h itself, untouched.
const Erosion = (() => {
  const VERSION = "erosion/1";

  // ---- hashing and noise, keyed to world integers only -------------------------------------------------------
  function mix(h) { h = Math.imul(h ^ (h >>> 16), 0x85ebca6b); h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35); return (h ^ (h >>> 16)) >>> 0; }
  function hash(a, b, c, d) { let h = mix((a | 0) + 0x9e3779b9); h = mix(h ^ (b | 0)); h = mix(h ^ (c | 0)); h = mix(h ^ (d | 0)); return h / 4294967296; }
  function vnoise(x, y, seed) {
    const ix = Math.floor(x), iy = Math.floor(y), fx = x - ix, fy = y - iy, ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
    const a = hash(ix, iy, seed, 1), b = hash(ix + 1, iy, seed, 1), c = hash(ix, iy + 1, seed, 1), d = hash(ix + 1, iy + 1, seed, 1);
    return 2 * (a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy) - 1;
  }
  function fbm(x, y, scale, seed, oct) { let s = 0, a = 1, f = 1 / scale, t = 0; for (let o = 0; o < oct; o++) { s += a * vnoise(x * f, y * f, seed + 31 * o); t += a; a *= 0.5; f *= 2.03; } return s / t; }

  const DEF = {
    seed: 1, sea: -120, strength: 1, rounds: 40,
    hydraulic: { on: true, density: 0.015, inertia: 0.35, capacity: 5, minSlope: 0.03, erode: 0.35, deposit: 0.3, evaporate: 0.025, gravity: 2, friction: 0.08, maxPath: 220, brush: 2.5, seaKeep: 0.3, maxSlope: 1.0, vmax: 6, scour: 2, model: "drops", flowIters: 3, flowCapacity: 0.5, flowErode: 0.3, pipeIters: 10, pipeDt: 0.05, pipeArea: 0.2, rain: 0.02, pipeCapacity: 0.5, pipeErode: 0.6, pipeDeposit: 0.6, pipeEvap: 0.05, pipeDeep: 1.5, pipeQmax: 2, vK: 4e-3, vM: 0.45, vIters: 5, fanSlope: 0.12, fanDrop: 0.5 },
    thermal: { on: true, repose: 34, rate: 0.5, iters: 2, rockSoft: 48, rockHard: 72, creep: 30, creepK: 0.08, settle: 0 },
    // Old shorelines (Maldives outer-slope multibeam, Aslam & Kench / Fürstenau et al.: terraces at 25, 29.5, 34.5, 38, 46, 56,
    // 70.5, 88.5, 106.5, ~120 m, widths 10-60 m, separated by sub-vertical cliffs). Each level: depth z (m, up +), width w (m).
    terraces: { on: true, levels: [[-25, 10], [-29.5, 6], [-34.5, 7], [-38, 6], [-46, 12], [-56, 13], [-70.5, 15], [-88.5, 12], [-106.5, 9], [-120, 18]],
      widthScale: 1, vary: 0.7, varyScale: 45, tread: 3, maxCliff: 22, rubble: 0.2 },
    strata: { on: true, thick: 3.5, vary: 0.6, hardFrac: 0.45, dipDeg: 1.5, dipAz: 40, warp: 2.0, warpScale: 70, weather: 0.3, soil: 1.0, dissolve: 0.8, joints: 0.55, jointAz: 25, jointSpacing: 7, rough: 0.5, roughScale: 6, sharp: 0.8, sharpR: 1.5, drape: 0, drapeR: 40 },
  };
  function merge(o) {
    o = o || {}; const r = { ...DEF, ...o };
    for (const k of ["hydraulic", "thermal", "strata", "terraces"]) r[k] = { ...DEF[k], ...(o[k] || {}) };
    return r;
  }

  // ---- strata: hardness of the rock at world (x, y) and elevation z ------------------------------------------
  // zoff folds the dip and the warp into one per-cell offset, so hardAt(c, z) = bed(z + zoff[c]).
  function makeStrata(g, S, seed) {
    const N = g.nx * g.ny, zoff = new Float32Array(N), az = S.dipAz * Math.PI / 180, tg = Math.tan(S.dipDeg * Math.PI / 180);
    for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) {
      const x = g.x0 + (i + 0.5) * g.cell, y = g.y0 + (j + 0.5) * g.cell;
      zoff[j * g.nx + i] = tg * (x * Math.sin(az) + y * Math.cos(az)) + S.warp * fbm(x, y, S.warpScale, seed + 700, 3);
    }
    // drape (0..1): beds follow the broad shape of the ground instead of lying flat, as lava flows stack down a volcano's
    // flank; valleys then cut through the stack and show its layers on their walls. drapeR = blur radius of that shape (m).
    if (S.drape > 0) { const nx = g.nx, ny = g.ny, r = Math.max(1, Math.round((S.drapeR || 40) / g.cell)), a = Float32Array.from(g.h), b = new Float32Array(N);
      for (let pass = 0; pass < 2; pass++) {
        for (let j = 0; j < ny; j++) { let s = 0; for (let d = -r; d <= r; d++) s += a[j * nx + Math.min(nx - 1, Math.max(0, d))];
          for (let i = 0; i < nx; i++) { b[j * nx + i] = s / (2 * r + 1); s += a[j * nx + Math.min(nx - 1, i + r + 1)] - a[j * nx + Math.max(0, i - r)]; } }
        for (let i = 0; i < nx; i++) { let s = 0; for (let d = -r; d <= r; d++) s += b[Math.min(ny - 1, Math.max(0, d)) * nx + i];
          for (let j = 0; j < ny; j++) { a[j * nx + i] = s / (2 * r + 1); s += b[Math.min(ny - 1, j + r + 1) * nx + i] - b[Math.max(0, j - r) * nx + i]; } } }
      for (let c = 0; c < N; c++) zoff[c] -= S.drape * a[c]; }
    const T = S.thick, V = Math.min(0.9, S.vary), BW = Math.min(0.35, 0.12 * T);
    const bnd = k => k * T + T * V * (hash(k, seed, 701, 0) - 0.5);           // bed k spans [bnd(k), bnd(k+1))
    const hk = k => hash(k, seed, 702, 0) < S.hardFrac ? 0.8 + 0.2 * hash(k, seed, 703, 0) : 0.06 + 0.22 * hash(k, seed, 704, 0);
    function bed(z) {
      let k = Math.floor(z / T); if (z < bnd(k)) k--; else if (z >= bnd(k + 1)) k++;
      const lo = bnd(k), hi = bnd(k + 1), a = hk(k);
      if (z - lo < BW) { const t = 0.5 + 0.5 * (z - lo) / BW; return hk(k - 1) + (a - hk(k - 1)) * t * t * (3 - 2 * t); }
      if (hi - z < BW) { const t = 0.5 + 0.5 * (hi - z) / BW; return hk(k + 1) + (a - hk(k + 1)) * t * t * (3 - 2 * t); }
      return a;
    }
    // table of bed(z) every 2 cm (the bed edges blend over >= 0.12 m, so the table is exact to the eye and fast)
    let zmin = 1e9, zmax = -1e9; for (let c = 0; c < N; c++) { const v = g.h[c] + zoff[c]; if (v < zmin) zmin = v; if (v > zmax) zmax = v; }
    zmin = Math.floor(zmin - 60); zmax = Math.ceil(zmax + 20); const dz = 0.02, nt = Math.ceil((zmax - zmin) / dz) + 2, tab = new Float32Array(nt);
    for (let k = 0; k < nt; k++) tab[k] = bed(zmin + k * dz);
    const at = (c, z) => { let u = (z + zoff[c] - zmin) / dz; if (u <= 0) return tab[0]; if (u >= nt - 1) return tab[nt - 1]; const k = u | 0; u -= k; return tab[k] + (tab[k + 1] - tab[k]) * u; };
    // joints: near-vertical fractures in two sets (world-keyed, warped), weaker than the bed around them; weathering and rain
    // find them first, so walls break into grooves and buttresses instead of smooth sheets
    const jw = new Float32Array(N);
    if (S.joints > 0) for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) {
      const x = g.x0 + (i + 0.5) * g.cell, y = g.y0 + (j + 0.5) * g.cell, sp0 = Math.max(S.jointSpacing, 3.5 * g.cell);   // cracks closer than 3.5 cells alias into hatching
      const wx = x + 0.45 * sp0 * fbm(x, y, 2.5 * sp0, seed + 720, 3), wy = y + 0.45 * sp0 * fbm(x, y, 2.5 * sp0, seed + 721, 3);   // cracks wander
      let w = 0;
      for (const [ang, spm, k] of [[S.jointAz, 1, 0], [S.jointAz + 78, 1.7, 1]]) {
        const sp = sp0 * spm, a = (ang + 12 * fbm(x, y, 60, seed + 725 + k, 2)) * Math.PI / 180, u = wx * Math.cos(a) + wy * Math.sin(a), v = -wx * Math.sin(a) + wy * Math.cos(a);
        const row = Math.floor(u / sp), off = 0.35 * (hash(row, k, seed + 723, 0) - 0.5), f = u / sp - row + off, fr = f - Math.floor(f);   // uneven spacing
        const seg = Math.floor(v / (sp * (1.5 + 2 * hash(row, k, seed + 724, 0)))), live = hash(row, seg, seed + 722 + k, 0);       // each crack runs a while, then stops
        const dist = Math.min(fr, 1 - fr) * sp, wd = Math.max(0.6 * g.cell, 0.6 + 0.9 * hash(row, seg, seed + 726 + k, 0));   // at least 0.6 cell wide, or a crack falls between cell centres
        if (live < 0.6) w = Math.max(w, Math.max(0, 1 - dist / wd) * (0.5 + 0.5 * live / 0.6));
      }
      jw[j * g.nx + i] = S.joints * w;
    }
    const at2 = (c, z) => Math.max(0, at(c, z) - jw[c]);
    const beds = z => { let k = Math.floor(z / T); if (z < bnd(k)) k--; else if (z >= bnd(k + 1)) k++; return { lo: bnd(k), hi: bnd(k + 1), h: hk(k), below: hk(k - 1) }; };
    return { zoff, bed, at: at2, joints: jw, beds };
  }

  function fromWorldGen(out) {
    const N = out.n * out.n, h = new Float32Array(N); for (let c = 0; c < N; c++) h[c] = -out.D[c];
    return { nx: out.n, ny: out.n, cell: out.cell, x0: out.x0, y0: out.x0, h };
  }
  // Outer slope (fore reef, wall and talus, deep) deeper than minDepth, feathered so no step shows where it stops.
  // Lagoon, back reef, reef flat, passes, land and pinned places get 0.
  function outerSlopeMask(out, o) {
    o = o || {}; const n = out.n, N = n * n, d0 = o.minDepth == null ? 6 : o.minDepth, ramp = o.ramp == null ? 8 : o.ramp;
    const inZone = c => { const z = out.Z[c]; return (z === 3 || z === 4 || z === 5) && out.D[c] >= d0; };
    let m = new Float32Array(N); for (let c = 0; c < N; c++) if (inZone(c)) m[c] = Math.min(1, (out.D[c] - d0) / ramp);
    const r = Math.max(1, Math.round((o.feather == null ? 6 : o.feather) / out.cell)), t = new Float32Array(N);
    const sep = (src, dst, rad, op) => {   // separable square filter: op "min" or "mean", rows then columns
      const tmp = new Float32Array(N);
      for (let pass = 0; pass < 2; pass++) { const a = pass ? tmp : src, b = pass ? dst : tmp;
        for (let q = 0; q < n; q++) for (let p = 0; p < n; p++) { let v = op === "min" ? 1e9 : 0, cnt = 0;
          for (let d = -rad; d <= rad; d++) { const pp = p + d; if (pp < 0 || pp >= n) { if (op === "min") v = 0; continue; } const x = pass ? a[pp * n + q] : a[q * n + pp]; if (op === "min") { if (x < v) v = x; } else { v += x; cnt++; } }
          b[pass ? p * n + q : q * n + p] = op === "min" ? v : v / cnt; } } };
    sep(m, t, 2 * r, "min"); sep(t, m, r, "mean"); sep(m, t, r, "mean");   // shrink, then blur back out: 0 at the zone edge, no step
    for (let c = 0; c < N; c++) m[c] = inZone(c) && t[c] > 1e-3 ? t[c] : 0;
    return m;
  }
  function window(g, i0, j0, w, h) {
    const o = new Float32Array(w * h); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) o[j * w + i] = g.h[(j0 + j) * g.nx + i0 + i];
    return { nx: w, ny: h, cell: g.cell, x0: g.x0 + i0 * g.cell, y0: g.y0 + j0 * g.cell, h: o };
  }

  // ---- the run --------------------------------------------------------------------------------------------------
  function run(g, opts) {
    const o = merge(opts);
    if ((opts && opts.off) || (!o.hydraulic.on && !o.thermal.on && !o.strata.on && !o.terraces.on) || !(o.strength > 0)) return { h: g.h, off: true, version: VERSION };
    const t0 = (typeof performance !== "undefined" ? performance : Date).now();
    const nx = g.nx, ny = g.ny, N = nx * ny, cs = g.cell, sea = o.sea, seed = o.seed | 0, mask = o.mask || null;
    const R = Float32Array.from(g.h), L = new Float32Array(N), flow = new Float32Array(N);
    // protected ground (lagoon, reef flat, passes, pins...): nothing lands there and nothing leaves; default = where the mask is 0
    // swell exposure (gen.js E, 0 lee .. 1 windward): waves sweep loose scree off the windward flank each round, the lee keeps its sand
    const EX = o.exposure || null, sweep = o.sweep == null ? 0.4 : o.sweep;
    const lock = o.protect || (mask ? Uint8Array.from(mask, v => v > 0 ? 0 : 1) : null), flush = o.flush || null;
    const gi0 = Math.round(g.x0 / cs), gj0 = Math.round(g.y0 / cs);   // world cell index of the grid's (0, 0)
    const S = makeStrata(g, o.strata, seed);
    const hardAt = o.strata.on ? (c => S.at(c, R[c])) : (() => 0.5);
    const M = c => mask ? mask[c] : 1;
    const H = o.hydraulic, TH = o.thermal, ST = o.strata;
    const rounds = Math.max(1, Math.round(o.rounds * o.strength));
    const st = { eroded: 0, deposited: 0, lostEdge: 0, lostSea: 0, lostLock: 0, flushed: 0, droplets: 0, steps: 0, rockFail: 0, weathered: 0, dissolved: 0, terraced: 0, scoured: 0, restored: 0, textured: 0 };

    // brush: erosion is spread over a small disc so channels have width, not one-cell slots
    const br = Math.max(1, H.brush / cs), bri = Math.ceil(br), BO = [], BW = [];
    for (let dj = -bri; dj <= bri; dj++) for (let di = -bri; di <= bri; di++) { const d = Math.hypot(di, dj); if (d <= br) { BO.push([di, dj]); BW.push(br - d + 0.5); } }
    let BWsum = 0; for (const w of BW) BWsum += w;

    const hAt = c => R[c] + L[c];
    let sH = 0, sGx = 0, sGy = 0;
    function sample(px, py) {   // bilinear height and gradient (m per cell) at cell-centre coordinates
      const ix = Math.min(nx - 2, Math.max(0, Math.floor(px))), iy = Math.min(ny - 2, Math.max(0, Math.floor(py))), fx = px - ix, fy = py - iy, c = iy * nx + ix;
      const a = hAt(c), b = hAt(c + 1), d = hAt(c + nx), e = hAt(c + nx + 1);
      sH = a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + d * (1 - fx) * fy + e * fx * fy;
      sGx = (b - a) * (1 - fy) + (e - d) * fy; sGy = (d - a) * (1 - fx) + (e - b) * fx;
    }
    function depositAt(px, py, amt) {
      if (amt <= 0) return;
      const ix = Math.min(nx - 2, Math.max(0, Math.floor(px))), iy = Math.min(ny - 2, Math.max(0, Math.floor(py))), fx = Math.min(1, Math.max(0, px - ix)), fy = Math.min(1, Math.max(0, py - iy)), c = iy * nx + ix;
      const q = [c, c + 1, c + nx, c + nx + 1], wq = [(1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy];
      for (let k = 0; k < 4; k++) { const a = amt * wq[k]; if (lock && lock[q[k]]) st.lostLock += a; else { L[q[k]] += a; st.deposited += a; } }
    }
    function spreadAt(px, py, amt) {   // deposit over the brush disc (deltas at the old shore)
      if (amt <= 0) return; const ci = Math.round(px), cj = Math.round(py); let wsum = 0;
      for (let k = 0; k < BO.length; k++) { const i = ci + BO[k][0], j = cj + BO[k][1]; if (i >= 0 && j >= 0 && i < nx && j < ny) wsum += BW[k]; }
      if (wsum <= 0) { st.lostEdge += amt; return; }
      for (let k = 0; k < BO.length; k++) { const i = ci + BO[k][0], j = cj + BO[k][1]; if (i >= 0 && j >= 0 && i < nx && j < ny) { const c = j * nx + i, a = amt * BW[k] / wsum; if (lock && lock[c]) st.lostLock += a; else { L[c] += a; st.deposited += a; } } }
    }
    // take up to amt from the disc round (px, py): loose first, then rock scaled by its hardness and the mask.
    function erodeAt(px, py, amt) {
      const ci = Math.round(px), cj = Math.round(py); let wsum = 0;
      if (ci >= bri && cj >= bri && ci < nx - bri && cj < ny - bri) wsum = BWsum;
      else for (let k = 0; k < BO.length; k++) { const i = ci + BO[k][0], j = cj + BO[k][1]; if (i < 0 || j < 0 || i >= nx || j >= ny) continue; wsum += BW[k]; }
      if (wsum <= 0) return 0; let got = 0;
      for (let k = 0; k < BO.length; k++) {
        const i = ci + BO[k][0], j = cj + BO[k][1]; if (i < 0 || j < 0 || i >= nx || j >= ny) continue;
        const c = j * nx + i, m = mask ? mask[c] : 1; if (m <= 0) continue;
        let want = amt * BW[k] / wsum * m;
        const fromL = Math.min(L[c], want); L[c] -= fromL; got += fromL; want -= fromL;
        if (want > 0) { const k2 = (1 - 0.92 * hardAt(c)) * want; R[c] -= k2; got += k2; }
      }
      st.eroded += got; return got;
    }

    // flow model (default, Gaea-like): water and sediment run over the whole grid as a flowing layer. Each pass: cells high to
    // low, rain area gathers downhill split by slope (multiple-flow), a channel can carry sediment in proportion to
    // sqrt(area) x slope; below that it cuts (soft beds faster), above it it drops the excess (fans where the slope eases,
    // pits fill). Branching valleys and ridges come out of the network itself.
    const ORD = new Uint32Array(N), AR = new Float64Array(N), QS = new Float64Array(N), WK = new Float64Array(8);
    function flowRound(r) {
      for (let c = 0; c < N; c++) ORD[c] = c;
      const Hs = new Float32Array(N); for (let c = 0; c < N; c++) Hs[c] = R[c] + L[c];
      ORD.sort((a, b) => (Hs[b] - Hs[a]) || (a - b));
      const area = cs * cs, kc = H.flowCapacity, ke = H.flowErode, p = 1.1, amp = cs * cs;
      for (let it = 0; it < H.flowIters; it++) {
        AR.fill(0); QS.fill(0);
        for (let q = 0; q < N; q++) {
          const c = ORD[q], i = c % nx, j = (c - i) / nx, h = R[c] + L[c];
          AR[c] += h >= sea ? area : 0;
          if (h < sea) { const keep = QS[c] * H.seaKeep, v = keep / amp; if (!(lock && lock[c])) { L[c] += v; st.deposited += v; } else st.lostLock += v; st.lostSea += (QS[c] - keep) / amp; continue; }
          let sum = 0, smax = 0;
          for (let k = 0; k < 8; k++) { WK[k] = 0; const ii = i + D8[k][0], jj = j + D8[k][1]; if (ii < 0 || jj < 0 || ii >= nx || jj >= ny) continue; const s2 = (h - R[jj * nx + ii] - L[jj * nx + ii]) / DL[k]; if (s2 > 0) { WK[k] = Math.pow(s2, p); sum += WK[k]; if (s2 > smax) smax = s2; } }
          const edge = i === 0 || j === 0 || i === nx - 1 || j === ny - 1;
          if (sum <= 0) { if (edge) { st.lostEdge += QS[c] / amp; continue; } const v = QS[c] / amp; if (lock && lock[c]) st.lostLock += v; else { L[c] += v; st.deposited += v; } continue; }   // a pit: the load settles and fills it
          const S = Math.min(smax, H.maxSlope), cap = kc * Math.sqrt(AR[c]) * S;
          let out = QS[c];
          if (out > cap) { const d = (out - cap) * H.deposit, v = d / amp; if (lock && lock[c]) st.lostLock += v; else { L[c] += v; st.deposited += v; } out -= d; }
          else { const m = mask ? mask[c] : 1;
            if (m > 0 && !(lock && lock[c])) { let want = Math.min((cap - out) * ke, smax * cs * 0.25 * amp) * m / amp;   // never deeper than a quarter of the drop to the next cell
              const fromL = Math.min(L[c], want); L[c] -= fromL; want -= fromL; const fr = want * (1 - 0.92 * hardAt(c)); R[c] -= fr; const got = fromL + fr; st.eroded += got; out += got * amp; } }
          for (let k = 0; k < 8; k++) if (WK[k] > 0) { const n2 = (j + D8[k][1]) * nx + i + D8[k][0], w = WK[k] / sum; AR[n2] += AR[c] * w; QS[n2] += out * w; }
          flow[c] += Math.sqrt(AR[c]);
        }
      }
    }
    // pipe model (Mei, Decaudin & Hu 2007 "Fast hydraulic erosion simulation and visualization on GPU"): a shallow water layer
    // moves through virtual pipes between cells, carries suspended sediment by its own fluxes (so no mass is lost), cuts where it
    // runs fast and drops its load where it slows. This is the same scheme the GPU path runs; this CPU code is its reference.
    let PW = null, PS = null, PF = null;
    function pipeRound(r) {
      if (!PW) { PW = new Float32Array(N); PS = new Float32Array(N); PF = [0, 1, 2, 3].map(() => new Float32Array(N)); }
      const W = PW, Sd = PS, F = PF, l = cs, l2 = cs * cs, dt = H.pipeDt, g9 = 9.81, Ap = H.pipeArea * l2;
      const DI = [-1, 1, 0, 0], DJ = [0, 0, -1, 1], OPP = [1, 0, 3, 2];
      const W2 = new Float32Array(N), S2 = new Float32Array(N), U = new Float32Array(N), V = new Float32Array(N);
      for (let it = 0; it < H.pipeIters; it++) {
        // 1 rain on dry land; the ice-age sea is a sink that holds its level
        for (let c = 0; c < N; c++) { const b = R[c] + L[c]; if (b >= sea) W[c] += H.rain * dt; }
        // 2 pipe fluxes, scaled so a cell never sends more water than it holds
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, hc = R[c] + L[c] + W[c]; let sum = 0;
          for (let k = 0; k < 4; k++) { const ii = i + DI[k], jj = j + DJ[k]; let hn; if (ii < 0 || jj < 0 || ii >= nx || jj >= ny) hn = R[c] + L[c]; else { const n2 = jj * nx + ii; hn = R[n2] + L[n2] + W[n2]; }
            const f = Math.max(0, F[k][c] + dt * Ap * g9 * (hc - hn) / l); F[k][c] = f; sum += f; }
          if (sum > 0) { const K = Math.min(1, W[c] * l2 / (sum * dt)); if (K < 1) for (let k = 0; k < 4; k++) F[k][c] *= K; } }
        // 3 water and sediment move by the same fluxes (conservative); velocity from the net flux
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; let out = 0, inW = 0, inS = 0;
          for (let k = 0; k < 4; k++) out += F[k][c];
          for (let k = 0; k < 4; k++) { const ii = i + DI[k], jj = j + DJ[k]; if (ii < 0 || jj < 0 || ii >= nx || jj >= ny) continue; const n2 = jj * nx + ii, fin = F[OPP[k]][n2]; if (fin <= 0) continue; inW += fin; inS += Sd[n2] * Math.min(1, fin * dt / Math.max(1e-9, W[n2] * l2)); }
          const fracOut = W[c] > 1e-9 ? Math.min(1, out * dt / (W[c] * l2)) : 0;
          W2[c] = Math.max(0, W[c] + dt * (inW - out) / l2); S2[c] = Sd[c] * (1 - fracOut) + inS;
          const fl = i > 0 ? F[1][c - 1] : 0, fr = i < nx - 1 ? F[0][c + 1] : 0, fb = j > 0 ? F[3][c - nx] : 0, ft = j < ny - 1 ? F[2][c + nx] : 0;
          const dbar = Math.max(1e-4, 0.5 * (W[c] + W2[c])); U[c] = (fl - F[0][c] + F[1][c] - fr) / (2 * l * dbar); V[c] = (fb - F[2][c] + F[3][c] - ft) / (2 * l * dbar); }
        // edge cells lose what leaves the grid
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { if (i > 0 && j > 0 && i < nx - 1 && j < ny - 1) continue; const c = j * nx + i; }
        W.set(W2); Sd.set(S2);
        // 4 erosion and deposition against the water's carrying capacity
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, b = R[c] + L[c];
          if (b < sea) { const v = Sd[c]; const keep = v * H.seaKeep; if (lock && lock[c]) st.lostLock += keep; else { L[c] += keep; st.deposited += keep; } st.lostSea += v - keep; Sd[c] = 0; W[c] = Math.min(W[c], sea - b); continue; }
          const i0 = Math.max(0, i - 1), i1 = Math.min(nx - 1, i + 1), j0 = Math.max(0, j - 1), j1 = Math.min(ny - 1, j + 1);
          const gx = (R[j * nx + i1] + L[j * nx + i1] - R[j * nx + i0] - L[j * nx + i0]) / ((i1 - i0) * l), gy = (R[j1 * nx + i] + L[j1 * nx + i] - R[j0 * nx + i] - L[j0 * nx + i]) / ((j1 - j0) * l);
          const g2 = gx * gx + gy * gy, sn = Math.max(H.minSlope, Math.min(H.maxSlope, Math.sqrt(g2 / (1 + g2)))), sp = Math.hypot(U[c], V[c]);
          const C = H.pipeCapacity * sn * Math.min(sp * W[c], H.pipeQmax) * Math.max(0, 1 - W[c] / H.pipeDeep);   // carrying capacity follows the discharge (speed x depth): runnels that gather water cut deeper, so channels feed themselves
          if (C > Sd[c]) { const m = mask ? mask[c] : 1; if (m > 0 && !(lock && lock[c])) { let want = Math.min(H.pipeErode * (C - Sd[c]) * dt * m, 0.05);
              const fromL = Math.min(L[c], want); L[c] -= fromL; want -= fromL; const fr2 = want * (1 - 0.92 * hardAt(c)); R[c] -= fr2; Sd[c] += fromL + fr2; st.eroded += fromL + fr2; } }
          else { const d = H.pipeDeposit * (Sd[c] - C) * dt; if (lock && lock[c]) st.lostLock += d; else { L[c] += d; st.deposited += d; } Sd[c] -= d; }
          flow[c] += sp * W[c];
          W[c] *= 1 - H.pipeEvap * dt; }
        // the grid edge: water and sediment that reach it leave
        for (let i = 0; i < nx; i++) for (const j of [0, ny - 1]) { const c = j * nx + i; st.lostEdge += Sd[c]; Sd[c] = 0; W[c] = 0; }
        for (let j = 0; j < ny; j++) for (const i of [0, nx - 1]) { const c = j * nx + i; st.lostEdge += Sd[c]; Sd[c] = 0; W[c] = 0; }
      }
    }
    // valleys model (stream power, Braun & Willett 2013 implicit update): every pass, rain area gathers downhill split over all
    // lower neighbours (multiple-flow, so no 8-direction streaks); each cell cuts toward its steepest receiver at a rate
    // K x area^m x slope, softer beds faster. Rivers that gather more water cut deeper, so valleys branch and ridges sharpen.
    // Material cut goes down the valley; where the slope eases below fanSlope part of the load settles (fans).
    const SR = new Int32Array(N), SD = new Float32Array(N), SA = new Float64Array(N), SQ = new Float64Array(N), SO = new Uint32Array(N); let SOok = false; const WK8 = new Float64Array(8);
    function valleysRound(r) {
      const K = H.vK, m = H.vM, pw = 1.5;
      for (let it = 0; it < H.vIters; it++) {
        const Hs = new Float64Array(N); for (let c = 0; c < N; c++) Hs[c] = R[c] + L[c];
        // high to low, ties by index: a total order, so the result is unique. Heights move little between passes, so after
        // the first full sort an insertion sort from the last order is near O(N); it falls back to the full sort if not.
        let fresh = !SOok;
        if (!fresh) { let moves = 0; const cap = 64 * N;
          for (let q = 1; q < N && !fresh; q++) { const c = SO[q], hc = Hs[c]; let p = q - 1;
            while (p >= 0) { const d = SO[p], hd = Hs[d]; if (hd > hc || (hd === hc && d < c)) break; SO[p + 1] = d; p--; if (++moves > cap) { fresh = true; break; } }
            SO[p + 1] = c; } }
        if (fresh) { for (let c = 0; c < N; c++) SO[c] = c; SO.sort((a, b) => (Hs[b] - Hs[a]) || (a - b)); SOok = true; }
        SA.fill(cs * cs); SQ.fill(0);
        for (let q = 0; q < N; q++) {
          const c = SO[q], i = c % nx, j = (c - i) / nx, h = Hs[c]; SR[c] = c; SD[c] = 1;
          if (i === 0 || j === 0 || i === nx - 1 || j === ny - 1) continue;
          let sum = 0, best = 0;
          for (let k = 0; k < 8; k++) { const n2 = (j + D8[k][1]) * nx + i + D8[k][0], s2 = (h - Hs[n2]) / DL[k]; if (s2 > 0) { const wk = Math.pow(s2, pw); WK8[k] = wk; sum += wk; if (s2 > best) { best = s2; SR[c] = n2; SD[c] = DL[k]; } } else WK8[k] = 0; }
          if (sum > 0) for (let k = 0; k < 8; k++) if (WK8[k] > 0) SA[(j + D8[k][1]) * nx + i + D8[k][0]] += SA[c] * (WK8[k] / sum);
        }
        // implicit cut, receivers first (low to high)
        for (let q = N - 1; q >= 0; q--) { const c = SO[q], rc = SR[c]; if (rc === c) continue; const mk = mask ? mask[c] : 1; if (mk <= 0 || (lock && lock[c])) continue;
          const hc = R[c] + L[c], hr = R[rc] + L[rc]; if (hc <= hr || hc < sea) continue;
          const kk = K * mk * (L[c] > 0.3 ? 1.5 : 1 - 0.8 * hardAt(c)), f = kk * Math.pow(SA[c], m) / SD[c], hn = (hc + f * hr) / (1 + f), cut = hc - hn;
          const fromL = Math.min(L[c], cut); L[c] -= fromL; R[c] -= cut - fromL; st.eroded += cut; SQ[c] += cut;
          flow[c] += Math.sqrt(SA[c]); }
        // the load runs down the steepest path and settles where the ground flattens (fans at valley mouths)
        for (let q = 0; q < N; q++) { const c = SO[q], rc = SR[c], load = SQ[c]; if (load <= 0) continue;
          const s2 = rc === c ? 0 : (R[c] + L[c] - R[rc] - L[rc]) / SD[c];
          const keep = s2 < H.fanSlope ? load * H.fanDrop * (1 - s2 / H.fanSlope) : 0;
          if (keep > 0) { if (lock && lock[c]) st.lostLock += keep; else { L[c] += keep; st.deposited += keep; } }
          if (rc === c || R[c] + L[c] < sea) { st.lostSea += load - keep; continue; }
          SQ[rc] += load - keep; }
      }
    }
    function hydraulicRound(r) {
      const pRain = H.density * cs * cs, kf = 1 - Math.pow(1 - H.friction, cs / 2), ke = 1 - Math.pow(1 - H.evaporate, cs / 2), kd = 1 - Math.pow(1 - H.deposit, cs / 2), kr = 1 - Math.pow(1 - H.erode, cs / 2);
      const maxSteps = Math.ceil(H.maxPath / cs), P = 1000003 % N === 0 ? 999983 : 1000003, off = Math.floor(hash(r, seed, 801, 0) * N);
      for (let k = 0; k < N; k++) {
        const c0 = (k * P + off) % N, i0 = c0 % nx, j0 = (c0 - i0) / nx, wi = gi0 + i0, wj = gj0 + j0;
        if (hash(wi, wj, seed * 977 + r, 802) >= pRain) continue;
        if (R[c0] + L[c0] < sea) continue;   // rain falls on dry land only
        let px = i0 + hash(wi, wj, seed + r, 803) - 0.5, py = j0 + hash(wi, wj, seed + r, 804) - 0.5;
        px = Math.min(nx - 1.001, Math.max(0, px)); py = Math.min(ny - 1.001, Math.max(0, py));
        let dx = 0, dy = 0, v = 1, w = 1, s = 0; st.droplets++;
        for (let step = 0; step < maxSteps; step++) {
          sample(px, py); const h0 = sH;
          if (h0 < sea) { const keep = s * H.seaKeep; spreadAt(px, py, keep); st.lostSea += s - keep; s = 0; break; }   // reached the ice-age shore: some of the load settles as a delta, the rest goes on down to the deep
          dx = dx * H.inertia - sGx * (1 - H.inertia); dy = dy * H.inertia - sGy * (1 - H.inertia);
          let len = Math.hypot(dx, dy);
          if (len < 1e-9) { const a = 2 * Math.PI * hash(wi, wj, seed + r * 131 + step, 805); dx = Math.cos(a); dy = Math.sin(a); len = 1; }
          dx /= len; dy /= len;
          const qx = px + dx, qy = py + dy;
          if (qx < 0 || qy < 0 || qx > nx - 1.001 || qy > ny - 1.001) { st.lostEdge += s; s = 0; break; }
          flow[Math.round(py) * nx + Math.round(px)] += w;
          sample(qx, qy); const dh = sH - h0; st.steps++;
          const cap = Math.min(Math.max(-dh / cs, H.minSlope), H.maxSlope) * v * w * H.capacity / (cs * cs);   // a sheer face does not carry more than a steep slope: water falls off it
          if (dh > 0 || s > cap) {
            const amt = dh > 0 ? Math.min(dh, s) : (s - cap) * kd;
            depositAt(px, py, amt); s -= amt;
          } else {
            s += erodeAt(px, py, Math.min((cap - s) * kr, -dh));
          }
          v = Math.min(H.vmax, Math.sqrt(Math.max(0, v * v - Math.max(-H.maxSlope * cs, dh) * H.gravity)) * (1 - kf));
          w *= (1 - ke);
          px = qx; py = qy;
          if (w < 0.05) break;
        }
        if (s > 0) depositAt(px, py, s);
      }
    }

    const D8 = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]], DL = D8.map(d => Math.hypot(d[0], d[1]) * cs);
    const dL = new Float64Array(N), dR = new Float64Array(N), HD = new Float32Array(N).fill(0.5);
    function thermal(fail = true, rate = TH.rate) {
      const tL = Math.tan(TH.repose * Math.PI / 180), ts = Math.tan(TH.rockSoft * Math.PI / 180), th = Math.tan(TH.rockHard * Math.PI / 180);
      dL.fill(0); dR.fill(0); let moved = 0;
      if (ST.on) for (let c = 0; c < N; c++) HD[c] = hardAt(c);
      const ex = new Float64Array(8);
      for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
        const c = j * nx + i, hc = R[c] + L[c];
        // rock failure: steeper than this bed can stand -> the excess breaks off as scree on this cell
        const m = M(c);
        if (fail && m > 0) {
          const hd = HD[c], tr = ts + (th - ts) * hd; let dmax = 0;
          for (let k = 0; k < 8; k++) { const ii = i + D8[k][0], jj = j + D8[k][1]; if (ii < 0 || jj < 0 || ii >= nx || jj >= ny) continue; const d = R[c] - (R[jj * nx + ii] + L[jj * nx + ii]) - tr * DL[k]; if (d > dmax) dmax = d; }
          if (dmax > 0) { const f = 0.5 * TH.rate * dmax * m; dR[c] -= f; dL[c] += f; st.rockFail += f; }
        }
        // scree: slides to lower neighbours until it rests at the repose angle
        if (L[c] <= 0 || (lock && lock[c])) continue;
        let sum = 0, dmax = 0;
        for (let k = 0; k < 8; k++) { const ii = i + D8[k][0], jj = j + D8[k][1]; ex[k] = 0; if (ii < 0 || jj < 0 || ii >= nx || jj >= ny || (lock && lock[jj * nx + ii])) continue; const d = hc - hAt(jj * nx + ii) - tL * DL[k]; if (d > 0) { ex[k] = d; sum += d; if (d > dmax) dmax = d; } }
        if (sum <= 0) continue;
        const mv = Math.min(L[c], 0.5 * rate * dmax); if (mv > moved) moved = mv;
        dL[c] -= mv; for (let k = 0; k < 8; k++) if (ex[k] > 0) dL[(j + D8[k][1]) * nx + i + D8[k][0]] += mv * ex[k] / sum;
      }
      for (let c = 0; c < N; c++) { R[c] += dR[c]; L[c] = Math.max(0, L[c] + dL[c]); }
      return moved;
    }

    // soil creep: loose cover slowly diffuses downhill (wet sand and rubble shuffle, burrowers, swell). It also damps the
    // one-cell ripple the grid's simultaneous scree moves leave on aprons. Mass-conserving, only loose cover moves, locks hold.
    const OR4 = [[1, 0, 1], [0, 1, 1], [1, 1, 0.5], [-1, 1, 0.5]];
    function creep(n, k) {
      const out = new Float64Array(N);
      for (let it = 0; it < n; it++) {
        dL.fill(0); out.fill(0);
        for (let pass = 0; pass < 2; pass++) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
          const c = j * nx + i; if (lock && lock[c]) continue; const hc = hAt(c);
          for (const [di, dj, w] of OR4) { const ii = i + di, jj = j + dj; if (ii < 0 || jj >= ny || ii >= nx) continue; const n2 = jj * nx + ii; if (lock && lock[n2]) continue;
            const d = hc - hAt(n2), hi = d > 0 ? c : n2, lo = d > 0 ? n2 : c; let f = k * w * Math.abs(d); if (!(f > 0) || L[hi] <= 0) continue;
            if (pass === 0) { out[hi] += f; continue; }   // first pass: total each cell wants to give; second: scale to what it has
            if (out[hi] > L[hi]) f *= L[hi] / out[hi]; dL[hi] -= f; dL[lo] += f; }
        }
        for (let c = 0; c < N; c++) L[c] = Math.max(0, L[c] + dL[c]);
      }
    }

    // weathering: exposed rock dissolves (most of it) or crumbles to scree, soft beds fastest, steep faces faster, slowed under its own cover
    function weather() {
      const W = ST.weather / Math.max(1, o.rounds / 40);
      for (let c = 0; c < N; c++) HD[c] = hardAt(c);
      for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) {
        const c = j * nx + i, m = M(c); if (m <= 0) continue; const hc = R[c] + L[c]; if (hc < sea) continue;
        const gx = (hAt(c + 1) - hAt(c - 1)) / (2 * cs), gy = (hAt(c + nx) - hAt(c - nx)) / (2 * cs), s2 = gx * gx + gy * gy, sn = Math.sqrt(s2 / (1 + s2));
        const sf = 1 - HD[c], r = W * m * sf * sf * Math.exp(-L[c] / ST.soil) * (0.1 + sn);
        R[c] -= r; L[c] += r * (1 - ST.dissolve); st.weathered += r; st.dissolved += r * ST.dissolve;   // limestone weathers mostly by dissolving: that share leaves in the water
      }
    }

    // old shorelines: while the sea stood at each level, waves planed the slope back into a bench (tread sloping a few degrees
    // seaward) and left a cliff behind it; its edge wanders with a world-keyed noise. Deepest first: the rising sea after the last lowstand paused at each level in turn.
    const notches = [];   // [x, y, z of the old sea, cliff height above] for the caves thread (a height grid cannot overhang)
    function terraces() {
      const T = o.terraces, D = new Float32Array(N), BIG = 1e9, d1 = cs, d2 = cs * Math.SQRT2, tg = Math.tan(T.tread * Math.PI / 180);
      const lv = T.levels.slice().sort((a, b) => a[0] - b[0]);
      for (let q = 0; q < lv.length; q++) {
        const zs = lv[q][0], wm = lv[q][1] * T.widthScale; if (!(wm > 0)) continue;
        for (let c = 0; c < N; c++) D[c] = R[c] + L[c] <= zs ? 0 : BIG;
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (D[c] === 0) continue; let v = D[c];   // chamfer distance to the old sea, two passes
          if (i > 0) v = Math.min(v, D[c - 1] + d1); if (j > 0) { v = Math.min(v, D[c - nx] + d1); if (i > 0) v = Math.min(v, D[c - nx - 1] + d2); if (i < nx - 1) v = Math.min(v, D[c - nx + 1] + d2); } D[c] = v; }
        for (let j = ny - 1; j >= 0; j--) for (let i = nx - 1; i >= 0; i--) { const c = j * nx + i; if (D[c] === 0) continue; let v = D[c];
          if (i < nx - 1) v = Math.min(v, D[c + 1] + d1); if (j < ny - 1) { v = Math.min(v, D[c + nx] + d1); if (i < nx - 1) v = Math.min(v, D[c + nx + 1] + d2); if (i > 0) v = Math.min(v, D[c + nx - 1] + d2); } D[c] = v; }
        for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
          const c = j * nx + i, d = D[c]; if (d === 0 || d >= BIG) continue; const m = M(c); if (m <= 0 || (lock && lock[c])) continue;
          const x = g.x0 + (i + 0.5) * cs, y = g.y0 + (j + 0.5) * cs, u = 0.5 + 0.5 * fbm(x, y, T.varyScale, seed + 900 + q * 7, 3);
          const w = wm * Math.max(0.15, 1 - T.vary + 2 * T.vary * u); if (d > w + cs) continue;
          const target = zs + tg * d, h = R[c] + L[c], cut = h - target; if (cut <= 0 || cut > T.maxCliff) continue;
          const f = m * Math.min(1, (w + cs - d) / cs);   // soft back edge one cell wide
          const take = cut * f, fromL = Math.min(L[c], take); L[c] -= fromL; R[c] -= take - fromL;
          L[c] += take * T.rubble; st.terraced += take; st.dissolved += take * (1 - T.rubble);   // most of what the waves took went out to sea
          if (d > w - cs && cut > 1.5 && hash(i + gi0, j + gj0, seed + q, 910) < 0.5) notches.push([+x.toFixed(1), +y.toFixed(1), zs, +cut.toFixed(1)]);   // cliff foot at the back of the bench: where the old sea cut its notch
        }
      }
    }
    // bedrock roughness: the old limestone surface is never smooth (karren, joint blocks); a world-keyed ridged texture, 
    // outer slope only, gives the rain and weathering something to find
    if (ST.on && ST.rough > 0) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, m = M(c); if (m <= 0 || (lock && lock[c])) continue;
      const x = g.x0 + (i + 0.5) * cs, y = g.y0 + (j + 0.5) * cs, rd = 1 - Math.abs(fbm(x, y, ST.roughScale, seed + 730, 4)), dr = m * ST.rough * (rd * rd - 0.5); R[c] += dr; st.textured += dr; }   // near zero-mean, not exactly: counted so volume checks close
    function sweepWaves(k) { if (!EX || !(k > 0)) return; for (let c = 0; c < N; c++) if (L[c] > 0 && EX[c] > 0 && !(lock && lock[c])) { const wb = Math.min(1, Math.max(0, (R[c] + L[c] + 50) / 30)), f = L[c] * k * EX[c] * wb * (mask ? mask[c] : 1); L[c] -= f; st.flushed += f; } }   // swell reaches the bed down to ~50 m (full above 20 m)
    for (let r = 0; r < rounds; r++) {
      if (H.on) { const f0 = Float32Array.from(flow); if (H.model === "drops") hydraulicRound(r); else if (H.model === "pipe") pipeRound(r); else if (H.model === "valleys") valleysRound(r); else flowRound(r);
        // runoff keeps its channels clear: where many drops ran this round, loose scree is carried on down (chutes stay open)
        if (H.scour > 0) { const k = H.scour / (H.density * cs * cs * 400); for (let c = 0; c < N; c++) { const q = flow[c] - f0[c]; if (q > 0 && L[c] > 0 && !(lock && lock[c])) { const f = L[c] * Math.min(0.6, k * q); L[c] -= f; st.scoured += f; } } } }
      if (ST.on) weather();
      if (TH.on) for (let k = 0; k < TH.iters; k++) thermal();
      sweepWaves(sweep);
      if (flush) for (let c = 0; c < N; c++) if (flush[c] > 0 && L[c] > 0) { const f = L[c] * flush[c] * 0.5; L[c] -= f; st.flushed += f; }   // canyon floors are conduits: loose fill is carried on down to the deep
    }
    if (o.terraces.on) terraces();   // the sea came back up after the lowstand, pausing at each level: terraces are cut last, into the eroded slope
    if (TH.on) for (let k = 0; k < 8; k++) thermal();   // the fresh terrace cliffs break back to what their beds can stand
    if (TH.on) { thermal(); for (let k = 0; k < 120; k++) if (thermal(false, 1) < 0.002) break; }   // let the last scree settle (no new break-off) until it moves < 2 mm
    if (EX && sweep > 0) { sweepWaves(1 - Math.pow(1 - sweep, 10)); if (TH.on) for (let k = 0; k < 40; k++) if (thermal(false, 1) < 0.002) break; }   // the Holocene swell sweeps the windward flank and its terraces clean
    if (o.flushLast) { const FL = o.flushLast; for (let c = 0; c < N; c++) { const k = typeof FL === "number" ? (flush ? flush[c] * FL : 0) : FL[c]; if (k > 0 && L[c] > 0 && !(lock && lock[c])) { const f = L[c] * Math.min(1, k); L[c] -= f; st.flushed += f; } } }   // today's currents: swept floors stay swept
    // crisp rock: weathered limestone breaks along joints and bed planes, so its edges stay sharp, while every grid process
    // here (brush-wide droplets, 8-way failure, settle) rounds them. An unsharp mask on bare rock only (zero-mean, so it moves
    // no net volume) restores the sharp edges and inside corners at the scale the grid rounded them. Loose cover is untouched.
    if (ST.on && ST.sharp > 0) {
      const r = Math.max(1, Math.round(ST.sharpR / cs)), Bx = new Float32Array(N), By = new Float32Array(N);
      for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { let a = 0, k = 0; for (let d = -r; d <= r; d++) { const ii = i + d; if (ii < 0 || ii >= nx) continue; a += R[j * nx + ii]; k++; } Bx[j * nx + i] = a / k; }
      for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { let a = 0, k = 0; for (let d = -r; d <= r; d++) { const jj = j + d; if (jj < 0 || jj >= ny) continue; a += Bx[jj * nx + i]; k++; } By[j * nx + i] = a / k; }
      for (let c = 0; c < N; c++) { const m = M(c); if (m <= 0 || (lock && lock[c])) continue; const bare = Math.max(0, 1 - L[c] / 0.3); if (bare <= 0) continue;
        let d = Math.max(-1.5, Math.min(1.5, ST.sharp * (R[c] - By[c]))) * m * bare; if (d > 0) d = Math.min(d, Math.max(0, g.h[c] - R[c]));   // an edge is only given back rock the grid rounded off, never built above the old ground
        R[c] += d; if (d < 0) { st.weathered -= d; st.dissolved -= d; } else st.restored += d; }
      if (TH.on) for (let k = 0; k < 30; k++) if (thermal(false, 1) < 0.002) break;
    }
    if (TH.on && TH.creep > 0) creep(TH.creep, TH.creepK * Math.min(1, 0.5 / cs));   // creep is slow in metres: the per-cell rate shrinks on coarser grids, where the gullies are only a few cells wide
    if (TH.on && TH.settle > 0) for (let k = 0; k < TH.settle; k++) if (thermal(false, 0.5) < 0.002) break;   // last of all: long scree slopes on coarse grids get more, gentler settling (rate 1 can trade scree back and forth between cells); 0 = off (atoll bake)

    const h = new Float32Array(N), hard = new Float32Array(N); let fmax = 0;
    for (let c = 0; c < N; c++) { h[c] = R[c] + L[c]; hard[c] = L[c] > 0.3 ? 0 : hardAt(c); if (flow[c] > fmax) fmax = flow[c]; }
    if (fmax > 0) for (let c = 0; c < N; c++) flow[c] = Math.log1p(flow[c]) / Math.log1p(fmax);
    st.ms = (typeof performance !== "undefined" ? performance : Date).now() - t0; st.rounds = rounds;
    return { h, loose: L, rock: R, flow, hard, notches, stats: st, version: VERSION };
  }

  return { VERSION, DEF, run, fromWorldGen, outerSlopeMask, window, makeStrata, hash, fbm };
})();
if (typeof module !== "undefined") module.exports = Erosion;
