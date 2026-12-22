// Tower islets, GROWN (Gary: grown not placed; terrain thread owns rec.islets since 16:28Z 8 Nov).
// rec.islets.cause: the rift fault lifted its north block of old reef limestone; rain dissolved the joints into gorges until
// only the hardest, least-jointed cores stood as towers; spray fluted their sides; the waves cut a notch at the waterline, so
// each tower stands on a narrow neck like a mushroom. A height grid cannot overhang, so this works on a 3-D rock field
// (voxels, 0.5 m) and meshes it with surface nets: one closed rock surface above the ground, skirt buried 1.5 m.
// Islets.grow(rec, gz, opts) -> { towers:[...measures], mesh:{pos, nor, col, idx}, field, stats }
//   gz(x, y): ground height (eroded ground: gen.js + ErosionBake.dz), island metres, z up, sea level 0.
const Islets = (() => {
  const fmix = h => { h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b); h ^= h >>> 13; h = Math.imul(h, 0xc2b2ae35); return (h ^ (h >>> 16)) >>> 0; };
  const hash3 = (i, j, k, s) => fmix(Math.imul(i, 73856093) ^ Math.imul(j, 19349663) ^ Math.imul(k, 83492791) ^ Math.imul(s, 2654435761)) / 4294967296;
  function vn3(x, y, z, s) { const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), u = x - i, v = y - j, w = z - k, U = u * u * (3 - 2 * u), V = v * v * (3 - 2 * v), Wt = w * w * (3 - 2 * w);
    const L = (a, b, t) => a + (b - a) * t, h = (a, b, c) => hash3(i + a, j + b, k + c, s);
    return L(L(L(h(0,0,0), h(1,0,0), U), L(h(0,1,0), h(1,1,0), U), V), L(L(h(0,0,1), h(1,0,1), U), L(h(0,1,1), h(1,1,1), U), V), Wt) * 2 - 1; }
  const fbm3 = (x, y, z, sc, s, o) => { let v = 0, a = 1, t = 0, f = 1 / sc; for (let q = 0; q < o; q++) { v += a * vn3(x * f, y * f, z * f, s + 17 * q); t += a; a *= 0.5; f *= 2; } return v / t; };
  const sm = t => { t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); };
  const DEF = { cell: 0.5, margin: 16, steps: 50, rate: 0.05, alcoves: 0, clefts: 0, notchZ: 0.5, notchW: 0.9, notch: 13, cap: 0.25, spray: 1.6, under: 0.12, joints: 1.6, jointSp: 9, core: 0.88,
    beds: 0.6, bedT: 2.6, flutes: 1.3, seed: 7,
    // v2 (Rock thread): wall detail gated above the notch zone; the notch dose is never multiplied by it (Erosion's lesson:
    // alcoves x notch cut the necks through). flat: 0 = v1 (loss by openness, rounds every corner), 1 = steady retreat of every
    // exposed face, so weak rock shows as relief instead of being smoothed away. wallBeds: soft beds recess on walls (ledges).
    flat: 0, wallBeds: 0, gateLo: 1.6, gateHi: 2.5, cleftW: 0.6, cleftPlan: 0, coreR: 1.12, fall: 0, fluteZ: 0.06, notchCore: 0.88, topJag: 0, grikes: 0, peakPin: 0, peakLift: 0.6, jagScale: 3.2, closeBase: 0, manifold: 0, faceNormals: 0, style: 0, crown: 1.4, lean: 0.09, styleSmoothMax: 2, skew: 0, baseCore: 0.02, baseDepth: 1.5, wetZ: -1, talus: 0, talusAngle: 34 };   // talus: share of the fallen rock that stays as an apron at the foot (34 deg scree)   // topJag: sharp pinnacles (spitzkarren) between joint grikes; grikes: rain drains the joints on the tops   // cleftPlan: rain drains the fine joints first, cutting vertical clefts between buttresses
  function grow(rec, gz, o) {
    o = Object.assign({}, DEF, o || {}); const T = (rec.islets && rec.islets.towers) || []; const cs = o.cell;
    // ART DIRECTION dial (Gary 18:33Z 8 Nov: "a touch of exaggeration/stylization"). style 0 = the realistic grow, 1 = stylised:
    // bold primary forms over fine noise (fewer, wider clefts, chunkier pinnacles, softer surfaces), a deeper mushroom notch,
    // top-heavy crowns, a slight lean away from the group, warmer and more saturated colour, lusher scrub. Same processes,
    // pushed levers; the record still pins heights.
    const sty = Math.max(0, Math.min(2, o.style || 0));   // up to 2 (Gary 18:54Z 'Push it')
    if (sty > 0) { o.peakLift -= 0.4 * sty; o.notch *= 1 + 0.25 * sty; o.coreR *= 1 + 0.2 * sty; o.topJag *= 1 + 0.35 * sty; o.flutes *= Math.max(0.15, 1 - 0.55 * sty); o.alcoves *= Math.max(0.2, 1 - 0.4 * sty); o.cleftW *= 1 + 0.5 * sty; o.cleftPlan *= 1 + 0.25 * sty; o.jagScale *= 1 + 0.6 * sty; o.wallBeds *= 1 + 0.35 * sty; }
    let xa = 1e9, xb = -1e9, ya = 1e9, yb = -1e9, zt = 0, zg = 0;
    for (const [x, y, h, r] of T) { xa = Math.min(xa, x - r * 2.2); xb = Math.max(xb, x + r * 2.2); ya = Math.min(ya, y - r * 2.2); yb = Math.max(yb, y + r * 2.2); zt = Math.max(zt, h); }
    xa -= o.margin; xb += o.margin; ya -= o.margin; yb += o.margin;
    // start-from-body hook (Rock 21 Nov, lagoon bommie b0): o.body = {xa, ya, nx, ny, z0, nz, R (Float32Array nx*ny*nz, 0..1), hard?}: the
    // rock starts as a given voxelised body instead of the lifted block; the same processes erode it. No towers (T empty).
    const B = o.body || null; if (B) { xa = B.xa; ya = B.ya; xb = xa + B.nx * cs; yb = ya + B.ny * cs; }
    const nx = B ? B.nx : Math.ceil((xb - xa) / cs), ny = B ? B.ny : Math.ceil((yb - ya) / cs), G = new Float32Array(nx * ny);
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const g = gz(xa + (i + 0.5) * cs, ya + (j + 0.5) * cs); G[j * nx + i] = g; zg = Math.min(zg, g); }
    let gT0 = 0; for (const [tx, ty] of T) gT0 = Math.min(gT0, gz(tx, ty)); let gCore = gT0; if (o.closeBase) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) for (const [tx, ty, h, r] of T) if (Math.hypot(xa + (i + 0.5) * cs - tx, ya + (j + 0.5) * cs - ty) < r * 2) gCore = Math.min(gCore, G[j * nx + i]);
    // closeBase: the grid reaches 3 m under the deepest ground under any tower, so the closed base never hangs in the water
    const z0 = B ? B.z0 : o.closeBase ? Math.floor(gCore - 3.5) : Math.floor(Math.max(zg, gT0 - 6) - 2), nz = B ? B.nz : Math.ceil((zt + 3 - z0) / cs), NXY = nx * ny, N = NXY * nz;
    const jointAt = (x, y) => { let jw = 0; for (const [az, sp, s] of [[25, o.jointSp, 1], [103, o.jointSp * 1.6, 2]]) { const a = (az + 10 * fbm3(x, y, 0, 50, o.seed + s, 2)) * Math.PI / 180, wx = x + 3 * fbm3(x, y, 0, 25, o.seed + 5 + s, 2), wy = y + 3 * fbm3(x, y, 0, 25, o.seed + 7 + s, 2);
      const u = (wx * Math.cos(a) + wy * Math.sin(a)) / sp, f = u - Math.floor(u), d = Math.min(f, 1 - f) * sp; jw = Math.max(jw, Math.max(0, 1 - d / 1.4)); } return jw; };
    const X = i => xa + (i + 0.5) * cs, Y = j => ya + (j + 0.5) * cs, Z = k => z0 + (k + 0.5) * cs;
    // 1. the lifted block: the fault raised the north block; its top is highest where the towers now stand (their cores are the
    //    remnants of it), falling to the reef flat away from them. Rock below the ground is the reef itself and never dissolves here.
    // Rain lowers the block column by column: joints drain it (fast), the hard, unjointed cores barely (slow). Each core's
    // hardness is what leaves its tower standing at the record's height (the record pins the design; rain does the shaping).
    // fine clefts: the same two joint sets at 3-5 m spacing cut vertical grooves into the tower walls (corridor karst in miniature)
    const cl = new Float32Array(NXY); for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const x = X(i), y = Y(j); let w = 0;
      for (const [az, sp, s2] of [[25, 3.4, 51], [103, 4.6, 52]]) { const a = (az + 14 * fbm3(x, y, 0, 12, o.seed + s2, 2)) * Math.PI / 180, u = (x * Math.cos(a) + y * Math.sin(a) + 1.2 * fbm3(x, y, 0, 6, o.seed + s2 + 5, 2)) / sp, f = u - Math.floor(u), d = Math.min(f, 1 - f) * sp;
        const live = hash3(Math.floor(u), s2, 0, o.seed) < 0.55 ? 1 : 0; w = Math.max(w, live * Math.max(0, 1 - d / o.cleftW)); } cl[j * nx + i] = w; }
    const top0 = zt + 3, own = new Int16Array(NXY), core = new Float32Array(NXY), top = new Float32Array(NXY), jw2 = new Float32Array(NXY);
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const x = X(i), y = Y(j), c = j * nx + i; jw2[c] = jointAt(x, y);
      let keep = 0, cc = 0, ow = -1, ti = -1;
      for (const [tx, ty, h, r, sd] of T) { ti++; const ang = Math.atan2(y - ty, x - tx), lob = 1 + 0.28 * fbm3(Math.cos(ang) * 2 + sd * 5, Math.sin(ang) * 2, sd, 1, o.seed + 11, 3) + 0.14 * fbm3(Math.cos(ang) * 7, Math.sin(ang) * 7, sd, 1, o.seed + 12, 2);
        const d = Math.hypot(x - tx, y - ty) / (r * o.coreR * (1 + 0.06 * sty * Math.max(0, 6 - r)) * lob * (1 - o.cleftPlan * cl[j * nx + i])), w = Math.exp(-Math.pow(d, 8)), gT = gz(tx, ty), hard = 1 - (top0 - h) / (top0 - gT);
        if (w > cc) { cc = w; ow = ti; } keep = Math.max(keep, w * hard); }
      own[c] = ow;
      core[c] = cc; const lower = (top0 - G[c]) * (1 - keep) * (1 + 0.15 * jw2[c] * (1 - cc));
      top[c] = Math.max(G[c] - 0.5, top0 - lower + cc * (1.6 * fbm3(x, y, 0, 5, o.seed + 3, 2) + 1.2 * Math.max(0, fbm3(x, y, 0, 1.8, o.seed + 4, 2)) + o.topJag * (ow >= 0 ? Math.max(0.45 + 0.25 * sty, Math.min(1.2, T[ow][3] / 8)) : 1) * (Math.pow(1 - Math.abs(fbm3(x, y, 0, sty > 0 && ow >= 0 ? Math.min(o.jagScale, 0.9 * T[ow][3]) : o.jagScale, o.seed + 45, 3)), 3) * 2.2 - 0.6 - 1.4 * cl[c]))); }   // pinnacled tops (spitzkarren)
    // v2 peak pin: the record height is each tower's highest summit, so the pinnacled crown is shifted until its highest
    // point (inside the core) sits peakLift above the record; erosion of the tops then takes it down to the record
    if (o.peakPin) { const mx = T.map(() => -1e9); for (let c = 0; c < NXY; c++) { const t = own[c]; if (t < 0 || core[c] <= 0.6) continue; const i = c % nx, j = (c - i) / nx; if (Math.hypot(X(i) - T[t][0], Y(j) - T[t][1]) > 0.8 * T[t][3]) continue; mx[t] = Math.max(mx[t], top[c] - T[t][2]); }   /* only the tower's own crown, never a neighbour's flank inside its footprint */
      for (let c = 0; c < NXY; c++) if (own[c] >= 0 && top[c] > G[c] - 0.5) top[c] = Math.max(G[c] - 0.5, top[c] - core[c] * (mx[own[c]] - o.peakLift)); }
    const R = new Float32Array(N);   // rock amount 0..1 per voxel
    if (B) R.set(B.R); else
    for (let k = 0; k < nz; k++) { const z = Z(k); for (let c = 0; c < NXY; c++) R[k * NXY + c] = Math.max(0, Math.min(1, top[c] - z + 0.5)); }
    // 2. what makes rock dissolve faster: joints (two wandering sets, wide-spaced at tower scale), soft beds, low core hardness,
    //    and where it sits: the waterline notch (bioerosion + wave), the spray zone, slow under water. Karren flutes run down the walls.
    // v2 wall beds: dipping (1.5 deg to az 40, as Erosion's strata), warped, beds of uneven thickness and uneven softness
    const dipX = Math.tan(1.5 * Math.PI / 180) * Math.sin(40 * Math.PI / 180), dipY = Math.tan(1.5 * Math.PI / 180) * Math.cos(40 * Math.PI / 180);
    const bedAmt = (x, y, z) => { const zb = z + dipX * x + dipY * y + 0.6 * fbm3(x, y, 0, 25, o.seed + 9, 2), u = zb / o.bedT + 0.45 * vn3(zb / (o.bedT * 2.7), 0.5, 0.5, o.seed + 43), kb = Math.floor(u), f = u - kb;
      const h = hash3(kb, 1, 0, o.seed + 41), soft = h < 0.45 ? 0.35 + 0.65 * (h / 0.45) : -0.35 * (h - 0.45) / 0.55;
      return soft * sm(Math.min(f, 1 - f) / 0.12) * (1 + 0.4 * fbm3(x, y, z, 6, o.seed + 44, 2)); };
    const Wk = new Float32Array(N), bedOf = z => { const kb = Math.floor(z / o.bedT); return hash3(kb, 0, 0, o.seed + 41) < 0.5 ? 1 : 0; };

    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const x = X(i), y = Y(j), c = j * nx + i; const jw = jw2[c];
      for (let k = 0; k < nz; k++) { const z = Z(k), q = k * NXY + c;
        const ex = z < o.wetZ ? o.under : 1 + (o.spray - 1) * sm((3.5 - z) / 2.5) * sm((z + 0.5) / 0.6) + o.notch * Math.exp(-Math.pow((z - o.notchZ) / o.notchW, 2)) * sm((z + 1.2) / 0.6);
        const soft = 1 + o.beds * (bedOf(z + 0.4 * fbm3(x, y, 0, 30, o.seed + 9, 2)) ? 0.6 : -0.3), fl = Math.max(0.2, 1 + o.flutes * (0.9 * fbm3(x * 1.1, y * 1.1, z * o.fluteZ, 1.0, o.seed + 13, 2) + 0.4 * fbm3(x, y, z, 2.5, o.seed + 14, 2)));
        const base = soft * fl * (1 + o.joints * jw) * (1 - o.core * core[c]);
        if (z < o.wetZ) { Wk[q] = Math.max(0.05, ex * base); continue; }
        const nt = o.notch * Math.exp(-Math.pow((z - o.notchZ) / o.notchW, 2)) * sm((z + 1.2) / 0.6), exW = ex - nt;
        // wall detail lives only above the notch zone: alcoves (patchy rock quality), joint clefts (buttresses between them),
        // soft beds recessed into ledges with hard-bed lips
        const g = sm((z - o.notchZ - o.gateLo) / o.gateHi), isSoft = bedAmt(x, y, z);
        const detail = 1 + g * (o.alcoves * fbm3(x, y, z * 0.7, 3.5, o.seed + 31, 3) + o.clefts * cl[c] * core[c] + o.wallBeds * isSoft);
        const hT = own[c] >= 0 ? T[own[c]][2] : 20, taper = 1 + sty * o.crown * (0.15 - 0.75 * sm((z - 0.55 * hT) / (0.35 * hT)));   // stylised: lower walls go faster, crowns slower (top-heavy)
        Wk[q] = Math.max(0.05, exW * taper * Math.max(0.15, base * detail + (g * o.clefts * cl[c] * core[c] * 0)) + nt * (sty > 0 && own[c] >= 0 ? Math.max(1, 1 + 0.12 * sty * (T[own[c]][3] - 6)) : 1) * soft * fl * (1 + o.joints * jw) * (1 - o.notchCore * core[c])); } }   /* stylised: wide towers get a deeper notch, so every neck reads */   // notch dose fixed: never scaled by wall-detail or core changes
    if (B && B.hard) for (let q = 0; q < N; q++) Wk[q] *= B.hard[q];   // body hook: per-voxel hardness (e.g. a sound arch beam)
    // 3. time: every exposed voxel loses rock in proportion to how open it is to the water and air around it (corners and
    //    edges go first, hollows last) and to its weakness. Nothing below the ground surface goes.
    const NB = [1, -1, nx, -nx, NXY, -NXY], open = new Float32Array(N);
    const fall = F => { const seen = new Uint8Array(N), st = []; let n = 0; for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY; if (F[q] >= 0.5 && Z(k) < G[c] - 0.5) { seen[q] = 1; st.push(q); } }
      while (st.length) { const q = st.pop(); for (let e = 0; e < 6; e++) { const p = q + NB[e]; if (p >= 0 && p < N && !seen[p] && F[p] >= 0.5) { seen[p] = 1; st.push(p); } } }
      for (let q = 0; q < N; q++) if (F[q] >= 0.5 && !seen[q]) { F[q] = 0.49; n++; } return n; };
    // 3a'. thin rock breaks (o.minThick cells, default off): real stone cannot wear down to a lace of 1-2 cell strands; a neck
    //      thinner than the limit snaps and drops. Opening by a 6-neighbour ball of radius minThick finds the rock that is too
    //      thin; it goes (above the ground only), then the rockfall pass drops anything it cut loose.
    const breakThin = F => { const r = o.minThick, A = new Uint8Array(N); for (let q = 0; q < N; q++) A[q] = F[q] >= 0.5 ? 1 : 0; let E = A;
      for (let it = 0; it < r; it++) { const E2 = new Uint8Array(N); for (let k = 1; k < nz - 1; k++) for (let c = 0; c < NXY; c++) { const q = k * NXY + c; if (!E[q]) continue; const i = c % nx, j = (c - i) / nx; if (i < 1 || j < 1 || i >= nx - 1 || j >= ny - 1) continue; let ok = 1; for (let e = 0; e < 6; e++) if (!E[q + NB[e]]) { ok = 0; break; } E2[q] = ok; } E = E2; }
      for (let it = 0; it < r; it++) { const D = E.slice(); for (let q = 0; q < N; q++) if (E[q]) for (let e = 0; e < 6; e++) { const p = q + NB[e]; if (p >= 0 && p < N) D[p] = 1; } E = D; }
      let n = 0; for (let q = 0; q < N; q++) { if (!A[q] || E[q]) continue; const k = (q / NXY) | 0, c = q - k * NXY; if (Z(k) < G[c] - 0.25) continue; F[q] = Math.min(F[q], 0.45); n++; }
      if (n && o.fall) fall(F); return n; };
    for (let st = 0; st < o.steps; st++) {
      for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) { const q = k * NXY + j * nx + i; if (R[q] <= 0) { open[q] = 0; continue; }
        let a = 0; for (let e = 0; e < 6; e++) a += 1 - R[q + NB[e]]; open[q] = a / 6; }
      for (let k = 1; k < nz - 1; k++) { const z = Z(k); for (let c = 0; c < NXY; c++) { const q = k * NXY + c; if (open[q] <= 0 || z < G[c] - 0.25) continue; const isTop = R[q + NXY] < 0.5 && R[q - NXY] >= 0.5 && z > 1.5, capF = isTop ? (o.cap + o.grikes * cl[q % NXY]) : 1; const fg = o.flat * sm((z - o.notchZ - o.gateLo) / o.gateHi), op = fg > 0 ? open[q] * (1 - fg) + Math.min(1, open[q] * 3) * fg : open[q]; R[q] = Math.max(0, R[q] - o.rate * op * Wk[q] * capF); } }   // tops: soil and scrub roots shield the rock
      if (o.minThick && ((st + 1) % (o.breakEvery || 4) === 0 || st === o.steps - 1)) breakThin(R);
    }
    // 3b. rockfall: any rock no longer joined to the buried base (an undercut lip, a cut-off pinnacle) falls (the Debris maker
    //     owns fallen blocks; here they are only counted). Run again after smoothing.
    let fallen = 0; const tal = new Uint8Array(NXY);
    if (o.fall && o.talus) {   // v5: rockfall builds the talus. Count what falls per tower, pile it as a blocky apron round the foot
      const fq = new Uint8Array(N); { const seen = new Uint8Array(N), st = []; for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY; if (R[q] >= 0.5 && Z(k) < G[c] - 0.5) { seen[q] = 1; st.push(q); } }
        while (st.length) { const q = st.pop(); for (let e = 0; e < 6; e++) { const p = q + NB[e]; if (p >= 0 && p < N && !seen[p] && R[p] >= 0.5) { seen[p] = 1; st.push(p); } } }
        for (let q = 0; q < N; q++) if (R[q] >= 0.5 && !seen[q]) fq[q] = 1; }
      const vol = T.map(() => 0); for (let q = 0; q < N; q++) if (fq[q]) { const c = q % NXY; if (own[c] >= 0) vol[own[c]] += cs * cs * cs; }
      fallen = fall(R);
      const tanA = Math.tan(o.talusAngle * Math.PI / 180);
      T.forEach(([tx, ty, h, r], t) => { const V = vol[t] * o.talus, rb = r * 0.95; if (V <= 0) return;
        let w = 1; for (let it = 0; it < 40; it++) { const hm = w * tanA, v = Math.PI * hm * w * (rb + w / 3); w *= Math.pow(V / Math.max(1e-3, v), 0.3); }   // ring cone: solve width for the fallen volume
        const hm = w * tanA, i0 = Math.max(1, Math.floor((tx - rb - w - xa) / cs)), i1 = Math.min(nx - 2, Math.ceil((tx + rb + w - xa) / cs)), j0 = Math.max(1, Math.floor((ty - rb - w - ya) / cs)), j1 = Math.min(ny - 2, Math.ceil((ty + rb + w - ya) / cs));
        for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const x = X(i), y = Y(j), c = j * nx + i, d = Math.hypot(x - tx, y - ty); if (d > rb + w) continue;
          const blk = 0.55 * Math.max(0, fbm3(x, y, 0, 1.6, o.seed + 71, 2)) + 0.35 * fbm3(x, y, 0, 4, o.seed + 72, 2), ht = Math.min(o.notchZ - 1.6, G[c] + hm * Math.min(1, (rb + w - d) / w) * (1 + blk));
          if (ht <= G[c]) continue; tal[c] = 1; for (let k = 0; k < nz; k++) { const z = Z(k); if (z > ht + 0.5) break; const q = k * NXY + c; R[q] = Math.max(R[q], Math.min(1, ht - z + 0.5) * (0.8 + 0.4 * Math.max(0, fbm3(x, y, z, 1.1, o.seed + 73, 2)) + 0.2)); } } });
    } else fallen = o.fall ? fall(R) : 0;
    // 4. one light smoothing of the field (the voxel staircase), then surface nets
    const S = new Float32Array(N); for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY, i = c % nx, j = (c - i) / nx; if (i < 1 || j < 1 || k < 1 || i >= nx - 1 || j >= ny - 1 || k >= nz - 1) { S[q] = R[q]; continue; }
      let s = 4 * R[q]; for (let e = 0; e < 6; e++) s += R[q + NB[e]]; S[q] = s / 10; }
    for (let pass = 0; pass < Math.min(o.styleSmoothMax, Math.round(2 * sty)); pass++) { const T2 = S.slice(); for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY, i = c % nx, j = (c - i) / nx; if (i < 1 || j < 1 || k < 1 || i >= nx - 1 || j >= ny - 1 || k >= nz - 1) continue;
      if (own[c] >= 0 && Z(k) > T[own[c]][2] - 5) continue; /* crowns stay crisp over soft walls */ let s2 = 4 * T2[q]; for (let e = 0; e < 6; e++) s2 += T2[q + NB[e]]; S[q] = s2 / 10; } }   // stylised: softer, rounder surfaces on the same bold forms
    // mesh only the towers: the ground around them is the terrain's (no second ground plate); rock deeper than 1.5 m under
    // the ground is closed off as a buried base
    for (let k = 0; k < nz; k++) { const z = Z(k); for (let c = 0; c < NXY; c++) if ((core[c] < o.baseCore && !tal[c]) || z < G[c] - o.baseDepth) S[k * NXY + c] = 0; }
    if (o.closeBase) for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY, i = c % nx, j = (c - i) / nx; if (k < 2 || i < 2 || j < 2 || i >= nx - 2 || j >= ny - 2 || k >= nz - 2) S[q] = 0; }   // v2: grid faces never hold rock, so the surface closes on itself
    if (o.fall) fallen += fall(S);
    if (o.postField) { o.postField(S, { nx, ny, nz, NXY, cs, xa, ya, z0, G }); if (o.fall) fallen += fall(S); }   // body hook: a caller's field pass after erosion (e.g. culling stray pieces)
    // v2 manifold pass: surface nets makes a non-manifold edge wherever rock touches rock only along a diagonal (a 2x2
    // checkerboard in any plane, or two opposite corners of a 2x2x2 cube). Fill the gap cells so every touch is a face touch.
    let filled = 0;
    if (o.manifold) for (let pass = 0; pass < 8; pass++) { let n = 0; const on = q => S[q] >= 0.5, put = q => { if (!on(q)) { S[q] = 0.52; n++; } };
      for (let k = 1; k < nz - 2; k++) for (let j = 1; j < ny - 2; j++) for (let i = 1; i < nx - 2; i++) { const q = k * NXY + j * nx + i;
        for (const [a, b] of [[1, nx], [1, NXY], [nx, NXY]]) { const p0 = on(q), p1 = on(q + a), p2 = on(q + b), p3 = on(q + a + b);
          if (p0 === p3 && p1 === p2 && p0 !== p1) { if (p0) { put(q + a); put(q + b); } else { put(q); put(q + a + b); } } }
        const cc = [q, q + 1, q + nx, q + 1 + nx, q + NXY, q + 1 + NXY, q + nx + NXY, q + 1 + nx + NXY]; let m = 0, cnt = 0; for (let e = 0; e < 8; e++) if (on(cc[e])) { m |= 1 << e; cnt++; }
        if (cnt === 2 || cnt === 6) for (let e = 0; e < 8; e++) { const f = 7 - e; if (cnt === 2 && (m === ((1 << e) | (1 << f)))) { for (let g = 0; g < 8; g++) put(cc[g]); }
          if (cnt === 6 && ((~m) & 255) === ((1 << e) | (1 << f))) { put(cc[e]); put(cc[f]); } } }
      filled += n; if (!n) break; }
    let mxC = 0, myC = 0; for (const t of T) { mxC += t[0] / T.length; myC += t[1] / T.length; }
    o._lean = sty > 0 && (o.lean > 0 || o.skew > 0) ? T.map(([tx, ty, h, r, sd]) => { const a = Math.atan2(ty - myC, tx - mxC) + 0.8 * (hash3(sd, 3, 0, o.seed) - 0.5); return [tx, ty, h, gz(tx, ty), Math.cos(a), Math.sin(a), r]; }) : null;
    o._sty = sty;
    const mesh = nets(S, nx, ny, nz, cs, xa, ya, z0, G, o);
    // measures per tower: top height, radius at mid-height and at the neck (notch), so the checks can hold them to the record
    const towers = T.map(([tx, ty, h, r, sd]) => { const ci = Math.round((tx - xa) / cs - 0.5), cj = Math.round((ty - ya) / cs - 0.5); let topZ = -1e9;
      for (let k = nz - 1; k >= 0; k--) if (S[k * NXY + cj * nx + ci] >= 0.5) { topZ = Z(k); break; }
      const rad = z => { const k = Math.round((z - z0) / cs - 0.5); if (k < 0 || k >= nz) return 0; let s = 0, n = 0; for (let a = 0; a < 32; a++) { const an = a / 32 * 2 * Math.PI; let rr = 0; for (let d = 0; d < 4 * r; d += cs) { const ii = Math.round(ci + Math.cos(an) * d / cs), jj = Math.round(cj + Math.sin(an) * d / cs); if (ii < 0 || jj < 0 || ii >= nx || jj >= ny || S[k * NXY + jj * nx + ii] < 0.5) break; rr = d; } s += rr; n++; } return s / n; };
      return { sd, want_h: h, want_r: r, top: +topZ.toFixed(1), r_mid: +rad(Math.max(2, h / 2)).toFixed(2), r_neck: +rad(o.notchZ).toFixed(2), r_above: +rad(o.notchZ + 2.5).toFixed(2) }; });
    return { towers, mesh, field: S, G, grid: { nx, ny, nz, cs, xa, ya, z0 }, stats: { voxels: N, tris: mesh.idx.length / 3, fallen, filled } };
  }
  // naive surface nets: one vertex per cell the surface crosses (mean of edge crossings), quads between them; skirt kept
  // down to 1.5 m under the ground, faces below that dropped (the engine's ground covers the join)
  function nets(S, nx, ny, nz, cs, xa, ya, z0, G, o) {
    const NXY = nx * ny, vid = new Int32Array(NXY * nz).fill(-1), P = [], C = [], I = [];
    const corner = [[0,0,0],[1,0,0],[0,1,0],[1,1,0],[0,0,1],[1,0,1],[0,1,1],[1,1,1]], edges = [[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]];
    const at = (i, j, k) => S[k * NXY + j * nx + i];
    for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
      let m = 0; const v = []; for (let c = 0; c < 8; c++) { const [a, b, d] = corner[c]; const s = at(i + a, j + b, k + d); v.push(s); if (s >= 0.5) m |= 1 << c; }
      if (m === 0 || m === 255) continue; let sx = 0, sy = 0, sz = 0, n = 0;
      for (const [p, q] of edges) { if ((v[p] >= 0.5) === (v[q] >= 0.5)) continue; const t = (0.5 - v[p]) / (v[q] - v[p]); const A = corner[p], B = corner[q]; sx += A[0] + t * (B[0] - A[0]); sy += A[1] + t * (B[1] - A[1]); sz += A[2] + t * (B[2] - A[2]); n++; }
      const x = xa + (i + 0.5 + sx / n) * cs, y = ya + (j + 0.5 + sy / n) * cs, z = z0 + (k + 0.5 + sz / n) * cs; vid[k * NXY + j * nx + i] = P.length / 3; P.push(x, y, z); }
    const gzAt = (x, y) => { const i = Math.max(0, Math.min(nx - 1, Math.round((x - xa) / cs - 0.5))), j = Math.max(0, Math.min(ny - 1, Math.round((y - ya) / cs - 0.5))); return G[j * nx + i]; };
    const quad = (a, b, c, d, flip) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; if (o._keep && !o._keep((P[3*a] + P[3*c]) / 2, (P[3*a+1] + P[3*c+1]) / 2)) return; const lo = Math.max(P[3 * a + 2], P[3 * b + 2], P[3 * c + 2], P[3 * d + 2]); if (!o.closeBase && lo < gzAt(P[3 * a], P[3 * a + 1]) - 1.5) return;   /* closeBase: keep the buried base cap (watertight for UE5) */ if (flip) I.push(a, c, b, a, d, c); else I.push(a, b, c, a, c, d); };
    const V = (i, j, k) => (i < 0 || j < 0 || k < 0 || i >= nx - 1 || j >= ny - 1 || k >= nz - 1) ? -1 : vid[k * NXY + j * nx + i];
    for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) { const s0 = at(i, j, k) >= 0.5;
      if (i < nx - 1 && s0 !== (at(i + 1, j, k) >= 0.5)) quad(V(i, j - 1, k - 1), V(i, j, k - 1), V(i, j, k), V(i, j - 1, k), !s0);
      if (j < ny - 1 && s0 !== (at(i, j + 1, k) >= 0.5)) quad(V(i - 1, j, k - 1), V(i - 1, j, k), V(i, j, k), V(i, j, k - 1), !s0);
      if (k < nz - 1 && s0 !== (at(i, j, k + 1) >= 0.5)) quad(V(i - 1, j - 1, k), V(i, j - 1, k), V(i, j, k), V(i - 1, j, k), !s0); }
    // normals from the field gradient, colours: limestone, darker soft beds, the notch dark and wet, green scrub on the tops
    // stylised lean: each tower bends away from the group, base fixed, top moved o.lean x height (quadratic with height)
    if (o._lean) for (let v = 0; v < P.length / 3; v++) { const x = P[3*v], y = P[3*v+1], z = P[3*v+2]; let best = null, bd = 1e9;
      let wx = 0, wy = 0, ws = 0; for (const L of o._lean) { const d = Math.hypot(x - L[0], y - L[1]) / L[6], w = Math.exp(-d * d * 1.5) + 1e-9;
        const t = Math.max(0, (z - L[3]) / (L[2] - L[3])), off = o._sty * L[2] * (o.lean * t * t + o.skew * t);   /* lean bends (t^2), skew slants (t) */
        wx += w * L[4] * off; wy += w * L[5] * off; ws += w; }
      P[3*v] += wx / ws; P[3*v+1] += wy / ws; }   // weights blend smoothly between towers, so the closed mesh never tears
    const nv = P.length / 3, nor = new Float32Array(nv * 3), col = new Uint8Array(nv * 3);
    // v3: normals from the faces (area-weighted) - the field gradient is zero inside thin fins and drew black patches
    const FN = new Float32Array(nv * 3); if (o.faceNormals) { for (let t = 0; t < I.length; t += 3) { const a = I[t], b = I[t + 1], c = I[t + 2];
        const ux = P[3*b] - P[3*a], uy = P[3*b+1] - P[3*a+1], uz = P[3*b+2] - P[3*a+2], wx = P[3*c] - P[3*a], wy = P[3*c+1] - P[3*a+1], wz = P[3*c+2] - P[3*a+2];
        const nx_ = uy * wz - uz * wy, ny_ = uz * wx - ux * wz, nz_ = ux * wy - uy * wx; for (const v of [a, b, c]) { FN[3*v] += nx_; FN[3*v+1] += ny_; FN[3*v+2] += nz_; } }
      for (let v = 0; v < nv; v++) { const l = Math.hypot(FN[3*v], FN[3*v+1], FN[3*v+2]) || 1; FN[3*v] /= l; FN[3*v+1] /= l; FN[3*v+2] /= l; } }
    const smp = (x, y, z) => { const i = Math.max(0, Math.min(nx - 1, Math.round((x - xa) / cs - 0.5))), j = Math.max(0, Math.min(ny - 1, Math.round((y - ya) / cs - 0.5))), k = Math.max(0, Math.min(nz - 1, Math.round((z - z0) / cs - 0.5))); return at(i, j, k); };
    for (let v = 0; v < nv; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2], e = cs;
      let gx = smp(x - e, y, z) - smp(x + e, y, z), gy = smp(x, y - e, z) - smp(x, y + e, z), gzz = smp(x, y, z - e) - smp(x, y, z + e); const l = Math.hypot(gx, gy, gzz) || 1; gx /= l; gy /= l; gzz /= l;
      nor[3 * v] = gx; nor[3 * v + 1] = gy; nor[3 * v + 2] = gzz; if (o.faceNormals) { gzz = FN[3 * v + 2]; }
      const bed = Math.floor(z / o.bedT), soft = hash3(bed, 0, 0, o.seed + 41) < 0.5, streak = 0.5 + 0.5 * fbm3(x * 0.7, y * 0.7, z * 0.05, 1, o.seed + 21, 2);
      const st = Math.min(1, o._sty || 0), sat = 1 + 0.35 * Math.max(0, (o._sty || 0) - 1), mix = (a, b) => a.map((u, i2) => u * (1 - st) + b[i2] * st);
      let c = soft ? mix([168, 160, 146], [196, 168, 132]) : mix([192, 186, 172], [228, 210, 178]); c = c.map(u => u * (0.82 + (0.25 + 0.15 * st) * streak));
      if (z < -0.6) c = c.map((u, i2) => u * 0.62 + mix([40, 52, 50], [30, 70, 78])[i2] * 0.38);
      const nt = Math.exp(-Math.pow((z - o.notchZ) / 1.1, 2)); c = c.map((u, i2) => u * (1 - (0.6 + 0.15 * st) * nt) + mix([70, 66, 58], [58, 50, 44])[i2] * (0.6 + 0.15 * st) * nt);
      const up = Math.max(0, gzz), grn = sm((up - 0.55 + 0.2 * st) / 0.3) * sm((z - 3) / 2) * (1 - st * sm(0.15 - fbm3(x, y, z, 3, o.seed + 61, 2)) * 0.85); /* stylised scrub in clumps, not rings */ c = c.map((u, i2) => u * (1 - grn) + mix([86, 116, 58], [84, 150, 56])[i2] * grn);
      if (sat > 1) { const m = (c[0] + c[1] + c[2]) / 3; c = c.map(u => m + (u - m) * sat); }
      for (let q = 0; q < 3; q++) col[3 * v + q] = Math.max(0, Math.min(255, Math.round(c[q]))); }
    let agree = 0; if (o.faceNormals) { for (let v = 0; v < nv; v++) agree += FN[3*v] * nor[3*v] + FN[3*v+1] * nor[3*v+1] + FN[3*v+2] * nor[3*v+2]; if (agree < 0) for (let i = 0; i < FN.length; i++) FN[i] = -FN[i]; nor.set(FN); }
    return { pos: Float32Array.from(P), nor, col, idx: Uint32Array.from(I), agree: +(agree / nv).toFixed(3) };
  }
  return { grow, DEF, nets, fbm3, sm, hash3 };
})();
if (typeof module !== "undefined") module.exports = Islets;
