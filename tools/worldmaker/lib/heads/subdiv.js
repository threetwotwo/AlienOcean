// subdiv.js (Giant Heads, 12 Nov, for Probes' GX1/GX7): manifold fix on the voxel field + one Loop subdivision step on the grown mesh.
// manifold(F, nx, ny, nz): surface nets puts 4 quads on one mesh edge wherever a grid face has its solid corners on one diagonal only
//   (two branches touching corner to corner inside one voxel). Those corners are fused (the two empty nodes are filled), as coral fuses
//   where it touches; repeated until no such face is left. Returns the number of nodes filled.
// loop(mesh): Loop subdivision, one step: every triangle becomes four, old points relax (Loop's weights), so 23 cm facets turning 33
//   degrees become 11 cm facets turning about 16. Edges with one face (the open rim under the ground) or more than two keep their line.
//   Returns { pos, nor, col, idx } (nor from faces, col averaged; later colour passes repaint).
function manifold(F, nx, ny, nz, lim = 0.5) { const NXY = nx * ny; let total = 0;
  for (let pass = 0; pass < 12; pass++) { let n = 0;
    const fix = (a, b, c, d) => { const A = F[a] >= lim, B = F[b] >= lim, C = F[c] >= lim, D = F[d] >= lim; if (A && C && !B && !D) { F[b] = F[d] = lim + 0.05; n++; } else if (B && D && !A && !C) { F[a] = F[c] = lim + 0.05; n++; } };
    for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) { const q = k * NXY + j * nx + i;
      fix(q, q + 1, q + 1 + nx, q + nx); fix(q, q + 1, q + 1 + NXY, q + NXY); fix(q, q + nx, q + nx + NXY, q + NXY); }
    total += n; if (!n) break; }
  return total; }
function loop(mesh) { const P = mesh.pos, I = mesh.idx, C = mesh.col, nv = P.length / 3, nt = I.length / 3;
  const key = (a, b) => a < b ? a * 4294967296 + b : b * 4294967296 + a, E = new Map();   // edge -> [midpoint id, face count, opposite a, opposite b]
  let ne = 0; for (let t = 0; t < nt; t++) for (let e = 0; e < 3; e++) { const a = I[3 * t + e], b = I[3 * t + (e + 1) % 3], c = I[3 * t + (e + 2) % 3], k = key(a, b); let r = E.get(k); if (!r) { r = [nv + ne++, 0, -1, -1]; E.set(k, r); } r[1]++; if (r[1] === 1) r[2] = c; else if (r[1] === 2) r[3] = c; }
  const N = nv + ne, Q = new Float32Array(N * 3), QC = C ? new Uint8Array(N * 3) : null;
  // old points: interior = Loop weights over neighbours joined by 2-face edges; a point on any other edge relaxes along those edges only
  const sum = new Float32Array(nv * 3), cnt = new Uint16Array(nv), bsum = new Float32Array(nv * 3), bcnt = new Uint8Array(nv);
  for (const [k, r] of E) { const a = Math.floor(k / 4294967296), b = k - a * 4294967296; if (r[1] === 2) { for (let q = 0; q < 3; q++) { sum[3 * a + q] += P[3 * b + q]; sum[3 * b + q] += P[3 * a + q]; } cnt[a]++; cnt[b]++; } else { for (let q = 0; q < 3; q++) { bsum[3 * a + q] += P[3 * b + q]; bsum[3 * b + q] += P[3 * a + q]; } bcnt[a]++; bcnt[b]++; } }
  for (let v = 0; v < nv; v++) { if (bcnt[v] === 2) { for (let q = 0; q < 3; q++) Q[3 * v + q] = 0.75 * P[3 * v + q] + 0.125 * bsum[3 * v + q]; } else if (bcnt[v] || !cnt[v]) { for (let q = 0; q < 3; q++) Q[3 * v + q] = P[3 * v + q]; } else { const n = cnt[v], c0 = 0.375 + 0.25 * Math.cos(6.283185307 / n), beta = (0.625 - c0 * c0) / n; for (let q = 0; q < 3; q++) Q[3 * v + q] = (1 - n * beta) * P[3 * v + q] + beta * sum[3 * v + q]; }
    if (QC) for (let q = 0; q < 3; q++) QC[3 * v + q] = C[3 * v + q]; }
  for (const [k, r] of E) { const a = Math.floor(k / 4294967296), b = k - a * 4294967296, m = r[0]; for (let q = 0; q < 3; q++) { Q[3 * m + q] = r[1] === 2 ? 0.375 * (P[3 * a + q] + P[3 * b + q]) + 0.125 * (P[3 * r[2] + q] + P[3 * r[3] + q]) : 0.5 * (P[3 * a + q] + P[3 * b + q]); if (QC) QC[3 * m + q] = (C[3 * a + q] + C[3 * b + q]) >> 1; } }
  const J = new Uint32Array(nt * 12); for (let t = 0; t < nt; t++) { const a = I[3 * t], b = I[3 * t + 1], c = I[3 * t + 2], ab = E.get(key(a, b))[0], bc = E.get(key(b, c))[0], ca = E.get(key(c, a))[0]; J.set([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca], 12 * t); }
  const nor = new Float32Array(N * 3); for (let t = 0; t < J.length; t += 3) { const a = J[t], b = J[t + 1], c = J[t + 2], ux = Q[3 * b] - Q[3 * a], uy = Q[3 * b + 1] - Q[3 * a + 1], uz = Q[3 * b + 2] - Q[3 * a + 2], wx = Q[3 * c] - Q[3 * a], wy = Q[3 * c + 1] - Q[3 * a + 1], wz = Q[3 * c + 2] - Q[3 * a + 2], x = uy * wz - uz * wy, y = uz * wx - ux * wz, z = ux * wy - uy * wx; for (const v of [a, b, c]) { nor[3 * v] += x; nor[3 * v + 1] += y; nor[3 * v + 2] += z; } }
  // keep the mesher's outward sense: if face normals disagree with the old point normals on average, flip
  let agree = 0; if (mesh.nor) for (let v = 0; v < nv; v++) agree += nor[3 * v] * mesh.nor[3 * v] + nor[3 * v + 1] * mesh.nor[3 * v + 1] + nor[3 * v + 2] * mesh.nor[3 * v + 2];
  const sg = agree < 0 ? -1 : 1; for (let v = 0; v < N; v++) { const l = (Math.hypot(nor[3 * v], nor[3 * v + 1], nor[3 * v + 2]) || 1) * sg; nor[3 * v] /= l; nor[3 * v + 1] /= l; nor[3 * v + 2] /= l; }
  return { pos: Q, nor, col: QC, idx: J, edges_odd: [...E.values()].filter(r => r[1] > 2).length }; }
