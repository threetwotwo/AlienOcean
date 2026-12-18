// World Maker lib: rock_wall.js (11 Dec 2026, level design thread, round 4: the Wall face). Stage S3 "rock".
// A drowned reef wall grown in 3-D, because a height grid cannot hold an overhang and a 1 m cell spans 4.7 m of a 78 deg face.
// Cause, in time order (design review plans/level_design/r4/design_review.md; old Wall story, rock-wall/1 stylised_v3s):
//   1. the old reef margin = the DRAWN ground (WorldHeight's own function at the live 2 m level): the plan view stays the
//      heightfield's (lip, face height, terrace, talus are landform rounds, not this one);
//   2. lowstand karst: rain dissolves along ONE named joint (an alcove into the face);
//   3. the sea rose in steps: at each stillstand waves and borers cut a level notch (roof above, bench below), the
//      exposure surface under it cemented hard (one thick band per stillstand, never hashed beds: the islets pinstripes);
//      slow retreat of the rest of the face leaves the hard benches standing as ledges;
//   4. Holocene corals accrete where light and the swell feed them, fastest on what already stands out (convex rock), so
//      buttresses rise where the lip bulges and lean up and out; one record item feeds the prow;
//   5. bioerosion along a second joint opens a window through the prow;
//   6. thin rock breaks (minThick); the fallen volume is counted for the talus round.
// Machinery lifted from world/erosion/islets/islets.js (hash/fbm, exposure loop, one smoothing, surface nets). Refused
// from it: alcoves blob noise, flutes, hashed bed hardness (design review D).
// Frames: island x east, y north, z up (sea level 0). WorldHeight's z = -y.
'use strict';
const fmix = h => { h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b); h ^= h >>> 13; h = Math.imul(h, 0xc2b2ae35); return (h ^ (h >>> 16)) >>> 0; };
const hash3 = (i, j, k, s) => fmix(Math.imul(i, 73856093) ^ Math.imul(j, 19349663) ^ Math.imul(k, 83492791) ^ Math.imul(s, 2654435761)) / 4294967296;
function vn3(x, y, z, s) { const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), u = x - i, v = y - j, w = z - k, U = u * u * (3 - 2 * u), V = v * v * (3 - 2 * v), Wt = w * w * (3 - 2 * w);
  const L = (a, b, t) => a + (b - a) * t, h = (a, b, c) => hash3(i + a, j + b, k + c, s);
  return L(L(L(h(0,0,0), h(1,0,0), U), L(h(0,1,0), h(1,1,0), U), V), L(L(h(0,0,1), h(1,0,1), U), L(h(0,1,1), h(1,1,1), U), V), Wt) * 2 - 1; }
const fbm3 = (x, y, z, sc, s, o) => { let v = 0, a = 1, t = 0, f = 1 / sc; for (let q = 0; q < o; q++) { v += a * vn3(x * f, y * f, z * f, s + 17 * q); t += a; a *= 0.5; f *= 2; } return v / t; };
const sm = t => { t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); };

const DEF = {
  cell: 0.5, box: [216, 290, -62, 96, -100, -3],   // x0 x1 y0 y1 z0 z1 (island m)
  ends: [-52, 88],          // the wall's run along y: the face band stops here (both in grooves of the softer slope)
  steep: 38, foot: -55,              // deg: the drawn face steeper than this is the wall
  margin: 7,                // m of rock riding over the ground round the face band before it dives: the recess bleed (keep) lands under it
  keep: 4,                  // m inside the footprint edge the recess leaves alone: the live ground (2 m box means, 2 m triangles) carries a
                            // lowered cell up to 3.5 m outward (the recess REACH), so a recess closer to the edge dug a trench past the rock (reef life R1, 11 Dec)
  rim_w: 3,                 // m over which the algal rim fades back from the lip (was tied to the margin)
  ride: 0.35, rim: 0.5,      // m: rock over the drawn ground in the margin; algal rim proud of the lip
  dive: 2.0,                // m down per m out past the margin (63 deg: crosses the ground steeply, no z-fight)
  stillstands: [-22, -37, -52], notchW: 0.9, notch: 7, notchBreak: 14, notchBias: 0.4, band: 1.5, hard: 0.25, bandLam: 16, retreat: 2.2,
  steps: 46, rate: 0.05,
  joint_az: [25, 103], alcove: { y: 64, z: -30, depth: 4, half: 3.5, w: 1.2 },
  grow: { steps: 10, rate: 0.5, gnorm: 0.45, gpow: 1.5, top: -10.5, bottom: -36, efold: 20, swell_from: 90, lam: 16, conv: 2.5, reach: 6,
    wOut: 0.6, wIn: 0.2, wSide: 0.3, spurBias: 0.02, spurs: true, spurMin: 0.55, spurGap: 14, spurW: 2.5, bodyMin: 0.25, bodyLam: 10, wUp: 1.0, wDown: 0.1, prow: { y: 4, z: -16, r: 9, feed: 0.8, reach: 6 },
    envelope: null },   // R14 (design r14/design_review.md): { belly, crownPow, wMin, asym, secPow, endTaper } = no term stops on a plane; null = the R4b clips
  window: { y: 4, z: -18, half_h: 1.3, w: 1.0, steps: 26 },
  minThick: 2, smooth: 2, seed: 11,
};

