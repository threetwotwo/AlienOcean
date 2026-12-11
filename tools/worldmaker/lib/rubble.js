// Rubble clasts round the Giant Heads forest (level design R7, 11 Dec 2026), grown by a process, not placed:
//   pieces: the Debris maker (lib/debris = pinned copy of life/debris_maker/debris.js) breaks dead reef framework (reef_rock source)
//     into a small library at three breakdown stages (broken, colonised, encrusted), low detail;
//   shedding: each tree drops pieces under its outer crown (more from elders), sizes 0.15-0.5 m (most small);
//   rolling: a piece rolls down the drawn ground's slope and drifts downstream with the current (less the bigger it is), and
//     stops against a trunk's foot or where the ground levels out, so pieces gather in scour hollows and at feet;
//   settling: a piece that would land on another is dropped (no overlaps); it sinks a share of its height into the sand and
//     tilts to the ground. None in the keep-clear discs (cave skylight, curtain crack).
// Frame: layout x east, y north (= -island z), z up. Output alien-ocean/clast-set/1 (see pack()).
const D = require("./debris/debris.js");

function rng(seed) { let a = (seed >>> 0) || 1; return () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

// library: n pieces, each scaled to a horizontal diameter of 1 and resting on z = 0
function library(o) {
  const stages = o.stages || ["broken", "colonised", "encrusted"], out = [];
  for (let v = 0; v < (o.pieces || 9); v++) {
    const m = D.build(D.record("reef_rock"), stages[v % stages.length], { seed: (o.seed || 7) * 101 + v, detail: o.detail || "sketch" });
    const P = Float32Array.from(m.pos), nv = P.length / 3; let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, z0 = 1e9;
    for (let i = 0; i < nv; i++) { x0 = Math.min(x0, P[3 * i]); x1 = Math.max(x1, P[3 * i]); y0 = Math.min(y0, P[3 * i + 1]); y1 = Math.max(y1, P[3 * i + 1]); z0 = Math.min(z0, P[3 * i + 2]); }
    const s = 1 / Math.max(x1 - x0, y1 - y0), cx = (x0 + x1) / 2, cy = (y0 + y1) / 2; let h = 0;
    for (let i = 0; i < nv; i++) { P[3 * i] = (P[3 * i] - cx) * s; P[3 * i + 1] = (P[3 * i + 1] - cy) * s; P[3 * i + 2] = (P[3 * i + 2] - z0) * s; h = Math.max(h, P[3 * i + 2]); }
    const col = new Uint8Array(nv * 3); for (let i = 0; i < nv; i++) for (let e = 0; e < 3; e++) col[3 * i + e] = m.col[4 * i + e];
    out.push({ stage: stages[v % stages.length], pos: P, nor: Float32Array.from(m.nrm), col, idx: Uint32Array.from(m.idx), h });
  }
  return out;
}

function grow(gz, L, feet, lib, o) {
  o = Object.assign({ seed: 7, density: 0.6, size: [0.15, 0.5], bury: [0.2, 0.4], current_from_deg: 90, drift: 0.35, steps: 60 }, o || {});
  const r = rng(o.seed * 7919 + 3), F = Object.fromEntries(feet.trees.map(t => [t.id, t])), T = L.heads.map(h => Object.assign({}, h, F[h.id] || {}));
  const dx = -Math.sin(o.current_from_deg * Math.PI / 180), dy = -Math.cos(o.current_from_deg * Math.PI / 180);   // downstream unit vector
  const clear = (L.keep_clear || []).map(k => [k.x, k.y, k.open_r + 1]), grid = new Map(), cs = 0.5, out = [];
  const near = (x, y, d) => { const i = Math.floor(x / cs), j = Math.floor(y / cs); for (let b = -2; b <= 2; b++) for (let a = -2; a <= 2; a++) for (const q of grid.get((i + a) + "," + (j + b)) || []) if (Math.hypot(q.x - x, q.y - y) < 0.5 * (q.d + d) * (o.touch || 0.75)) return true; return false; };
  const grad = (x, y) => [(gz(x + 0.5, y) - gz(x - 0.5, y)), (gz(x, y + 0.5) - gz(x, y - 0.5))];
  for (const t of T) {
    const n = Math.round(o.density * t.r * t.r * (t.elder ? 1.5 : 1) * (0.8 + 0.4 * r()));
    for (let k = 0; k < n; k++) {
      const a = 2 * Math.PI * r(), rad = t.r * (0.5 + 0.55 * r()), d = o.size[0] + (o.size[1] - o.size[0]) * Math.pow(r(), 2.2);
      let x = t.x + rad * Math.cos(a), y = t.y + rad * Math.sin(a);
      for (let s = 0; s < o.steps; s++) {   // roll: downslope plus current drift (smaller pieces drift further)
        const [gx, gy] = grad(x, y), vx = -gx * 0.6 + dx * o.drift * 0.15 / (d + 0.1) * (0.5 + r()), vy = -gy * 0.6 + dy * o.drift * 0.15 / (d + 0.1) * (0.5 + r());
        const v = Math.hypot(vx, vy); if (v < 0.04) break; const st = Math.min(0.25, v);
        let nx = x + vx / v * st, ny = y + vy / v * st, hit = false;
        for (const u of T) { const q = Math.hypot(nx - u.x, ny - u.y), stop = (u.base_r || 2) + d / 2; if (q < stop) { nx = u.x + (nx - u.x) / q * stop; ny = u.y + (ny - u.y) / q * stop; hit = true; } }
        x = nx; y = ny; if (hit) break;
      }
      if (clear.some(([cx, cy, cr]) => Math.hypot(x - cx, y - cy) < cr)) continue;
      if (near(x, y, d)) continue;
      // open sand keeps few stones: current and burrowers bury or carry them off (critic r7: trails across bright sand)
      if (o.sub && o.sub[(Math.round(-y + 299.5) * o.N + Math.round(x + 299.5)) * 4] === 0 && r() > (o.sand_keep == null ? 0.2 : o.sand_keep)) continue;
      const li = Math.floor(r() * lib.length), h = lib[li].h * d, [gx, gy] = grad(x, y), nl = Math.hypot(gx, gy, 1);
      const c = { li, x, y, z: gz(x, y) - (o.bury[0] + (o.bury[1] - o.bury[0]) * r()) * h, yaw: 2 * Math.PI * r(), d, h, n: [-gx / nl, -gy / nl, 1 / nl] };
      out.push(c); const key = Math.floor(x / cs) + "," + Math.floor(y / cs); if (!grid.has(key)) grid.set(key, []); grid.get(key).push(c);
    }
  }
  return out;
}

// 'AOCL', u32 library count; per piece: u32 nv, u32 nt, f32 positions (unit diameter, resting on z 0), f32 normals, u32 indices
// (counter-clockwise from outside), u8 rgb per vertex padded to 4; then u32 clast count; per clast 9 x f32: piece, x, y, z (base),
// yaw (rad, about the ground normal), diameter (m), normal x, y, z (ground normal: the piece's up)
function pack(lib, cl) {
  const parts = []; const h = Buffer.alloc(8); h.write("AOCL", 0); h.writeUInt32LE(lib.length, 4); parts.push(h);
  for (const p of lib) { const nv = p.pos.length / 3, nt = p.idx.length / 3, pad = (4 - (nv * 3) % 4) % 4, b = Buffer.alloc(8 + nv * 24 + nt * 12 + nv * 3 + pad); b.writeUInt32LE(nv, 0); b.writeUInt32LE(nt, 4); let o = 8;
    Buffer.from(p.pos.buffer, p.pos.byteOffset, p.pos.byteLength).copy(b, o); o += nv * 12; Buffer.from(p.nor.buffer, p.nor.byteOffset, p.nor.byteLength).copy(b, o); o += nv * 12;
    Buffer.from(p.idx.buffer, p.idx.byteOffset, p.idx.byteLength).copy(b, o); o += nt * 12; Buffer.from(p.col.buffer, p.col.byteOffset, p.col.byteLength).copy(b, o); parts.push(b); }
  const c = Buffer.alloc(4 + cl.length * 36); c.writeUInt32LE(cl.length, 0);
  cl.forEach((q, k) => { const o = 4 + 36 * k; [q.li, q.x, q.y, q.z, q.yaw, q.d, q.n[0], q.n[1], q.n[2]].forEach((v, e) => c.writeFloatLE(v, o + 4 * e)); }); parts.push(c);
  return Buffer.concat(parts);
}

// R7 measures: count, sizes, where they lie (substrate zone under each), none in keep-clear, none floating
function measure(cl, lib, L, sub, N, gz) {
  const zc = {}; let clear = 0, floating = 0, tris = 0; const clr = (L.keep_clear || []).map(k => [k.x, k.y, k.open_r]);
  for (const q of cl) { const k = (Math.round(-q.y + 299.5) * N + Math.round(q.x + 299.5)) * 4; zc[sub[k]] = (zc[sub[k]] || 0) + 1;
    if (clr.some(([x, y, r]) => Math.hypot(q.x - x, q.y - y) < r)) clear++; if (q.z > gz(q.x, q.y) + 0.01) floating++; tris += lib[q.li].idx.length / 3; }
  const n = cl.length, ds = cl.map(q => q.d).sort((a, b) => a - b);
  return { clasts: n, d_p10_p50_p90: n ? [ds[Math.floor(0.1 * (n - 1))], ds[Math.floor(0.5 * (n - 1))], ds[Math.floor(0.9 * (n - 1))]].map(v => +v.toFixed(2)) : null,
    on_rubble_or_framework: n ? +(((zc[2] || 0) + (zc[4] || 0)) / n).toFixed(2) : 0, on_sand: n ? +((zc[0] || 0) / n).toFixed(2) : 0, in_keep_clear: clear, floating, tris_all: tris };
}

module.exports = { library, grow, pack, measure };
