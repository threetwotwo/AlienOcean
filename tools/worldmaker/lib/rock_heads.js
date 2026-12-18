// Giant Heads place stage (level design thread, 11 Dec 2026, round 5). Ports the approved Unreal-era forest builder (Giant Heads
// thread, v56 = Gary's "Keep v56" 12 Nov 13:09Z: 37 coral trees on layout v9g) unchanged from the 27 Nov archive
// (archive/ue_era/world.tar.gz: world/rock/heads/*.js) into lib/heads/, and grows it on the build's OWN drawn ground instead of the
// Unreal engine bake. Frame: layout x east, y north (= -island z), z up, sea level 0 (the same frame as rock_wall.js).
// Output: alien-ocean/coral-mesh/1 pieces: lod 0 = the builder's mesh as approved (near), lod 1 = QEM-decimated (far + collision).
const path = require("path"), { fbm3 } = require("./heads/islets.js");
const Heads = require("./heads/heads.js"), Ground = require("./heads/ground.js"), { decimate } = require("./heads/decimate.js");

function grow(gz, opts, layoutFile) {
  Ground.set(gz);
  const o = Object.assign({}, opts, { layout: layoutFile });
  if (o.age) o.age = Object.assign({}, o.age, { record: path.join(__dirname, "heads/giant_coral_tree.json") });
  return Heads.grow(o);
}

// one mesh view: positions, normals, rgb, age, tip, indices (typed)
function view(m) {
  const nv = m.pos.length / 3;
  return { pos: Float32Array.from(m.pos), nor: Float32Array.from(m.nor), col: Uint8Array.from(m.col), age: m.age ? Uint8Array.from(m.age) : new Uint8Array(nv),
    tip: m.tip ? Uint8Array.from(m.tip) : new Uint8Array(nv), idx: Uint32Array.from(m.idx) };
}

// far level: QEM decimate (open rims frozen), normals from faces, colour/age/tip from the nearest lod 0 vertex (0.5 m hash)
function lod1(m, ratio) {
  const nt0 = m.idx.length / 3, nv0 = m.pos.length / 3, E = new Map();
  for (let t = 0; t < m.idx.length; t += 3) for (let e = 0; e < 3; e++) { const a = m.idx[t + e], b = m.idx[t + (e + 1) % 3], k = a < b ? a * 4294967296 + b : b * 4294967296 + a; E.set(k, (E.get(k) || 0) + 1); }
  const fr = new Uint8Array(nv0); for (const [k, c] of E) if (c === 1) { fr[Math.floor(k / 4294967296)] = 1; fr[k % 4294967296] = 1; }
  const r = decimate(m.pos, m.idx, Math.round(nt0 * ratio), 3, fr), used = new Int32Array(r.P.length / 3).fill(-1); let n = 0;
  for (const v of r.I) if (used[v] < 0) used[v] = n++;
  const pos = new Float32Array(n * 3), idx = new Uint32Array(r.I.length);
  for (let v = 0; v < used.length; v++) if (used[v] >= 0) for (let e = 0; e < 3; e++) pos[used[v] * 3 + e] = r.P[v * 3 + e];
  for (let q = 0; q < r.I.length; q++) idx[q] = used[r.I[q]];
  const nor = new Float32Array(n * 3);
  for (let t = 0; t < idx.length; t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3, ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], wx = pos[c] - pos[a], wy = pos[c + 1] - pos[a + 1], wz = pos[c + 2] - pos[a + 2];
    const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx; for (const p of [a, b, c]) { nor[p] += nx; nor[p + 1] += ny; nor[p + 2] += nz; } }
  for (let v = 0; v < n; v++) { const l = Math.hypot(nor[3 * v], nor[3 * v + 1], nor[3 * v + 2]) || 1; nor[3 * v] /= l; nor[3 * v + 1] /= l; nor[3 * v + 2] /= l; }
  const S = 0.5, key = (x, y, z) => Math.floor(x / S) + "," + Math.floor(y / S) + "," + Math.floor(z / S), Hm = new Map();
  for (let v = 0; v < nv0; v++) { const k = key(m.pos[3 * v], m.pos[3 * v + 1], m.pos[3 * v + 2]); let l = Hm.get(k); if (!l) Hm.set(k, l = []); l.push(v); }
  const col = new Uint8Array(n * 3), age = new Uint8Array(n), tip = new Uint8Array(n);
  for (let v = 0; v < n; v++) { const x = pos[3 * v], y = pos[3 * v + 1], z = pos[3 * v + 2], i = Math.floor(x / S), j = Math.floor(y / S), k = Math.floor(z / S); let best = -1, bd = 1e9;
    for (let c = -1; c <= 1; c++) for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) for (const u of Hm.get((i + a) + "," + (j + b) + "," + (k + c)) || []) { const d = (m.pos[3 * u] - x) ** 2 + (m.pos[3 * u + 1] - y) ** 2 + (m.pos[3 * u + 2] - z) ** 2; if (d < bd) { bd = d; best = u; } }
    if (best >= 0) { for (let e = 0; e < 3; e++) col[3 * v + e] = m.col[3 * best + e]; age[v] = m.age[best]; tip[v] = m.tip[best]; } }
  return { pos, nor, col, age, tip, idx };
}

