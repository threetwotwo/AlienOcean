// Ported unchanged from world/rock/pillars/checks_pillars.js (D1-D7, PASS_CHECKS.md), level design R20.
// Pillar measures (PASS_CHECKS.md D1-D8). node checks_pillars.js '<opts>'
const Pl = require("./pillars.js");
function measure(r) { const M = r.mesh, L = r.layout, per = r.list.map(p => { let top = -1e9; const band = {}; let roof = 0;
    for (let v = 0; v < M.pos.length / 3; v++) { const x = M.pos[3 * v], y = M.pos[3 * v + 1], z = M.pos[3 * v + 2], dz = z - p.zb, cx = p.x + p.lx * dz, cy = p.y + p.ly * dz, d = Math.hypot(x - cx, y - cy);
      if (d > Math.max(p.foot_d, p.top_d) / 2 + 1.5 && !(p.roof_stub && Math.hypot(x - p.x, y - p.y) < p.roof_stub.len + p.top_d)) continue; if (z > top) top = z;
      if (d < Math.max(p.foot_d, p.top_d) / 2 + 1) { const b = Math.round((z - p.foot_z)); (band[b] = band[b] || []).push(d); } if (M.nor[3 * v + 2] < -0.6 && z > p.top_z - p.roof_stub?.thick - 0.5) roof++; }
    const rad = b => band[b] ? band[b].sort((a, c) => a - c)[Math.floor(band[b].length * 0.9)] : 0, H = p.top_z - p.foot_z, mid = Math.round(H * 0.5), rf = rad(0) || rad(1), rm = Math.min(rad(mid - 1), rad(mid), rad(mid + 1)), rtop = rad(Math.round(H) - 1);
    return { id: p.id, top: +top.toFixed(2), want_top: p.top_z, waist_ratio: +(rm / rf).toFixed(2), top_flare: +(rtop / rm).toFixed(2), lean_deg: +(Math.atan(Math.hypot(p.lx, p.ly)) * 180 / Math.PI).toFixed(1), stub: !!p.roof_stub, stub_roof_v: p.roof_stub ? roof : 0 }; });
  const k = L.keep_clear; let inStrip = 0; for (let v = 0; v < M.pos.length / 3; v++) { const x = M.pos[3 * v], y = M.pos[3 * v + 1], z = M.pos[3 * v + 2]; if (x > k.x[0] && x < k.x[1] && y > k.y[0] && y < k.y[1] && z > L.chamber.floor_z) inStrip++; }
  const surv = per.filter(p => p.want_top > -5);
  const m = { n: per.length, top_err_max: +Math.max(...per.map(p => Math.abs(p.top - p.want_top))).toFixed(2), waist_ratio_max: Math.max(...surv.map(p => p.waist_ratio)), top_flare_min: Math.min(...surv.map(p => p.top_flare)), lean_max: Math.max(...per.map(p => p.lean_deg)),
    stubs_with_underside: per.filter(p => p.stub && p.stub_roof_v > 20).length, strip_vertices: inStrip, tris: r.stats.tris, ms: r.stats.ms, per };
  m.pass = { D1: m.top_err_max <= 0.6, D2: m.waist_ratio_max <= 0.8, D3: m.top_flare_min >= 1.15, D4: m.lean_max <= 4, D5: m.stubs_with_underside === per.filter(p => p.stub).length, D6: m.strip_vertices === 0, D7: m.tris <= 150000 && m.ms <= 5000 }; return m; }
module.exports = { measure };
if (require.main === module) { const m = measure(Pl.grow(JSON.parse(process.argv[2] || "{}"))); console.log(JSON.stringify(m)); }