// W: world_height.js object; o: options (DEF + profile rock.wall)
function grow(W, o) {
  o = Object.assign({}, DEF, o || {}); o.grow = Object.assign({}, DEF.grow, (o && o.grow) || {});
  const EV = o.grow.envelope ? Object.assign({ belly: 0.62, crownPow: 2, wMin: 0.45, asym: 0.3, secPow: 2.0, endTaper: 14, stack: 0, stackLam: 8, wander: 1.5, wanderLam: 9 }, o.grow.envelope) : null;
  const t0 = Date.now(), cs = o.cell, [bx0, bx1, by0, by1, bz0, bz1] = o.box;
  const nx = Math.round((bx1 - bx0) / cs), ny = Math.round((by1 - by0) / cs), nz = Math.round((bz1 - bz0) / cs), NXY = nx * ny, N = NXY * nz;
  const X = i => bx0 + (i + 0.5) * cs, Y = j => by0 + (j + 0.5) * cs, Z = k => bz0 + (k + 0.5) * cs;
  const D = (x, y) => W.drawn(x, -y, 2, W.LIVE_OX, W.LIVE_OZ);
  // 1. the drawn ground per column, its slope, the face band and the distance out of it
  const G = new Float32Array(NXY), slope = new Float32Array(NXY), nxh = new Float32Array(NXY), nyh = new Float32Array(NXY);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) G[j * nx + i] = D(X(i), Y(j));
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, x = X(i), y = Y(j);
    const gx = (D(x + 1, y) - D(x - 1, y)) / 2, gy = (D(x, y + 1) - D(x, y - 1)) / 2, l = Math.hypot(gx, gy) || 1;
    slope[c] = Math.atan(Math.hypot(gx, gy)) * 180 / Math.PI; nxh[c] = -gx / l; nyh[c] = -gy / l; }
  const band0 = new Uint8Array(NXY);
  for (let j = 0; j < ny; j++) { const y = Y(j); if (y < o.ends[0] || y > o.ends[1]) continue; for (let i = 0; i < nx; i++) { const c = j * nx + i; if (slope[c] > o.steep && G[c] > o.foot) band0[c] = 1; } }
  // closing (fill the stair gaps of the 2 m facets), radius 1.5 m
  const dil = (m, r) => { const out = new Uint8Array(NXY), R = Math.round(r / cs); for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { if (!m[j * nx + i]) continue;
      for (let b = -R; b <= R; b++) for (let a = -R; a <= R; a++) { if (a * a + b * b > R * R) continue; const ii = i + a, jj = j + b; if (ii >= 0 && jj >= 0 && ii < nx && jj < ny) out[jj * nx + ii] = 1; } } return out; };
  const ero = (m, r) => { const inv = new Uint8Array(NXY); for (let c = 0; c < NXY; c++) inv[c] = m[c] ? 0 : 1; const d = dil(inv, r); for (let c = 0; c < NXY; c++) d[c] = d[c] ? 0 : 1; return d; };
  const band = ero(dil(band0, 1.5), 1.5);
  // distance out of the band (chamfer, m), used for the margin ride and the dive
  const dOut = new Float32Array(NXY).fill(1e9); for (let c = 0; c < NXY; c++) if (band[c]) dOut[c] = 0;
  const a1 = cs, a2 = cs * Math.SQRT2;
  for (let pass = 0; pass < 2; pass++) {
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; let v = dOut[c];
      if (i > 0) v = Math.min(v, dOut[c - 1] + a1); if (j > 0) v = Math.min(v, dOut[c - nx] + a1); if (i > 0 && j > 0) v = Math.min(v, dOut[c - nx - 1] + a2); if (i < nx - 1 && j > 0) v = Math.min(v, dOut[c - nx + 1] + a2); dOut[c] = v; }
    for (let j = ny - 1; j >= 0; j--) for (let i = nx - 1; i >= 0; i--) { const c = j * nx + i; let v = dOut[c];
      if (i < nx - 1) v = Math.min(v, dOut[c + 1] + a1); if (j < ny - 1) v = Math.min(v, dOut[c + nx] + a1); if (i < nx - 1 && j < ny - 1) v = Math.min(v, dOut[c + nx + 1] + a2); if (i > 0 && j < ny - 1) v = Math.min(v, dOut[c + nx - 1] + a2); dOut[c] = v; } }
  // the lip: band columns whose up-slope neighbour 2 m in from the face is flat (the reef flat's edge); the rim stands there
  const lipW = new Float32Array(NXY);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (dOut[c] > o.margin) continue; const x = X(i), y = Y(j);
    const g = G[c]; if (g < -16) continue; lipW[c] = sm((g + 16) / 5) * (1 - sm((dOut[c] - 1) / (o.rim_w - 1))); }
  // 2. the starting rock: the drawn ground inside the band, riding over it in the margin, diving under it past the margin
  const T0 = new Float32Array(NXY);
  // out of the band the ride is over the column's highest ground (centre and corners): a 0.5 m column on a steep slope has ground
  // up to 0.25 tan(slope) above its centre, and the rock must cover the whole column (K3 at the wall's ends, 11 Dec)
  const h = cs / 2, Gt = (c, x, y) => Math.max(G[c], D(x - h, y - h), D(x + h, y - h), D(x - h, y + h), D(x + h, y + h));
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, d = dOut[c]; if (d > o.margin + 1) { T0[c] = -1e9; continue; }
    T0[c] = d <= 0 ? G[c] + o.rim * lipW[c] : Gt(c, X(i), Y(j)) + (d <= o.margin ? o.ride + o.rim * lipW[c] : o.ride - o.dive * (d - o.margin)); }
  const R = new Float32Array(N);
  for (let k = 0; k < nz; k++) { const z = Z(k), b = k * NXY; for (let c = 0; c < NXY; c++) R[b + c] = Math.max(0, Math.min(1, T0[c] - z + 0.5)); }
  // weathering only inside the band (soft edge 1 m), never in the margin: the margin is the join, not the face
  const live = new Float32Array(NXY); for (let c = 0; c < NXY; c++) live[c] = 1 - sm(dOut[c] / 1.0);
  // R14 envelope: the wall's ends fade over endTaper metres instead of stopping on the constant-y planes of o.ends (a buttressed
  // stretch grades into plain slope; it does not stop)
  const endEnv = y => EV ? sm((y - o.ends[0]) / EV.endTaper) * sm((o.ends[1] - y) / EV.endTaper) : 1;
  if (EV) for (let j = 0; j < ny; j++) { const e = endEnv(Y(j)); for (let i = 0; i < nx; i++) live[j * nx + i] *= e; }
  // along-wall coordinate: y (the wall runs north-south); the notch strength breaks where hard joints cross the level
  const jointAt = (x, y, az, sp, s) => { const a = (az + 10 * fbm3(x, y, 0, 50, o.seed + s, 2)) * Math.PI / 180, wx = x + 3 * fbm3(x, y, 0, 25, o.seed + 5 + s, 2), wy = y + 3 * fbm3(x, y, 0, 25, o.seed + 7 + s, 2);
    const u = (wx * Math.cos(a) + wy * Math.sin(a)) / sp, f = u - Math.floor(u); return Math.min(f, 1 - f) * sp; };
  const notchK = o.stillstands.map((zn, n) => { const arr = new Float32Array(ny); for (let j = 0; j < ny; j++) arr[j] = Math.max(0, Math.min(1.3, o.notchBias + 1.4 * fbm3(0, Y(j), n * 7.3, o.notchBreak, o.seed + 61 + n, 2))); return arr; });
  // the cemented exposure surface under each notch is patchy along the wall (where soil and roots lay, not everywhere): its
  // hardness breaks every few tens of metres, so a ledge runs and stops instead of ruling a line along the whole wall
  // R16 (coherence r13/r14: a notch exactly level for 140 m drew one ruled line, a box top, from any eye at its depth): the old
  // shoreline was level, but the notch we see is what survived: later bioerosion, collapse and differential cementing move its
  // roof up and down along the wall. notchWander metres of smooth drift per stillstand (0 = level, today's bytes)
  const notchZ = o.stillstands.map((zn, n) => { const arr = new Float32Array(ny); if (o.notchWander) for (let j = 0; j < ny; j++) arr[j] = o.notchWander * 2 * fbm3(0, Y(j), n * 3.7, o.notchWanderLam || 18, o.seed + 41 + n, 2); return arr; });
  const bandK = o.stillstands.map((zn, n) => { const arr = new Float32Array(ny); for (let j = 0; j < ny; j++) arr[j] = sm((fbm3(Y(j), 0, n * 5.1, o.bandLam, o.seed + 51 + n, 2) + 0.12) / 0.25); return arr; });
  // 3a. lowstand karst + stillstand notches + face retreat (islets exposure loop: every exposed voxel loses rock in
  //     proportion to how open it is and to its weakness)
  const al = o.alcove, Wk = new Float32Array(N);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (live[c] <= 0) continue; const x = X(i), y = Y(j);
    // the alcove joint: a vertical plane across the face (azimuth joint_az[1]) through alcove.y; dissolution along it, in a
    // band of the face height round alcove.z; the plane's own wobble keeps it from reading as a cut
    const ja = Math.abs(y - al.y + 1.2 * fbm3(x, y, 0, 6, o.seed + 71, 2) + (x - 240) * Math.tan((o.joint_az[1] - 90) * Math.PI / 180));
    const jA = Math.max(0, 1 - ja / al.w) * sm((x - 0) / 1);
    for (let k = 0; k < nz; k++) { const z = Z(k), q = k * NXY + c; let notch = 0, hard = 1;
      for (let n = 0; n < o.stillstands.length; n++) { const zn = o.stillstands[n] + (o.notchWander ? notchZ[n][j] : 0); notch += o.notch * notchK[n][j] * Math.exp(-Math.pow((z - zn) / o.notchW, 2));
        if (z < zn - o.notchW && z > zn - o.notchW - o.band) hard = Math.min(hard, 1 - (1 - o.hard) * bandK[n][j]); }
      const alc = 14 * jA * Math.exp(-Math.pow((z - al.z) / al.half, 4));
      Wk[q] = live[c] * (o.retreat * hard + notch * hard + alc); } }
  const NB = [1, -1, nx, -nx, NXY, -NXY], open = new Float32Array(N);
  const exposure = () => { for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) { const q = k * NXY + j * nx + i; if (R[q] <= 0) { open[q] = 0; continue; }
      let a = 0; for (let e = 0; e < 6; e++) a += 1 - R[q + NB[e]]; open[q] = a / 6; } };
  const dissolve = (W2, steps) => { for (let st = 0; st < steps; st++) { exposure();
      for (let k = 1; k < nz - 1; k++) { for (let c = 0; c < NXY; c++) { const q = k * NXY + c; if (open[q] <= 0 || W2[q] <= 0) continue; R[q] = Math.max(0, R[q] - o.rate * open[q] * W2[q]); } } } };
  dissolve(Wk, o.steps);
  // 4. coral accretion: air next to rock gains rock at light x swell x the feeding rock's openness (convex grows fastest);
  //    growth goes up and out (rock below feeds most, sideways less, above little). Along the wall the feed follows the lip's
  //    plan convexity (bulges catch the swell) times patchy recruitment; one prow gets more feed.
  const gr = o.grow, sf = gr.swell_from * Math.PI / 180, sx = Math.sin(sf), sy = Math.cos(sf);
  const lipX = new Float32Array(ny);   // the lip line x(y): first band column from the west
  for (let j = 0; j < ny; j++) { lipX[j] = NaN; for (let i = 0; i < nx; i++) if (band[j * nx + i]) { lipX[j] = X(i); break; } }
  const conv = new Float32Array(ny);   // plan convexity at the buttress scale: lip x minus its 30 m running mean (east = out)
  for (let j = 0; j < ny; j++) { if (isNaN(lipX[j])) continue; let s = 0, n = 0; const R2 = Math.round(15 / cs); for (let b = -R2; b <= R2; b++) { const jj = j + b; if (jj >= 0 && jj < ny && !isNaN(lipX[jj])) { s += lipX[jj]; n++; } } conv[j] = lipX[j] - s / n; }
  const alongF = new Float32Array(ny);
  for (let j = 0; j < ny; j++) { const y = Y(j), P = gr.prow, pr = P ? P.feed * Math.exp(-Math.pow((y - P.y) / P.r, 2)) : 0;
    // spurs, not a curtain: recruitment is patchy, so the grooves between buttresses get almost nothing
    alongF[j] = (sm((fbm3(0, y, 3.1, gr.lam, o.seed + 81, 2) + gr.spurBias + gr.conv * 0.04 * conv[j]) / 0.28) + pr) * endEnv(y); }
  // the old face line per row and level (before any weathering): reach is measured from it, so a buttress is a spur of
  // limited reach, not a slab spreading over the blue
  const face0 = new Float32Array(ny * nz).fill(NaN);
  for (let j = 0; j < ny; j++) for (let k = 0; k < nz; k++) { const z = Z(k); for (let i = 0; i < nx; i++) { const c = j * nx + i; if (dOut[c] <= o.margin && T0[c] < z) { face0[j * nz + k] = X(i); break; } } }
  // R14 envelope: each row's crest = the lip's own ground (plus the rim), so spurs roll over into the reef top at its real height
  // instead of being cut level at grow.top; zf = the spur root depth. roll(s): full reach up to the belly, a convex shoulder to 0
  const zcJ = new Float32Array(ny).fill(gr.top), zfE = gr.bottom - 14;
  if (EV) for (let j = 0; j < ny; j++) { if (isNaN(lipX[j])) continue; const i = Math.round((lipX[j] - bx0) / cs - 0.5); zcJ[j] = Math.min(-1, G[j * nx + i] + o.rim); }
  let zcMax = gr.top; for (let j = 0; j < ny; j++) zcMax = Math.max(zcMax, zcJ[j]);
  const rollS = s => s <= EV.belly ? 1 : s >= 1 ? 0 : 1 - Math.pow((s - EV.belly) / (1 - EV.belly), EV.crownPow);
  const reachJ = new Float32Array(ny);
  for (let j = 0; j < ny; j++) { const P = gr.prow, y = Y(j); reachJ[j] = gr.reach + (P ? P.reach * Math.exp(-Math.pow((y - P.y) / P.r, 2)) : 0); }
  // SPUR BODIES (R4b, critic r4 fault 2 "buttresses are flat panels"): a reach cap on voxel accretion makes planar fronts,
  // so the structure changes: each buttress is one coral mass rooted on the face where recruitment and the lip's bulge peak
  // (alongF maxima, at least spurGap apart). Its outward reach follows the light (deepest short, widest near the top, so it
  // leans out), its cross-section is a rounded lobe whose width also follows the light, and its axis wanders a little with
  // depth. The voxel accretion below then only roughens it (few steps).
  const spurs = [], FW = gr.framework ? Object.assign({ gens: 5, rLo: 1.5, rK: 2.0, space: 0.8, cement: 2, lo: [-48, -26], hi0: -30, plateZ: -25, plate: 0.5, feed: 1.0, reachK: 1.3, zMin: -42, zMax: -9, out: 0.4, up: 0.2, sizeSig: 0, plateShare: 0, plateW: 1.4, plateH: 0.4, prune: false, chutes: null }, gr.framework) : null;
  if (gr.spurs && !FW) { const cand = []; for (let j = 2; j < ny - 2; j++) { const y = Y(j); if (y < o.ends[0] + 6 || y > o.ends[1] - 6) continue; if (alongF[j] > gr.spurMin && alongF[j] >= alongF[j - 1] && alongF[j] >= alongF[j + 1]) cand.push([alongF[j], y]); }
    cand.sort((a, b) => b[0] - a[0]); for (const [f, y] of cand) if (spurs.every(sp => Math.abs(sp.y - y) >= gr.spurGap)) spurs.push({ y, f: Math.min(1.6, f), lean: hash3(Math.round(y * 10), 3, 0, o.seed) < 0.5 ? -1 : 1 });
    for (const sp of spurs) { const P = gr.prow; if (P && Math.abs(sp.y - P.y) < P.r) sp.prow = true; }
    for (const sp of spurs) { const jr = Math.max(0, Math.min(ny - 1, Math.round((sp.y - by0) / cs - 0.5))); sp.zc = EV ? zcJ[jr] : gr.top;
      sp.side = EV ? 1 + EV.asym * (2 * hash3(Math.round(sp.y * 10), 5, 0, o.seed) - 1) : 1; }
    const zTop = EV ? Math.max(...spurs.map(sp => sp.zc), gr.top) : gr.top + 0.5;
    for (let k = 1; k < nz - 1; k++) { const z = Z(k); if (z > zTop || z < gr.bottom - 14) continue; const lt = Math.exp((z - gr.top) / gr.efold);
      for (const sp of spurs) { const R0 = (sp.prow ? gr.prow.reach + gr.reach : gr.reach) * Math.min(1, sp.f), hw0 = gr.spurW + 2.5 * Math.min(1, sp.f);
        let reach, hwL, hwR, pw = 2.4, hk = 3;
        if (EV) { if (z > sp.zc) continue; const s2 = (z - zfE) / (sp.zc - zfE); reach = R0 * sm(s2 / 0.45) * rollS(s2);   // rooted base, belly, rolled crown
          // R15 stacked heads: a buttress is coral heads grown on heads, so its reach and width swell and pinch with depth (one smooth
          // field per spur, period ~stackLam m) instead of one section swept down the belly (the straight full-height spur edges, r01)
          if (EV.stack > 0) reach *= 1 - EV.stack * sm(0.5 + 1.6 * fbm3(sp.y * 3.7, z, 0, EV.stackLam, o.seed + 97, 2));
          if (reach < 0.3) continue; const w = hw0 * (EV.wMin + (1 - EV.wMin) * reach / R0); hwL = w * sp.side; hwR = w * (2 - sp.side); pw = EV.secPow; hk = 1.5; }
        else { if (z > gr.top + 0.5) continue; const base = sm((z - gr.bottom + 14) / 22); reach = R0 * (0.45 + 0.55 * lt) * base; hwL = hwR = hw0 * (1.25 - 0.35 * lt); }   // rooted: the base flares into the face (no hanging column)
        const hw = Math.max(hwL, hwR);
        const yc = sp.y + sp.lean * 0.12 * (z - gr.top) + (EV ? EV.wander * fbm3(sp.y, z, 0, EV.wanderLam, o.seed + 93, 2) : 1.5 * fbm3(sp.y, z, 0, 9, o.seed + 93, 2));
        for (let j = Math.max(1, Math.floor((yc - hw - 2 - by0) / cs)); j <= Math.min(ny - 2, Math.ceil((yc + hw + 2 - by0) / cs)); j++) { const fx = face0[j * nz + k]; if (isNaN(fx)) continue; const y = Y(j), u = (y - yc) / (y < yc ? hwL : hwR);
          if (Math.abs(u) >= 1.15) continue;
          for (let i = 1; i < nx - 1; i++) { const de = X(i) - fx; if (de < -1 || de > reach + 2) continue; const x = X(i);
            const q = Math.pow(Math.max(0, de) / reach, 2) + Math.pow(Math.abs(u), pw) + 0.12 * fbm3(x, y, z, 2.5, o.seed + 95, 2);
            const c = j * nx + i, qq = k * NXY + c; R[qq] = Math.max(R[qq], Math.min(1, Math.max(0, (1 - q) * hk))); } } } } }
  const gain = new Float32Array(N), WU = [gr.wOut, gr.wIn, gr.wSide, gr.wSide, gr.wUp, gr.wDown];   // rock at -x (grow out, east), +x, -y, +y, below (grow up), above
  const NBr = [-1, 1, -nx, nx, -NXY, NXY];   // neighbour of an air cell that holds the feeding rock
  const cement = (steps, capped) => { for (let st = 0; st < steps; st++) { exposure(); gain.fill(0);
    for (let k = 1; k < nz - 1; k++) { const z = Z(k); if ((EV ? z > zcMax : z > gr.top) || z < gr.bottom) continue; const light = Math.exp((Math.min(z, gr.top) - gr.top) / gr.efold) * sm((z - gr.bottom) / 4);
      for (let j = 1; j < ny - 1; j++) { const y = Y(j); if (y < o.ends[0] || y > o.ends[1]) continue; const fx = face0[j * nz + k]; if (isNaN(fx)) continue; const rl = EV ? rollS((z - zfE) / (zcJ[j] - zfE)) : 1; if (rl <= 0) continue;
        // a buttress is a body, not a panel: its reach swells and narrows with depth (coral heads stacked on heads), so the
        // front is rounded in both directions and leans out toward the light; the prow keeps its extra reach
        const fj = alongF[j], rj = reachJ[j] * (gr.bodyMin + (1 - gr.bodyMin) * sm(0.5 + 0.9 * fbm3(0, y * 0.8, z * 0.5, gr.bodyLam, o.seed + 87, 2))) * (0.55 + 0.45 * sm((z - gr.bottom) / 18));
        for (let i = 1; i < nx - 1; i++) { const c = j * nx + i, q = k * NXY + c; if (R[q] >= 1) continue;
          const de = X(i) - fx; if (capped && de > rj) continue; const reachF = capped ? 1 - sm((de - 0.5 * rj) / (0.5 * rj)) : 1;
          let g = 0, hit = false; for (let e = 0; e < 6; e++) { const r = q + NBr[e]; if (R[r] <= 0.5) continue; hit = true; g += WU[e] * open[r]; }
          if (!hit || g <= 0) continue;
          const facing = Math.max(0, nxh[c] * sx + nyh[c] * sy);
          gain[q] = light * rl * fj * reachF * (0.35 + 0.65 * facing) * Math.pow(Math.min(1, g / gr.gnorm), gr.gpow); } } }
    for (let k = 1; k < nz - 1; k++) for (let c = 0; c < NXY; c++) { const q = k * NXY + c; if (gain[q] > 0) R[q] = Math.min(1, R[q] + gr.rate * gain[q]); } } };
  // R21 FRAMEWORK (Fable design plans/level_design/r21/design_review.md): the face is grown as coral generations instead of
  // swept spur bodies joined by a hard max (the full-height creases, no 2-6 m tier). Deepest first as the sea rose, each generation
  // recruits dome heads (plates below plateZ) on the current surface where light x swell facing x recruitment x openness feed
  // them (proud rock gets most, so heads stack on heads and spurs EMERGE), deposits them as a soft SUM (fillets, not creases),
  // never fills air under rock (rock_head.py keep mask: notches and roofs stay open), then cements with a few uncapped accretion steps.
  let fwHeads = 0, fwPruned = 0;
  // R21 round 3 CHUTES (both round-2 critics: all convex, no vertical grooves or concave faces): where recruitment is poorest
  // (alongF lows between the spurs) sand drains down the face; it abrades the rock and keeps larvae off, so grooves run down between
  // the buttresses. chuteK(y, z): low alongF, the groove axis wandering a little with depth
  const LIP = FW && FW.lip ? Object.assign({ out: 0.9, drop: 0, edge: 2 }, FW.lip) : null;
  const CH = FW && FW.chutes ? Object.assign({ lo: 0.25, hi: 0.55, wander: 1.5, lam: 10, w: 2.5, steps: 20, depth: 3 }, FW.chutes) : null;
  const chuteAt = (j, z) => { if (!CH) return 0; const y = Y(j) + CH.wander * fbm3(0, Y(j), z, CH.lam, o.seed + 131, 2), jj = Math.max(0, Math.min(ny - 1, Math.round((y - by0) / cs - 0.5)));
    const e = endEnv(Y(jj)); if (e < 0.98) return 0; return (1 - sm((alongF[jj] / e - CH.lo) / (CH.hi - CH.lo))) * sm((e - 0.98) / 0.02); };   // no chutes where the wall fades out (its ends: alongF is low there by the taper, not by poor recruitment; E5)
  if (FW) { const sp2 = (4 / cs) | 0, dep = new Float32Array(N);
    for (let g = 0; g < FW.gens; g++) { const tg = FW.gens > 1 ? g / (FW.gens - 1) : 1, lo = FW.lo[0] + tg * (FW.lo[1] - FW.lo[0]), hi = FW.hi0 + tg * (zcMax - FW.hi0);
      exposure(); const acc = [], H = new Map(), hk = (x, y, z) => Math.floor(x / 4) + ',' + Math.floor(y / 4) + ',' + Math.floor(z / 4);
      for (let k = 1; k < nz - 1; k++) { const z = Z(k); if (z < Math.max(lo, FW.zMin) || z > Math.min(hi, FW.zMax)) continue; const light = Math.exp((Math.min(z, gr.top) - gr.top) / gr.efold);
        for (let j = 1; j < ny - 1; j++) { const y = Y(j), fx = face0[j * nz + k]; if (isNaN(fx)) continue; const rl = EV ? rollS((z - zfE) / (zcJ[j] - zfE)) : 1; if (rl <= 0) continue; const ee = endEnv(y);
          for (let i = 1; i < nx - 1; i++) { const c = j * nx + i, q = k * NXY + c; if (live[c] <= 0 || R[q] < 0.5 || open[q] <= 0) continue;
            const de = X(i) - fx, reachF = 1 - sm(de / (FW.reachK * reachJ[j])), facing = Math.max(0, nxh[c] * sx + nyh[c] * sy);
            const feed = (1 - chuteAt(j, z)) * FW.feed * light * (0.35 + 0.65 * facing) * (0.15 + 0.85 * Math.min(1, alongF[j])) * Math.pow(open[q], 1.5) * rl * ee * live[c] * reachF;
            if (hash3(i, j, k, o.seed + 1000 + g) >= feed) continue;
            // R21 round 2 (both critics: near-uniform lobes = a bubble pile): head size spreads by recruitment luck and feed (sizeSig, log scale),
            // and some heads grow as plates (plateShare: wide, thin, reaching out: the shelves that tie lobes into one wall)
            const x = X(i), hs = 2 * hash3(i, j, k, o.seed + 1500 + g) - 1, r = (FW.rLo + FW.rK * light) * Math.exp(FW.sizeSig * (hs + 0.5 * (Math.min(1, alongF[j]) - 0.5))); let clash = false;
            for (let a = -1; a <= 1 && !clash; a++) for (let bb = -1; bb <= 1 && !clash; bb++) for (let cc = -1; cc <= 1 && !clash; cc++) { const L = H.get((Math.floor(x / 4) + a) + ',' + (Math.floor(y / 4) + bb) + ',' + (Math.floor(z / 4) + cc)); if (L) for (const h2 of L) if (Math.hypot(h2.x - x, h2.y - y, h2.z - z) < FW.space * Math.max(r, h2.r)) { clash = true; break; } }
            if (clash) continue; const hd = { x, y, z, r, i, j, k, plate: hash3(i, j, k, o.seed + 1700 + g) < FW.plateShare }; acc.push(hd); const kk = hk(x, y, z); if (H.has(kk)) H.get(kk).push(hd); else H.set(kk, [hd]); } } }
      // deposit: centre out along the field gradient and up; a dome above plateZ, a flattened plate below (shingles, overhangs)
      dep.fill(0);
      for (const hd of acc) { const q0 = hd.k * NXY + hd.j * nx + hd.i; let gx = R[q0 - 1] - R[q0 + 1], gy = R[q0 - nx] - R[q0 + nx], gz = R[q0 - NXY] - R[q0 + NXY]; const gl = Math.hypot(gx, gy, gz) || 1; gx /= gl; gy /= gl; gz /= gl;
        const r = hd.plate ? hd.r * FW.plateW : hd.r, rz = hd.plate ? FW.plateH * hd.r : hd.z < FW.plateZ ? FW.plate * r : r;
        // R22 LIPS (both R21 critics: fat lens ledges, a convex bubble pile): a plate grows as a real plating colony does, out over open
        // water toward the light, flat underneath (its own shade: nothing grows or settles under it), so the lip has a thin edge and a
        // sharp undercut. The plate is pushed out along the HORIZONTAL outward gradient (lip.out x r) and only its top half is laid.
        const lp = hd.plate && LIP, hl = lp ? Math.hypot(gx, gy) || 1 : 1, ox = lp ? LIP.out * gx / hl : FW.out * gx, oy = lp ? LIP.out * gy / hl : FW.out * gy;
        const cx = hd.x + ox * r, cy = hd.y + oy * r, cz = hd.z + (lp ? LIP.drop * r : FW.out * r * gz + (hd.plate ? 0 : FW.up * r));
        const i0 = Math.max(1, Math.floor((cx - r - bx0) / cs)), i1 = Math.min(nx - 2, Math.ceil((cx + r - bx0) / cs)), j0 = Math.max(1, Math.floor((cy - r - by0) / cs)), j1 = Math.min(ny - 2, Math.ceil((cy + r - by0) / cs)), k0 = Math.max(1, Math.floor((cz - rz - bz0) / cs)), k1 = Math.min(nz - 2, Math.ceil((cz + rz - bz0) / cs));
        for (let k = k0; k <= k1; k++) for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const c = j * nx + i; if (live[c] <= 0) continue; const ex = (X(i) - cx) / r, ey = (Y(j) - cy) / r, ez = (Z(k) - cz) / rz, dist = Math.sqrt(ex * ex + ey * ey + ez * ez) * r;
          let v = Math.max(0, Math.min(1, (r - dist) / (2 * cs))); if (lp && ez < 0) v = 0;   // flat underside
          if (lp) v = Math.min(1, v * LIP.edge); if (v > 0) dep[k * NXY + c] += v * live[c]; } }
      for (let q = NXY; q < N - NXY; q++) { if (dep[q] <= 0) continue; if (R[q] < 0.5 && R[q + NXY] >= 0.5) continue; R[q] = Math.min(1, R[q] + dep[q]); }   // keep mask: air under rock stays open
      fwHeads += acc.length; cement(FW.cement, false); }
    if (CH) { const Wc = new Float32Array(N);   // abrasion: only the face and what grew on it (x past the old face - depth), never the reef top
      for (let k = 1; k < nz - 1; k++) { const z = Z(k); if (z > zcMax - 1 || z < gr.bottom - 14) continue; for (let j = 1; j < ny - 1; j++) { const fx = face0[j * nz + k]; if (isNaN(fx)) continue; const ck = chuteAt(j, z); if (ck <= 0.02) continue;
          for (let i = 1; i < nx - 1; i++) { const c = j * nx + i; if (live[c] <= 0 || X(i) < fx - CH.depth) continue; Wc[k * NXY + c] = 22 * ck * live[c]; } } }
      dissolve(Wc, CH.steps); }
    // unsupported rock falls (critics: cap pieces read as detached, r01): solid not connected to the old rock (at or under T0) is removed
    if (FW.prune) { const seen = new Uint8Array(N), st = []; for (let k = 0; k < nz; k++) for (let c = 0; c < NXY; c++) { const q = k * NXY + c; if (R[q] >= 0.5 && Z(k) <= T0[c]) { seen[q] = 1; st.push(q); } }
      while (st.length) { const q = st.pop(); for (let e = 0; e < 6; e++) { const r2 = q + NB[e]; if (r2 >= 0 && r2 < N && !seen[r2] && R[r2] >= 0.5) { seen[r2] = 1; st.push(r2); } } }
      for (let q = 0; q < N; q++) if (R[q] >= 0.5 && !seen[q]) { fwPruned += R[q] * cs * cs * cs; R[q] = 0; } } }
  else cement(gr.steps, true);
  // 5. bioerosion along the window joint: a vertical plane across the prow (normal along y), in a soft bed at window.z
  const wn = o.window; if (wn) { const W2 = new Float32Array(N);
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, x = X(i), y = Y(j); if (dOut[c] > 0.5 && G[c] > Z(0)) {
      const d = Math.abs(y - wn.y + 0.6 * fbm3(x, y, 0, 4, o.seed + 91, 2)); const jw = Math.max(0, 1 - d / wn.w); if (jw <= 0) continue;
      for (let k = 0; k < nz; k++) { const z = Z(k); W2[k * NXY + c] = 22 * jw * Math.exp(-Math.pow((z - wn.z) / wn.half_h, 4)); } } }
    // only rock that grew out past the old face dissolves here (the window is through the prow, not into the cliff)
    for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (isNaN(lipX[j]) || X(i) < lipX[j] + 3) for (let k = 0; k < nz; k++) W2[k * NXY + c] = 0; }
    dissolve(W2, wn.steps); }
  // 6. thin rock breaks: a voxel with water under it and less than minThick of rock above it in its column falls
  let fallen = 0;
  for (let it = 0; it < 3; it++) for (let c = 0; c < NXY; c++) for (let k = 1; k < nz - 1; k++) { const q = k * NXY + c; if (R[q] < 0.5 || R[q - NXY] >= 0.5) continue;
    let run = 0; for (let kk = k; kk < nz && R[kk * NXY + c] >= 0.5 && run <= o.minThick; kk++) run++;
    if (run < o.minThick && k + run < nz && R[(k + run) * NXY + c] < 0.5) { for (let kk = k; kk < k + run; kk++) { fallen += R[kk * NXY + c] * cs * cs * cs; R[kk * NXY + c] = 0; } } }
  // 7. smoothing (the voxel staircase), then surface nets
  let S = R; for (let p = 0; p < o.smooth; p++) { const S2 = new Float32Array(N); for (let q = 0; q < N; q++) { const k = (q / NXY) | 0, c = q - k * NXY, i = c % nx, j = (c - i) / nx;
      if (i < 1 || j < 1 || k < 1 || i >= nx - 1 || j >= ny - 1 || k >= nz - 1) { S2[q] = S[q]; continue; } let s = 4 * S[q]; for (let e = 0; e < 6; e++) s += S[q + NB[e]]; S2[q] = s / 10; } S = S2; }
  return { S, spurs, framework_heads: fwHeads, framework_pruned_m3: +fwPruned.toFixed(1), grid: { nx, ny, nz, cs, x0: bx0, y0: by0, z0: bz0 }, G, band, dOut, lipX, conv, alongF, fallen_m3: +fallen.toFixed(1), ms: Date.now() - t0, opts: o };
}