// pieces on a square tile grid (island m): each triangle goes to the tile of its centroid; vertices re-indexed with their attributes
function split(m, tile) {
  const out = new Map(), nt = m.idx.length / 3;
  for (let t = 0; t < nt; t++) { const a = m.idx[3 * t], b = m.idx[3 * t + 1], c = m.idx[3 * t + 2];
    const tx = Math.floor((m.pos[3 * a] + m.pos[3 * b] + m.pos[3 * c]) / 3 / tile), ty = Math.floor((m.pos[3 * a + 1] + m.pos[3 * b + 1] + m.pos[3 * c + 1]) / 3 / tile), key = tx + "_" + ty;
    let p = out.get(key); if (!p) { p = { tx, ty, map: new Map(), v: [], idx: [] }; out.set(key, p); }
    for (const v of [a, b, c]) { let u = p.map.get(v); if (u === undefined) { u = p.v.length; p.map.set(v, u); p.v.push(v); } p.idx.push(u); } }
  return [...out.values()].sort((a, b) => a.tx - b.tx || a.ty - b.ty).map(p => { const n = p.v.length, q = { tx: p.tx, ty: p.ty, pos: new Float32Array(n * 3), nor: new Float32Array(n * 3), col: new Uint8Array(n * 3), age: new Uint8Array(n), tip: new Uint8Array(n), idx: Uint32Array.from(p.idx) };
    p.v.forEach((v, u) => { for (let e = 0; e < 3; e++) { q.pos[3 * u + e] = m.pos[3 * v + e]; q.nor[3 * u + e] = m.nor[3 * v + e]; q.col[3 * u + e] = m.col[3 * v + e]; } q.age[u] = m.age[v]; q.tip[u] = m.tip[v]; }); return q; });
}

// 'AOCM', u32 piece count, per piece: i32 lod, tx, ty, u32 nv, nt, f32 positions, f32 normals, u32 indices, u8 x4 per vertex (r, g, b, age), u8 tip per vertex padded to 4
function pack(levels, tile) {
  const parts = [], pieces = [];
  for (const [lod, m] of levels) for (const pc of split(m, tile)) { const nv = pc.pos.length / 3, nt = pc.idx.length / 3, pad = (4 - nv % 4) % 4, b = Buffer.alloc(20 + nv * 24 + nt * 12 + nv * 4 + nv + pad);
    b.writeInt32LE(lod, 0); b.writeInt32LE(pc.tx, 4); b.writeInt32LE(pc.ty, 8); b.writeUInt32LE(nv, 12); b.writeUInt32LE(nt, 16); let o = 20;
    Buffer.from(pc.pos.buffer, pc.pos.byteOffset, pc.pos.byteLength).copy(b, o); o += nv * 12;
    Buffer.from(pc.nor.buffer, pc.nor.byteOffset, pc.nor.byteLength).copy(b, o); o += nv * 12;
    Buffer.from(pc.idx.buffer, pc.idx.byteOffset, pc.idx.byteLength).copy(b, o); o += nt * 12;
    for (let v = 0; v < nv; v++, o += 4) { b[o] = pc.col[3 * v]; b[o + 1] = pc.col[3 * v + 1]; b[o + 2] = pc.col[3 * v + 2]; b[o + 3] = pc.age[v]; }
    for (let v = 0; v < nv; v++, o++) b[o] = pc.tip[v];
    parts.push(b); pieces.push({ lod, tx: pc.tx, ty: pc.ty, tris: nt }); }
  const head = Buffer.alloc(8); head.write("AOCM", 0); head.writeUInt32LE(parts.length, 4);
  return { bytes: Buffer.concat([head, ...parts]), pieces };
}

