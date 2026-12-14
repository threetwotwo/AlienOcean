// The Arch, GROWN (Rock thread, v1 19:4xZ 8 Nov 2026). Story: an old rim cave dissolved along a N-S joint under the reef crest
// (floor at an old sea level near -12/-13 m); its roof fell in to the north (an open slot from the reef flat) and the fore-reef
// slope cut its south end, so one span of roof survives as a bridge: a swim-through from the reef flat out to the fore reef.
// Rock field (0.5 m voxels) = reef limestone under the eroded ground; dissolution carves the passage where the joint and the
// soft beds make the rock weak; unsupported rock falls; surface nets over the changed area only = a ground-replacement patch
// whose border sits on gz(x,y) (Caves contract). Arch.grow(gz, opts) -> { mesh, field, grid, mask, measures }.
const I = require("../heads/islets.js"), { fbm3, sm } = I;
const Arch = (() => {
  const DEF = { cell: 0.5, x: -150, yN: -190, yB1: -201, yB2: -208.5, yS: -224, floorB: -13, floorN: -5, height: 5.5, width: 7, slotFlare: 0.22,
    meander: 2.2, weak: 0.9, beds: 0.6, bedT: 2.6, rough: 1.0, archRise: 1.2, openSouth: 1, wvar: 0.5, floorVar: 0.6, style: 0, seed: 11, faceNormals: 1, tuck: 0.12, front: 0, frontProj: 6, frontButt: 4.5, frontFace: 80, skyline: 0, asym: 0, warp: 0, clefts: 0, colour: 0, mouthFlare: 0, open: 0 };
  function grow(gz, o) {
    o = Object.assign({}, DEF, o || {}); const sty = Math.max(0, Math.min(2, o.style)), cs = o.cell;
    if (sty > 0) { o.width *= 1 + 0.12 * sty; o.height *= 1 + 0.06 * sty; o.rough *= Math.max(0.2, 1 - 0.45 * sty); o.archRise *= 1 + 0.25 * sty; o.meander *= 1 + 0.2 * sty; }
    const xa = o.x - 26, xb = o.x + 26, ya = o.yS - 6, yb = o.yN + 8, z0 = -40, zt = 2, nx = Math.ceil((xb - xa) / cs), ny = Math.ceil((yb - ya) / cs), nz = Math.ceil((zt - z0) / cs), NXY = nx * ny, N = NXY * nz;
    const X = i => xa + (i + 0.5) * cs, Y = j => ya + (j + 0.5) * cs, Z = k => z0 + (k + 0.5) * cs, G = new Float32Array(NXY);
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) G[j * nx + i] = gz(X(i), Y(j));
    const R = new Float32Array(N); for (let k = 0; k < nz; k++) for (let c = 0; c < NXY; c++) R[k * NXY + c] = Math.max(0, Math.min(1, G[c] - Z(k) + 0.5));
    const R0 = R.slice();
    // v4 REEF FRONT: the rim's fore-reef face was built by corals (accretion outpaces the slope), so the old cave's mouth opens as a portal in a
    // steep buttressed face, not a hole in a hillside. Fill rock up to the rim height in front of the bridge's south end; spur buttresses either
    // side of the mouth project further down-slope; the face leans o.frontFace deg. Dissolution below then carves the portal through it.
    if (o.front) { const by = o.yB2, rimZ = gz(o.x, (o.yB1 + o.yB2) / 2) + 0.3, tf = Math.tan(o.frontFace * Math.PI / 180), proj = o.frontProj * (1 + 0.25 * sty), bw = o.frontButt, as = o.asym;
      // v8 ASYMMETRY (Gary 20:02Z "Don't be too symmetrical"): the two spurs differ: east = a tall crown set wide that LEANS out over the fore reef,
      // west = a low, narrow, broken spur close to the mouth; the face line is recessed on the west. as = 0 gives the v6 mirrored pair.
      const sp = [{ s: 1, off: 0.5 * o.width + 5 + 3 * as, bw: bw * (1 + 0.25 * as), h: 1, cr: 1 + 0.15 * as, pr: 1 + 0.1 * as },
                  { s: -1, off: 0.5 * o.width + 5 - 2.2 * as, bw: bw * (1 - 0.3 * as), h: 0.8 - 0.35 * as, cr: 1 - 0.75 * as, pr: 0.8 - 0.25 * as }];
      const topAt = (x, y, c) => { const dx = x - o.x, ax = Math.abs(dx), S2 = dx > 0 ? sp[0] : sp[1], cl = o.clefts * Math.pow(Math.max(0, Math.cos(2 * Math.PI * (dx / 6.5 + 0.35 * fbm3(x, y, 0, 9, o.seed + 35, 2)))), 8) * sm((ax - 0.5 * o.width - 1) / 2);   /* v8c clefts split the built face into columns of different height */
        const butt = Math.exp(-Math.pow((ax - S2.off) / S2.bw, 2)) * S2.h * (S2.s < 0 ? 1 - 0.5 * as * Math.max(0, fbm3(x, y, 0, 2.5, o.seed + 26, 2)) : 1),   /* west spur broken into blocks */
          yF = by - 1 - proj * (0.25 + 0.75 * butt / Math.max(0.3, S2.h)) * S2.pr * sm((22 - ax) / 6) + 1.2 * fbm3(x, 0, 0, 6, o.seed + 21, 2) + (dx < 0 ? 1.5 * as : 0) + 3 * cl,
          p = yF - y, crest = rimZ - 0.25 * Math.max(0, -p) - 0.9 * fbm3(x, y, 0, 4, o.seed + 23, 2) - 1.2 * butt * Math.min(1, Math.max(0, (by - 1 - y) / Math.max(1, proj)))
            + o.skyline * (1.2 * butt + 3.2 * S2.cr * Math.pow(butt / Math.max(0.3, S2.h), 3) * S2.h * (0.75 + 0.25 * fbm3(x, y, 0, 3, o.seed + 24, 2)) + 1.2 * fbm3(x, 0, 0, 7, o.seed + 25, 2))   /* crowns on the spur tops */
            - 5 * cl - 1.6 * o.clefts * fbm3(Math.round(dx / 6.5), 0, 0, 1, o.seed + 36, 1) * sm((ax - 0.5 * o.width - 1) / 2) - o.skyline * 0.7 * Math.max(0, ax - 10) * (dx < 0 ? 1 + 0.4 * as : 1 - 0.3 * as),   /* face ends step down into the slope */
          top0 = p <= 0 ? crest : crest - p * tf - 0.6 * fbm3(x, y, 0, 3, o.seed + 22, 2) * Math.min(1, p);
        const tc = top0 > -2.6 ? -2.6 + 1.5 * Math.tanh((top0 + 2.6) / 1.5) : top0;   /* crowns round off under the surface (no flat cut at -1 m) */
        return G[c] + (tc - G[c]) * sm((26 - ax) / 5) * sm((by + 2 - y) / 3); };
      const zL = rimZ - 8, lean = 0.35 * as;   /* east crown leans seaward (-y) by `lean` m per m of height above zL: an overhanging prow */
      for (let j = 0; j < ny; j++) { const y = Y(j); if (y > by + 2 || y < by - proj * 1.3 - bw - 14) continue;
        for (let i = 0; i < nx; i++) { const x = X(i), c = j * nx + i, wE = Math.max(0, Math.min(1, (x - o.x - 4) / 4));
          const t0 = topAt(x, y, c); let tl = t0; if (lean > 0 && wE > 0) { for (let dz = 0; dz < 14; dz += 1) { const t = topAt(x, y + lean * dz * wE, c); if (t > zL + dz) tl = Math.max(tl, Math.min(t, zL + dz + 1)); } }
          const top = Math.max(t0, tl); if (!(top > G[c])) continue;
          for (let k = 0; k < nz; k++) { const z = Z(k); if (z > top + 0.5) break; const q = k * NXY + c;
            let v = Math.max(0, Math.min(1, t0 - z + 0.5));
            if (o.warp > 0 && z > G[c] - 1) { /* v8b: 3-D warp so the built face bulges and pinches with depth (coral heads, ribs) instead of reading as an extruded slab */
              const wx = o.warp * fbm3(x, y, z * 1.4, 6, o.seed + 31, 3), wy = o.warp * fbm3(x, y, z * 1.4, 6, o.seed + 32, 3) + 0.5 * o.warp * Math.cos((x - o.x) * 2.1 + 1.2 * fbm3(x, y, z, 4, o.seed + 33, 2));   /* + vertical flutes */
              const i2 = Math.max(0, Math.min(nx - 1, Math.floor((x + wx - xa) / cs))), j2 = Math.max(0, Math.min(ny - 1, Math.floor((y + wy - ya) / cs)));
              v = Math.max(0, Math.min(1, topAt(x + wx, y + wy, j2 * nx + i2) - z + 0.5 + 0.8 * o.warp * fbm3(x, y, z, 2.2, o.seed + 34, 2))); } if (lean > 0 && wE > 0 && z > zL) { const yy = y + lean * (z - zL) * wE, j2 = Math.max(0, Math.min(ny - 1, Math.floor((yy - ya) / cs))); v = Math.max(z < t0 ? v : 0, Math.max(0, Math.min(1, topAt(x, yy, j2 * nx + i) - z + 0.5))); }
            R[q] = Math.max(R[q], v); } } } }
    // v11 clean-up of the BUILT rock: a morphological opening (erode, then dilate, 6-neighbour, o.open passes) removes thin blades and needles
    // that the lean and the warp leave on top; only voxels that were added by the build can change.
    if (o.front && o.open > 0) { const NB6 = [1, -1, nx, -nx, NXY, -NXY]; let B = new Uint8Array(N); for (let q = 0; q < N; q++) B[q] = R[q] >= 0.5 ? 1 : 0;
      const step = (src, keep) => { const d = src.slice(); for (let q = NXY; q < N - NXY; q++) { if (R[q] <= R0[q] + 1e-6 && R0[q] >= 0.5) continue; let all = 1, any = 0; for (const e of NB6) { const v = src[q + e]; all &= v; any |= v; } d[q] = keep ? (src[q] & all) : (src[q] | any); } return d; };
      let E = B; for (let n = 0; n < o.open; n++) E = step(E, true); for (let n = 0; n < o.open; n++) E = step(E, false);
      for (let q = 0; q < N; q++) if (R[q] > R0[q] + 1e-6 && !E[q]) R[q] = Math.min(R[q], Math.max(R0[q], 0.3)); }
    // passage axis: the joint wanders a little; floor ramps from the reef flat down to the old sea level, then runs level out
    const axX = y => o.x + o.meander * fbm3(0, y, 0, 14, o.seed, 2), floor = y => y > o.yB1 ? o.floorB + (o.floorN - o.floorB) * sm((y - o.yB1) / (o.yN - o.yB1)) : o.floorB;
    const soft = z => { const u = z / o.bedT, kb = Math.floor(u), f = u - kb; return (I.hash3(kb, 2, 0, o.seed) < 0.45 ? 1 : -0.4) * sm(Math.min(f, 1 - f) / 0.15); };
    // dissolution: rock goes where it lies inside the passage, widened by weak beds and the rock's patchiness; north of the bridge
    // the roof has fallen (open slot, walls flaring up to the reef flat); the bridge keeps its roof, arched from below
    for (let j = 0; j < ny; j++) { const y = Y(j); if (y > o.yN + 6 || y < o.yS - 4) continue; const cx = axX(y), f0 = floor(y), endN = sm((o.yN + 5 - y) / 5);
      const inBridge = y <= o.yB1 && y >= o.yB2, bt = inBridge ? Math.sin(Math.PI * (o.yB1 - y) / (o.yB1 - o.yB2)) : 0;
      for (let i = 0; i < nx; i++) { const x = X(i), c = j * nx + i, dx = x - cx, f = f0 + o.floorVar * fbm3(x, y, 0, 3, o.seed + 13, 2);
        for (let k = 0; k < nz; k++) { const z = Z(k), q = k * NXY + c; if (R[q] <= 0) continue;
          const wk = 1 + o.weak * (o.beds * soft(z + 0.3 * fbm3(x, y, 0, 20, o.seed + 3, 2)) + o.rough * fbm3(x, y, z, 2.6, o.seed + 5, 3));
          const hw = 0.5 * o.width * (1 + o.mouthFlare * (o.front ? sm((o.yB2 + 4 - y) / 6) : 0)) * wk * (1 + o.wvar * fbm3(0, y, z * 0.3, 9, o.seed + 7, 2)) * (1 + 0.45 * Math.sign(dx) * fbm3(0, y, z * 0.5, 5, o.seed + 9 + (dx > 0 ? 1 : 0), 2)), ceil = f + o.height * (0.85 + 0.15 * wk) + bt * o.archRise, zc = f + 0.5 * o.height;
          let inside;
          if (y > o.yB1 || (o.openSouth && !o.front && y < o.yB2)) inside = z > f - 0.4 * wk && Math.abs(dx) < (hw + o.slotFlare * Math.max(0, z - zc)) * endN;   // open slot (roof fallen; south of the bridge the fore-reef wall's retreat opened it too)
          else { const ez = z < zc ? (zc - z) / (zc - f + 0.6) : (z - zc) / (ceil - zc); inside = ez < 1 && Math.abs(dx) < hw * Math.sqrt(Math.max(0, 1 - Math.pow(Math.max(0, ez), 2.2))); }
          if (inside) R[q] = 0; } } }
    // rockfall: anything not joined to the rock at the box floor falls (the Debris maker owns blocks)
    const NB = [1, -1, nx, -nx, NXY, -NXY]; { const seen = new Uint8Array(N), st = []; for (let c = 0; c < NXY; c++) if (R[c] >= 0.5) { seen[c] = 1; st.push(c); }
      while (st.length) { const q = st.pop(); for (let e = 0; e < 6; e++) { const p = q + NB[e]; if (p >= 0 && p < N && !seen[p] && R[p] >= 0.5) { seen[p] = 1; st.push(p); } } } for (let q = 0; q < N; q++) if (R[q] >= 0.5 && !seen[q]) R[q] = 0.49; }
    // smoothing (more for the stylised look)
    let S = R; for (let pass = 0; pass < 1 + Math.round(sty); pass++) { const T2 = S.slice(); S = T2.slice(); for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY, i = c % nx, j = (c - i) / nx; if (i < 1 || j < 1 || k < 1 || i >= nx - 1 || j >= ny - 1 || k >= nz - 1) continue;
      if (Math.abs(R[q] - R0[q]) < 1e-6 && Math.abs(R[q + NXY] - R0[q + NXY]) < 1e-6 && Math.abs(R[q - NXY] - R0[q - NXY]) < 1e-6) continue; let s = 4 * T2[q]; for (let e = 0; e < 6; e++) s += T2[q + NB[e]]; S[q] = s / 10; } }
    // ground-replacement mask: 2 m cells where the rock changed, grown by one cell
    const M2 = new Map(); for (let q = 0; q < N; q++) if (Math.abs(S[q] - R0[q]) > 0.02) { const c = q % NXY, i = c % nx, j = (c - i) / nx, mi = Math.floor(X(i) / 2), mj = Math.floor(Y(j) / 2); M2.set(mi + "," + mj, 1); }
    const mask = new Set(); for (const key of M2.keys()) { const [a, b] = key.split(",").map(Number); for (let di = -1; di <= 1; di++) for (let dj = -1; dj <= 1; dj++) mask.add((a + di) + "," + (b + dj)); }
    const inMask = (x, y) => mask.has(Math.floor(x / 2) + "," + Math.floor(y / 2));
    const mo = Object.assign({}, I.DEF, { bedT: o.bedT, seed: o.seed, notchZ: 99, closeBase: 1, faceNormals: o.faceNormals, _sty: Math.min(1, sty), _keep: inMask });
    const mesh = I.nets(S, nx, ny, nz, cs, xa, ya, z0, G, mo);
    // v9 COLOUR (stylised): underwater reef limestone, not island sand. Warm limestone body with soft bed bands; coralline-pink crust on lit,
    // up-facing rock; deep violet-blue in overhang roofs and cavities (ambient occlusion from the field); pale where it is still the sea floor.
    if (o.colour) { const P = mesh.pos, Nn = mesh.nor, Cc = mesh.col, nv = P.length / 3, at = (x, y, z) => { const i = Math.floor((x - xa) / cs), j = Math.floor((y - ya) / cs), k = Math.floor((z - z0) / cs); return i < 0 || j < 0 || k < 0 || i >= nx || j >= ny || k >= nz ? (z < gz(x, y) ? 1 : 0) : S[k * NXY + j * nx + i]; };
      const dirs = []; for (let a = 0; a < 14; a++) { const u = (a + 0.5) / 14, th = Math.acos(1 - 2 * u), ph = a * 2.39996; dirs.push([Math.sin(th) * Math.cos(ph), Math.sin(th) * Math.sin(ph), Math.cos(th)]); }
      const mix = (a, b, t) => a.map((u, i) => u + (b[i] - u) * t);
      for (let v = 0; v < nv; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2], nzv = Nn[3 * v + 2];
        let occ = 0; for (const d of dirs) for (const r of [1.2, 2.6]) occ += Math.max(0, Math.min(1, at(x + d[0] * r, y + d[1] * r, z + d[2] * r))); occ /= dirs.length * 2;   // ~0.5 on a flat face
        const bed = Math.floor((z + 0.4 * fbm3(x, y, 0, 8, o.seed + 41, 2)) / o.bedT), band = I.hash3(bed, 0, 0, o.seed + 42), streak = 0.5 + 0.5 * fbm3(x * 0.6, y * 0.6, z * 0.08, 1, o.seed + 43, 2);
        let c = mix([182, 158, 134], [150, 128, 116], band * 0.8); c = c.map(u => u * (0.86 + 0.24 * streak));
        const crust = sm((z - o.floorB - 2.5) / 1.5) * sm((nzv - 0.25) / 0.5) * sm((0.55 - occ) / 0.2) * (0.55 + 0.45 * sm(fbm3(x, y, z, 2.5, o.seed + 44, 2) + 0.1));   /* coralline algae on lit tops and lips */
        c = mix(c, [204, 118, 138], 0.6 * crust * o.colour);
        const roof = sm((-nzv - 0.2) / 0.4), cav = sm((occ - 0.52) / 0.18);   /* overhang roofs, cavities */
        c = mix(c, [64, 60, 96], Math.min(0.85, 0.55 * roof + 0.6 * cav) * o.colour);
        const floorW = Math.max(Math.max(0, 1 - Math.abs(z - gz(x, y)) / 0.5), sm((o.floorB + 2.5 - z) / 1.2)) * sm((nzv - 0.55) / 0.2);   /* sea floor and the passage floor: pale sand */ c = mix(c, [190, 180, 156], 0.85 * floorW);   /* still the sea floor: pale sand */
        const m = (c[0] + c[1] + c[2]) / 3; c = c.map(u => m + (u - m) * (1 + 0.25 * o.colour));
        for (let q = 0; q < 3; q++) Cc[3 * v + q] = Math.max(0, Math.min(255, Math.round(c[q]))); } }
    // seam: vertices on the mask border sit exactly on the ground
    const edgeCell = (x, y) => { for (const [dx, dy] of [[cs, 0], [-cs, 0], [0, cs], [0, -cs]]) if (!inMask(x + dx, y + dy)) return true; return false; };
    let seamMax = 0, seamN = 0;
    // open columns: the rock is gone just under the ground (the terrain must be cut there); distance to them on the 0.5 m grid
    const OD = new Float32Array(NXY).fill(99); { const qd = []; for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, k = Math.floor((G[c] - 0.4 - z0) / cs); if (k >= 0 && k < nz && S[k * NXY + c] < 0.5) { OD[c] = 0; qd.push(c); } }
      for (let h = 0; h < qd.length; h++) { const c = qd[h], i = c % nx, j = (c - i) / nx; for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, b = j + dj; if (a < 0 || b < 0 || a >= nx || b >= ny) continue; const e = b * nx + a; if (OD[e] > OD[c] + cs) { OD[e] = OD[c] + cs; qd.push(e); } } } }
    const odAt = (x, y) => { const i = Math.floor((x - xa) / cs), j = Math.floor((y - ya) / cs); return i < 0 || j < 0 || i >= nx || j >= ny ? 99 : OD[j * nx + i]; };
    if (o.tuck > 0) { /* v3b: near a hole (<1.5 m) the skin rides o.tuck OVER gz so it hides the terrain's cut edge (terrain is cut 1 m past the hole); 1.5-3 m it crosses to o.tuck under */ /* v3 TUCK seam: the patch's ground-like skin sits o.tuck under gz, so the terrain covers it and stays the visible ground; the terrain is
      dropped only where the rock opened it (open cells). No vertex is snapped (v2's snap moved rim vertices up to 1 m = saw teeth). */
      for (let v = 0; v < mesh.pos.length / 3; v++) { const x = mesh.pos[3 * v], y = mesh.pos[3 * v + 1], z = mesh.pos[3 * v + 2], d = z - gz(x, y); if (Math.abs(d) >= 0.6) continue;
        const w = 1 - Math.abs(d) / 0.6; const od = odAt(x, y), sg = 1 - 2 * Math.max(0, Math.min(1, (od - 1.5) / 1.5)); mesh.pos[3 * v + 2] = z + o.tuck * w * sg * (edgeCell(x, y) ? 2 : 1); seamN++; seamMax = Math.max(seamMax, o.tuck * w); } }
    else for (let v = 0; v < mesh.pos.length / 3; v++) { const x = mesh.pos[3 * v], y = mesh.pos[3 * v + 1]; if (!edgeCell(x, y)) continue; const g = gz(x, y); seamMax = Math.max(seamMax, Math.abs(mesh.pos[3 * v + 2] - g)); mesh.pos[3 * v + 2] = g; seamN++; }
    return { mesh, field: S, grid: { nx, ny, nz, cs, xa, ya, z0 }, G, mask: [...mask].map(s => s.split(",").map(v => +v * 2)), o, axX, floor, odAt, seam: { snapped: seamN, maxMove: +seamMax.toFixed(2) } };
  }
  return { grow, DEF };
})();
if (typeof module !== "undefined") module.exports = Arch;