// weld(mesh, tol): points joined by an edge shorter than tol (default 4 mm) become one point; the faces that collapse are dropped.
//   Surface nets leaves a few pairs under 1 mm apart, which a gate welding by position reads as edges with four faces.
function weld(mesh, tol = 0.004) { const P = mesh.pos, I = mesh.idx; let n = 0;   // v50b: not a collapse (a collapse pinched 9 edges): the two ends of an edge under tol are pushed apart along it to 1.5 x tol
  for (let pass = 0; pass < 3; pass++) { let m = 0; for (let t = 0; t < I.length; t += 3) for (let e = 0; e < 3; e++) { const a = I[t + e], b = I[t + (e + 1) % 3]; let dx = P[3 * b] - P[3 * a], dy = P[3 * b + 1] - P[3 * a + 1], dz = P[3 * b + 2] - P[3 * a + 2], l = Math.hypot(dx, dy, dz); if (l >= tol) continue; if (l < 1e-7) { dx = 1; dy = 0; dz = 0; l = 1; } const s = (1.5 * tol - (l === 1 && dx === 1 ? 0 : l)) / 2 / l; P[3 * a] -= dx * s; P[3 * a + 1] -= dy * s; P[3 * a + 2] -= dz * s; P[3 * b] += dx * s; P[3 * b + 1] += dy * s; P[3 * b + 2] += dz * s; m++; } n += m; if (!m) break; }
  return n; }
