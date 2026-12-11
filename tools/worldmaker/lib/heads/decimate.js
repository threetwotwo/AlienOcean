// QEM decimate, pinned copy of life/debris_maker/debris.js decimate() (Debris maker, 21 Nov 2026), as world/lod/lodkit.js lifted it
// for the Giant Heads builder (subdiv.js decimate). Pinned here so World Maker does not read another tool's folder.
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
function decimator() { return decimate; }
module.exports = { decimate, decimator };