// the understorey of a column: the top of the lowest solid run (what you see with every overhang taken away)
function understorey(r, x, y) {
  const { nx, ny, nz, cs, x0, y0, z0 } = r.grid, i = Math.floor((x - x0) / cs), j = Math.floor((y - y0) / cs);
  if (i < 0 || j < 0 || i >= nx || j >= ny) return null; const c = j * nx + i, NXY = nx * ny;
  let k = 0; while (k < nz && r.S[k * NXY + c] >= 0.5) k++; return k === 0 ? -Infinity : z0 + k * cs; }
// the iso surface the mesh shows (S = 0.5, linear between voxel centres in z): the seam check reads this, not the voxel blocks
function insideIso(r, x, y, z) {
  const { nx, ny, nz, cs, x0, y0, z0 } = r.grid, i = Math.floor((x - x0) / cs), j = Math.floor((y - y0) / cs);
  if (i < 0 || j < 0 || i >= nx || j >= ny) return false; const f = (z - z0) / cs - 0.5, k = Math.floor(f), t = f - k, NXY = nx * ny;
  if (k < 0) return true; if (k >= nz - 1) return false; const c = j * nx + i; return r.S[k * NXY + c] * (1 - t) + r.S[(k + 1) * NXY + c] * t >= 0.5; }