// refine(mesh, o): a second, local split. Edges that still turn more than o.turn degrees (default 17) and are longer than o.len (5 cm)
//   mark both their faces; a marked face splits all three edges, its neighbours take the matching 2- or 3-piece split, so no crack opens.
//   New points sit on the curved surface, not on the chord (Phong tessellation: pulled 3/4 of the way to the tangent planes of the two ends).
function refine(mesh, o = {}) { const P = mesh.pos, I = mesh.idx, Nn = mesh.nor, C = mesh.col, nv = P.length / 3, nt = I.length / 3, cosT = Math.cos((o.turn || 17) * Math.PI / 180), minL = o.len || 0.05, cos60 = Math.cos(62 * Math.PI / 180);
  const key = (a, b) => a < b ? a * 4294967296 + b : b * 4294967296 + a, FNm = new Float32Array(nt * 3);
  for (let t = 0; t < nt; t++) { const a = I[3 * t], b = I[3 * t + 1], c = I[3 * t + 2], ux = P[3 * b] - P[3 * a], uy = P[3 * b + 1] - P[3 * a + 1], uz = P[3 * b + 2] - P[3 * a + 2], wx = P[3 * c] - P[3 * a], wy = P[3 * c + 1] - P[3 * a + 1], wz = P[3 * c + 2] - P[3 * a + 2]; let x = uy * wz - uz * wy, y = uz * wx - ux * wz, z = ux * wy - uy * wx; const l = Math.hypot(x, y, z) || 1; FNm[3 * t] = x / l; FNm[3 * t + 1] = y / l; FNm[3 * t + 2] = z / l; }
  const E = new Map(); for (let t = 0; t < nt; t++) for (let e = 0; e < 3; e++) { const k = key(I[3 * t + e], I[3 * t + (e + 1) % 3]); const r = E.get(k); if (!r) E.set(k, [t, -1, 1]); else { if (r[1] < 0) r[1] = t; r[2]++; } }
  const mark = new Uint8Array(nt); let flagged = 0;
  for (const [k, r] of E) { if (r[2] !== 2) continue; const d = FNm[3 * r[0]] * FNm[3 * r[1]] + FNm[3 * r[0] + 1] * FNm[3 * r[1] + 1] + FNm[3 * r[0] + 2] * FNm[3 * r[1] + 2]; if (d > cosT || d < cos60) continue; const a = Math.floor(k / 4294967296), b = k - a * 4294967296; if (Math.hypot(P[3 * a] - P[3 * b], P[3 * a + 1] - P[3 * b + 1], P[3 * a + 2] - P[3 * b + 2]) < minL) continue; mark[r[0]] = mark[r[1]] = 1; flagged++; }
  const mid = new Map(), NP = [], NC = []; let nn = nv;
  const M = (a, b) => { const k = key(a, b); let m = mid.get(k); if (m !== undefined) return m; m = nn++; mid.set(k, m); const p = [0, 0, 0]; for (let q = 0; q < 3; q++) p[q] = 0.5 * (P[3 * a + q] + P[3 * b + q]); const out = [p[0], p[1], p[2]];
    for (const v of [a, b]) { const dd = (P[3 * v] - p[0]) * Nn[3 * v] + (P[3 * v + 1] - p[1]) * Nn[3 * v + 1] + (P[3 * v + 2] - p[2]) * Nn[3 * v + 2]; for (let q = 0; q < 3; q++) out[q] += 0.75 * 0.5 * dd * Nn[3 * v + q]; }
    { const el = Math.hypot(P[3 * a] - P[3 * b], P[3 * a + 1] - P[3 * b + 1], P[3 * a + 2] - P[3 * b + 2]), dl = Math.hypot(out[0] - p[0], out[1] - p[1], out[2] - p[2]), cap = Math.min(0.12 * el, o.liftMax || 1e9); if (dl > cap) for (let q = 0; q < 3; q++) out[q] = p[q] + (out[q] - p[q]) * cap / dl; }   // never lift a new point more than 12 % of its edge (a larger lift folded one face pair at a fork)
    NP.push(out[0], out[1], out[2]); if (C) for (let q = 0; q < 3; q++) NC.push((C[3 * a + q] + C[3 * b + q]) >> 1); return m; };
  for (let t = 0; t < nt; t++) if (mark[t]) { M(I[3 * t], I[3 * t + 1]); M(I[3 * t + 1], I[3 * t + 2]); M(I[3 * t + 2], I[3 * t]); }
  const J = []; for (let t = 0; t < nt; t++) { const v = [I[3 * t], I[3 * t + 1], I[3 * t + 2]], m = [0, 1, 2].map(e => mid.get(key(v[e], v[(e + 1) % 3]))), n = m.filter(x => x !== undefined).length;
    if (n === 0) J.push(v[0], v[1], v[2]); else if (n === 3) J.push(v[0], m[0], m[2], m[0], v[1], m[1], m[2], m[1], v[2], m[0], m[1], m[2]);
    else if (n === 1) { const e = m.findIndex(x => x !== undefined), a = v[e], b = v[(e + 1) % 3], c = v[(e + 2) % 3]; J.push(a, m[e], c, m[e], b, c); }
    else { const e = m.findIndex(x => x === undefined), a = v[e], b = v[(e + 1) % 3], c = v[(e + 2) % 3], mb = m[(e + 1) % 3], mc = m[(e + 2) % 3]; J.push(c, mc, mb, mc, a, mb, a, b, mb); } }   // edge a-b unsplit: mb on b-c, mc on c-a
  const Q = new Float32Array(nn * 3); Q.set(P); Q.set(NP, nv * 3); let QC = null; if (C) { QC = new Uint8Array(nn * 3); QC.set(C); QC.set(NC, nv * 3); }
  const idx = Uint32Array.from(J), nor = new Float32Array(nn * 3); for (let t = 0; t < idx.length; t += 3) { const a = idx[t], b = idx[t + 1], c = idx[t + 2], ux = Q[3 * b] - Q[3 * a], uy = Q[3 * b + 1] - Q[3 * a + 1], uz = Q[3 * b + 2] - Q[3 * a + 2], wx = Q[3 * c] - Q[3 * a], wy = Q[3 * c + 1] - Q[3 * a + 1], wz = Q[3 * c + 2] - Q[3 * a + 2], x = uy * wz - uz * wy, y = uz * wx - ux * wz, z = ux * wy - uy * wx; for (const v of [a, b, c]) { nor[3 * v] += x; nor[3 * v + 1] += y; nor[3 * v + 2] += z; } }
  let agree = 0; for (let v = 0; v < nv; v++) agree += nor[3 * v] * Nn[3 * v] + nor[3 * v + 1] * Nn[3 * v + 1] + nor[3 * v + 2] * Nn[3 * v + 2]; const sg = agree < 0 ? -1 : 1;
  for (let v = 0; v < nn; v++) { const l = (Math.hypot(nor[3 * v], nor[3 * v + 1], nor[3 * v + 2]) || 1) * sg; nor[3 * v] /= l; nor[3 * v + 1] /= l; nor[3 * v + 2] /= l; }
  return { pos: Q, nor, col: QC, idx, flagged, split: mid.size }; }
