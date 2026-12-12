// Coral trees for the Giant Heads hero place (Gary 11:01Z 9 Nov: "I need the canopy to be wider. Like big old trees with wide canopies...
// how about creating corals with that kind of shape and detail?").
// Each flat head becomes one coral tree: a thick trunk forks into a few heavy limbs that rise and then spread (old oak / acacia),
// each limb forks again near the canopy, and the limb ends carry thin plate clumps (tabular growth) that together make one wide
// umbrella canopy filling the head's grown crown (crown.js keeps neighbouring trees apart: the light slits). Light comes through
// the gaps between clumps. Grounded in branching Acropora (forks) + table corals (plates on branch ends); scale pushed for the hero place.
// addTrees(V, heads, CR, G, o, gzE): writes into the rock field V (positive = rock, ~metres), returns { trees, segs }.
const { fbm3, hash3, sm } = require("./islets.js");
function addTrees(V, heads, CR, G, o, gzE) {
  const { nx, ny, nz, cs, xa, ya, z0 } = G, NXY = nx * ny, X = i => xa + (i + 0.5) * cs, Y = j => ya + (j + 0.5) * cs, Z = k => z0 + (k + 0.5) * cs;
  const put = (i, j, k, v) => { const q = k * NXY + j * nx + i; if (v > V[q]) V[q] = v; };
  const trees = [], segAll = [];
  // rasterise capsules (tapered), bark ridges along the limbs
  const rast = (segs, sd) => {
    for (const s of segs) { const [ax, ay, az, bx, by, bz, ra, rb] = s, m = Math.max(ra, rb) + 0.6;
      const i0 = Math.max(0, Math.floor((Math.min(ax, bx) - m - xa) / cs)), i1 = Math.min(nx - 1, Math.ceil((Math.max(ax, bx) + m - xa) / cs)), j0 = Math.max(0, Math.floor((Math.min(ay, by) - m - ya) / cs)), j1 = Math.min(ny - 1, Math.ceil((Math.max(ay, by) + m - ya) / cs)), k0 = Math.max(0, Math.floor((Math.min(az, bz) - m - z0) / cs)), k1 = Math.min(nz - 1, Math.ceil((Math.max(az, bz) + m - z0) / cs));
      const dx = bx - ax, dy = by - ay, dz = bz - az, L2 = dx * dx + dy * dy + dz * dz + 1e-9;
      for (let k = k0; k <= k1; k++) for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const x = X(i), y = Y(j), z = Z(k); let t = ((x - ax) * dx + (y - ay) * dy + (z - az) * dz) / L2; t = t < 0 ? 0 : t > 1 ? 1 : t;
        const px = ax + dx * t - x, py = ay + dy * t - y, pz = az + dz * t - z, r = ra + (rb - ra) * t, ridge = o.treeBark * fbm3(x * 1.3, y * 1.3, z * 0.35, 1, sd + 5, 2);
        let v = r * (1 + ridge) - Math.hypot(px, py, pz); if (z < gzE(x, y) - o.sink) v = Math.min(v, (z - gzE(x, y) + o.sink + cs) * 2); put(i, j, k, v); } }
  };
  if (o._skel) { let n0 = 0; for (const t of o._skel.trees) { rast(o._skel.segs.slice(n0, n0 + t.segs), o.seed + 300 + t.k * 17); n0 += t.segs; } return o._skel; }   /* v52 fine: the skeleton was grown on the plan cells; here it is only drawn into the finer field */
  const PADS = o.treePads ? Object.fromEntries(JSON.parse(require("fs").readFileSync(o.treePads)).crowns.map(c => [c.id, c])) : null;   // v30 grove plate numbers (Concept sheets plate III): per crown pad count, pad areas, heavy vector
  // v32: a tree the plate has no numbers for gets pads by the plate's rule: one pad per ~24 m2 of crown (6 to 12), sizes falling by ~0.62 each, the largest toward open water (away from its neighbours)
  const autoPads = h => { const capD = CR.capD[h.k]; let n = 0; for (let c = 0; c < NXY; c++) if (capD[c] > 0) n++; const A = n * cs * cs, np = Math.max(6, Math.min(12, Math.round(A / 24))), w = Array.from({ length: np }, (_, q) => Math.pow(0.62, q) * (0.85 + 0.3 * hash3(h.k, q, 5, o.seed + 77))), ws = w.reduce((a, b) => a + b, 0);
    let ax = 0, ay = 0; for (const q of heads) { if (q === h || !q.flat) continue; const d = Math.hypot(q.x - h.x, q.y - h.y); if (d < 30) { ax += (h.x - q.x) / (d * d); ay += (h.y - q.y) / (d * d); } } const al = Math.hypot(ax, ay) || 1, rc = h.rCap || h.r;
    return { id: h.id, pads: np, pad_areas: w.map(v => +(v / ws * A).toFixed(1)), heavy: [ax / al * rc * 0.3, ay / al * rc * 0.3], auto: true }; };
  for (const h of heads) { if (!h.flat || !CR) continue;
    const capD = CR.capD[h.k], g = h.g, top = h.topZ, Ht = top - g, rc = h.rCap || h.r, sd = o.seed + 300 + h.k * 17, rnd = n => hash3(h.k, n, 7, sd);
    // crown reach along an angle: march out until the crown mask ends
    const reach = a => { let d = 0; for (let s = 0.5; s < 40; s += 0.25) { const x = h.x + Math.cos(a) * s, y = h.y + Math.sin(a) * s, i = Math.floor((x - xa) / cs), j = Math.floor((y - ya) / cs); if (i < 0 || j < 0 || i >= nx || j >= ny || capD[j * nx + i] <= 0) break; d = s; } return d; };
    const canopyZ = top - o.treePlateT * 0.5, forkZ = g + o.treeFork * (h.dominant ? 0.75 : 1) * Ht, rT = Math.max(0.6, o.treeTrunk * rc), PP = o.treeStyle === "grove" && (PADS || o.treePadsAuto) ? ((PADS && PADS[h.id]) || autoPads(h)) : null, lean = PP && Math.hypot(PP.heavy[0], PP.heavy[1]) > 0.5 ? Math.atan2(PP.heavy[1], PP.heavy[0]) : 2 * Math.PI * rnd(1), leanD = o.treeLean * Ht * (PP ? 0.6 + 0.4 * rnd(2) : rnd(2));
    const F = [h.x + Math.cos(lean) * leanD, h.y + Math.sin(lean) * leanD, forkZ];
    const segs = [];   // [ax, ay, az, bx, by, bz, ra, rb]
    // trunk: slight S-bend, flared foot
    const nT = 6; let pPrev = [h.x, h.y, g - o.sink];
    for (let s = 1; s <= nT; s++) { const t = s / nT, b = 0.25 * Math.sin(t * Math.PI) * leanD, p = [h.x + (F[0] - h.x) * t + Math.cos(lean + 1.6) * b, h.y + (F[1] - h.y) * t + Math.sin(lean + 1.6) * b, g - o.sink + (forkZ - g + o.sink) * t];
      const ra = rT * (1 + o.treeFootFlare * (1 - sm((s - 1) / nT / 0.35))), rb = rT * (1 + o.treeFootFlare * (1 - sm(s / nT / 0.35)));
      segs.push([...pPrev, ...p, ra, rb]); pPrev = p; }
    let tips = [];
    if (o.treeStyle === "dragon") {   // v23 DRAGON'S BLOOD form (Gary 11:10Z photo): K0 limbs from the fork, then G two-way forks; every branch reaches up and out to the underside of a domed canopy
      const K0 = Math.max(3, Math.min(5, Math.round(3 + rc / 6))), G = o.treeGen, domeH = o.treeDome * rc, zEdge = top - domeH, under = rr => zEdge - o.treePlateT + domeH * (1 - Math.min(1, rr) ** 2) * (o.treeMeet ? 1 : 0.85);
      const grow = (P, a0, a1, r, gen) => { const am = (a0 + a1) / 2 + 0.25 * (a1 - a0) * (rnd(200 + gen * 37 + Math.round(a0 * 100)) - 0.5), Rr = Math.max(2, reach(am)), fg = (gen + 1) / (G + 1), f = Math.pow(fg, o.treeFanPow), rho = Rr * o.treeTipR * f, zt = F[2] + (under(f * o.treeTipR) + (o.treeMeet ? o.treeMeet : -0.15) - F[2]) * Math.pow(fg, o.treeRisePow);   /* cone fan: rise ~ linear, spread slower at first (branches climb steeply, then open) */
        const Q = [h.x + Math.cos(am) * rho, h.y + Math.sin(am) * rho, zt], C = [P[0] + (Q[0] - P[0]) * 0.3, P[1] + (Q[1] - P[1]) * 0.3, P[2] + (Q[2] - P[2]) * 0.7], r1 = Math.max(o.treeMinR, r * 0.76); let w0 = P;
        for (let s2 = 1; s2 <= 3; s2++) { const t = s2 / 3, u = 1 - t, w = [0, 1, 2].map(e => u * u * P[e] + 2 * u * t * C[e] + t * t * Q[e]); segs.push([...w0, ...w, r + (r1 - r) * (s2 - 1) / 3, r + (r1 - r) * s2 / 3]); w0 = w; }
        if (gen >= G) { tips.push({ x: Q[0], y: Q[1], z: Q[2], r: o.treeClump }); return; }
        const sp = 0.5 + 0.1 * (rnd(300 + gen * 13 + Math.round(a0 * 77)) - 0.5); grow(Q, a0, a0 + (a1 - a0) * sp, r1, gen + 1); grow(Q, a0 + (a1 - a0) * sp, a1, r1, gen + 1); };
      for (let l = 0; l < K0; l++) { const a0 = 2 * Math.PI * l / K0 + lean * 0.3 + 0.3 * (rnd(500 + l) - 0.5), a1 = a0 + 2 * Math.PI / K0; grow(F, a0, a1, rT * o.treeLimbR, 0); }
      // dense domed canopy over the whole grown crown: plate follows the dome; scalloped edge and a few small gaps from tip clumps
      const R2 = h.R || rc * 2, i0 = Math.max(0, Math.floor((h.x - R2 - xa) / cs)), i1 = Math.min(nx - 1, Math.ceil((h.x + R2 - xa) / cs)), j0 = Math.max(0, Math.floor((h.y - R2 - ya) / cs)), j1 = Math.min(ny - 1, Math.ceil((h.y + R2 - ya) / cs));
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const c = j * nx + i, cd = capD[c]; if (cd < -0.5) continue; const x = X(i), y = Y(j), rr = Math.hypot(x - h.x, y - h.y) / Math.max(2, reach(Math.atan2(y - h.y, x - h.x)) + 0.5);
        let cl = -9, lu = 0; for (const tp of tips) { const dd = Math.hypot(x - tp.x, y - tp.y), v = tp.r * (1 + 0.25 * fbm3(x * 0.5, y * 0.5, tp.x, 1, sd + 9, 2)) - dd; if (v > cl) cl = v; const q = dd / (tp.r * o.treeLumpR); if (q < 1) lu = Math.max(lu, (1 - q * q) ** 1.5); }   /* v26 lu: each branch-end clump bulges (dragon's blood crowns read lumpy, not one flat sheet) */
        const plan = Math.min(cl + o.treeFill, cd), zB0 = zEdge + domeH * (1 - Math.min(1, rr) ** 2) + 0.08 * fbm3(x * 0.8, y * 0.8, 0, 1, sd + 11, 2), lumpZ = o.treeLump * lu * sm(Math.max(0, plan) / o.treeEdgeW), zTop = zB0 + lumpZ, tT = o.treePlateT * (0.12 + 0.88 * sm(Math.max(0, plan) / o.treeEdgeW)), zBot = (o.treeMeet ? zB0 : zTop) - tT;   /* v27 treeMeet: the lumps thicken the crown upward only (the underside stays where the branches meet it) */   /* v25 (Gary 12:28Z 'why is there a lip around the canopy'): the crown thins to nothing at its edge; the underside rises to meet the domed top, no rolled rim */
        const k0 = Math.max(0, Math.floor((zBot - 0.6 - z0) / cs)), k1 = Math.min(nz - 1, Math.ceil((zTop + 0.6 - z0) / cs)), er = Math.min(0.12, 0.3 * tT);
        for (let k = k0; k <= k1; k++) { const z = Z(k), dS = plan, dT = Math.min(zTop - z, z - zBot), v = dS < er && dT < er ? er - Math.hypot(er - Math.min(er, dS), er - Math.min(er, dT)) : Math.min(dS, dT); put(i, j, k, v + 0.07 * fbm3(x * 1.8, y * 1.8, z * 1.8, 1, sd + 13, 2)); } }
    }
    if (o.treeStyle === "coral") {   // v29 GROWN CORAL CANOPY (Gary 13:21Z: plate glued on branches is 'two things joined virtually together'; coral surface = branch ends). No plate: the limbs keep forking
      // (Leonardo: child radius = r / sqrt 2) and each branch owns a polar patch of the grown crown; patches split by area, so the final branch ends spread evenly under the whole dome,
      // then each end throws a corymbose tuft of short upturned branchlets whose tips make the domed canopy surface (corymbose / table Acropora). Light passes between tufts.
      const domeH = o.treeDome * rc, area = Math.PI * rc * rc * 1.3, K0 = Math.max(3, Math.min(5, Math.round(3 + rc / 6))), G = Math.max(3, Math.min(7, Math.round(Math.log2(area / o.treeTipA / K0))));
      const zDome = (x, y) => { const a = Math.atan2(y - h.y, x - h.x), rr = Math.min(1, Math.hypot(x - h.x, y - h.y) / Math.max(2, reach(a) + 0.3)); return top - 0.25 - domeH * rr * rr - o.treeEdgeDrop * Math.max(0, rr - 0.75) / 0.25; };
      const cen = (R) => { const am = (R[0] + R[1]) / 2, sm2 = Math.sqrt((R[2] * R[2] + R[3] * R[3]) / 2), Rr = Math.max(2, reach(am)) * o.treeTipR; return [h.x + Math.cos(am) * sm2 * Rr, h.y + Math.sin(am) * sm2 * Rr]; };
      const seg3 = (P, Q, C, r, r1) => { let w0 = P; for (let s2 = 1; s2 <= 3; s2++) { const t = s2 / 3, u = 1 - t, w = [0, 1, 2].map(e => u * u * P[e] + 2 * u * t * C[e] + t * t * Q[e]); segs.push([...w0, ...w, r + (r1 - r) * (s2 - 1) / 3, r + (r1 - r) * s2 / 3]); w0 = w; } };
      const grow = (P, R, r, gen) => { const c = cen(R), jx = (rnd(200 + gen * 37 + Math.round(R[0] * 100 + R[2] * 50)) - 0.5) * 0.6, jy = (rnd(210 + gen * 41 + Math.round(R[1] * 100 + R[3] * 50)) - 0.5) * 0.6;
        const fg = (gen + 1) / (G + 1), zt0 = zDome(c[0], c[1]) - o.treeTuftH, zt = F[2] + (zt0 - F[2]) * Math.pow(fg, o.treeRisePow);
        const Q = [P[0] + (c[0] + jx - P[0]) * Math.pow(fg, 0.35), P[1] + (c[1] + jy - P[1]) * Math.pow(fg, 0.35), zt];
        if (gen >= G) { Q[0] = c[0] + jx; Q[1] = c[1] + jy; }
        const C = [P[0] + (Q[0] - P[0]) * 0.3, P[1] + (Q[1] - P[1]) * 0.3, P[2] + (Q[2] - P[2]) * 0.7], r1 = Math.max(o.treeMinR, r / Math.SQRT2); seg3(P, Q, C, r, r1);
        if (gen >= G) {   // corymbose tuft: short upturned branchlets from the branch end; their rounded tips are the canopy surface
          const nB = 3 + (rnd(400 + gen + Math.round(Q[0] * 7)) > 0.5 ? 1 : 0), sp = Math.sqrt(o.treeTipA) * 0.42;
          for (let b = 0; b < nB; b++) { const ab = 2 * Math.PI * b / nB + 6.28 * rnd(410 + b + Math.round(Q[1] * 7)), d = sp * (0.6 + 0.5 * rnd(420 + b + Math.round(Q[0] * 5))), tx = Q[0] + Math.cos(ab) * d, ty = Q[1] + Math.sin(ab) * d, T = [tx, ty, zDome(tx, ty) - 0.1 * rnd(430 + b)];
            seg3(Q, T, [Q[0] + (T[0] - Q[0]) * 0.25, Q[1] + (T[1] - Q[1]) * 0.25, Q[2] + (T[2] - Q[2]) * 0.75], Math.max(o.treeMinR, r1 * 0.85), Math.max(o.treeMinR, r1 * 0.85) * 1.15); tips.push({ x: T[0], y: T[1], z: T[2], r: 0 }); }
          return; }
        const arc = (R[1] - R[0]) * (R[2] + R[3]) / 2 * Math.max(2, reach((R[0] + R[1]) / 2)), rad = (R[3] - R[2]) * Math.max(2, reach((R[0] + R[1]) / 2)), q = 0.5 + 0.12 * (rnd(300 + gen * 13 + Math.round(R[0] * 77)) - 0.5);
        if (arc >= rad) { const am = R[0] + (R[1] - R[0]) * q; grow(Q, [R[0], am, R[2], R[3]], r1, gen + 1); grow(Q, [am, R[1], R[2], R[3]], r1, gen + 1); }
        else { const smd = Math.sqrt(R[2] * R[2] + (R[3] * R[3] - R[2] * R[2]) * q); grow(Q, [R[0], R[1], R[2], smd], r1, gen + 1); grow(Q, [R[0], R[1], smd, R[3]], r1, gen + 1); } };
      for (let l = 0; l < K0; l++) { const a0 = 2 * Math.PI * l / K0 + lean * 0.3 + 0.3 * (rnd(500 + l) - 0.5); grow(F, [a0, a0 + 2 * Math.PI / K0, 0, 1], rT * o.treeLimbR, 0); }
    }
    let padInfo = null;
    if (o.treeStyle === "grove") {   // v30 GROVE (Gary card 09:28Z 11 Nov "Build the forest once", plate III coral_tree_grove): v29 grown canopy + PADS. The crown mask is divided into a few pads of unequal area
      // (weighted cells around seeds; the largest toward the plate's heavy side = open water), with notches between pads that deepen toward the rim. Limbs feed pads: the fork splits the pads into limb groups by azimuth,
      // groups split down to single pads, each pad's cells split in two (area halves) down to one twig tuft. Branch radius follows the area it feeds (r ~ sqrt area: pipe rule), so big pads get heavy limbs.
      const domeH = o.treeDome * rc, i0 = Math.max(0, Math.floor((h.x - 2 * rc - 2 - xa) / cs)), i1 = Math.min(nx - 1, Math.ceil((h.x + 2 * rc + 2 - xa) / cs)), j0 = Math.max(0, Math.floor((h.y - 2 * rc - 2 - ya) / cs)), j1 = Math.min(ny - 1, Math.ceil((h.y + 2 * rc + 2 - ya) / cs));
      const cells = []; for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) if (capD[j * nx + i] > 0.35) cells.push(j * nx + i);
      const cx = c => X(c % nx), cy = c => Y((c - c % nx) / nx), Atot = cells.length * cs * cs;
      const pa = (PP ? PP.pad_areas : [1]).slice().sort((a, b) => b - a), nP = pa.length, pSum = pa.reduce((a, b) => a + b, 0), tgt = pa.map(a => a / pSum);
      // seeds: largest on the heavy side, the rest by farthest-point sampling; nearer the trunk = larger
      const hv = PP ? PP.heavy : [0, 0], seeds = [[h.x + hv[0], h.y + hv[1]]];
      while (seeds.length < nP) { let best = -1, bc = cells[0]; for (let q = 0; q < cells.length; q += 3) { const c = cells[q], x = cx(c), y = cy(c); let d = 1e9; for (const sdd of seeds) d = Math.min(d, Math.hypot(x - sdd[0], y - sdd[1])); d *= 0.85 + 0.3 * hash3(c, seeds.length, 3, sd); if (d > best) { best = d; bc = c; } } seeds.push([cx(bc), cy(bc)]); }
      const rest = seeds.slice(1).sort((a, b) => Math.hypot(a[0] - h.x, a[1] - h.y) - Math.hypot(b[0] - h.x, b[1] - h.y)); for (let q = 1; q < nP; q++) seeds[q] = rest[q - 1];
      const w = tgt.map(t => Math.sqrt(t)), own = new Int16Array(NXY).fill(-1);
      for (let it = 0; it < 10; it++) { const n = new Array(nP).fill(0), sx = new Array(nP).fill(0), sy = new Array(nP).fill(0);
        for (const c of cells) { const x = cx(c), y = cy(c); let b = 0, bd = 1e9; for (let q = 0; q < nP; q++) { const d = Math.hypot(x - seeds[q][0], y - seeds[q][1]) / w[q]; if (d < bd) { bd = d; b = q; } } own[c] = b; n[b]++; sx[b] += x; sy[b] += y; }
        for (let q = 0; q < nP; q++) { if (n[q]) { const k = q === 0 ? 0.35 : 0.7; seeds[q] = [seeds[q][0] + (sx[q] / n[q] - seeds[q][0]) * k, seeds[q][1] + (sy[q] / n[q] - seeds[q][1]) * k]; } w[q] *= Math.pow(tgt[q] / Math.max(1e-4, n[q] / cells.length), 0.35); } }
      // distance (m) from each cell to the nearest other pad: notch between pads
      const dN = new Float32Array(NXY).fill(1e9); for (const c of cells) for (const d of [1, -1, nx, -nx]) if (own[c + d] >= 0 && own[c + d] !== own[c]) { dN[c] = cs * 0.5; break; }
      for (let pass = 0; pass < 2; pass++) { const L = pass ? cells.slice().reverse() : cells; for (const c of L) { let v = dN[c]; for (const [d, l] of [[1, cs], [-1, cs], [nx, cs], [-nx, cs], [nx + 1, cs * 1.414], [nx - 1, cs * 1.414], [-nx + 1, cs * 1.414], [-nx - 1, cs * 1.414]]) if (own[c + d] === own[c]) v = Math.min(v, dN[c + d] + l); dN[c] = v; } }
      const rrOf = (x, y) => Math.min(1, Math.hypot(x - h.x, y - h.y) / Math.max(2, reach(Math.atan2(y - h.y, x - h.x)) + 0.3));
      const aMax = tgt[0], aMin = tgt[nP - 1], lift = q => nP > 1 ? o.treePadStep * (tgt[q] - aMin) / Math.max(1e-6, aMax - aMin) - (tgt[q] < 0.06 ? o.treePadTuck : 0) : 0;
      const zLeaf = (x, y, c) => { const rr = rrOf(x, y), edge = Math.min(dN[c] < 1e8 ? dN[c] : 9, Math.max(0, capD[c])); return top - 0.25 - domeH * rr * rr - o.treeEdgeDrop * Math.max(0, rr - 0.75) / 0.25 + lift(own[c]) - o.treePadDip * (1 - sm(edge / 1.4)); };
      const padCells = Array.from({ length: nP }, () => []); for (const c of cells) { const x = cx(c), y = cy(c); if (dN[c] >= o.treeNotch * (0.25 + 0.75 * sm(rrOf(x, y) / 0.7))) padCells[own[c]].push(c); }
      const closeOn = o.treePadClose > 0 && (!o.treePadCloseIds || o.treePadCloseIds.includes(h.id));
      const seg3 = (P, Q, C, r, r1) => { let w0 = P; for (let s2 = 1; s2 <= 3; s2++) { const t = s2 / 3, u = 1 - t, wq = [0, 1, 2].map(e => u * u * P[e] + 2 * u * t * C[e] + t * t * Q[e]); segs.push([...w0, ...wq, r + (r1 - r) * (s2 - 1) / 3, r + (r1 - r) * s2 / 3]); w0 = wq; } };
      const rOf = A => Math.max(o.treeMinR, rT * o.treeLimbR * 1.5 * Math.sqrt(A / Atot)), lgA = Math.log(Math.max(2, Atot / o.treeTipA));
      const cenOf = L => { let x = 0, y = 0; for (const c of L) { x += cx(c); y += cy(c); } return [x / L.length, y / L.length]; };
      const nearest = (L, x, y) => { let b = L[0], bd = 1e9; for (const c of L) { const d = (cx(c) - x) ** 2 + (cy(c) - y) ** 2; if (d < bd) { bd = d; b = c; } } return b; };
      // grow: node = list of cell-lists (pads) or one cell list
      const grow = (P, groups, rPar, key) => { const L = groups.length === 1 ? groups[0] : [].concat(...groups), A = L.length * cs * cs; if (!L.length) return;
        const c0 = cenOf(L), cc = nearest(L, c0[0], c0[1]), fg = Math.max(0.12, Math.min(1, 1 - Math.log(Math.max(1, A / o.treeTipA)) / lgA)), clo = closeOn ? sm((Math.min(dN[cc] < 1e8 ? dN[cc] : 9, Math.max(0, capD[cc])) - o.treePadRim) / 0.8) : 0, leaf = groups.length === 1 && A <= o.treeTipA * 0.75 * (1 - o.treePadDense * clo);   /* v31 clo: 0 in the pad's rim band .. 1 in its middle (partly closed pads, Gary 09:56Z 11 Nov 'Doesn't need to close completely') */
        const zt = F[2] + (zLeaf(cx(cc), cy(cc), cc) - o.treeTuftH - F[2]) * Math.pow(fg, o.treeRisePow), k = leaf ? 1 : Math.pow(fg, 0.35), Q = [P[0] + (cx(cc) - P[0]) * k, P[1] + (cy(cc) - P[1]) * k, zt], r1 = Math.min(rPar, rOf(A));
        seg3(P, Q, [P[0] + (Q[0] - P[0]) * 0.3, P[1] + (Q[1] - P[1]) * 0.3, P[2] + (Q[2] - P[2]) * 0.7], rPar, r1);
        if (leaf) { const nB = 3 + (hash3(cc, 1, 9, sd) > 0.5 ? 1 : 0) + Math.round(clo); for (let b = 0; b < nB; b++) { const tc = L[Math.floor((b + hash3(cc, b, 11, sd)) / nB * L.length) % L.length], tx = Q[0] + (cx(tc) - Q[0]) * 0.8, ty = Q[1] + (cy(tc) - Q[1]) * 0.8, tcc = nearest(L, tx, ty), T = [tx, ty, zLeaf(tx, ty, tcc) - 0.1 * hash3(cc, b, 13, sd)], rt = Math.max(o.treeMinR, r1 * 0.85);
            const ec = closeOn ? sm((Math.min(dN[tcc] < 1e8 ? dN[tcc] : 9, Math.max(0, capD[tcc])) - o.treePadRim) / 0.8) : 0; seg3(Q, T, [Q[0] + (T[0] - Q[0]) * 0.25, Q[1] + (T[1] - Q[1]) * 0.25, Q[2] + (T[2] - Q[2]) * 0.75], rt, rt * (1.15 + o.treePadClose * ec * (0.8 + 0.4 * hash3(tcc, b, 19, sd)))); tips.push({ x: T[0], y: T[1], z: T[2], r: 0 }); } return; }   /* twig tips swell toward the pad middle and grow into their neighbours (fused branchlets, as in a table Acropora); no plate */
        if (groups.length > 1) { let acc = 0, cut = 1; const tot = groups.reduce((a, g2) => a + g2.length, 0); for (let q = 0; q < groups.length - 1; q++) { acc += groups[q].length; cut = q + 1; if (acc >= tot * 0.5) break; } grow(Q, groups.slice(0, cut), r1, key * 2); grow(Q, groups.slice(cut), r1, key * 2 + 1); return; }
        // split one pad's cells across its longer axis at the area median (jittered)
        let sxx = 0, syy = 0, sxy = 0; for (const c of L) { const dx = cx(c) - c0[0], dy = cy(c) - c0[1]; sxx += dx * dx; syy += dy * dy; sxy += dx * dy; } const th = 0.5 * Math.atan2(2 * sxy, sxx - syy), ux = Math.cos(th), uy = Math.sin(th);
        const pr = L.map(c => (cx(c) - c0[0]) * ux + (cy(c) - c0[1]) * uy), srt = pr.slice().sort((a, b) => a - b), med = srt[Math.floor(srt.length * (0.5 + 0.14 * (hash3(cc, key & 1023, 17, sd) - 0.5)))], A1 = [], A2 = []; L.forEach((c, q) => (pr[q] < med ? A1 : A2).push(c));
        if (!A1.length || !A2.length) return; grow(Q, [A1], r1, key * 2); grow(Q, [A2], r1, key * 2 + 1); };
      // fork: pads in azimuth order around the trunk, cut into K0 limb groups of roughly equal area
      const ord = padCells.map((L, q) => ({ L, a: Math.atan2(seeds[q][1] - F[1], seeds[q][0] - F[0]) })).filter(e => e.L.length > 8).sort((a, b) => a.a - b.a), K0 = Math.min(ord.length, Math.max(3, Math.min(5, Math.round(3 + rc / 6)))), totC = ord.reduce((a, e) => a + e.L.length, 0);
      let gcur = [], acc = 0, made = 0; for (let q = 0; q < ord.length; q++) { gcur.push(ord[q].L); acc += ord[q].L.length; const left = ord.length - q - 1; if ((acc >= totC * (made + 1) / K0 && left >= K0 - made - 1) || left === K0 - made - 1 && gcur.length) { if (made < K0 - 1 || left === 0) { grow(F, gcur, rT * o.treeLimbR, 2 + made); gcur = []; made++; } } } if (gcur.length) grow(F, gcur, rT * o.treeLimbR, 2 + made);
      padInfo = { own, dN, padCells, pads: nP, areas: padCells.map(L => +(L.length * cs * cs).toFixed(1)), seeds: seeds.map(q => [+q[0].toFixed(1), +q[1].toFixed(1)]) };
    }
    const K = o.treeStyle === "dragon" || o.treeStyle === "coral" || o.treeStyle === "grove" ? 0 : Math.max(3, Math.min(7, Math.round(o.treeLimbs * Math.sqrt(rc / 4))));
    for (let l = 0; l < K; l++) { const a = 2 * Math.PI * (l + 0.35 * (rnd(10 + l) - 0.5)) / K + lean * 0.3, R = reach(a); if (R < 2) continue;
      const d1 = R * (0.45 + 0.15 * rnd(20 + l)), z1 = canopyZ - 0.9 - 0.8 * rnd(30 + l), P = [h.x + Math.cos(a) * d1, h.y + Math.sin(a) * d1, z1];
      const C = [F[0] + Math.cos(a) * d1 * 0.25, F[1] + Math.sin(a) * d1 * 0.25, F[2] + (z1 - F[2]) * 0.85];   // rises first, then spreads
      const rL0 = rT * o.treeLimbR, rL1 = Math.max(0.3, rL0 * 0.55); let q0 = F;
      for (let s = 1; s <= 7; s++) { const t = s / 7, u = 1 - t, q = [0, 1, 2].map(e => u * u * F[e] + 2 * u * t * C[e] + t * t * P[e]); segs.push([...q0, ...q, rL0 + (rL1 - rL0) * (s - 1) / 7, rL0 + (rL1 - rL0) * s / 7]); q0 = q; }
      const nS = 2 + (rnd(40 + l) > 0.5 ? 1 : 0), span = 2 * Math.PI / K * 0.9;
      for (let b = 0; b < nS; b++) { const ab = a + span * ((b + 0.5) / nS - 0.5) * (0.8 + 0.4 * rnd(50 + l * 3 + b)), Rb = reach(ab), d2 = Math.max(d1 + 1.2, Rb * (0.78 + 0.12 * rnd(60 + l * 3 + b)));
        const Q = [h.x + Math.cos(ab) * d2, h.y + Math.sin(ab) * d2, canopyZ - 0.35 - 0.3 * rnd(70 + l * 3 + b)], Cb = [P[0] + (Q[0] - P[0]) * 0.4, P[1] + (Q[1] - P[1]) * 0.4, Q[2] + 0.15];
        const r0 = rL1 * 0.8, r1 = Math.max(0.22, r0 * 0.5); let w0 = P;
        for (let s = 1; s <= 5; s++) { const t = s / 5, u = 1 - t, w = [0, 1, 2].map(e => u * u * P[e] + 2 * u * t * Cb[e] + t * t * Q[e]); segs.push([...w0, ...w, r0 + (r1 - r0) * (s - 1) / 5, r0 + (r1 - r0) * s / 5]); w0 = w; }
        tips.push({ x: Q[0], y: Q[1], z: Q[2], r: o.treeClump * (0.8 + 0.4 * rnd(80 + l * 3 + b)) * Math.sqrt(rc / 4) }); }
      tips.push({ x: P[0], y: P[1], z: P[2] + 0.6, r: o.treeClump * 0.7 * Math.sqrt(rc / 4) }); }
    rast(segs, sd);
    // canopy: thin plate clumps on the limb ends, inside the grown crown; gaps between clumps let light through
    if (o.treeStyle !== "dragon" && o.treeStyle !== "coral" && o.treeStyle !== "grove") { const R = h.R || rc * 2, i0 = Math.max(0, Math.floor((h.x - R - xa) / cs)), i1 = Math.min(nx - 1, Math.ceil((h.x + R - xa) / cs)), j0 = Math.max(0, Math.floor((h.y - R - ya) / cs)), j1 = Math.min(ny - 1, Math.ceil((h.y + R - ya) / cs));
    for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const c = j * nx + i, cd = capD[c]; if (cd < -0.5) continue; const x = X(i), y = Y(j);
      let cl = -9, zc = canopyZ; for (const tp of tips) { const th = Math.atan2(y - tp.y, x - tp.x), wob = 1 + 0.22 * fbm3(Math.cos(th) * 1.4, Math.sin(th) * 1.4, tp.x * 0.1, 1, sd + 9, 2), v = tp.r * wob - Math.hypot(x - tp.x, y - tp.y); if (v > cl) { cl = v; zc = tp.z; } }
      const plan = Math.min(cl, cd), tap = 1 - o.treeTaper * (1 - sm(Math.max(0, plan) / 1.8)), tT = o.treePlateT * tap, zTop = Math.max(zc + 0.25, canopyZ - 0.25) + 0.25 * sm(plan / 3) + 0.05 * fbm3(x * 0.9, y * 0.9, 0, 1, sd + 11, 2), zBot = zTop - tT;
      const k0 = Math.max(0, Math.floor((zBot - 0.6 - z0) / cs)), k1 = Math.min(nz - 1, Math.ceil((zTop + 0.6 - z0) / cs)), er = Math.min(0.3, 0.45 * tT);
      for (let k = k0; k <= k1; k++) { const z = Z(k), dS = plan, dT = Math.min(zTop - z, z - zBot), v = dS < er && dT < er ? er - Math.hypot(er - Math.min(er, dS), er - Math.min(er, dT)) : Math.min(dS, dT); put(i, j, k, v + 0.06 * fbm3(x * 1.6, y * 1.6, z * 1.6, 1, sd + 13, 2)); } }
    }
    trees.push({ id: h.id, k: h.k, K, tips: tips.length, segs: segs.length, canopyZ: +canopyZ.toFixed(2), forkZ: +forkZ.toFixed(2), pad: padInfo, tipXYZ: tips.map(t => [+t.x.toFixed(2), +t.y.toFixed(2), +t.z.toFixed(2)]) }); segAll.push(...segs); }
  return { trees, segs: segAll }; }
module.exports = { addTrees };
