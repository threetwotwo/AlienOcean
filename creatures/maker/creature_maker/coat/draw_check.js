// draw_check.js (checks.py CT6): is the grown coat's point sample local? argv[2] = JSON {V: flat xyz, F: flat triangles (the coat's skin,
// solver units), h, seed, x_head (solver units), fault}. Samples the skin as grow_rd.js does, then again with every vertex ahead of x_head
// moved (the head widened 3 %), and reports how many points more than margin behind the moved skin differ and whether they keep their order (the solve's
// summation order) and their own seeds (grow_rd.js pointRand).
"use strict";
const fs = require("fs"), GR = require("./grow_rd.js");
const J = JSON.parse(fs.readFileSync(process.argv[2], "utf8")), V = Float64Array.from(J.V), T = Int32Array.from(J.F), V2 = Float64Array.from(V);
for (let i = 0; i < V.length / 3; i++) if (V[3 * i] < J.x_head) { const w = (J.x_head - V[3 * i]) / J.x_head; V2[3 * i + 1] *= 1 + 0.03 * w; V2[3 * i + 2] *= 1 + 0.03 * w; }
// the moved skin reaches as far back as the last vertex of any triangle with a moved corner (a coarse cage's triangles span a few % SL)
let xm = J.x_head; for (let t = 0; t < T.length / 3; t++) { const c = [T[3 * t], T[3 * t + 1], T[3 * t + 2]]; if (c.some(i => V[3 * i] < J.x_head)) for (const i of c) xm = Math.max(xm, V[3 * i]); }
const A = GR.bluePoints(V, T, J.h, J.seed, J.fault), B = GR.bluePoints(V2, T, J.h, J.seed, J.fault), x0 = xm + J.margin;
const keys = Q => { const o = []; for (let i = 0; i < Q.n; i++) if (Q.P[3 * i] > x0) o.push(Q.P[3 * i] + "," + Q.P[3 * i + 1] + "," + Q.P[3 * i + 2] + "," + GR.pointRand(Q.P, i, J.seed, 2).toFixed(12)); return o; };
const ka = keys(A), kb = keys(B), sb = new Set(kb); let diff = 0; for (const k of ka) if (!sb.has(k)) diff++; diff += Math.max(0, kb.length - (ka.length - diff));
fs.writeFileSync(process.argv[3], JSON.stringify({ x_moved: xm, n: [A.n, B.n], behind: [ka.length, kb.length], differ: diff, order_same: diff === 0 && ka.join("|") === kb.join("|") }));
