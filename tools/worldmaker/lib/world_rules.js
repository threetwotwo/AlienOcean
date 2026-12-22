// World rules (level design, 13 Dec 2026): the v8 key-frame WORLD_RULES (plans/look/v8/WORLD_RULES.md v0.1, coherence lead) as
// measurable checks, one checker for every layout: a lagoon dress manifest (key-frame frame, pieces resolved to their glb) or
// World Maker's own outputs. Rules here: R1 islands in sand, R2 column fill, R3 tiers (R8, R9, R12, R13 follow).
// Frame: Godot-local (x right, y up, z = -forward), floor y = 0, surface y = depth (lagoon 2.4 m, Gary's pick).
"use strict";
const fs = require("fs"), path = require("path"), G = require("./glb.js");

// piece kind: same rule as the game's dress_cell._kind (lead QG8w, 13 Dec): skirt = SB_Skirt* / *_skirt / *_skirt_*; rock = SB_*, v8_head_*, v8_bommie_*, v8_pinnacle_*
const ROLE = p => p.startsWith("SB_Skirt") || p.endsWith("_skirt") || p.includes("_skirt_") ? "skirt" : /^(SB_|v8_head_|v8_bommie_|v8_pinnacle_)/.test(p) ? "rock" : /seagrass|grass/.test(p) ? "grass" : /rubble/.test(p) ? "rubble" : "coral";

