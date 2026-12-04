// iris_designer.js (Eyes, 12 Nov 2026): the creature eye designer's iris and pupil (tools/creature_sculpt/part_eye.js looks +
// part_js1.js EYE_GLSL: pupilSD, ifib, igran, irisPig) carried over to plain JS, so the cage fish wear the designer's eye
// instead of the v9 stand-in paint. Same layers, same names, same numbers as the shader; the view-dependent parts (film
// colour shift, glints, catchlight) stay the Unreal material's job: here the silver layer enters as a still average.
// make(look, shape, seed, indiv) -> { at(x, y) -> { rgb (sRGB 0..1), pupil 0..1, r } } with x, y in iris radii (1 = limbus).
const PATS = ["radial", "speckled", "ringed", "mottled", "netted", "band", "flecked", "veined", "spoked"], PUPILS = ["round", "vslit", "hslit", "U", "W"];
const fract = x => x - Math.floor(x), clamp = (x, a, b) => Math.max(a, Math.min(b, x)), mix = (a, b, t) => a + (b - a) * t;
const sst = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, ssr = (a, b, x) => 1 - sst(b, a, x);
const eh = (x, y) => fract(Math.sin(x * 127.1 + y * 311.7) * 43758.5453);
const evn = (x, y) => { const ix = Math.floor(x), iy = Math.floor(y); let fx = x - ix, fy = y - iy; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
  return mix(mix(eh(ix, iy), eh(ix + 1, iy), fx), mix(eh(ix, iy + 1), eh(ix + 1, iy + 1), fx), fy); };
const eh3 = (x, y, z) => fract(Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453);
const evn3 = (x, y, z) => { const ix = Math.floor(x), iy = Math.floor(y), iz = Math.floor(z); let fx = x - ix, fy = y - iy, fz = z - iz; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); fz = fz * fz * (3 - 2 * fz);
  const L = k => mix(mix(eh3(ix, iy, iz + k), eh3(ix + 1, iy, iz + k), fx), mix(eh3(ix, iy + 1, iz + k), eh3(ix + 1, iy + 1, iz + k), fx), fy); return mix(L(0), L(1), fz); };
const efbm = (x, y) => { let s = 0, a = 0.5; for (let i = 0; i < 4; i++) { s += a * evn(x, y); x = x * 2.03 + 1.7; y = y * 2.03 + 9.2; a *= 0.5; } return s / 0.9375; };
const worl = (qx, qy) => { const cx = Math.floor(qx), cy = Math.floor(qy); let m = 9, id = 0;
  for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) { const gx = cx + i, gy = cy + j, dd = Math.hypot(qx - gx - eh(gx, gy), qy - gy - eh(gx + 7.1, gy + 7.1)); if (dd < m) { m = dd; id = eh(gx + 3.3, gy + 3.3); } } return [m, id]; };
const worlE = (qx, qy) => { const cx = Math.floor(qx), cy = Math.floor(qy); let m1 = 9, m2 = 9;
  for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) { const gx = cx + i, gy = cy + j, dd = Math.hypot(qx - gx - eh(gx, gy), qy - gy - eh(gx + 7.1, gy + 7.1)); if (dd < m1) { m2 = m1; m1 = dd; } else if (dd < m2) m2 = dd; } return m2 - m1; };
