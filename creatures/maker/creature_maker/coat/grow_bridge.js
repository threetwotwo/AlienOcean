// grow_bridge.js: runs Paint's grown-coat solver (grow_rd.js, Paint round 11, ported unchanged) on the creature maker's body.
// Input: argv[2] = a JSON job written by coat/grown.py:
//   { SL, V: flat xyz, F: flat triangles, lab: per-triangle 1 body | 2 fin, PV: flat xyz samples, plab: per-sample 0 | 1 | 2,
//     ext: {x: [...], yc: [...], up: [...], lo: [...]}, arc: {x: [...], per: [...]}, eye: {u, y, z, R} | null, lm: {name: s},
//     ll: {x: [...], f: [...]} | null, layers: [record paint.marks entries of kind "grown"], cache }
// Output: argv[3] = binary: per layer, core (float32 x ns), ring (float32 x ns, zeros when none); argv[3] + ".json" = cells per layer.
"use strict";
const fs = require("fs"), GR = require("./grow_rd.js");
const J = JSON.parse(fs.readFileSync(process.argv[2], "utf8")), out = process.argv[3];
if (J.cache) process.env.GRD_CACHE = J.cache;
const nV = J.V.length / 3, V = []; for (let i = 0; i < nV; i++) V.push([J.V[3 * i], J.V[3 * i + 1], J.V[3 * i + 2]]);
const nF = J.F.length / 3, F = []; for (let f = 0; f < nF; f++) F.push([J.F[3 * f], J.F[3 * f + 1], J.F[3 * f + 2]]);
const ns = J.PV.length / 3, PV = []; for (let i = 0; i < ns; i++) PV.push([J.PV[3 * i], J.PV[3 * i + 1], J.PV[3 * i + 2]]);
const interp = (X, Y, x) => { if (x <= X[0]) return Y[0]; const n = X.length; if (x >= X[n - 1]) return Y[n - 1]; let lo = 0, hi = n - 1; while (hi - lo > 1) { const m = (lo + hi) >> 1; if (X[m] <= x) lo = m; else hi = m; } const t = (x - X[lo]) / (X[hi] - X[lo]); return Y[lo] + t * (Y[hi] - Y[lo]); };
const E = J.ext, extAt = x => ({ yc: interp(E.x, E.yc, x), up: interp(E.x, E.up, x), lo: interp(E.x, E.lo, x) });
// paint.js arcAt: the girth arc at x (model units), with .per(SL) giving it in shares of SL
const arcTab = new Map(), arcAt = J.arc ? x => { const X = J.arc.x, n = X.length; let k = 0; while (k < n - 1 && X[k + 1] <= x) k++; let f = arcTab.get(k); if (f) return f;
  const A = J.arc.a[k], H = J.arc.h, top = A[A.length - 1], bot = A[0], hhU = J.ext.up[k], hhD = J.ext.lo[k];
  f = h => h >= 1 ? top + (h - 1) * hhU : h <= -1 ? bot + (h + 1) * hhD : interp(H, A, h);
  f.per = sc => f["_" + sc] || (f["_" + sc] = (q => f(q) / sc)); arcTab.set(k, f); return f; } : null;
const llF = J.ll ? x => interp(J.ll.x, J.ll.f, x) : null;
const notes = [], meta = [];
const bufs = [];
// argv[4]: this layer alone (a layer is grown from its own record, so layers may grow side by side)
for (const L of process.argv[4] === undefined ? J.layers : [J.layers[+process.argv[4]]]) {
  const t0 = Date.now();
  const r = GR.layer(L, { m: { V, F }, faceLab: f => J.lab[f], solveLab: lb => lb, PV, sampleLab: i => J.plab[i], extAt, arcAt, SL: J.SL, llF, notes,
    lm: nm => J.lm[nm], eye: J.eye, plan: null, planRegions: L.regions !== undefined ? L.regions : (J.regions !== undefined ? J.regions : undefined) });
  const core = Float32Array.from(r.core), ring = r.ring ? Float32Array.from(r.ring) : new Float32Array(ns);
  bufs.push(Buffer.from(core.buffer), Buffer.from(ring.buffer));
  meta.push({ cls: L.class || "spots", cells: r.cells || null, ringCells: r.ringCells || null, ring: !!r.ring, ms: Date.now() - t0, info: r.info || null });
}
fs.writeFileSync(out, Buffer.concat(bufs));
fs.writeFileSync(out + ".json", JSON.stringify({ layers: meta, notes }));