// a dress manifest -> forms [{name, role, pos (Godot local, placed), idx, top, base}] + cams
function fromManifest(file, piecesDir, style) {
  style = style === undefined ? "nemo" : style;   // like dress_cell: style_<style>/ first, then the base dir
  const M = JSON.parse(fs.readFileSync(file, "utf8")), cache = new Map(), forms = [], grass = [];
  const get = p => { if (!cache.has(p)) { const fs1 = style ? path.join(piecesDir, "style_" + style, p + ".glb") : null, f0 = path.join(piecesDir, p + ".glb"), f = fs1 && fs.existsSync(fs1) ? fs1 : f0; cache.set(p, fs.existsSync(f) ? G.read(f) : null); } return cache.get(p); };
  for (const it of M.items) for (const p of [it.p].concat(it.with ? [].concat(it.with) : [])) {
    const g = get(p); if (!g) continue; let role = ROLE(p);
    if (role === "rock" && [].concat(it.with || []).some(w => /bank/.test(w))) role = "pavement";   // the low patch rock with a bank skirt is pavement, not a structure rock (lead, 13 Dec)
    if (role === "skirt" || role === "rubble") continue;
    const th = it.rot || 0, c = Math.cos(th), s = Math.sin(th), k = it.s || 1, [x, y, z] = it.at, pos = new Float32Array(g.pos.length);
    let top = -1e9, base = 1e9;
    for (let v = 0; v < g.pos.length; v += 3) { const px = g.pos[v] * k, py = g.pos[v + 1] * k, pz = g.pos[v + 2] * k;
      pos[v] = c * px + s * pz + x; pos[v + 1] = py + z; pos[v + 2] = -s * px + c * pz - y; top = Math.max(top, pos[v + 1]); base = Math.min(base, pos[v + 1]); }
    if (g.idx.length) (role === "grass" ? grass : forms).push({ name: p, role, outer: /^outer/.test(it.role || ""), pos, idx: g.idx, top, base }); }
  const K = v => [v[0], v[2], -v[1]], cams = Object.entries(M.cams || {}).map(([name, c]) => ({ name, at: K(c.at), look: K(c.look), vfov: c.vfov || 50 }));
  // the player view (coherence_shots: the girl swims the lane [0.5, -1.5] -> [-5.2, 7.4] at 1 m; the game camera ~3 m behind her)
  const gl = M.girl_lane, la = gl ? gl.from.slice(0, 2) : [0.5, -1.5], lb = gl ? gl.to.slice(0, 2) : [-5.2, 7.4],   /* m.girl_lane (manifest v0.3.2+), else v7c's lane, like coherence_shots */ ld = Math.hypot(lb[0] - la[0], lb[1] - la[1]), u = [(lb[0] - la[0]) / ld, (lb[1] - la[1]) / ld], gm = [la[0] + u[0] * 3, la[1] + u[1] * 3];
  cams.push({ name: "player", at: K([gm[0] - u[0] * 3, gm[1] - u[1] * 3, 1.5]), look: K([gm[0] + u[0] * 6, gm[1] + u[1] * 6, 0.9]), vfov: 60 });
  // the school camera: 4.5 m from the school's home (keep_clear "fish school" volume) toward the key camera, 0.3 m lower
  const sc = (M.keep_clear || []).find(k => /school/.test(k.what || "") && k.at), kc = (M.cams || {}).key;
  if (sc && kc) { const dx = kc.at[0] - sc.at[0], dy = kc.at[1] - sc.at[1], dl = Math.hypot(dx, dy); cams.push({ name: "school", at: K([sc.at[0] + dx / dl * 4.5, sc.at[1] + dy / dl * 4.5, sc.at[2] - 0.3]), look: K(sc.at), vfov: 50 }); }
  return { forms, grass, cams, name: M.name, depth: M.water_z || 2.4, flow: M.flow };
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
  o = Object.assign({ cs: 0.1, lift: 0.05, cell: 40, cover: [0.15, 0.25], size: [4, 10], lane: 3, join: 0.5, hero: 0 }, o || {});
  // WORLD_RULES v0.2 draft (lead QG8w, 13 Dec): forms closer than 1.0 m join one island; one hero massif per 40 m cell up to 16 m; other islands 2-10 m
  if (o.rules === "v0.2") Object.assign(o, { join: 1.0, size: [2, 10], hero: 16 });
  const pl = plan(forms, o.cs, o.lift), { R, nx, nz, cs } = pl, N = nx * nz;
  const on = new Uint8Array(N); for (let k = 0; k < N; k++) on[k] = R[k] >= 0 ? 1 : 0;
  // clusters: covered cells joined across gaps < join m (dilate by join/2)
  const rr = Math.round(o.join / 2 / cs), dil = new Uint8Array(N);
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) if (on[j * nx + i]) for (let dj = -rr; dj <= rr; dj++) for (let di = -rr; di <= rr; di++) { const a = i + di, b = j + dj; if (a >= 0 && b >= 0 && a < nx && b < nz && di * di + dj * dj <= rr * rr) dil[b * nx + a] = 1; }
  const lab = new Int32Array(N).fill(-1), cl = [];
  for (let k = 0; k < N; k++) { if (!dil[k] || lab[k] >= 0) continue; const id = cl.length, st = [k]; lab[k] = id; let i0 = 1e9, i1 = -1e9, j0 = 1e9, j1 = -1e9, area = 0, cells = [];
    while (st.length) { const q = st.pop(), i = q % nx, j = (q - i) / nx; if (on[q]) { area++; i0 = Math.min(i0, i); i1 = Math.max(i1, i); j0 = Math.min(j0, j); j1 = Math.max(j1, j); cells.push(q); }
      for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, b = j + dj; if (a < 0 || b < 0 || a >= nx || b >= nz) continue; const p = b * nx + a; if (dil[p] && lab[p] < 0) { lab[p] = id; st.push(p); } } }
    if (area) cl.push({ id, area: area * cs * cs, across: Math.max(i1 - i0 + 1, j1 - j0 + 1) * cs, cells, ci: Math.floor((i0 + i1) / 2 * cs / o.cell), cj: Math.floor((j0 + j1) / 2 * cs / o.cell) }); }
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
  const big = cl.filter(c => c.area >= 1.0);
  if (o.hero) { const best = new Map(); for (const c of big) { const k = c.ci + "," + c.cj; if (!best.has(k) || best.get(k).area < c.area) best.set(k, c); } for (const c of best.values()) c.hero = true; }
  const sizeOk = c => c.hero ? c.across >= o.size[0] && c.across <= o.hero : c.across >= o.size[0] && c.across <= o.size[1];
  const sizesOk = big.filter(sizeOk).length, narrow = lanes.filter(d => d < o.lane).length;
  const pass = cells.every(c => c >= o.cover[0] && c <= o.cover[1]) && big.length > 0 && sizesOk / big.length >= 0.75 && narrow === 0;
  return { id: "R1", pass, cover: cells.map(c => +c.toFixed(3)), clusters: big.map(c => +c.across.toFixed(1)), sizes_ok: sizesOk + "/" + big.length, lanes_min: lanes.length ? +Math.min(...lanes).toFixed(2) : null, lanes_narrow: narrow,
    msg: `cover per ${o.cell} m cell [${cells.map(c => (100 * c).toFixed(1) + "%").join(", ")}] (want ${100 * o.cover[0]}-${100 * o.cover[1]} %), islands across [${big.map(c => c.across.toFixed(1) + (c.hero ? "H" : "")).join(", ")}] m (${sizesOk}/${big.length} in ${o.size[0]}-${o.size[1]} m${o.hero ? ", hero H up to " + o.hero + " m" : ""}), narrowest lane ${lanes.length ? Math.min(...lanes).toFixed(2) : "-"} m (${narrow} under ${o.lane} m)` };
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
  const open = new Uint8Array(W * H);   // empty pixels: 1 = sand floor within far_m, 2 = open water beyond (the 'opening')
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const k = j * W + i; if (id[k] >= 0) continue; const sx = ((i + 0.5) / W * 2 - 1) * th * asp, sy = (1 - (j + 0.5) / H * 2) * th;
    const d = [F[0] + Rr[0] * sx + U[0] * sy, F[1] + Rr[1] * sx + U[1] * sy, F[2] + Rr[2] * sx + U[2] * sy], dl = Math.hypot(...d), dy = d[1] / dl;
    const t = dy < -1e-4 ? -c.at[1] / dy : 1e9; open[k] = t <= 25 ? 1 : 2; zb[k] = t; }
  return { id, zb, yb, open, W, H };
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
  o = Object.assign({ up: 0.85, bin: 0.05, merge: 0.25, rel: 0.2, minArea: 0.25, gap: [0.5, 0.7], count: [2, 3], topSkip: 0.3, baseSkip: 0.3, minTop: 1.2 }, o || {});
  // structure rocks = rock forms at least half the 2.4 m depth tall; a 0.7-0.9 m head has no room for 2 ledges 0.5 m apart (reported, not judged)
  const small = forms.filter(f => f.role === "rock" && f.top < o.minTop).map(f => f.name);
  // the hero massif is exempt (WORLD_RULES v0.2, lead 13 Dec: Gary's v18c arch): per 40 m cell the rock with the widest plan, if wider than 10 m (an island past the normal size)
  const ext = f => { let a = 1e9, b = -1e9, c = 1e9, d = -1e9; for (let v = 0; v < f.pos.length; v += 3) { a = Math.min(a, f.pos[v]); b = Math.max(b, f.pos[v]); c = Math.min(c, f.pos[v + 2]); d = Math.max(d, f.pos[v + 2]); } return { w: Math.max(b - a, d - c), cx: (a + b) / 2, cz: (c + d) / 2 }; };
  const heroes = new Map(); for (const f of forms.filter(f => f.role === "rock")) { const e = ext(f); if (e.w <= 10) continue; const k = Math.floor(e.cx / 40) + "," + Math.floor(e.cz / 40); if (!heroes.has(k) || heroes.get(k).w < e.w) heroes.set(k, { w: e.w, f }); }
  const hero = new Set([...heroes.values()].map(h => h.f));
  const res = forms.filter(f => f.role === "rock" && f.top >= o.minTop && !hero.has(f)).map(f => { const P = f.pos, I = f.idx, H = new Map();
    // one-sided: only UP faces are shelves (overhang soffits face down; surfaces 13 Dec). Winding from the signed volume, so an inside-out mesh still reads right; calib case "overhanging rims"
    let vol = 0; for (let t = 0; t < I.length; t += 3) { const a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2]; vol += P[a] * (P[b + 1] * P[c + 2] - P[b + 2] * P[c + 1]) - P[a + 1] * (P[b] * P[c + 2] - P[b + 2] * P[c]) + P[a + 2] * (P[b] * P[c + 1] - P[b + 1] * P[c]); } const sg = vol < 0 ? -1 : 1;
    for (let t = 0; t < I.length; t += 3) { const a = 3 * I[t], b = 3 * I[t + 1], c = 3 * I[t + 2], ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], wx = P[c] - P[a], wy = P[c + 1] - P[a + 1], wz = P[c + 2] - P[a + 2];
      const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx, l = Math.hypot(nx, ny, nz); if (!l) continue; const nyN = ny / l; if (sg * nyN < o.up) continue;
      const y = (P[a + 1] + P[b + 1] + P[c + 1]) / 3; if (y < o.baseSkip || y > f.top - o.topSkip) continue; /* below 0.3 m = the foot flaring onto its apron, not a ledge (v8 grown heads, 13 Dec) */ const k = Math.round(y / o.bin); H.set(k, (H.get(k) || 0) + l / 2); }
    // shelves = histogram PEAKS (>= minArea, >= both neighbours), peaks closer than o.merge (0.25 m: a 4 deg tilt spreads one shelf over ~0.2 m) merged into the larger; chaining every non-empty
    // neighbour bin ran T3's 0.6 / 0.75 / 1.0 / 1.3 m shelves together into one "ledge" at 0.85 m (lead QG8w, 13 Dec)
    const hk = k => H.get(k) || 0, ks = [...H.keys()].sort((a, b) => a - b), pk = [];
    for (const k of ks) { const v = hk(k); if (v < hk(k - 1) || v < hk(k + 1)) continue; const area = hk(k - 1) + v + hk(k + 1), yw = (hk(k - 1) * (k - 1) + v * k + hk(k + 1) * (k + 1)) * o.bin;
      const last = pk[pk.length - 1]; if (last && (k - last.k) * o.bin < o.merge) { if (area > last.area) Object.assign(last, { k, area, yw }); continue; } pk.push({ k, area, yw }); }
    const big = Math.max(0, ...pk.map(q => q.area)), shelves = pk.filter(q => q.area >= o.minArea && q.area >= o.rel * big);   // a ledge is a real shelf: >= 0.25 m2 and >= 20 % of the rock's biggest
    const lv = shelves.filter(s => s.area >= o.minArea).map(s => +(s.yw / s.area).toFixed(2)), gaps = lv.slice(1).map((y, i) => +(y - lv[i]).toFixed(2));
    const ok = lv.length >= o.count[0] && lv.length <= o.count[1] && gaps.every(g => g >= o.gap[0] - 0.1 && g <= o.gap[1] + 0.15);   // 2-3 ledges, every gap 0.4-0.85 m (0.5-0.7 with tolerance)
    return { name: f.name, top: +f.top.toFixed(2), ledges: lv, gaps, pass: ok }; });
  const pass = res.length > 0 && res.every(r => r.pass);
  return { id: "R3", pass, rocks: res, msg: `${res.filter(r => r.pass).length}/${res.length} structure rocks tiered: ` + res.map(r => `${r.name} top ${r.top} m: ${r.ledges.length} ledges [${r.ledges.join(", ")}] gaps [${r.gaps.join(", ")}]${r.pass ? "" : " FAIL"}`).join("; ") + (hero.size ? `; hero massif exempt: ${[...hero].map(f => f.name).join(", ")}` : "") + (small.length ? `; small heads under ${o.minTop} m not judged: ${small.join(", ")}` : "") };
}

