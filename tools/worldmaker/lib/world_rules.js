// World rules (level design, 13 Dec 2026): the v8 key-frame WORLD_RULES (plans/look/v8/WORLD_RULES.md v0.1, coherence lead) as
// measurable checks, one checker for every layout: a lagoon dress manifest (key-frame frame, pieces resolved to their glb) or
// World Maker's own outputs. Rules here: R1 islands in sand, R2 column fill, R3 tiers (R8, R9, R12, R13 follow).
// Frame: Godot-local (x right, y up, z = -forward), floor y = 0, surface y = depth (lagoon 2.4 m, Gary's pick).
"use strict";
const fs = require("fs"), path = require("path"), G = require("./glb.js");

const ROLE = p => p.startsWith("SB_Skirt") ? "skirt" : p.startsWith("SB_") ? "rock" : /seagrass|grass/.test(p) ? "grass" : /rubble/.test(p) ? "rubble" : "coral";

// a dress manifest -> forms [{name, role, pos (Godot local, placed), idx, top, base}] + cams
function fromManifest(file, piecesDir) {
  const M = JSON.parse(fs.readFileSync(file, "utf8")), cache = new Map(), forms = [];
  const get = p => { if (!cache.has(p)) { const f = path.join(piecesDir, p + ".glb"); cache.set(p, fs.existsSync(f) ? G.read(f) : null); } return cache.get(p); };
  for (const it of M.items) for (const p of [it.p].concat(it.with ? [].concat(it.with) : [])) {
    const g = get(p); if (!g) continue; let role = ROLE(p);
    if (role === "rock" && [].concat(it.with || []).some(w => /bank/.test(w))) role = "pavement";   // the low patch rock with a bank skirt is pavement, not a structure rock (lead, 13 Dec)
    if (role === "grass" || role === "skirt" || role === "rubble") continue;
    const th = it.rot || 0, c = Math.cos(th), s = Math.sin(th), k = it.s || 1, [x, y, z] = it.at, pos = new Float32Array(g.pos.length);
    let top = -1e9, base = 1e9;
    for (let v = 0; v < g.pos.length; v += 3) { const px = g.pos[v] * k, py = g.pos[v + 1] * k, pz = g.pos[v + 2] * k;
      pos[v] = c * px + s * pz + x; pos[v + 1] = py + z; pos[v + 2] = -s * px + c * pz - y; top = Math.max(top, pos[v + 1]); base = Math.min(base, pos[v + 1]); }
    if (g.idx.length) forms.push({ name: p, role, pos, idx: g.idx, top, base }); }
  const cams = Object.entries(M.cams || {}).map(([name, c]) => ({ name, at: [c.at[0], c.at[2], -c.at[1]], look: [c.look[0], c.look[2], -c.look[1]], vfov: c.vfov || 50 }));
  return { forms, cams, name: M.name, depth: M.water_z || 2.4, flow: M.flow };
}

// plan raster (0.1 m) of everything standing above the floor (y > lift)
function plan(forms, cs, lift) {
  let x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9;
  for (const f of forms) for (let v = 0; v < f.pos.length; v += 3) { x0 = Math.min(x0, f.pos[v]); x1 = Math.max(x1, f.pos[v]); z0 = Math.min(z0, f.pos[v + 2]); z1 = Math.max(z1, f.pos[v + 2]); }
  x0 -= 4; z0 -= 4; x1 += 4; z1 += 4;
  const nx = Math.ceil((x1 - x0) / cs), nz = Math.ceil((z1 - z0) / cs), R = new Int16Array(nx * nz).fill(-1);
  forms.forEach((f, fi) => { const P = f.pos, I = f.idx;
    for (let t = 0; t < I.length; t += 3) { const a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2]; if (Math.max(P[a + 1], P[b + 1], P[c + 1]) < lift) continue;
      const ax = (P[a] - x0) / cs, az = (P[a + 2] - z0) / cs, bx = (P[b] - x0) / cs, bz = (P[b + 2] - z0) / cs, cx = (P[c] - x0) / cs, cz = (P[c + 2] - z0) / cs;
      const i0 = Math.max(0, Math.floor(Math.min(ax, bx, cx))), i1 = Math.min(nx - 1, Math.ceil(Math.max(ax, bx, cx))), j0 = Math.max(0, Math.floor(Math.min(az, bz, cz))), j1 = Math.min(nz - 1, Math.ceil(Math.max(az, bz, cz)));
      const d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz); if (Math.abs(d) < 1e-9) continue;
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const px = i + 0.5, pz = j + 0.5, u = ((bz - cz) * (px - cx) + (cx - bx) * (pz - cz)) / d, w = ((cz - az) * (px - cx) + (ax - cx) * (pz - cz)) / d;
        if (u >= -0.02 && w >= -0.02 && u + w <= 1.02) R[j * nx + i] = fi; } } });
  return { R, nx, nz, cs, x0, z0 };
}