// pass-check measures (R5 H3-H5, H8): trunks meet the drawn ground, keep-clear discs open, nothing above the low-water cap, colour range
function measure(m, gz, L) {
  const P = m.pos, nv = P.length / 3, trees = L.heads, seat = trees.map(() => 1e9);
  let zmax = -1e9, inClear = 0; const clear = L.keep_clear || [];
  for (let v = 0; v < nv; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2]; zmax = Math.max(zmax, z);
    for (let k = 0; k < trees.length; k++) { const t = trees[k]; if (Math.hypot(x - t.x, y - t.y) < 1.0) seat[k] = Math.min(seat[k], z - gz(x, y)); }
    for (const c of clear) if (Math.hypot(x - c.x, y - c.y) < c.open_r && z > gz(x, y) + 0.3) inClear++; }
  const lin = c => { c /= 255; return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4; }, Ls = [];
  for (let v = 0; v < nv; v += 7) { const Y = 0.2126 * lin(m.col[3 * v]) + 0.7152 * lin(m.col[3 * v + 1]) + 0.0722 * lin(m.col[3 * v + 2]); Ls.push(Y > 0.008856 ? 116 * Math.cbrt(Y) - 16 : 903.3 * Y); }
  Ls.sort((a, b) => a - b); const q = f => +Ls[Math.floor(f * (Ls.length - 1))].toFixed(1);
  const floating = seat.map((s, k) => [trees[k].id, +s.toFixed(2)]).filter(s => s[1] > 0);
  return { trees: trees.length, floating_trunks: floating, keep_clear_verts: inClear, z_max: +zmax.toFixed(2), hls_z: L.hls_z, lstar_p05_p50_p95: [q(0.05), q(0.5), q(0.95)] };
}

// R6 the ground under the forest, from the forest's own causes (before the trees grow, so they seat on it). Island grid edits
// (1 m, row = +z south) and substrate cells:
//   platform: centuries of shed limbs and dead framework under each clump of crowns bind into a low rubble platform (raised,
//     reef-flat rubble, shaded by the canopy); aisles and the bay between clumps stay lagoon sand
//   moat: the current (from current_from_deg, compass) scours a hollow round each spreading foot, deepest up-current, bare hard
//     framework in its floor; none within keep_m of a cave opening (thin roofs)
//   apron: limbs fall at the drip line and roll downstream: a rubble ring with a sand film
// G = { N, cell, x0 (island x of col 0), h: Float32Array heights m, sub: Buffer rgba } edited in place; returns measures
function ground(G, L, feet, g) {
  g = Object.assign({ platform_m: 0.5, moat_m: 0.7, moat_w: 2.2, apron_m: 3.0, apron_w: 2.5, keep_m: 6, current_from_deg: 90 }, g || {});
  const N = G.N, cell = G.cell, ca = Math.sin(g.current_from_deg * Math.PI / 180), sa = Math.cos(g.current_from_deg * Math.PI / 180);   // unit vector TOWARD the current's source (compass: 90 = east = +x)
  const F = Object.fromEntries(feet.trees.map(t => [t.id, t])), T = L.heads.map(h => Object.assign({}, h, F[h.id] || {}));
  const sm = t => { t = Math.min(Math.max(t, 0), 1); return t * t * (3 - 2 * t); };
  let xa = 1e9, xb = -1e9, ya = 1e9, yb = -1e9; for (const t of T) { xa = Math.min(xa, t.x - t.r - 12); xb = Math.max(xb, t.x + t.r + 12); ya = Math.min(ya, t.y - t.r - 12); yb = Math.max(yb, t.y + t.r + 12); }
  const c0 = Math.floor((xa - G.x0) / cell), c1 = Math.ceil((xb - G.x0) / cell), nx = c1 - c0 + 1, ny = Math.ceil(yb - ya) + 1;
  // crown cover on a 1 m plan (layout frame), then a 3 m box blur = the clump field
  const C = new Float32Array(nx * ny), X = i => G.x0 + (c0 + i) * cell, Y = j => ya + j;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { let c = 0; for (const t of T) c = Math.max(c, sm((t.r + 1.5 - Math.hypot(X(i) - t.x, Y(j) - t.y)) / (0.2 * t.r + 1.5))); C[j * nx + i] = c; }
  const B = new Float32Array(nx * ny), R = 3;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { let s = 0, n = 0; for (let b = -R; b <= R; b++) for (let a = -R; a <= R; a++) { const ii = i + a, jj = j + b; if (ii >= 0 && jj >= 0 && ii < nx && jj < ny) { s += C[jj * nx + ii]; n++; } } B[j * nx + i] = s / n; }
  const open = (L.keep_clear || []).map(k => [k.x, k.y, k.open_r]);
  let cells = 0, moatMax = 0;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    const x = X(i), y = Y(j), col = c0 + i, row = Math.round(-y - G.x0); if (col < 0 || row < 0 || col >= N || row >= N) continue;
    const P = sm((B[j * nx + i] - 0.3) / 0.45);
    let dO = 1e9; for (const [ox, oy, orr] of open) dO = Math.min(dO, Math.hypot(x - ox, y - oy) - orr);
    const keep = sm((dO - g.keep_m) / 4);
    let moat = 0, apron = 0;
    for (const t of T) { const dx = x - t.x, dy = y - t.y, q = Math.hypot(dx, dy), foot = t.base_r || 2; if (q > foot + 12) continue;
      const up = (dx * ca + dy * sa) / Math.max(q, 1e-3), qq = q - foot;
      if (qq > -0.5) moat = Math.max(moat, Math.exp(-Math.pow(Math.max(qq, 0) / g.moat_w, 2)) * (0.55 + 0.45 * up) * sm((qq + 0.5) / 0.8));
      apron = Math.max(apron, Math.exp(-Math.pow((q - (t.r * 0.85)) / g.apron_w, 2)) * (0.6 - 0.4 * up) + Math.exp(-Math.pow((qq - g.apron_m) / g.apron_w, 2)) * (0.6 - 0.4 * up)); }
    moat *= keep; apron = Math.min(apron, 1) * (1 - moat);
    // patchiness at two scales (rubble gathers in lows and against feet, sand blows across in streaks along the current)
    const nz = 0.6 * fbm3(x, y, 0, 9, 301, 3) + 0.4 * fbm3(x * 0.5, y * 1.6, 0, 4, 302, 2);   // ~ -0.5..0.5, stretched across-current
    const dz = g.platform_m * P - g.moat_m * moat; if (Math.abs(dz) < 0.005 && apron < 0.05 && P < 0.05) continue;
    const k = row * N + col; G.h[k] += dz; moatMax = Math.max(moatMax, g.moat_m * moat); cells++;
    // substrate: zone (0 lagoon, 2 reef flat = rubble, 4 = bare framework), loose x 2/255 m, hard, shelter (canopy shade)
    const o = k * 4, rub = Math.max(P * (0.75 + 1.2 * nz), apron * (0.8 + nz));
    if (moat > 0.35) { G.sub[o] = 4; G.sub[o + 1] = 0; G.sub[o + 2] = Math.round(255 * Math.min(1, 0.6 + moat * 0.4)); }
    else if (rub > 0.55) { G.sub[o] = 2; G.sub[o + 1] = Math.round(0.12 / 2 * 255 * (1 - P)); G.sub[o + 2] = Math.round(255 * (0.45 + 0.3 * P)); }
    G.sub[o + 3] = Math.max(G.sub[o + 3], Math.round(255 * C[j * nx + i] * 0.8)); }
  return { cells, moat_max_m: +moatMax.toFixed(2), platform_m: g.platform_m };
}