// R22 pond (Fable r22 review: sand on every convex crown = the 'sliced caps'): mean field over a 1.5 m cube round the point; a flat
// face reads ~0.5, a convex crown less, a ledge back / saddle / chute floor more. pond 0..1 = where sediment settles and stays.
function pond(r, x, y, z) {
  const { nx, ny, nz, cs, x0, y0, z0 } = r.grid, S = r.S, NXY = nx * ny, R = Math.round(1.5 / cs), i0 = Math.floor((x - x0) / cs), j0 = Math.floor((y - y0) / cs), k0 = Math.floor((z - z0) / cs);
  let s = 0, n = 0; for (let k = k0 - R; k <= k0 + R; k++) for (let j = j0 - R; j <= j0 + R; j++) for (let i = i0 - R; i <= i0 + R; i++) { n++; if (i < 0 || j < 0 || i >= nx || j >= ny || k >= nz) continue; s += k < 0 ? 1 : S[k * NXY + j * nx + i]; }
  const m = s / n, t = Math.max(0, Math.min(1, (m - 0.40) / 0.12)); return t * t * (3 - 2 * t); }
function solidAt(r, x, y, z) {
  const { nx, ny, nz, cs, x0, y0, z0 } = r.grid, i = Math.floor((x - x0) / cs), j = Math.floor((y - y0) / cs), k = Math.floor((z - z0) / cs);
  if (i < 0 || j < 0 || i >= nx || j >= ny || k >= nz) return false; if (k < 0) return true; return r.S[k * nx * ny + j * nx + i] >= 0.5; }