// v52 relax (Gary 12 Nov "models look unpolished"): the mesher leaves each point up to half a cell off the true surface, which shows as pimples and small facets in raking sun.
// Taubin smoothing (a shrink step then a matching swell step, so limbs keep their thickness) evens those out. Points on an open rim (the seam into the ground) stay put. Point normals are rebuilt from the faces.
function relax(mesh, iters = 3, lam = 0.5, mu = -0.53) { const P = mesh.pos, I = mesh.idx, nv = P.length / 3, nt = I.length / 3;
  const deg = new Uint32Array(nv + 1); for (let t = 0; t < I.length; t++) deg[I[t] + 1] += 2; for (let v = 0; v < nv; v++) deg[v + 1] += deg[v];
  const adj = new Uint32Array(deg[nv]), fill = deg.slice(0, nv); for (let t = 0; t < nt; t++) for (let e = 0; e < 3; e++) { const a = I[3 * t + e], b = I[3 * t + (e + 1) % 3]; adj[fill[a]++] = b; adj[fill[b]++] = a; }
  // rim points: an edge listed once from a point (each inner edge appears twice in its fan)
  const rim = new Uint8Array(nv); for (let v = 0; v < nv; v++) { const L = Array.from(adj.subarray(deg[v], deg[v + 1])).sort((x, y) => x - y); for (let q = 0; q < L.length; q++) { if (L[q] === L[q + 1]) { q++; continue; } rim[v] = 1; break; } }
  let Q = new Float32Array(P.length);
  for (let it = 0; it < 2 * iters; it++) { const f = it % 2 ? mu : lam; for (let v = 0; v < nv; v++) { const n = deg[v + 1] - deg[v]; if (rim[v] || !n) { Q[3 * v] = P[3 * v]; Q[3 * v + 1] = P[3 * v + 1]; Q[3 * v + 2] = P[3 * v + 2]; continue; }
      let x = 0, y = 0, z = 0; for (let q = deg[v]; q < deg[v + 1]; q++) { const w = adj[q]; x += P[3 * w]; y += P[3 * w + 1]; z += P[3 * w + 2]; } Q[3 * v] = P[3 * v] + f * (x / n - P[3 * v]); Q[3 * v + 1] = P[3 * v + 1] + f * (y / n - P[3 * v + 1]); Q[3 * v + 2] = P[3 * v + 2] + f * (z / n - P[3 * v + 2]); }
    P.set(Q); }
  const N = new Float32Array(P.length); let agree = 0; for (let t = 0; t < nt; t++) { const a = I[3 * t], b = I[3 * t + 1], c = I[3 * t + 2], ux = P[3 * b] - P[3 * a], uy = P[3 * b + 1] - P[3 * a + 1], uz = P[3 * b + 2] - P[3 * a + 2], wx = P[3 * c] - P[3 * a], wy = P[3 * c + 1] - P[3 * a + 1], wz = P[3 * c + 2] - P[3 * a + 2];
    const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx; agree += nx * mesh.nor[3 * a] + ny * mesh.nor[3 * a + 1] + nz * mesh.nor[3 * a + 2]; for (const v of [a, b, c]) { N[3 * v] += nx; N[3 * v + 1] += ny; N[3 * v + 2] += nz; } }
  const sg = agree < 0 ? -1 : 1; for (let v = 0; v < nv; v++) { const l = Math.hypot(N[3 * v], N[3 * v + 1], N[3 * v + 2]) || 1; mesh.nor[3 * v] = sg * N[3 * v] / l; mesh.nor[3 * v + 1] = sg * N[3 * v + 1] / l; mesh.nor[3 * v + 2] = sg * N[3 * v + 2] / l; }
  return iters; }