// R6 measures on the drawn ground: moat depth per trunk (lowest point of the up-current ring foot..foot+3 m below the ground
// 9 m up-current), rubble / framework / sand areas over the forest box
function groundMeasure(gz, L, feet, g, sub, N) {
  g = Object.assign({ current_from_deg: 90, keep_m: 6 }, g || {});
  const ca = Math.sin(g.current_from_deg * Math.PI / 180), sa = Math.cos(g.current_from_deg * Math.PI / 180), F = Object.fromEntries(feet.trees.map(t => [t.id, t]));
  const open = (L.keep_clear || []).map(k => [k.x, k.y, k.open_r]), depths = [];
  for (const h of L.heads) { const t = F[h.id], foot = t.base_r || 2; let dO = 1e9; for (const [ox, oy, orr] of open) dO = Math.min(dO, Math.hypot(h.x - ox, h.y - oy) - orr - foot); if (dO < g.keep_m + 4) continue;
    let lo = 1e9; for (let a = -60; a <= 60; a += 10) for (let q = foot; q <= foot + 3; q += 0.5) { const an = Math.atan2(sa, ca) + a * Math.PI / 180; lo = Math.min(lo, gz(h.x + q * Math.cos(an), h.y + q * Math.sin(an))); }
    depths.push(+(gz(h.x + (foot + 9) * ca, h.y + (foot + 9) * sa) - lo).toFixed(2)); }
  depths.sort((a, b) => a - b);
  let xa = 1e9, xb = -1e9, ya = 1e9, yb = -1e9; for (const h of L.heads) { xa = Math.min(xa, h.x - h.r); xb = Math.max(xb, h.x + h.r); ya = Math.min(ya, h.y - h.r); yb = Math.max(yb, h.y + h.r); }
  const zc = {}; let n = 0;
  for (let y = Math.ceil(ya); y <= yb; y++) for (let x = Math.ceil(xa); x <= xb; x++) { const k = (Math.round(-y + 299.5) * N + Math.round(x + 299.5)) * 4; zc[sub[k]] = (zc[sub[k]] || 0) + 1; n++; }
  return { moat_depth_p10_p50: depths.length ? [depths[Math.floor(0.1 * (depths.length - 1))], depths[Math.floor(0.5 * (depths.length - 1))]] : null, moat_trunks: depths.length,
    box_m2: n, rubble_m2: zc[2] || 0, framework_m2: zc[4] || 0, sand_share: +((zc[0] || 0) / n).toFixed(2) };
}

module.exports = { ground, groundMeasure, grow, view, lod1, split, pack, measure };