// naive surface nets (islets.js nets): one vertex per crossed cell, quads between; faces deeper than bury m under the ground
// function gz(x, y) are dropped (the ground covers them). Normals from the field gradient.
function mesh(r, gz, bury) {
  const { nx, ny, nz, cs, x0: xa, y0: ya, z0 } = r.grid, S = r.S, NXY = nx * ny, vid = new Int32Array(N_(r)).fill(-1), P = [], I = [];
  const corner = [[0,0,0],[1,0,0],[0,1,0],[1,1,0],[0,0,1],[1,0,1],[0,1,1],[1,1,1]], edges = [[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]];
  const at = (i, j, k) => S[k * NXY + j * nx + i];
  for (let k = 0; k < nz - 1; k++) for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
    let m = 0; const v = []; for (let c = 0; c < 8; c++) { const [a, b, d] = corner[c]; const s = at(i + a, j + b, k + d); v.push(s); if (s >= 0.5) m |= 1 << c; }
    if (m === 0 || m === 255) continue; let sx = 0, sy = 0, sz = 0, n = 0;
    for (const [p, q] of edges) { if ((v[p] >= 0.5) === (v[q] >= 0.5)) continue; const t = (0.5 - v[p]) / (v[q] - v[p]); const A = corner[p], B = corner[q]; sx += A[0] + t * (B[0] - A[0]); sy += A[1] + t * (B[1] - A[1]); sz += A[2] + t * (B[2] - A[2]); n++; }
    vid[k * NXY + j * nx + i] = P.length / 3; P.push(xa + (i + 0.5 + sx / n) * cs, ya + (j + 0.5 + sy / n) * cs, z0 + (k + 0.5 + sz / n) * cs); }
  const quad = (a, b, c, d, flip) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; const hi = Math.max(P[3 * a + 2], P[3 * b + 2], P[3 * c + 2], P[3 * d + 2]), lo = Math.min(gz(P[3 * a], P[3 * a + 1]), gz(P[3 * b], P[3 * b + 1]), gz(P[3 * c], P[3 * c + 1]), gz(P[3 * d], P[3 * d + 1])); if (hi < lo - bury) return; /* buried under the ground at all four corners */ if (flip) I.push(a, c, b, a, d, c); else I.push(a, b, c, a, c, d); };
  const V = (i, j, k) => (i < 0 || j < 0 || k < 0 || i >= nx - 1 || j >= ny - 1 || k >= nz - 1) ? -1 : vid[k * NXY + j * nx + i];
  for (let k = 1; k < nz - 1; k++) for (let j = 1; j < ny - 1; j++) for (let i = 1; i < nx - 1; i++) { const s0 = at(i, j, k) >= 0.5;
    if (s0 !== (at(i + 1, j, k) >= 0.5)) quad(V(i, j - 1, k - 1), V(i, j, k - 1), V(i, j, k), V(i, j - 1, k), !s0);
    if (s0 !== (at(i, j + 1, k) >= 0.5)) quad(V(i - 1, j, k - 1), V(i - 1, j, k), V(i, j, k), V(i, j, k - 1), !s0);
    if (s0 !== (at(i, j, k + 1) >= 0.5)) quad(V(i - 1, j - 1, k), V(i, j - 1, k), V(i, j, k), V(i - 1, j, k), !s0); }
  const nv = P.length / 3, nor = new Float32Array(nv * 3);
  const smp = (x, y, z) => { const i = Math.max(0, Math.min(nx - 1, Math.round((x - xa) / cs - 0.5))), j = Math.max(0, Math.min(ny - 1, Math.round((y - ya) / cs - 0.5))), k = Math.max(0, Math.min(nz - 1, Math.round((z - z0) / cs - 0.5))); return at(i, j, k); };
  for (let v = 0; v < nv; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2], e = cs;
    let gx = smp(x - e, y, z) - smp(x + e, y, z), gy = smp(x, y - e, z) - smp(x, y + e, z), gzz = smp(x, y, z - e) - smp(x, y, z + e); const l = Math.hypot(gx, gy, gzz) || 1;
    nor[3 * v] = gx / l; nor[3 * v + 1] = gy / l; nor[3 * v + 2] = gzz / l; }
  // drop vertices no face uses (the buried skirt), keep order
  const used = new Int32Array(nv).fill(-1); let m = 0; for (const a of I) if (used[a] < 0) used[a] = -2;
  for (let v = 0; v < nv; v++) if (used[v] === -2) used[v] = m++;
  const pos = new Float32Array(m * 3), nr = new Float32Array(m * 3);
  for (let v = 0; v < nv; v++) { const u = used[v]; if (u < 0) continue; for (let q = 0; q < 3; q++) { pos[3 * u + q] = P[3 * v + q]; nr[3 * u + q] = nor[3 * v + q]; } }
  return { pos, nor: nr, idx: Uint32Array.from(I, a => used[a]) };
}
const N_ = r => r.grid.nx * r.grid.ny * r.grid.nz;

