// Roam (22 Dec 2026, thread "Make the reef look good from anywhere"): a layout judged from random swimmer views, offline and in
// seconds, before any game render. The game-side twin (real pieces, reef colonies, grass) is engine/godot/tools/roam_views.gd +
// tests/roam_check.py; same draw rules (place area-uniform in the zone, 0.5 m over the sand to 0.35 m under the surface, heading
// uniform, pitch normal -6/12 deg, 74 deg lens, solid >= 0.3 m away), same fault names, but not the same random numbers.
"use strict";
const { view } = require("./world_rules.js");

function rng(seed) { let a = seed >>> 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

// vertex hash (0.3 m cells) for the lens clearance, and per form its box for the inside test
function solids(forms) {
  const C = 0.3, H = new Set(), key = (x, y, z) => Math.floor(x / C) + "," + Math.floor(y / C) + "," + Math.floor(z / C), box = [];
  for (const f of forms) { const b = [1e9, 1e9, 1e9, -1e9, -1e9, -1e9], P = f.pos; for (let v = 0; v < P.length; v += 3) { H.add(key(P[v], P[v + 1], P[v + 2])); for (let k = 0; k < 3; k++) { b[k] = Math.min(b[k], P[v + k]); b[k + 3] = Math.max(b[k + 3], P[v + k]); } } box.push(b); }
  const near = p => { for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) for (let k = -1; k <= 1; k++) if (H.has(key(p[0] + i * C, p[1] + j * C, p[2] + k * C))) return true; return false; };
  const inside = p => forms.some((f, n) => { const b = box[n]; if (p[0] < b[0] || p[0] > b[3] || p[2] < b[2] || p[2] > b[5] || p[1] > b[4]) return false; const P = f.pos, I = f.idx; let c = 0;
    for (let t = 0; t < I.length; t += 3) { const A = 3 * I[t], B = 3 * I[t + 1], D = 3 * I[t + 2], d = (P[B + 2] - P[D + 2]) * (P[A] - P[D]) + (P[D] - P[B]) * (P[A + 2] - P[D + 2]); if (Math.abs(d) < 1e-12) continue;
      const u = ((P[B + 2] - P[D + 2]) * (p[0] - P[D]) + (P[D] - P[B]) * (p[2] - P[D + 2])) / d, w = ((P[D + 2] - P[A + 2]) * (p[0] - P[D]) + (P[A] - P[D]) * (p[2] - P[D + 2])) / d; if (u < 0 || w < 0 || u + w > 1) continue;
      if (u * P[A + 1] + w * P[B + 1] + (1 - u - w) * P[D + 1] > p[1]) c++; } return c % 2 === 1; });
  return { box, ok: p => !near(p) && !inside(p) };
}

function cams(L, o) {
  // o.zoneOf: the layout whose footprint is the zone (a candidate that adds rocks is judged from the SAME places as its base)
  o = Object.assign({ zoneOf: L, seed: 1, n: 200, margin: 4, fov: 74, flats: 20 }, o || {});
  const R = rng(o.seed), S = solids(L.forms), mid = F => solids(F).box.map(b => [(b[0] + b[3]) / 2, (b[2] + b[5]) / 2]), gar = mid(o.zoneOf.forms.filter(f => !f.outer)), isl = mid(o.zoneOf.forms.filter(f => f.outer)), out = [];
  // zones: "garden" = within the margin of an item that is not an outer island; "islands" = of an outer island, and not in the garden; "flats" = the rest
  const cen = o.zone === "islands" ? isl : gar, to = (C, x, z) => Math.min(Infinity, ...C.map(c => Math.hypot(c[0] - x, c[1] - z))); if (!cen.length) return out;
  let x0 = Math.min(...cen.map(c => c[0])) - o.margin, x1 = Math.max(...cen.map(c => c[0])) + o.margin, z0 = Math.min(...cen.map(c => c[1])) - o.margin, z1 = Math.max(...cen.map(c => c[1])) + o.margin;
  if (o.zone === "flats") { x0 -= o.flats; x1 += o.flats; z0 -= o.flats; z1 += o.flats; }
  const sx = R(), sz = R(), nrm = () => Math.sqrt(-2 * Math.log(1 - R())) * Math.cos(2 * Math.PI * R());
  for (let t = 0; out.length < o.n && t < o.n * 400; t++) { const x = x0 + (x1 - x0) * ((sx + 0.7548776662 * t) % 1), z = z0 + (z1 - z0) * ((sz + 0.5698402910 * t) % 1);
    if ((to(gar, x, z) <= o.margin ? "garden" : to(isl, x, z) <= o.margin ? "islands" : "flats") !== (o.zone || "garden")) continue;
    const y = 0.5 + R() * (L.depth - 0.35 - 0.5), at = [x, y, z]; if (!S.ok(at)) continue;
    const yaw = R() * 2 * Math.PI, pt = Math.max(-40, Math.min(30, -6 + 12 * nrm())) * Math.PI / 180;
    out.push({ name: `r${o.seed}_${o.zone || "garden"}_${out.length}`, at, look: [x + Math.sin(yaw) * Math.cos(pt), y + Math.sin(pt), z - Math.cos(yaw) * Math.cos(pt)], vfov: o.fov }); }
  return out;
}

// stand-in grass on the ground of grow_meadows.js: an upright card of a sheaf's width in every cell, 0.25 m high at a bed's front, 0.75 m in its middle
function standIn(D) {
  const pos = [], idx = [], R = rng(1);
  D.full.forEach((row, j) => { for (let i = 0; i < row.length; i++) { const f = +row[i] / 9; if (!f) continue;
    const a = R() * Math.PI, c = 0.16 * Math.cos(a), s = 0.16 * Math.sin(a), h = 0.25 + 0.5 * f, k = pos.length / 3, X = D.origin[0] + (i + R()) * D.cell, Z = D.origin[1] + (j + R()) * D.cell;
    pos.push(X - c, 0, Z - s, X + c, 0, Z + s, X + c, h, Z + s, X - c, h, Z - s); idx.push(k, k + 1, k + 2, k, k + 2, k + 3); } });
  return { name: "meadow stand-in", role: "grass", pos, idx };
}

// shares per view + faults EMPTY (forms < 5 %) and FLAT (fewer than 2 of the 3 layers <3, 3-8, 8-20 m hold >= 2 %, and no near form fills a quarter of the frame); fog hides past 20 m
function judge(L, C, W, H) {
  const F = L.forms.concat(L.grass); W = W || 96; H = H || 54;
  return C.map(c => { const v = view(F, c, W, H), b = [0, 0, 0]; let sand = 0; for (let k = 0; k < v.id.length; k++) { if (v.id[k] < 0) { if (v.open[k] === 1) sand++; continue; } const z = v.zb[k]; if (z < 3) b[0]++; else if (z < 8) b[1]++; else if (z < 20) b[2]++; }
    const N = W * H, s = b.map(x => x / N), forms = s[0] + s[1] + s[2], f = []; if (forms < 0.05) f.push("EMPTY"); if (s[0] < 0.25 && s.filter(x => x >= 0.02).length < 2) f.push("FLAT");
    return { name: c.name, at: c.at, look: c.look, near: s[0], mid: s[1], far: s[2], forms, sand: sand / N, faults: f }; });
}
module.exports = { standIn, cams, judge, rng };