// R1 islands in sand: cover 15-25 % per 40 m cell (cells at least half inside the layout), clusters 4-10 m across, lanes >= 3 m
function r1(forms, o) {
  o = Object.assign({ cs: 0.1, lift: 0.05, cell: 40, cover: [0.15, 0.25], size: [4, 10], lane: 3, join: 0.5 }, o || {});
  const pl = plan(forms, o.cs, o.lift), { R, nx, nz, cs } = pl, N = nx * nz;
  const on = new Uint8Array(N); for (let k = 0; k < N; k++) on[k] = R[k] >= 0 ? 1 : 0;
  // clusters: covered cells joined across gaps < join m (dilate by join/2)
  const rr = Math.round(o.join / 2 / cs), dil = new Uint8Array(N);
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) if (on[j * nx + i]) for (let dj = -rr; dj <= rr; dj++) for (let di = -rr; di <= rr; di++) { const a = i + di, b = j + dj; if (a >= 0 && b >= 0 && a < nx && b < nz && di * di + dj * dj <= rr * rr) dil[b * nx + a] = 1; }
  const lab = new Int32Array(N).fill(-1), cl = [];
  for (let k = 0; k < N; k++) { if (!dil[k] || lab[k] >= 0) continue; const id = cl.length, st = [k]; lab[k] = id; let i0 = 1e9, i1 = -1e9, j0 = 1e9, j1 = -1e9, area = 0, cells = [];
    while (st.length) { const q = st.pop(), i = q % nx, j = (q - i) / nx; if (on[q]) { area++; i0 = Math.min(i0, i); i1 = Math.max(i1, i); j0 = Math.min(j0, j); j1 = Math.max(j1, j); cells.push(q); }
      for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, b = j + dj; if (a < 0 || b < 0 || a >= nx || b >= nz) continue; const p = b * nx + a; if (dil[p] && lab[p] < 0) { lab[p] = id; st.push(p); } } }
    if (area) cl.push({ id, area: area * cs * cs, across: Math.max(i1 - i0 + 1, j1 - j0 + 1) * cs, cells }); }
  // lanes: the narrowest sand gap between two different clusters (sampled on cluster edges)
  let lanes = [];
  if (cl.length > 1) { const edge = c => c.cells.filter(q => { const i = q % nx, j = (q - i) / nx; return [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([di, dj]) => { const a = i + di, b = j + dj; return a < 0 || b < 0 || a >= nx || b >= nz || !on[b * nx + a]; }); }).filter((_, n) => n % 3 === 0);
    const E = cl.map(edge);
    for (let a = 0; a < cl.length; a++) for (let b = a + 1; b < cl.length; b++) { let m = 1e9; for (const p of E[a]) { const pi = p % nx, pj = (p - pi) / nx; for (const q of E[b]) { const qi = q % nx, qj = (q - qi) / nx, d = Math.hypot(pi - qi, pj - qj) * cs; if (d < m) m = d; } } lanes.push(m); } }
  // cover per cell: the layout's own extent when it is smaller than one cell
  const W = nx * cs, H = nz * cs, cw = Math.min(o.cell, W), ch = Math.min(o.cell, H), cells = [];
  for (let cz = 0; cz + ch * 0.5 <= H + 1e-6; cz += ch) for (let cx = 0; cx + cw * 0.5 <= W + 1e-6; cx += cw) { let n = 0, c = 0;
    for (let j = Math.floor(cz / cs); j < Math.min(nz, Math.floor((cz + ch) / cs)); j++) for (let i = Math.floor(cx / cs); i < Math.min(nx, Math.floor((cx + cw) / cs)); i++) { n++; c += on[j * nx + i]; }
    if (n) cells.push(c / n); }
  const big = cl.filter(c => c.area >= 1.0), sizesOk = big.filter(c => c.across >= o.size[0] && c.across <= o.size[1]).length, narrow = lanes.filter(d => d < o.lane).length;
  const pass = cells.every(c => c >= o.cover[0] && c <= o.cover[1]) && big.length > 0 && sizesOk / big.length >= 0.75 && narrow === 0;
  return { id: "R1", pass, cover: cells.map(c => +c.toFixed(3)), clusters: big.map(c => +c.across.toFixed(1)), sizes_ok: sizesOk + "/" + big.length, lanes_min: lanes.length ? +Math.min(...lanes).toFixed(2) : null, lanes_narrow: narrow,
    msg: `cover per ${o.cell} m cell [${cells.map(c => (100 * c).toFixed(1) + "%").join(", ")}] (want ${100 * o.cover[0]}-${100 * o.cover[1]} %), islands across [${big.map(c => c.across.toFixed(1)).join(", ")}] m (${sizesOk}/${big.length} in ${o.size[0]}-${o.size[1]} m), narrowest lane ${lanes.length ? Math.min(...lanes).toFixed(2) : "-"} m (${narrow} under ${o.lane} m)` };
}