// RECESS (design review B): inside the rock's footprint the drawn ground goes under the rock, never through it: no holes in
// the live ground or its collider, no vertex tuck. Target per 0.5 m column: understorey - skin (the floor you would see with
// every overhang gone, 0.3 m under it). The island grid's 1 m cells are lowered until the engine's own drawn function
// (blend with the flank, 2 m box-mean level, the live mesh's triangles) is under the target everywhere in the footprint.
// Only cells inside the footprint less a 1 m edge move; every other byte of the grid stays.
// WH: world_height.js module; isl, flank: grids ({nx, nz, cell, x0, z0, h}); returns {h: new island heights, cells, iters, worst}
function recess(r, WH, isl, flank, skin) {
  // Closed form, no iteration: the drawn height at a point is a convex mix of the island cells round it (2 x 2 means, then the
  // mesh triangle) blended with the flank by w, so if every island cell within REACH of a point is at most
  // (target - (1 - w) flank) / w, the drawn ground there is at most the target. Each cell takes the least such bound over the
  // targets within REACH (a 7 m square window: conservative, the over-recess stays hidden under the rock).
  skin = skin == null ? 0.3 : skin; const o = r.opts, { nx, ny, cs, x0, y0 } = r.grid, NXY = nx * ny, REACH = 3.5;
  const h = Float32Array.from(isl.h), cells = [];
  const W0 = WH.make(isl, flank), fl2 = W0.lod[2][1];
  const bound = new Float32Array(NXY).fill(Infinity);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (r.dOut[c] > o.margin) continue; const x = x0 + (i + 0.5) * cs, y = y0 + (j + 0.5) * cs;
    const u = understorey(r, x, y); if (u == null || u === -Infinity) continue; const w = Math.max(0.05, W0.islandWeight(x, -y)), f = WH.sample(fl2, x, -y);
    bound[c] = (u - skin - (1 - w) * f) / w; }
  // square min filter, separable (x then y), radius REACH
  const R = Math.ceil(REACH / cs), tmp = new Float32Array(NXY), fb = new Float32Array(NXY);
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { let m = Infinity; for (let a = Math.max(0, i - R); a <= Math.min(nx - 1, i + R); a++) m = Math.min(m, bound[j * nx + a]); tmp[j * nx + i] = m; }
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { let m = Infinity; for (let b = Math.max(0, j - R); b <= Math.min(ny - 1, j + R); b++) m = Math.min(m, tmp[b * nx + i]); fb[j * nx + i] = m; }
  for (let cj = 0; cj < isl.nz; cj++) { const y = -(isl.z0 + cj * isl.cell); if (y < y0 || y >= y0 + ny * cs) continue;
    for (let ci = 0; ci < isl.nx; ci++) { const x = isl.x0 + ci * isl.cell; if (x < x0 || x >= x0 + nx * cs) continue;
      const i = Math.floor((x - x0) / cs), j = Math.floor((y - y0) / cs), c = j * nx + i; if (r.dOut[c] > o.margin - o.keep) continue;
      const k = cj * isl.nx + ci, v = fb[c]; if (v < h[k]) { h[k] = v; cells.push(k); } } }
  const W = WH.make({ ...isl, h }, flank); let worst = 0;
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i; if (r.dOut[c] >= o.margin || bound[c] === Infinity) continue; const x = x0 + (i + 0.5) * cs, y = y0 + (j + 0.5) * cs;
    const e = W.drawn(x, -y, 2, W.LIVE_OX, W.LIVE_OZ) - (bound[c] * Math.max(0.05, W0.islandWeight(x, -y)) + (1 - Math.max(0.05, W0.islandWeight(x, -y))) * WH.sample(fl2, x, -y)); worst = Math.max(worst, e); }
  return { h, cells: cells.sort((a, b) => a - b), iters: 0, worst: +worst.toFixed(3), W };
}
// LOD 1: the same field at 1 m (2 x 2 x 2 mean): re-meshed, never decimated (design review D); also the collision
function coarsen(r) {
  const { nx, ny, nz, cs, x0, y0, z0 } = r.grid, mx = nx >> 1, my = ny >> 1, mz = nz >> 1, S = new Float32Array(mx * my * mz), NXY = nx * ny;
  for (let k = 0; k < mz; k++) for (let j = 0; j < my; j++) for (let i = 0; i < mx; i++) { let s = 0;
    for (let c = 0; c < 2; c++) for (let b = 0; b < 2; b++) for (let a = 0; a < 2; a++) s += r.S[(2 * k + c) * NXY + (2 * j + b) * nx + 2 * i + a];
    S[k * mx * my + j * mx + i] = s / 8; }
  return { S, grid: { nx: mx, ny: my, nz: mz, cs: cs * 2, x0, y0, z0 } };
}
// pieces on a square tile grid (island m): each triangle goes to the tile of its first vertex's centroid; vertices re-indexed
function split(m, tile) {
  const out = new Map(), nt = m.idx.length / 3;
  for (let t = 0; t < nt; t++) { const a = m.idx[3 * t], b = m.idx[3 * t + 1], c = m.idx[3 * t + 2];
    const cx = (m.pos[3 * a] + m.pos[3 * b] + m.pos[3 * c]) / 3, cy = (m.pos[3 * a + 1] + m.pos[3 * b + 1] + m.pos[3 * c + 1]) / 3;
    const tx = Math.floor(cx / tile), ty = Math.floor(cy / tile), key = tx + "_" + ty;
    let p = out.get(key); if (!p) { p = { tx, ty, map: new Map(), pos: [], nor: [], idx: [] }; out.set(key, p); }
    for (const v of [a, b, c]) { let u = p.map.get(v); if (u === undefined) { u = p.pos.length / 3; p.map.set(v, u); for (let q = 0; q < 3; q++) { p.pos.push(m.pos[3 * v + q]); p.nor.push(m.nor[3 * v + q]); } } p.idx.push(u); } }
  return [...out.values()].sort((a, b) => a.tx - b.tx || a.ty - b.ty).map(p => ({ tx: p.tx, ty: p.ty, pos: Float32Array.from(p.pos), nor: Float32Array.from(p.nor), idx: Uint32Array.from(p.idx) }));
}
// pass-check measures over the face band (design review C): roofs, lit ledge tops, overhang share, notch levels, buttresses
function measure(r, W2) {
  const gz = (x, y) => W2.drawn(x, -y, 2, W2.LIVE_OX, W2.LIVE_OZ), m = mesh(r, gz, 1.0), { nx, cs, x0, y0 } = r.grid, o = r.opts;
  const inBand = (x, y) => { const i = Math.floor((x - x0) / cs), j = Math.floor((y - y0) / cs); return r.dOut[j * nx + i] <= 0.5; };
  let roof = 0, top = 0, face = 0, over = 0; const roofZ = {}; const nt = m.idx.length / 3;
  for (let t = 0; t < nt; t++) { const A = [0, 1, 2].map(q => m.idx[3 * t + q]).map(v => [m.pos[3 * v], m.pos[3 * v + 1], m.pos[3 * v + 2]]);
    const u = [0, 1, 2].map(q => A[1][q] - A[0][q]), w = [0, 1, 2].map(q => A[2][q] - A[0][q]), n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]];
    const l = Math.hypot(...n), ar = l / 2, nzv = n[2] / (l || 1), cx = (A[0][0] + A[1][0] + A[2][0]) / 3, cy = (A[0][1] + A[1][1] + A[2][1]) / 3, cz = (A[0][2] + A[1][2] + A[2][2]) / 3;
    if (cz > -9 || !inBand(cx, cy)) continue;
    if (nzv <= -0.5) { roof += ar; const b = Math.round(cz); roofZ[b] = (roofZ[b] || 0) + ar; }
    else if (nzv >= 0.7) { let clear = true; for (let z = cz + 0.8; z < -3; z += 0.5) if (solidAt(r, cx, cy, z)) { clear = false; break; } if (clear) top += ar; }
    else face += ar; if (nzv < 0) over += ar; }
  // buttresses: along the wall at -16 m, the rock's east edge minus its 40 m running mean; peaks over 2 m, 8 m apart
  const ys = [], ex = []; for (let y = o.ends[0]; y <= o.ends[1]; y += 1) { let e = NaN; for (let x = o.box[1] - 0.25; x > o.box[0]; x -= 0.25) if (solidAt(r, x, y, -16)) { e = x; break; } ys.push(y); ex.push(e); }
  const det = ex.map((e, i) => { let s = 0, n = 0; for (let b = -20; b <= 20; b++) { const v = ex[i + b]; if (v === v && v !== undefined) { s += v; n++; } } return e - s / n; });
  const peaks = []; for (let i = 1; i < det.length - 1; i++) if (det[i] > 2 && det[i] >= det[i - 1] && det[i] >= det[i + 1] && (!peaks.length || ys[i] - peaks[peaks.length - 1].y >= 8)) peaks.push({ y: ys[i], reach: +det[i].toFixed(1) });
  const levels = Object.entries(roofZ).filter(([z, a]) => a > 20).map(([z, a]) => [+z, Math.round(a)]).sort((a, b) => b[0] - a[0]);
  const k3 = seam(r, W2);
  return { seam_outside: k3.outside, seam_samples: k3.samples, trench: k3.trench, trench_worst: k3.trench_worst, tris_l0: nt, roof_m2: Math.round(roof), lit_tops_m2: Math.round(top), face_m2: Math.round(face), overhang_share: +(over / (face + roof + top)).toFixed(3), roof_levels: levels, buttresses: peaks };
}
// K3 seam: every drawn live-ground sample (0.25 m) inside the footprint (dOut < margin) lies inside the rock surface (iso 0.5); returns the count
// outside and the first few spots. W2 = world_height object of the grid under test.
function seam(r, W2) {
  const { nx, ny, cs, x0, y0 } = r.grid, o = r.opts; let bad = 0, n = 0; const where = [];
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { if (r.dOut[j * nx + i] >= o.margin) continue; const x = x0 + (i + 0.5) * cs, y = y0 + (j + 0.5) * cs;
    for (const [a, b] of [[-0.125, -0.125], [0.125, 0.125]]) { n++; const g = W2.drawn(x + a, -(y + b), 2, W2.LIVE_OX, W2.LIVE_OZ); if (!insideIso(r, x + a, y + b, g + 0.02)) { bad++; if (where.length < 5) where.push([+(x + a).toFixed(2), +(y + b).toFixed(2), +g.toFixed(2)]); } } }
  // K3b no trench: just outside the footprint (margin .. margin + 2 m) the recess must not show: the drawn ground stays at the
  // rock's own ground G (pre-recess) within 10 cm. A lowered ground there stands as a trench and a lone facet beside the rim.
  let tr = 0, tn = 0, worst = 0; const twhere = [];
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const c = j * nx + i, d = r.dOut[c]; if (d < o.margin || d > o.margin + 2) continue; const x = x0 + (i + 0.5) * cs, y = y0 + (j + 0.5) * cs;
    if (x < x0 + 2 || y < y0 + 2 || x > x0 + nx * cs - 2 || y > y0 + ny * cs - 2) continue; tn++;
    const e = r.G[c] - W2.drawn(x, -y, 2, W2.LIVE_OX, W2.LIVE_OZ); if (e > 0.10) { tr++; worst = Math.max(worst, e); if (twhere.length < 5) twhere.push([+x.toFixed(2), +y.toFixed(2), +e.toFixed(2)]); } }
  return { outside: bad, samples: n, where, trench: tr, trench_samples: tn, trench_worst: +worst.toFixed(2), trench_where: twhere };
}
// engine fit (R21, Fable design 2): when a framework wall overflows its triangle budget, QEM-decimate to the cap with open rims
// frozen (tile and box edges stay put, so K2 and the seams hold); flat stretches pay, heads keep their triangles. Off when no cap.
function fit(m, cap) {
  const nt0 = m.idx.length / 3; if (!cap || nt0 <= cap) return m;
  const { decimate } = require("./heads/decimate.js"), nv0 = m.pos.length / 3, E = new Map();
  for (let t = 0; t < m.idx.length; t += 3) for (let e = 0; e < 3; e++) { const a = m.idx[t + e], b = m.idx[t + (e + 1) % 3], k = a < b ? a * 4294967296 + b : b * 4294967296 + a; E.set(k, (E.get(k) || 0) + 1); }
  const fr = new Uint8Array(nv0); for (const [k, c] of E) if (c === 1) { fr[Math.floor(k / 4294967296)] = 1; fr[k % 4294967296] = 1; }
  const r = decimate(m.pos, m.idx, cap, 3, fr), used = new Int32Array(r.P.length / 3).fill(-1); let n = 0;
  for (const v of r.I) if (used[v] < 0) used[v] = n++;
  const pos = new Float32Array(n * 3), idx = new Uint32Array(r.I.length), nor = new Float32Array(n * 3);
  for (let v = 0; v < used.length; v++) if (used[v] >= 0) for (let e = 0; e < 3; e++) pos[used[v] * 3 + e] = r.P[v * 3 + e];
  for (let q = 0; q < r.I.length; q++) idx[q] = used[r.I[q]];
  for (let t = 0; t < idx.length; t += 3) { const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3, ux = pos[b] - pos[a], uy = pos[b + 1] - pos[a + 1], uz = pos[b + 2] - pos[a + 2], wx = pos[c] - pos[a], wy = pos[c + 1] - pos[a + 1], wz = pos[c + 2] - pos[a + 2];
    const nx = uy * wz - uz * wy, ny = uz * wx - ux * wz, nz = ux * wy - uy * wx; for (const q of [a, b, c]) { nor[q] += nx; nor[q + 1] += ny; nor[q + 2] += nz; } }
  for (let v = 0; v < n; v++) { const l = Math.hypot(nor[3 * v], nor[3 * v + 1], nor[3 * v + 2]) || 1; nor[3 * v] /= l; nor[3 * v + 1] /= l; nor[3 * v + 2] /= l; }
  return { pos, nor, idx };
}
module.exports = { fit, seam, coarsen, split, measure, grow, mesh, recess, understorey, solidAt, pond, DEF, fbm3, hash3 };
