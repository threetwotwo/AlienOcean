// S3 heads pass checks (level design R5): node test/heads_checks.js <export dir>
//   H2 faithful port: lod 0 within 1 % of the approved v56 forest (3.8 M tris; the Unreal build measured 3.79 M on its own ground)
//   H3 every trunk meets the drawn ground   H4 keep-clear discs (skylight, curtain crack) hold no coral
//   H6 the coral file parses to its end, every index inside its piece   H7 lod 1 (collision) <= 350k tris
//   H8 colour inside the approved pink range (Slice look 12 Nov: L* 56..76): p05 >= 56, p95 <= 76
//   H9 scour moats (R6): up-current hollow p50 >= 0.6 m, p10 >= 0.25 m   H10 rubble platform 1500-4000 m2, sand share 0.4-0.7
//   H11-H13 rubble clasts (R7): >= 1200, >= 85 % on rubble/framework (open sand keeps few), none in keep-clear or floating, p50 0.15-0.35 m, <= 1.6 M tris
//   INFO z_max vs the layout's low-water cap (the approved crowns ride up to 0.6 m over it)
const fs = require("fs"), path = require("path"), dir = process.argv[2];
const d = JSON.parse(fs.readFileSync(path.join(dir, "island.json"))), h = d.heads; let rc = 0;
const r = (id, ok, msg) => { console.log((ok ? "PASS " : "FAIL ") + id + " " + msg); if (!ok) rc = 1; };
if (!h || !h.file) { console.log("FAIL H0 no heads block"); process.exit(1); }
const m = h.measures, b = fs.readFileSync(path.join(dir, h.file));
r("H2", Math.abs(m.tris_l0 - 3.79e6) / 3.79e6 <= 0.01, "lod0 " + m.tris_l0 + " tris (v56 3.79 M)");
r("H3", m.floating_trunks.length === 0 && m.trees === 37, m.trees + " trunks, floating " + JSON.stringify(m.floating_trunks));
r("H4", m.keep_clear_verts === 0, "coral vertices in keep-clear discs " + m.keep_clear_verts);
let ok = b.toString("ascii", 0, 4) === "AOCM", o = 8, n = ok ? b.readUInt32LE(4) : 0, bad = 0;
for (let p = 0; p < n && ok; p++) { const nv = b.readUInt32LE(o + 12), nt = b.readUInt32LE(o + 16); o += 20 + nv * 24;
  for (let k = 0; k < nt * 3; k++) if (b.readUInt32LE(o + 4 * k) >= nv) { bad++; break; }
  o += nt * 12 + nv * 4 + nv + (4 - nv % 4) % 4; if (o > b.length) ok = false; }
r("H6", ok && o === b.length && bad === 0, n + " pieces, " + (o === b.length ? "ends at the file's end" : "length mismatch") + ", bad pieces " + bad);
r("H7", m.tris_l1 <= 350000, "lod1 " + m.tris_l1 + " tris (<= 350000)");
const [p05, , p95] = m.lstar_p05_p50_p95; r("H8", p05 >= 56 && p95 <= 76, "L* p05/p50/p95 " + m.lstar_p05_p50_p95.join("/"));
if (m.ground) { const g = m.ground;   // R6 ground under the forest
  r("H9", g.moat_depth_p10_p50 && g.moat_depth_p10_p50[1] >= 0.6 && g.moat_depth_p10_p50[0] >= 0.25, "scour moats p10/p50 " + JSON.stringify(g.moat_depth_p10_p50) + " m over " + g.moat_trunks + " trunks away from cave openings (gen.js scour alone: 0.01/0.40)");
  r("H10", g.rubble_m2 >= 1500 && g.rubble_m2 <= 4000 && g.sand_share >= 0.4 && g.sand_share <= 0.7 && g.framework_m2 <= 1500, "rubble " + g.rubble_m2 + " m2, bare framework " + g.framework_m2 + " m2, sand share " + g.sand_share + " of the forest box (aisles and bay stay sand)"); }
if (m.clasts) { const c = m.clasts;   // R7 rubble clasts
  r("H11", c.clasts >= 1200 && c.on_rubble_or_framework >= 0.85, c.clasts + " clasts, " + c.on_rubble_or_framework + " on rubble or framework, " + c.on_sand + " on sand");
  r("H12", c.in_keep_clear === 0 && c.floating === 0, "in keep-clear " + c.in_keep_clear + ", floating " + c.floating);
  r("H13", c.d_p10_p50_p90[1] >= 0.15 && c.d_p10_p50_p90[1] <= 0.35 && c.tris_all <= 1.6e6, "diameters p10/p50/p90 " + c.d_p10_p50_p90.join("/") + " m, " + c.tris_all + " tris all clasts (<= 1.6 M)"); }
console.log("INFO z_max " + m.z_max + " m, layout cap " + m.hls_z + " m");
process.exit(rc);