// a coarse id + depth + height buffer from a manifest camera (software z-buffer, W x H): what each pixel sees first
function view(forms, c, W, H) {
  W = W || 192; H = H || 108;
  const f3 = [c.look[0] - c.at[0], c.look[1] - c.at[1], c.look[2] - c.at[2]], l = Math.hypot(...f3), F = f3.map(v => v / l), rl = Math.hypot(F[2], F[0]), Rr = [-F[2] / rl, 0, F[0] / rl];
  const U = [Rr[1] * F[2] - Rr[2] * F[1], Rr[2] * F[0] - Rr[0] * F[2], Rr[0] * F[1] - Rr[1] * F[0]], th = Math.tan(c.vfov * Math.PI / 360), asp = W / H;
  const id = new Int16Array(W * H).fill(-1), zb = new Float32Array(W * H).fill(1e9), yb = new Float32Array(W * H);
  const pr = (P, v) => { const d0 = P[v] - c.at[0], d1 = P[v + 1] - c.at[1], d2 = P[v + 2] - c.at[2], z = d0 * F[0] + d1 * F[1] + d2 * F[2];
    return [((d0 * Rr[0] + d1 * Rr[1] + d2 * Rr[2]) / (z * th * asp) * 0.5 + 0.5) * W, (0.5 - (d0 * U[0] + d1 * U[1] + d2 * U[2]) / (z * th) * 0.5) * H, z, P[v + 1]]; };
  forms.forEach((f, fi) => { const P = f.pos, I = f.idx;
    for (let t = 0; t < I.length; t += 3) { const A = pr(P, 3 * I[t]), B = pr(P, 3 * I[t + 1]), C = pr(P, 3 * I[t + 2]); if (A[2] < 0.1 || B[2] < 0.1 || C[2] < 0.1) continue;
      const i0 = Math.max(0, Math.floor(Math.min(A[0], B[0], C[0]))), i1 = Math.min(W - 1, Math.ceil(Math.max(A[0], B[0], C[0]))), j0 = Math.max(0, Math.floor(Math.min(A[1], B[1], C[1]))), j1 = Math.min(H - 1, Math.ceil(Math.max(A[1], B[1], C[1])));
      if (i0 > i1 || j0 > j1) continue; const d = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1]); if (Math.abs(d) < 1e-9) continue;
      for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const px = i + 0.5, py = j + 0.5, u = ((B[1] - C[1]) * (px - C[0]) + (C[0] - B[0]) * (py - C[1])) / d, w = ((C[1] - A[1]) * (px - C[0]) + (A[0] - C[0]) * (py - C[1])) / d, x = 1 - u - w;
        if (u < 0 || w < 0 || x < 0) continue; const z = u * A[2] + w * B[2] + x * C[2], k = j * W + i; if (z < zb[k]) { zb[k] = z; id[k] = fi; yb[k] = u * A[3] + w * B[3] + x * C[3]; } } } });
  return { id, zb, yb, W, H };
}