// R8 halo: bare sand 1-2 m round every island: no grass within `halo` m of a structure or coral footprint
function r8(forms, grass, o) {
  // WORLD_RULES 8: bare sand 1-2 m round EVERY island, no grass inside it. Judged per island (form): the worst halo's grass share <= maxShare (blade tips leaning in)
  o = Object.assign({ cs: 0.1, halo: 1.0, maxShare: 0.02 }, o || {});   // "no grass inside the halo": meadow <= 2 % of each island's halo (leaning blade tips; scales with the island's rim)
  if (!grass.length) return { id: "R8", pass: true, msg: "no grass in the layout" };
  const all = forms.concat(grass), pl = plan(all, o.cs, 0.05), { R, nx, nz, cs } = pl, nf = forms.length, rr = Math.round(o.halo / cs);
  const halo = new Int16Array(nx * nz).fill(-1);
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const f = R[j * nx + i]; if (f < 0 || f >= nf) continue; for (let dj = -rr; dj <= rr; dj += 2) for (let di = -rr; di <= rr; di += 2) { const a = i + di, b = j + dj; if (a >= 0 && b >= 0 && a < nx && b < nz && di * di + dj * dj <= rr * rr && halo[b * nx + a] < 0) halo[b * nx + a] = f; } }
  // grass raster on its own (the shared raster keeps the last writer only)
  let pg = plan(grass, cs, 0.02); const inH = new Float64Array(nf), nH = new Float64Array(nf), foot = new Float64Array(nf); let gN = 0;
  for (let k = 0; k < R.length; k++) if (R[k] >= 0 && R[k] < nf) foot[R[k]] += cs * cs;
  // meadow = blade raster closed by 0.2 m (dilate + erode: blades are thin triangles; a tile's ground between its blades is meadow, not sand)
  { const G = new Uint8Array(pg.R.length), d = 2; for (let j = 0; j < pg.nz; j++) for (let i = 0; i < pg.nx; i++) if (pg.R[j * pg.nx + i] >= 0) for (let dj = -d; dj <= d; dj++) for (let di = -d; di <= d; di++) { const a = i + di, b = j + dj; if (a >= 0 && b >= 0 && a < pg.nx && b < pg.nz) G[b * pg.nx + a] = 1; }
    const E = new Uint8Array(G.length); for (let j = 0; j < pg.nz; j++) for (let i = 0; i < pg.nx; i++) { let all = 1; for (let dj = -d; dj <= d && all; dj++) for (let di = -d; di <= d; di++) { const a = i + di, b = j + dj; if (a < 0 || b < 0 || a >= pg.nx || b >= pg.nz || !G[b * pg.nx + a]) { all = 0; break; } } E[j * pg.nx + i] = all; }
    for (let k = 0; k < E.length; k++) if (E[k] && pg.R[k] < 0) pg.R[k] = 0; }   // islands = forms of >= 1 m2 plan (R1's size floor); a lone 0.8 m colony is not an island
  for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) { const k = j * nx + i, f = halo[k]; if (f < 0 || R[k] >= 0 && R[k] < nf) continue; nH[f]++;
    const x = pl.x0 + (i + 0.5) * cs, z = pl.z0 + (j + 0.5) * cs, gi = Math.floor((x - pg.x0) / cs), gj = Math.floor((z - pg.z0) / cs);
    if (gi >= 0 && gj >= 0 && gi < pg.nx && gj < pg.nz && pg.R[gj * pg.nx + gi] >= 0) inH[f]++; }
  for (let k = 0; k < pg.R.length; k++) if (pg.R[k] >= 0) gN++;
  const A = cs * cs; let worst = 0, wn = "-", tot = 0, totN = 0; for (let f = 0; f < nf; f++) { tot += inH[f]; totN += nH[f]; if (foot[f] < 1 || nH[f] * A < 0.5) continue; const sh = inH[f] / nH[f]; if (sh > worst) { worst = sh; wn = forms[f].name + ", " + (inH[f] * A).toFixed(2) + " m2"; } }
  const bad = forms.map((f, n) => foot[n] >= 1 && nH[n] * A >= 0.5 && inH[n] / nH[n] > o.maxShare ? f.name : null).filter(Boolean);
  return { id: "R8", pass: worst <= o.maxShare, share: +worst.toFixed(3), msg: `worst island halo ${(100 * worst).toFixed(1)} % meadow (${wn}; want <= ${100 * o.maxShare} % of the ${o.halo} m sand halo round every island; all halos ${(100 * (totN ? tot / totN : 0)).toFixed(1)} %; meadow plan ${(gN * A).toFixed(0)} m2)${bad.length ? " over: " + bad.join(", ") : ""}` };
}