// v53 decimate (Optimise 10:46Z on v52: 0.94 M tree triangles a view vs a 0.65 M share; fine cells only where the surface curves): QEM edge collapse (the shared Debris maker decimate, read through world/lod/lodkit.js) thins flat and gently curved surface to ratio x faces; the ground seam (open rim) is frozen. A refine pass after it puts points back only where the surface still turns. Normals rebuilt from faces; colour is set later by the colour pass.
function decimate(mesh, ratio) { const D = require("./decimate.js").decimator(), I = mesh.idx, nv = mesh.pos.length / 3, E = new Map();
  for (let t = 0; t < I.length; t += 3) for (let e = 0; e < 3; e++) { const a = I[t + e], b = I[t + (e + 1) % 3], k = a < b ? a * 4294967296 + b : b * 4294967296 + a; E.set(k, (E.get(k) || 0) + 1); }
  const fr = new Uint8Array(nv); for (const [k, c] of E) if (c === 1) { fr[Math.floor(k / 4294967296)] = 1; fr[k % 4294967296] = 1; }
  const n0 = I.length / 3, r = D(mesh.pos, I, Math.round(n0 * ratio), 3, fr), used = new Int32Array(r.P.length / 3).fill(-1); let n = 0; for (const v of r.I) if (used[v] < 0) used[v] = n++;
  const P = new Float32Array(n * 3), J = new Uint32Array(r.I.length); for (let v = 0; v < used.length; v++) if (used[v] >= 0) for (let e = 0; e < 3; e++) P[used[v] * 3 + e] = r.P[v * 3 + e]; for (let q = 0; q < r.I.length; q++) J[q] = used[r.I[q]];
  const N = new Float32Array(n * 3); for (let t = 0; t < J.length; t += 3) { const a = J[t] * 3, b = J[t + 1] * 3, c = J[t + 2] * 3, ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2], x = uy * wz - uz * wy, y = uz * wx - ux * wz, z = ux * wy - uy * wx; for (const v of [a, b, c]) { N[v] += x; N[v + 1] += y; N[v + 2] += z; } }
  for (let v = 0; v < n; v++) { const l = Math.hypot(N[3 * v], N[3 * v + 1], N[3 * v + 2]) || 1; N[3 * v] /= l; N[3 * v + 1] /= l; N[3 * v + 2] /= l; }
  mesh.pos = P; mesh.nor = N; mesh.idx = J; mesh.col = new Uint8Array(n * 3).fill(200); return { from: n0, to: J.length / 3 }; }
module.exports = { manifold, loop, weld, refine, relax, decimate };
