// Adapter between the Giant Heads tree grower (world/rock/heads/, owner Giant Heads) and the ageing step (world/ageing/age.js).
// A DRAFT for Giant Heads to install: its grower calls this once, after trees.js has written the trees into the field.
//   const AG = o.age && TR ? require("../../ageing/adapters/giant_heads.js").ageTrees(V, G, heads, TR, o, gzE, L.keep_clear) : null;   // after addTrees
//   if (AG && o.colour) AG.tint(mesh);                                                                                              // after the colour steps
// o.age absent or amount 0: nothing is called and the field is bit for bit the same.
// Option: o.age = { record, amount: 1.0, trees: ["head_4"] (omit = all), currentDeg: 200, bySize: true }
// Switches, all optional and all on by default: stumps: false (no stumps), hollows: false (no hollows), notch: false (no undercut foot),
//   patina: false (no colour change at all: mesh.age is still written for Textures and the macro layer).
// bySize: lighter on small trees. Each tree's amount = amount x (its trunk radius / the grove's middle trunk radius) ^ 1.5, held between 0.5 and 1.3 of amount.
const Age = require("./age.js"), fs = require("fs");
function ageTrees(V, G, heads, TR, o, gzE, keepClear) {
  const cfg = o.age; if (!cfg || cfg.amount === 0) return null;
  const rec = JSON.parse(fs.readFileSync(cfg.record)); if (cfg.stumps === false) rec.stubs.count = 0; if (cfg.hollows === false) rec.hollows.count = 0; if (cfg.notch === false) { rec.notch.depth_current = 0; rec.notch.depth_lee = 0; }
  const out = [], free = (x, y) => !(keepClear || []).some(k => Math.hypot(x - k.x, y - k.y) < (k.clear_r || k.open_r));
  const list = []; let n0 = 0; for (const t of TR.trees) { const segs = TR.segs.slice(n0, n0 + t.segs); n0 += t.segs; if (!cfg.trees || cfg.trees.includes(t.id)) list.push({ t, segs, r: Age.trunkSize(segs, gzE).radius }); }
  const rs = list.map(q => q.r).sort((a, b) => a - b), mid = cfg.sizeRef || rs[rs.length >> 1] || 1;
  // which trees lost a limb: only those whose own fork has the widest empty sector, and only a share of the grove (record stubs.chance), never every tree
  const minGap = ((rec.stubs.min_gap_deg || 110) * Math.PI) / 180, gaps = list.map(q => Age.forkGap(q.segs).gap), nSt = rec.stubs.count > 0 ? Math.round((rec.stubs.chance === undefined ? 0.2 : rec.stubs.chance) * list.length) : 0;
  const pick = new Set(gaps.map((gp, n) => [gp, n]).filter(q => q[0] >= minGap).sort((a, b) => b[0] - a[0]).slice(0, nSt).map(q => q[1]));
  list.forEach((q, n) => { q.stump = pick.has(n); });
  for (const { t, segs, r: rT, stump } of list) {
    const amount = cfg.bySize ? +(cfg.amount * Math.min(1.3, Math.max(0.5, (rT / mid) ** 1.5))).toFixed(2) : cfg.amount;
    const h = heads[t.k], r = Age.field(V, G, { segs }, gzE, rec, { amount, seed: (rec.seed | 0) + 13 * h.k, currentDeg: cfg.currentDeg, free, stump, others: out.flatMap(q => q.stubs) });   /* others: stumps already in this grove, so a new one is never like them */
    if (r) { r.id = t.id; r.box = [h.x, h.y, (h.rCap || h.r) * 1.6 + 2]; out.push(r); }
  }
  for (const r of out) r.pinch_filled = fixPinch(V, G, r, o.smooth | 0);
  return out.length ? { record: rec.id, trees: out, tint: mesh => Age.tint(mesh, out, rec, { colour: cfg.patina !== false }) } : null;
}
// The grower's mesher (surface nets on the smoothed field) makes a pinched edge wherever solid touches solid only along a diagonal.
// A carved hollow or an added stub can leave such a touch. This looks at the field as the mesher will see it, round each aged trunk,
// and fills the gap cell so every touch is a face touch (same rule as islets.js "manifold pass"). It only ever adds a little solid.
function fixPinch(V, G, r, smooth) {
  const { nx, ny, nz, cs, xa, ya, z0 } = G, NXY = nx * ny, pts = [[r.box[0], r.box[1], r.trunk.ground]]; for (const h of r.holes) pts.push([h.x, h.y, h.z]); for (const s of r.stubs) pts.push(s.base, s.tip);
  const lo = e => Math.min(...pts.map(p => p[e])) - 2.0, hi = e => Math.max(...pts.map(p => p[e])) + 2.0, cl = (v, n) => Math.max(2, Math.min(n - 4, v));
  const i0 = cl(Math.floor((lo(0) - xa) / cs), nx), i1 = cl(Math.ceil((hi(0) - xa) / cs), nx), j0 = cl(Math.floor((lo(1) - ya) / cs), ny), j1 = cl(Math.ceil((hi(1) - ya) / cs), ny), k0 = cl(Math.floor((lo(2) - z0) / cs), nz), k1 = cl(Math.ceil((hi(2) - z0) / cs), nz);
  const H = smooth + 1, mx = i1 - i0 + 1 + 2 * H, my = j1 - j0 + 1 + 2 * H, mz = k1 - k0 + 1 + 2 * H, MXY = mx * my; let total = 0;
  const gq = (i, j, k) => { const I = i0 - H + i, J = j0 - H + j, K = k0 - H + k; return I < 0 || J < 0 || K < 0 || I >= nx || J >= ny || K >= nz ? -1 : K * NXY + J * nx + I; };
  for (let pass = 0; pass < 8; pass++) {
    let F = new Float32Array(mx * my * mz); for (let k = 0; k < mz; k++) for (let j = 0; j < my; j++) for (let i = 0; i < mx; i++) { const q = gq(i, j, k); F[k * MXY + j * mx + i] = q < 0 ? 0 : Math.max(0, Math.min(1, 0.5 + V[q] / (2 * cs))); }
    for (let p = 0; p < smooth; p++) { const T = F; F = T.slice(); for (let k = 1; k < mz - 1; k++) for (let j = 1; j < my - 1; j++) for (let i = 1; i < mx - 1; i++) { const q = k * MXY + j * mx + i; F[q] = (4 * T[q] + T[q + 1] + T[q - 1] + T[q + mx] + T[q - mx] + T[q + MXY] + T[q - MXY]) / 10; } }
    let n = 0; const on = q => F[q] >= 0.5, put = (i, j, k) => { const q = gq(i, j, k); if (q >= 0 && V[q] < cs) { V[q] = cs; n++; } };
    for (let k = H; k < mz - H - 1; k++) for (let j = H; j < my - H - 1; j++) for (let i = H; i < mx - H - 1; i++) { const q = k * MXY + j * mx + i;
      for (const [a, b, da, db] of [[1, mx, [1, 0, 0], [0, 1, 0]], [1, MXY, [1, 0, 0], [0, 0, 1]], [mx, MXY, [0, 1, 0], [0, 0, 1]]]) { const p0 = on(q), p1 = on(q + a), p2 = on(q + b), p3 = on(q + a + b);
        if (p0 === p3 && p1 === p2 && p0 !== p1) { if (p0) { put(i + da[0], j + da[1], k + da[2]); put(i + db[0], j + db[1], k + db[2]); } else { put(i, j, k); put(i + da[0] + db[0], j + da[1] + db[1], k + da[2] + db[2]); } } } }
    total += n; if (!n) break;
  }
  return total;
}
module.exports = { ageTrees, fixPinch };