// R9 four layers per viewpoint + R12 quiet, from each camera's buffer
function r9r12(forms, cams, o) {
  o = Object.assign({ fg: [0.10, 0.25], fgM: 3, side: [5, 15], focal: [6, 12], opening: 0.03, quiet: [0.30, 0.40], quietSchool: [0.30, 0.45] }, o || {});
  const res = cams.map(c => { const v = view(forms, c), N = v.W * v.H; let fg = 0, sideL = 0, sideR = 0, focal = 0, openN = 0;
    for (let j = 0; j < v.H; j++) for (let i = 0; i < v.W; i++) { const k = j * v.W + i; if (v.id[k] < 0) { if (v.open[k] === 2) openN++; continue; } const z = v.zb[k];
      if (z <= o.fgM) fg++; if (z >= o.side[0] && z <= o.side[1]) { if (i < v.W / 3) sideL++; else if (i >= 2 * v.W / 3) sideR++; }
      if (z >= o.focal[0] && z <= o.focal[1] && i >= v.W * 0.2 && i < v.W * 0.8 && j >= v.H * 0.15 && j < v.H * 0.85) focal++; }
    // quiet: the largest connected region of empty pixels (water or sand)
    const seen = new Uint8Array(N); let best = 0;
    for (let k = 0; k < N; k++) { if (v.id[k] >= 0 || seen[k]) continue; let n = 0; const st = [k]; seen[k] = 1;
      while (st.length) { const q = st.pop(); n++; const i = q % v.W, j = (q - i) / v.W; for (const [di, dj] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const a = i + di, b = j + dj; if (a < 0 || b < 0 || a >= v.W || b >= v.H) continue; const p = b * v.W + a; if (v.id[p] < 0 && !seen[p]) { seen[p] = 1; st.push(p); } } }
      if (n > best) best = n; }
    const fgS = fg / N, sideS = Math.max(sideL, sideR) / N, focS = focal / N, openS = openN / N, quiet = best / N, qb = c.name === "school" ? o.quietSchool : o.quiet;
    const l9 = { fg: fgS >= o.fg[0] && fgS <= o.fg[1], side: sideS >= 0.03, focal: focS >= 0.02, opening: openS >= o.opening };
    return { cam: c.name, fg: +fgS.toFixed(3), side: +sideS.toFixed(3), focal: +focS.toFixed(3), opening: +openS.toFixed(3), quiet: +quiet.toFixed(3), r9: l9.fg && l9.side && l9.focal && l9.opening, l9, r12: quiet >= qb[0] && quiet <= qb[1] }; });
  const f = x => (100 * x).toFixed(0) + "%";
  return [{ id: "R9", pass: res.every(r => r.r9), cams: res, msg: `per camera fg<=${o.fgM}m (want ${f(o.fg[0])}-${f(o.fg[1])}) / side ${o.side[0]}-${o.side[1]} m / focal ${o.focal[0]}-${o.focal[1]} m / open water: ` + res.map(r => `${r.cam} ${f(r.fg)}${r.l9.fg ? "" : "!"} ${f(r.side)}${r.l9.side ? "" : "!"} ${f(r.focal)}${r.l9.focal ? "" : "!"} ${f(r.opening)}${r.l9.opening ? "" : "!"}`).join(", ") },
    { id: "R12", pass: res.every(r => r.r12), cams: res, msg: `largest quiet region (water or sand, want ${f(o.quiet[0])}-${f(o.quiet[1])}, school ${f(o.quietSchool[1])}): ` + res.map(r => `${r.cam} ${f(r.quiet)}${r.r12 ? "" : "!"}`).join(", ") }];
}