// R2 column fill: per 20 m cell a form to >= 90 % of depth and one at 50-75 %; per camera a visible form >= 55 % of the column, <= 2 at the surface
function r2(forms, cams, o) {
  o = Object.assign({ depth: 2.4, cell: 20, tall: 0.9, mid: [0.5, 0.75], sky: 0.55, surf: 0.95, maxSurf: 2 }, o || {});
  const cen = f => { let x = 0, z = 0, n = 0; for (let v = 0; v < f.pos.length; v += 30) { x += f.pos[v]; z += f.pos[v + 2]; n++; } return [x / n, z / n]; };
  const cells = new Map(); for (const f of forms) { const [x, z] = cen(f), k = Math.floor(x / o.cell) + "," + Math.floor(z / o.cell); if (!cells.has(k)) cells.set(k, []); cells.get(k).push(f.top / o.depth); }
  const cellRes = [...cells.entries()].map(([k, hs]) => ({ k, tall: hs.some(h => h >= o.tall), mid: hs.some(h => h >= o.mid[0] && h <= o.mid[1]), max: Math.max(...hs) }));
  const camRes = cams.map(c => { const v = view(forms, c), px = new Map(); let ymax = -1e9;
    for (let k = 0; k < v.id.length; k++) if (v.id[k] >= 0) { px.set(v.id[k], (px.get(v.id[k]) || 0) + 1); if (v.yb[k] > ymax) ymax = v.yb[k]; }
    const minPx = v.W * v.H * 0.002, seen = [...px.entries()].filter(([, n]) => n >= minPx).map(([fi]) => forms[fi]);
    const surfN = new Set(seen.filter(f => f.top / o.depth >= o.surf).map(f => f.name + "@" + f.pos[0].toFixed(1))).size, sky = ymax / o.depth;
    return { cam: c.name, seen: seen.length, sky: +sky.toFixed(2), surf: surfN, pass: sky >= o.sky && surfN <= o.maxSurf }; });
  const pass = cellRes.every(c => c.tall && c.mid) && camRes.every(c => c.pass);
  return { id: "R2", pass, cells: cellRes, cams: camRes,
    msg: `cells ${cellRes.filter(c => c.tall && c.mid).length}/${cellRes.length} with a form >= ${100 * o.tall} % and one at ${100 * o.mid[0]}-${100 * o.mid[1]} % of ${o.depth} m [${cellRes.map(c => c.k + ":" + (c.tall ? "T" : "-") + (c.mid ? "M" : "-") + " max " + (100 * c.max).toFixed(0) + "%").join(" ")}]; cameras (skyline top / depth, want >= ${o.sky}; surface-touching forms seen, want <= ${o.maxSurf}) ${camRes.map(c => c.cam + " sky " + c.sky + " surf " + c.surf + (c.pass ? "" : " FAIL")).join(", ")}` };
}

// R3 tiers: each structure rock carries 2-3 ledges (up-facing shelves >= minArea m2 below its top) 0.5-0.7 m apart
function r3(forms, o) {
  o = Object.assign({ up: 0.85, bin: 0.1, minArea: 0.25, gap: [0.5, 0.7], count: [2, 3], topSkip: 0.15 }, o || {});
  const res = forms.filter(f => f.role === "rock").map(f => { const P = f.pos, I = f.idx, H = new Map();
    for (let t = 0; t < I.length; t += 3) { const a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2], ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2];
      const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx, l = Math.hypot(nx, ny, nz); if (!l) continue; const nyN = ny / l; if (Math.abs(nyN) < o.up) continue;
      const y = (P[a + 1] + P[b + 1] + P[c + 1]) / 3; if (y < 0.15 || y > f.top - o.topSkip) continue; const k = Math.round(y / o.bin); H.set(k, (H.get(k) || 0) + l / 2); }
    // merge neighbouring bins into shelves (a shelf can tilt a little)
    const ks = [...H.keys()].sort((a, b) => a - b), shelves = []; let cur = null;
    for (const k of ks) { if (cur && k - cur.k1 <= 1) { cur.k1 = k; cur.area += H.get(k); cur.yw += H.get(k) * k * o.bin; } else { if (cur) shelves.push(cur); cur = { k0: k, k1: k, area: H.get(k), yw: H.get(k) * k * o.bin }; } }
    if (cur) shelves.push(cur);
    const lv = shelves.filter(s => s.area >= o.minArea).map(s => +(s.yw / s.area).toFixed(2)), gaps = lv.slice(1).map((y, i) => +(y - lv[i]).toFixed(2));
    const ok = lv.length >= o.count[0] && lv.length <= o.count[1] + 1 && gaps.filter(g => g >= o.gap[0] - 0.1 && g <= o.gap[1] + 0.15).length >= Math.min(gaps.length, o.count[0] - 1);
    return { name: f.name, top: +f.top.toFixed(2), ledges: lv, gaps, pass: ok }; });
  const pass = res.length > 0 && res.every(r => r.pass);
  return { id: "R3", pass, rocks: res, msg: res.map(r => `${r.name} top ${r.top} m: ${r.ledges.length} ledges [${r.ledges.join(", ")}] gaps [${r.gaps.join(", ")}]${r.pass ? "" : " FAIL"}`).join("; ") };
}

module.exports = { fromManifest, view, plan, r1, r2, r3, ROLE };