const lin = h => [1, 3, 5].map(i => Math.pow(parseInt(String(h).slice(i, i + 2), 16) / 255, 2.2));
// the inner band when a look has none: the outer colour, warmer and brighter (part_eye.js irisInner)
const irisInner = h => "#" + [1, 3, 5].map((i, k) => parseInt(h.slice(i, i + 2), 16) * [1.35, 1.2, 0.8][k] + [30, 18, 0][k]).map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, "0")).join("");
const DEF = { pat: "radial", seed: 0, fib: 0.1, gran: 0.7, irid: 0.5, spark: 0.4, ruff: 0.8, silver: 0.3, fleck: 0.55, rim: 0.6, tap: 0 };
function make(lookIn, pupilIn, indiv) {
  const lk = Object.assign({}, DEF, lookIn || {}), pu = Object.assign({ shape: "round", slit: 1, pupil: 0.45 }, pupilIn || {}), I = Object.assign({ k: 1, ox: 0, oy: 0, ps: 1 }, indiv || {});
  const sd = lk.seed || 0, sx = (sd * 0.6180339) % 1 * 97, sy = (sd * 0.4142135) % 1 * 89;   // the designer's own seed pair (part_eye.js lookUniforms)
  const cI = lin(lk.iris || "#a88a3c"), cI2 = lin(lk.iris2 || irisInner(lk.iris || "#a88a3c")), uPat = Math.max(0, PATS.indexOf(lk.pat)), uPupS = Math.max(0, PUPILS.indexOf(pu.shape)), uPupW = pu.slit, RP = pu.pupil;
  const uFib = lk.fib, uGran = lk.gran, uFleck = lk.fleck, uRimDk = lk.rim, uRuff = lk.ruff, uSilver = lk.silver;
  function pupilSD(x, y, rp) {
    x -= I.ox * rp; y -= I.oy * rp; rp *= I.k;
    const w = Math.max(uPupW, 0.05), a = Math.atan2(y, x), dx = Math.cos(a), dy = Math.sin(a);
    const k1 = fract(sx * 0.173), k2 = fract(sy * 0.291), k3 = pu.notch != null ? Math.sqrt(1.6 * pu.notch) : fract((sx + sy) * 0.117);   // notch (new): the aphakic gap toward the snout, 0..1 from the record
    const wob = rp * ((0.02 + 0.05 * k1) * (evn(dx * 3 + sx, dy * 3 + sy) - 0.5) + (0.01 + 0.02 * k2) * (evn(dx * 9 + sx + 3.1, dy * 9 + sy + 3.1) - 0.5) + 0.05 * (k2 - 0.5) * Math.cos(2 * (a - sx)));
    const notch = rp * 0.22 * k3 * k3 * Math.pow(Math.max(Math.cos(a - 0.15 * (k1 - 0.5)), 0), 6);
    if (uPupS < 0.5) { const q = Math.sqrt(pu.oval || 1); return (Math.hypot(x * q, y / q) - rp) * Math.min(q, 1 / q) - wob - notch; }   // oval (new): a round pupil's height over its width; under 1 flattened (triggerfish), over 1 tall (barracuda)
    const yn = y / rp;
    if (uPupS < 1.5) { const ww = w * (1 + 0.12 * -yn + 0.1 * (evn(yn * 2.5 + sx, sy) - 0.5)); return (Math.hypot(x / ww, y) - rp) * ww - wob * 0.5; }
    if (uPupS < 2.5) { const ww = w * (1 + 0.1 * x / rp + 0.1 * (evn(x / rp * 2.5 + sx, sy) - 0.5)); return (Math.hypot(x, y / ww) - rp) * ww - wob * 0.5; }
    const c = Math.hypot(x, y) - rp - wob;
    if (uPupS < 3.5) { const qx = x, qy = y - rp * 0.95, fa = Math.atan2(qy, qx), low = ssr(0, -0.8, Math.sin(fa));
      const rf = rp * mix(0.2, 0.75, 1 - w) * (1 + low * (0.16 * Math.sin(fa * 7 + sx) + 0.1 * Math.sin(fa * 13 + sy) + 0.14 * (evn(fa * 3 + sx, sy) - 0.5)));
      return Math.max(c, -(Math.hypot(qx, qy) - rf)); }
    const ph = sx * 0.1, k = 1.5 + 0.3 * (evn(sx, sy) - 0.5);
    x += rp * 0.12 * (evn(y / rp * 2 + sx, 4 + sy) - 0.5); y += rp * 0.1 * (evn(x / rp * 1.7 + sx, 6 + sy) - 0.5) * Math.abs(x / rp);
    const band = Math.abs(y + rp * (0.25 + 0.06 * (evn(x / rp * 2 + sx, sy) - 0.5)) * Math.cos(x / rp * 3.1416 * k + ph + 0.5 * (evn(x / rp + sx, 8 + sy) - 0.5))) - rp * w * (0.6 + 0.15 * (evn(x / rp * 3 + sx, 1 + sy) - 0.5));
    return Math.max(Math.max(c, band), -(Math.hypot(x, y - rp * 1.1) - rp * 0.35)); }
  function ifib(x, y) { const q = Math.hypot(x, y) * 2.2, a = Math.atan2(y, x), d0x = Math.cos(a), d0y = Math.sin(a), s3 = sx * 0.37;
    const aw = a + 0.16 * (evn3(d0x * 3 + sx, d0y * 3 + sy, q * 1.2 + s3) - 0.5) + 0.05 * (evn3(d0x * 12 + sx, d0y * 12 + sy, q * 3 + s3) - 0.5), dx = Math.cos(aw), dy = Math.sin(aw);
    const f1 = 0.6 * evn3(dx * 14 + sx, dy * 14 + sy, q * 1.4 + s3) + 0.4 * evn3(dx * 28 + sx + 3.1, dy * 28 + sy + 3.1, q * 2.6 + s3 + 3.1);
    const brk = sst(0.25, 0.6, evn3(dx * 35 + sx + 7.7, dy * 35 + sy + 7.7, q * 7 + s3 + 7.7));
    return { dx, dy, f1, f2: mix(0.5, evn3(dx * 60 + sx + 1.3, dy * 60 + sy + 1.3, q * 2.2 + s3 + 1.3), 0.35 + 0.65 * brk), f3: evn3(dx * 140 + sx + 5.9, dy * 140 + sy + 5.9, q * 3.5 + s3 + 5.9) }; }
  function igran(x, y) { const wx = 0.5 * evn(x * 7 + sx, y * 7 + sy) + 0.25 * evn(x * 19 + sx + 2, y * 19 + sy + 2), wy = 0.5 * evn(x * 7 + sx + 4, y * 7 + sy + 4) + 0.25 * evn(x * 19 + sx + 6, y * 19 + sy + 6);
    const [m1, id1] = worl((x + wx * 0.06) * 24 + sx, (y + wy * 0.06) * 24 + sy), [m2, id2] = worl((x + wx * 0.04) * 58 + sx * 1.7, (y + wy * 0.04) * 58 + sy * 1.7);
    const big = (id1 >= 0.55 ? 1 : 0) * sst(0.35, 0.65, efbm(x * 5 + sx, y * 5 + sy));
    const c1 = 1 - sst(0.25 + 0.3 * id1, 0.6 + 0.25 * id1, m1), c2 = 1 - sst(0.2 + 0.3 * id2, 0.55 + 0.3 * id2, m2 + 0.1 * (evn(x * 150 + sx, y * 150 + sy) - 0.5));
    const smo = sst(0.3, 0.7, efbm(x * 3 + sx + 9, y * 3 + sy + 9));
    return [mix(c2 * (0.4 + 0.6 * id2), c1 * (0.5 + 0.5 * id1), big) * (0.35 + 0.65 * smo), mix(id2, id1, big)]; }
  function irisPig(x, y, r) {
    x *= I.ps; y *= I.ps; const a = Math.atan2(y, x), { dx, dy, f1, f2, f3 } = ifib(x, y);
    const ridge = 1 - Math.abs(2 * f2 - 1), fs = mix(0.5, clamp(0.55 * f1 + 0.3 * ridge * ridge + 0.15 * f3, 0, 1), uFib);
    const crypt = ssr(0.24, 0.08, f2 * 0.7 + f3 * 0.3) * sst(0.06, 0.25, r) * ssr(1, 0.75, r) * uFib, [gb, gid] = igran(x, y);
    const grain = evn(x * 170 + sx, y * 170 + sy) * 0.6 + evn(x * 85 + sx * 1.3, y * 85 + sy * 1.3) * 0.4;
    const edge = (lk.inner != null ? lk.inner : 0.32) + 0.14 * (efbm(dx * 5 + sx, dy * 5 + sy) - 0.5) + 0.08 * (f2 - 0.5), ew = 0.16 * (1 - uFib) * Math.min(1, (lk.inner != null ? lk.inner : 0.32) / 0.32), inner = 1 - sst(edge - 0.03 - ew, edge + 0.04 + ew, r);
    let c = cI.map((v, i) => mix(v, cI2[i], Math.min(1, inner * (0.75 + 0.4 * f2))));
    const drift = 0.25 * (efbm(x * 6 + sx * 0.7, y * 6 + sy * 0.7) - 0.5), k0 = (0.5 + 0.85 * fs) * (0.82 + 0.36 * grain) * (1 - 0.6 * crypt) * mix(1, (0.55 + 0.65 * gb) * (0.8 + 0.4 * gid), uGran) * (1.12 - 0.3 * sst(0.15, 1, r));
    c = c.map((v, i) => v * (1 + drift * [1, 0.85, 0.6][i]) * k0);
    const lim = lk.rimAt != null ? sst(lk.rimAt, lk.rimAt + (lk.rimW || 0.06), r + 0.03 * (f1 - 0.5)) : sst(0.84, 1, r + 0.05 * (f1 - 0.5)),  /* rimAt (Eyes v26, F88): the dark outer rim starts at the window's edge, so it shows all round when the iris reaches past the lid */ dens = uFleck * (0.7 + 0.6 * sst(0.4, 1, r)) * (1 - 0.5 * inner); let spot;
    const [m0, id] = worl(x * 11 + sx + 0.4 * evn(x * 5 + sx, y * 5 + sy), y * 11 + sy + 0.4 * evn(x * 5 + sx + 4.2, y * 5 + sy + 4.2)), m = m0 + 0.1 * (evn(x * 60 + sx, y * 60 + sy) - 0.5), fi = fract(id * 13.7);
    const cell = (1 - sst(0.12 + 0.25 * fi, 0.3 + 0.3 * fi, m)) * (id >= 1 - dens ? 1 : 0);
    if (uPat < 0.5) { const wx = x * 7 + 0.8 * evn(x * 4 + sx, y * 4 + sy), wy = y * 7 + 0.8 * evn(x * 4 + sx + 4.2, y * 4 + sy + 4.2);
      const clump = efbm(wx + sx, wy + sy) * 0.8 + evn(dx * 34 + r * 2.2 + sx, dy * 34 + r * 1.3 + sy) * 0.35 + 0.12 * r;
      spot = sst(1.02 - 0.7 * dens, 1.25 - 0.7 * dens, clump) * (0.6 + 0.4 * grain) + cell * 0.35; }
    else if (uPat < 1.5) { const [m2a, id2] = worl(x * 24 + sx * 2 + 0.35 * evn(x * 30 + sx, y * 30 + sy), y * 24 + sy * 2 + 0.35 * evn(x * 30 + sx + 5, y * 30 + sy + 5)), m2 = m2a + 0.12 * (evn(x * 90 + sx, y * 90 + sy) - 0.5), f7 = fract(id2 * 7.3);
      spot = Math.max(cell * 0.9, (1 - sst(0.1 + 0.2 * f7, 0.25 + 0.25 * f7, m2)) * (id2 >= 1 - dens * 1.2 ? 1 : 0) * 0.8); }
    else if (uPat < 2.5) { const band = 0.5 + 0.5 * Math.sin(r * mix(9, 15, fract(sx * 0.13)) + 6 * (efbm(x * 2.5 + sx, y * 2.5 + sy) - 0.5) + 3 * (efbm(dx * 5 + sx, dy * 5 + sy) - 0.5) + sy);
      const brk = sst(0.3, 0.5, efbm(dx * 6 + r * 4 + sx * 1.7, dy * 6 + sy * 1.7));
      spot = sst(0.55, 0.85, band) * brk * dens * 1.1 * (0.7 + 0.3 * grain) + cell * 0.25; const t = ssr(0.15, 0, band) * 0.6 * brk; c = c.map((v, i) => mix(v, v * [1.15, 1.05, 0.95][i] + 0.02, t)); }
    else if (uPat < 3.5) { const bl = efbm(x * 4.5 + sx + 0.5 * efbm(x * 2 + sx, y * 2 + sy), y * 4.5 + sy + 0.5 * efbm(x * 2 + sx + 3, y * 2 + sy + 3));
      spot = sst(0.62 - 0.35 * dens, 0.8 - 0.35 * dens, bl) * (0.7 + 0.3 * grain) + cell * 0.3; }
    else if (uPat < 4.5) { const sc = 12 + 5 * efbm(x * 2 + sx, y * 2 + sy), e = worlE(x * sc + sx + 0.8 * efbm(x * 3 + sx, y * 3 + sy), y * sc + sy + 0.8 * efbm(x * 3 + sx + 7, y * 3 + sy + 7)) + 0.1 * (evn(x * 50 + sx, y * 50 + sy) - 0.5);
      spot = (1 - sst(0.02, 0.1 + 0.06 * dens, e)) * (0.3 + 0.4 * dens) * (0.6 + 0.4 * grain) * (0.6 + 0.4 * efbm(x * 3 + sx, y * 3 + sy)); }
    else if (uPat < 5.5) { const ba = lk.bandA != null ? lk.bandA : sx * 0.37, t = -x * Math.sin(ba) + y * Math.cos(ba) + 0.18 * (efbm(x * 2.5 + sx, y * 2.5 + sy) - 0.5) + 0.05 * (evn(x * 14 + sx, y * 14 + sy) - 0.5), hw = 0.28 + 0.15 * fract(sy * 0.29);
      spot = (1 - sst(hw - 0.06, hw + 0.06, Math.abs(t))) * (0.85 + 0.15 * grain) + cell * 0.2; }
    else if (uPat < 6.5) { const [m3a, id3] = worl(x * 20 + sx * 1.7 + 0.4 * evn(x * 25 + sx, y * 25 + sy), y * 20 + sy * 1.7 + 0.4 * evn(x * 25 + sx + 3, y * 25 + sy + 3)), m3 = m3a + 0.1 * (evn(x * 80 + sx, y * 80 + sy) - 0.5), f5 = fract(id3 * 5.1);
      const fl = (1 - sst(0.1 + 0.15 * f5, 0.22 + 0.2 * f5, m3)) * (id3 >= 0.35 ? 1 : 0), t = fl * (1 - inner * 0.5); c = c.map((v, i) => mix(v * 0.4, cI2[i] * (1.2 + 0.4 * grain), t)); spot = cell * 0.3 * dens; }
    else if (uPat > 7.5) { const n = 7 + Math.floor(fract(sx * 0.43) * 5), sp = 0.5 + 0.5 * Math.cos(n * (a + 0.3 * (efbm(dx * 2 + sx, dy * 2 + sy) - 0.5)) + sy);   // spoked (new, 12 Nov): dark wedges that run out from the pupil, as where a lionfish's or a scorpionfish's head stripes cross the eye
      spot = sst(0.45, 0.7, sp + 0.25 * (efbm(x * 5 + sx, y * 5 + sy) - 0.5)) * sst(0.02, 0.2, r) * Math.min(1, dens * 1.4) * (0.75 + 0.25 * grain) + cell * 0.2; }
    else { const wx = x * 3.5 + sx + 0.7 * efbm(x * 2 + sx, y * 2 + sy), wy = y * 3.5 + sy + 0.7 * efbm(x * 2 + sx + 5, y * 2 + sy + 5);
      const v1 = 1 - Math.abs(2 * efbm(wx, wy) - 1), v2 = 1 - Math.abs(2 * efbm(wx * 2.3 + 4, wy * 2.3 + 4) - 1);
      spot = Math.max(sst(0.86, 0.97, v1), 0.7 * sst(0.9, 0.98, v2)) * (0.6 + 0.5 * dens) + cell * 0.2; }
    // cap (new, 12 Nov): the darker upper iris many reef fish carry (a sun shade over the pupil), wavy edged
    if (lk.cap) spot = Math.max(spot, lk.cap * sst(0.15, 0.7, Math.sin(a) + 0.3 * (efbm(dx * 3 + sx, dy * 3 + sy) - 0.5)) * sst(0.03, 0.3, r) * (0.8 + 0.2 * grain));
    spot = clamp(spot, 0, 1); const rim = uRimDk * lim; c = c.map(v => v * (1 - 0.85 * spot) * (1 - 0.8 * rim));
    const rw = (0.015 + 0.035 * fract(sy * 0.71)) * (0.35 + 1.5 * evn(dx * 3.5 + sx + 1, dy * 3.5 + sy + 1)) + 0.02 * evn(dx * 14 + sx, dy * 14 + sy) + 0.01 * f3;
    let ring = (1 - sst(rw * 0.5, rw, r)) * uRuff; const kr = 0.35 + 0.65 * sst(0, 0.012, r);
    c = c.map((v, i) => mix(v, (cI2[i] * 0.9 + 0.03) * (0.6 + 0.6 * f3) * (0.8 + 0.4 * grain), 0.7 * ring) * kr);
    let hide = clamp(0.15 + 0.35 * inner + 0.3 * fs + spot + rim * 0.8, 0, 1) * (1 - 0.7 * ring);
    const ax = Math.cos(a), ay = Math.sin(a), rO = 0.93 + 0.035 * Math.cos(a - sx * 0.31) - 0.05 * (evn(ax * 2.2 + sx, ay * 2.2 + sy) - 0.5) - 0.03 * (evn(ax * 7 + sx + 2, ay * 7 + sy + 2) - 0.5) - 0.012 * (evn(ax * 25 + sx, ay * 25 + sy) - 0.5);
    const oe = sst(rO - 0.035, rO + 0.015, r); c = c.map((v, i) => mix(v, cI[i] * 0.08 + 0.008, oe)); hide = mix(hide, 1, oe); ring *= 1 - oe;
    return { c, hide, ring }; }
  // the still share of the shining layer: the argentea seen in soft blue-green water light, filtered by the pigment over it
  const SIL0 = [0.26, 0.32, 0.33], SIL = lk.silverC ? (() => { const q = lin(lk.silverC), y = 0.2126 * q[0] + 0.7152 * q[1] + 0.0722 * q[2], y0 = 0.2126 * SIL0[0] + 0.7152 * SIL0[1] + 0.0722 * SIL0[2]; return q.map(v => v * y0 / Math.max(1e-4, y)); })() : SIL0,   // v34: the guanine reflector's tint (look.silverC; silver default; gold/orange irises reflect warm, Gur 2018 + red ceiling fish)
  TAP = lk.tap ? lin(lk.tapC || "#8fcab8").map(v => v * 0.06 * lk.tap) : [0.0, 0.0, 0.0];
  // the designer works in eye radii: the iris plane's edge sits at riO = sqrt(1 - zi^2) (part_eye.js eyeGeo, lens 0.4: zi 0.45 for a
  // round pupil, 0.59 for slit, U and W), so patterns are sampled there; x, y here are in iris radii (1 = limbus), the pupil a share of the iris
  const LENS = lk.lens || 0.4, ZL = Math.min(0.92 - LENS, 2.55 * LENS - 0.86), ZI = pu.shape && pu.shape !== "round" ? Math.min(0.86, ZL + LENS + 0.03) : Math.max(0.45, Math.min(0.7, ZL + 0.55 * LENS)), RIO = Math.sqrt(1 - ZI * ZI), RPE = RP * RIO;
  function pig(x, y) { const X = x * RIO, Y = y * RIO, sdv = pupilSD(X, Y, RPE); return { sdv, r: Math.max(sdv, 0) / (RIO - RPE), p: irisPig(X, Y, Math.max(sdv, 0) / (RIO - RPE)) }; }
  function at(x, y) { const X = x * RIO, Y = y * RIO, sdv = pupilSD(X, Y, RPE), r = Math.max(sdv, 0) / (RIO - RPE), pup = 1 - sst(-0.012, 0.012, sdv);
    let c = [0.004, 0.005, 0.007].map((v, i) => v + TAP[i]), shn = [0, 0, 0];
    if (pup < 1) { const p = irisPig(X, Y, r), mx = Math.max(0.04, ...p.c), k = (1 - p.hide) * uSilver + 0.5 * p.ring;
      const SPLIT = typeof process !== 'undefined' && process.env && +process.env.EYESHINE > 0, ci = p.c.map((v, i) => v + (SPLIT ? 0 : k * SIL[i] * mix(1, v / mx, 0.3))); c = c.map((v, i) => mix(ci[i], v, pup)); if (SPLIT) shn = [k * (1 - pup), lk.spark * (1 - p.hide) * (1 - pup), lk.irid * (1 - pup)]; }   /* v11 EYESHINE (Gary 09:11Z 'washed out ... where did the glints go'): the argentea is a mirror, not paint: albedo keeps the pigment, the mirror share / glint density / film go out as shine for the material */
    return { rgb: c.map(v => Math.pow(clamp(v * 1.1, 0, 1), 1 / 2.2)), pupil: pup, r, shine: shn }; }
  return { at, pig, pupilSD, look: lk, pupil: pu, riO: RIO };
}
// the stylised layer over a look (k 0..1; Gary's art direction: real first, stylised as a subtle layer): fewer dark cells and
// granules, stronger colour, a brighter ring at the pupil, a touch more shine. One rule for every species.
const sat = (h, k) => { const c = [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255), l = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]; return "#" + c.map(v => Math.round(255 * clamp((l + (v - l) * (1 + k)) * (1 + 0.12 * k), 0, 1)).toString(16).padStart(2, "0")).join(""); };
const style = (l, k) => !k ? l : Object.assign({}, l, { iris: sat(l.iris, 0.5 * k * (l.stylise != null ? l.stylise : 1)), iris2: sat(l.iris2 || irisInner(l.iris), 0.6 * k * (l.stylise != null ? l.stylise : 1)),   // stylise (Slice look 12 Nov): colour gain by need, 0 for eyes already as strong as the hero yellow fleck: (l.fleck != null ? l.fleck : DEF.fleck) * (1 - 0.45 * k), gran: (l.gran != null ? l.gran : DEF.gran) * (1 - 0.5 * k),
  ruff: Math.min(1, (l.ruff != null ? l.ruff : DEF.ruff) + 0.25 * k), rim: Math.min(1, (l.rim != null ? l.rim : DEF.rim) + 0.15 * k), spark: Math.min(1, (l.spark != null ? l.spark : DEF.spark) + 0.3 * k), shine: Math.min(0.1, (l.shine || 0.02) * (1 + 1.5 * k)) });
module.exports = { make, style, PATS, PUPILS, irisInner };