// R13 one line: 3-4 stepping forms lead the eye from the foreground to the opening. Geometry half only: forms (>= 0.3 % of frame) whose screen centre lies
// within 15 % of frame width of the line bottom-centre -> opening centroid, chained by rising depth (>= 1 m apart) and rising progress along the line.
// The saliency half (peak on the focal, second on the opening) needs a lit frame: coherence_shots + look_check, not this checker.
function r13(forms, cams, o) {
  o = Object.assign({ steps: [3, 4], minShare: 0.003, corridor: 0.15, dz: 1.0 }, o || {});
  const res = cams.map(c => { const v = view(forms, c), N = v.W * v.H, S = forms.map(() => ({ n: 0, x: 0, y: 0, z: [] })); let ox = 0, oy = 0, on = 0;
    for (let j = 0; j < v.H; j++) for (let i = 0; i < v.W; i++) { const k = j * v.W + i, f = v.id[k]; if (f < 0) { if (v.open[k] === 2) { ox += i; oy += j; on++; } continue; } const s = S[f]; s.n++; s.x += i; s.y += j; if (s.n % 4 === 1) s.z.push(v.zb[k]); }
    if (!on) return { cam: c.name, steps: 0, pass: false, why: "no opening" };
    ox /= on; oy /= on; const ax = v.W / 2, ay = v.H, dx = ox - ax, dy = oy - ay, L = Math.hypot(dx, dy);
    const C = []; S.forEach((s, f) => { if (s.n / N < o.minShare) return; const x = s.x / s.n, y = s.y / s.n, t = ((x - ax) * dx + (y - ay) * dy) / (L * L), d = Math.abs((x - ax) * dy - (y - ay) * dx) / L;
      if (t < -0.05 || t > 1.05 || d > o.corridor * v.W) return; s.z.sort((a, b) => a - b); C.push({ f, t, z: s.z[s.z.length >> 1] }); });
    C.sort((a, b) => a.z - b.z); const best = C.map(() => 1);   // longest chain: depth and progress both rise
    for (let a = 0; a < C.length; a++) for (let b = 0; b < a; b++) if (C[a].z - C[b].z >= o.dz && C[a].t > C[b].t) best[a] = Math.max(best[a], best[b] + 1);
    const n = C.length ? Math.max(...best) : 0; return { cam: c.name, steps: n, pass: n >= o.steps[0] && n <= o.steps[1] }; });
  return { id: "R13", pass: res.every(r => r.pass), cams: res, msg: `stepping forms on the line to the opening (want ${o.steps[0]}-${o.steps[1]}; saliency half = lit frames, coherence_shots): ` + res.map(r => `${r.cam} ${r.why || r.steps}${r.pass ? "" : "!"}`).join(", ") };
}
module.exports = { r13, r8, r9r12, fromManifest, view, plan, r1, r2, r3, ROLE };
