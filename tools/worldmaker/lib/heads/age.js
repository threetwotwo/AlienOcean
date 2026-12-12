// age.js: the ageing step for giant corals. Owner: Ageing thread (world/ageing/). v1, 11 Nov 2026.
//
// Gary 11 Nov 09:55Z: "For mega fauna, is it sensible to do an erosion pass from the erosion thread". Not Terrain's erosion (it
// carves ground seen from above). Real giant corals age through animals: borers hollow the oldest skeleton at the base, grazers
// wear the outside, shaded low branches are bored at the base and snap. Papers: records/<id>.json, block "refs".
//
// A grown form goes in, an aged form comes out. The form is a rock field (positive inside, about metres, as the growers write it).
//   Age.field(V, G, coral, gz, rec, opt) -> { ageAt(x,y,z), holes, stubs, notch, stats }      V is changed in place
//     V     Float32Array, nx*ny*nz, k*nx*ny + j*nx + i, positive = inside, about metres near the surface
//     G     { nx, ny, nz, cs, xa, ya, z0 }   cell size cs, cell centres at xa + (i + 0.5) cs
//     coral { segs: [[ax,ay,az,bx,by,bz,ra,rb], ...] }   the grower's own skeleton of ONE coral (trunk first or not), or
//           { base: { x, y, r, top } }                   a mound or table with no skeleton
//     gz    (x, y) -> ground height
//     rec   an ageing record (schema alien-ocean/ageing-record/1)
//     opt   { amount, seed, currentDeg (where the current comes FROM, degrees, atan2(y, x)), free(x, y, z) -> false where nothing may be added }
// Amount 0 returns at once and V is not touched (off means off).
// Three scales: this file carves SHAPE of 2 cells or more (notch, hollows, stubs). Pits of 4 to 12 cm and all pinholes are NOT
// geometry: ageAt() gives every surface point an age 0..1 and Textures / the macro layer draw them from it.
const Age = (() => {
  const fmix = h => { h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b); h ^= h >>> 13; h = Math.imul(h, 0xc2b2ae35); return (h ^ (h >>> 16)) >>> 0; };
  const hash3 = (i, j, k, s) => fmix(Math.imul(i, 73856093) ^ Math.imul(j, 19349663) ^ Math.imul(k, 83492791) ^ Math.imul(s | 0, 2654435761)) / 4294967296;
  const sm = t => { t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); };
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  function vnoise(x, y, z, s) {                       // value noise, -1..1
    const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), u = sm(x - i), v = sm(y - j), w = sm(z - k), L = (a, b, t) => a + (b - a) * t, h = (a, b, c) => hash3(i + a, j + b, k + c, s);
    return 2 * L(L(L(h(0, 0, 0), h(1, 0, 0), u), L(h(0, 1, 0), h(1, 1, 0), u), v), L(L(h(0, 0, 1), h(1, 0, 1), u), L(h(0, 1, 1), h(1, 1, 1), u), v), w) - 1;
  }
  const fbm = (x, y, z, s) => 0.62 * vnoise(x, y, z, s) + 0.38 * vnoise(x * 2.1 + 7, y * 2.1 + 3, z * 2.1 + 5, s + 17);
  const rng = seed => { let n = 0; return (a = 0, b = 1) => a + (b - a) * hash3(n++, 11, 29, seed); };
  const segPoint = (s, t) => [s[0] + (s[3] - s[0]) * t, s[1] + (s[4] - s[1]) * t, s[2] + (s[5] - s[2]) * t];

  // the trunk: from the lowest thick end upward, segment after segment, until the skeleton forks
  function trunkChain(segs) {
    const rmax = Math.max(...segs.map(s => Math.max(s[6], s[7]))); let cur = null;
    for (const s of segs) if (Math.max(s[6], s[7]) > 0.7 * rmax && (!cur || s[2] < cur[2])) cur = s;
    const chain = [cur], near = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) < 0.08;
    for (;;) { const end = [cur[3], cur[4], cur[5]], nxt = segs.filter(s => s !== cur && !chain.includes(s) && near([s[0], s[1], s[2]], end)); if (nxt.length !== 1) break; cur = nxt[0]; chain.push(cur); }
    return chain;
  }

  // the tree's own fork: the first limbs leaving the top of the trunk, and the widest empty sector between them (where a limb is missing)
  function forkGap(segs) {
    const trunk = trunkChain(segs), last = trunk[trunk.length - 1], Fk = [last[3], last[4], last[5]], kids = segs.filter(s => !trunk.includes(s) && Math.hypot(s[0] - Fk[0], s[1] - Fk[1], s[2] - Fk[2]) < 0.08);
    const azs = kids.map(s => Math.atan2(s[4] - s[1], s[3] - s[0])).sort((p, q) => p - q); let gap = 0, mid = 0;
    for (let n = 0; n < azs.length; n++) { const p = azs[n], q = n + 1 < azs.length ? azs[n + 1] : azs[0] + 2 * Math.PI; if (q - p > gap) { gap = q - p; mid = 0.5 * (p + q); } }
    return { trunk, Fk, kids, gap: kids.length >= 2 ? gap : 0, mid };
  }
  // trunk radius about 1 m above the ground, the size every record scales by (the same reading field() takes)
  function trunkSize(segs, gz) {
    const ch = trunkChain(segs), g = gz(ch[0][0], ch[0][1]), zT = ch[ch.length - 1][5], z = g + Math.min(1.0, 0.5 * (zT - g));
    for (const c of ch) if (z <= c[5]) { const t = clamp((z - c[2]) / (c[5] - c[2] + 1e-9), 0, 1); return { ground: g, radius: c[6] + (c[7] - c[6]) * t }; }
    return { ground: g, radius: ch[ch.length - 1][7] };
  }
  // path distance from each skeleton piece (its middle) to the farthest growing tip above it; pieces join end to start
  function tipDist(segs) {
    const key = (s, o) => Math.round(s[o] * 100) + "," + Math.round(s[o + 1] * 100) + "," + Math.round(s[o + 2] * 100), starts = new Map();
    segs.forEach((s, n) => { const k = key(s, 0); if (!starts.has(k)) starts.set(k, []); starts.get(k).push(n); });
    const len = s => Math.hypot(s[3] - s[0], s[4] - s[1], s[5] - s[2]), below = new Float64Array(segs.length).fill(-1);
    for (let n = segs.length - 1; n >= 0; n--) if (below[n] < 0) { const st = [n]; while (st.length) { const m = st[st.length - 1], kids = (starts.get(key(segs[m], 3)) || []).filter(c => c !== m); const todo = kids.filter(c => below[c] === -1);
      if (todo.length) { below[m] = -2; for (const c of todo) st.push(c); continue; } below[m] = len(segs[m]) + Math.max(0, ...kids.map(c => Math.max(0, below[c]))); st.pop(); } }
    return segs.map((s, n) => below[n] - 0.5 * len(s));
  }
  function field(V, G, coral, gz, rec, opt) {
    opt = opt || {}; const am = opt.amount === undefined ? rec.amount : opt.amount; if (!(am > 0)) return null;
    const t0 = Date.now(), { nx, ny, nz, cs, xa, ya, z0 } = G, NXY = nx * ny, X = i => xa + (i + 0.5) * cs, Y = j => ya + (j + 0.5) * cs, Z = k => z0 + (k + 0.5) * cs;
    const fq = Math.min(1, 0.11 / cs), lob = (x, y, z, f, sd) => (cs > 0.15 ? vnoise(x * f * fq, y * f * fq, z * f * fq, sd) : fbm(x * f * fq, y * f * fq, z * f * fq, sd));   /* shape noise: on a coarse grid one octave, wavelength 4 cells or more (finer aliases into pinched edges) */
    const seed = (opt.seed === undefined ? rec.seed : opt.seed) | 0, R = rng(seed), free = opt.free || (() => true);
    const at = (x, y, z) => { const i = Math.floor((x - xa) / cs), j = Math.floor((y - ya) / cs), k = Math.floor((z - z0) / cs); return i < 0 || j < 0 || k < 0 || i >= nx || j >= ny || k >= nz ? -9 : V[k * NXY + j * nx + i]; };
    const segs = coral.segs || []; let axis, g, H, rT, zTop;
    if (segs.length) {
      const ch = trunkChain(segs), zs = [ch[0][2], ...ch.map(s => s[5])], pts = [[ch[0][0], ch[0][1], ch[0][6]], ...ch.map(s => [s[3], s[4], s[7]])];
      axis = z => { let n = 0; while (n < zs.length - 2 && z > zs[n + 1]) n++; const t = clamp((z - zs[n]) / (zs[n + 1] - zs[n] + 1e-9), 0, 1); return [pts[n][0] + (pts[n + 1][0] - pts[n][0]) * t, pts[n][1] + (pts[n + 1][1] - pts[n][1]) * t, pts[n][2] + (pts[n + 1][2] - pts[n][2]) * t]; };
      g = gz(ch[0][0], ch[0][1]); zTop = Math.max(...segs.map(s => Math.max(s[2], s[5]))); H = zTop - g; rT = axis(g + Math.min(1.0, 0.5 * (zs[zs.length - 1] - g)))[2];
    } else {
      const b = coral.base; g = gz(b.x, b.y); zTop = b.top; H = zTop - g; rT = b.r; axis = () => [b.x, b.y, b.r];
    }
    const k_ = clamp(rT / (rec.ref_trunk_r || rT), 0.5, 2.0);                       // sizes in the record are for a trunk of ref_trunk_r; other corals scale
    const thC = ((opt.currentDeg === undefined ? rec.current_deg || 180 : opt.currentDeg) * Math.PI) / 180, cur = th => Math.pow(0.5 + 0.5 * Math.cos(th - thC), 1.5);
    // the true surface, read from the field: how far the solid reaches from the axis at height z toward angle th
    const reach = (z, th) => { const a = axis(z), c = Math.cos(th), s = Math.sin(th); let d = 0; for (let q = 0.5 * cs; q < 3 * a[2] + 2; q += 0.5 * cs) { if (at(a[0] + c * q, a[1] + s * q, z) <= 0) break; d = q; } return d; };

    // ---- age of every piece of wood = how long ago it grew = how far it sits below the growing tips, measured ALONG the skeleton.
    // The last young_m metres under the tips are the living crown (age 0); the trunk foot is 1. (Round 2: this replaced a thickness rule,
    // which left 95 % of the skeleton tied at 0 and did not follow the growth order.)
    const ag = rec.age, dTip = tipDist(segs), dMax = Math.max(1e-6, ...dTip), dY = Math.min(ag.young_m * k_, 0.5 * dMax);
    const ages = segs.map((s, n) => clamp((dTip[n] - dY) / (dMax - dY), 0, 1) ** ag.pow);
    // segments sorted into 1.5 m buckets, so the age of a surface point is read from the few pieces near it (not all of them)
    const BK = 1.5, bk = new Map(), bkey = (i, j, k) => (i + 512) * 1048576 + (j + 512) * 1024 + (k + 512);
    segs.forEach((s, n) => { const m = Math.max(s[6], s[7]) + 0.6; for (let i = Math.floor((Math.min(s[0], s[3]) - m) / BK); i <= Math.floor((Math.max(s[0], s[3]) + m) / BK); i++) for (let j = Math.floor((Math.min(s[1], s[4]) - m) / BK); j <= Math.floor((Math.max(s[1], s[4]) + m) / BK); j++) for (let k = Math.floor((Math.min(s[2], s[5]) - m) / BK); k <= Math.floor((Math.max(s[2], s[5]) + m) / BK); k++) { const q = bkey(i, j, k); let L = bk.get(q); if (!L) bk.set(q, (L = [])); L.push(n); } });
    const ageAt = segs.length
      ? (x, y, z) => { const L = bk.get(bkey(Math.floor(x / BK), Math.floor(y / BK), Math.floor(z / BK))); if (!L) return 0; let best = -1e9, a = 0; for (const n of L) { const s = segs[n], dx = s[3] - s[0], dy = s[4] - s[1], dz = s[5] - s[2]; let t = ((x - s[0]) * dx + (y - s[1]) * dy + (z - s[2]) * dz) / (dx * dx + dy * dy + dz * dz + 1e-9); t = clamp(t, 0, 1);
          const v = s[6] + (s[7] - s[6]) * t - Math.hypot(s[0] + dx * t - x, s[1] + dy * t - y, s[2] + dz * t - z); if (v > best) { best = v; a = ages[n]; } } return best > -0.6 ? a : 0; }
      : (x, y, z) => clamp(1 - (z - g) / H, 0, 1) ** (1 / ag.pow);   // a mound grows outward and up: oldest at the foot

    // ---- 1 the worn foot. No two trees wear alike (Gary 11 Nov 15:43Z): how much, how high, which side and how lopsided are drawn per tree,
    // and the upper edge rises and falls round the trunk, so it is never a level ring. Some trees are barely worn.
    const nt = rec.notch, Rn = rng(seed + 101), vy = nt.vary === undefined ? 1 : nt.vary;
    const str = vy ? 0.1 + 1.5 * Rn(0, 1) ** 1.3 : 1, zTopF = vy ? Rn(0.6, 1.5) : 1, pk = vy ? Rn(0.3, 0.62) : nt.peak, thN = thC + (vy ? Rn(-1.1, 1.1) : 0), leeF = vy ? Rn(0.25, 1.0) : 1;
    const ph2 = Rn(0, 6.283), a2 = vy ? Rn(0.15, 0.45) : 0, ph3 = Rn(0, 6.283), a3 = vy ? Rn(0.1, 0.3) : 0;
    const zA = g + nt.z0, hB = nt.z1 * zTopF, kp = Math.log(0.5) / Math.log(pk), curN = th => Math.pow(0.5 + 0.5 * Math.cos(th - thN), 1.5);
    const cap = Math.min(1, ((nt.max_of_radius || 0.34) * rT) / (nt.depth_current * k_ * am * str + 1e-9)), dC = nt.depth_current * k_ * am * str * cap, dL = nt.depth_lee * leeF * k_ * am * str * cap;   /* never deeper than a share of the trunk radius, whatever size, amount and the tree's own draw multiply to */
    let nCarved = 0;
    for (let k = Math.max(0, Math.floor((zA - z0) / cs)); k <= Math.min(nz - 1, Math.ceil((g + hB * (1 + a3) - z0) / cs)); k++) {
      const z = Z(k), a = axis(z), m = 1.6 * a[2] + 1.0;
      for (let j = Math.max(0, Math.floor((a[1] - m - ya) / cs)); j <= Math.min(ny - 1, Math.ceil((a[1] + m - ya) / cs)); j++)
        for (let i = Math.max(0, Math.floor((a[0] - m - xa) / cs)); i <= Math.min(nx - 1, Math.ceil((a[0] + m - xa) / cs)); i++) {
          const q = k * NXY + j * nx + i; if (V[q] < -4) continue; const x = X(i), y = Y(j), th = Math.atan2(y - a[1], x - a[0]), zB = g + hB * (1 + a3 * Math.sin(th - ph3));
          const bb = Math.sin(Math.PI * clamp((z - zA) / (zB - zA), 0, 1) ** kp) ** 1.7; if (bb <= 0) continue;
          V[q] -= Math.min(bb * (dL + (dC - dL) * curN(th)) * (1 + a2 * Math.cos(2 * (th - ph2))) * (1 + 0.22 * lob(x, y, z * 1.5, 1.7, seed + 3)), 0.48 * rT); nCarved++; }   /* lobes and noise never gouge past 0.48 of the trunk radius */
    }

    // ---- 2 a lost limb, read from THIS tree's own fork: the widest gap between its first limbs is where one is missing. A tree whose fork has
    // no such gap gets none, and most trees get none anyway. It is limb sized, short (never a rod), and either broken (an uneven slanted face)
    // or healed over (a low burl). Size, length, rise, side and kind all come from the tree, so no two are alike.
    const sb = rec.stubs, Rs = rng(seed + 202), stubs = [], luck = Rs(0, 1);
    const want = opt.stump === undefined ? luck < (sb.chance === undefined ? 1 : sb.chance) * Math.min(am, 1.4) : !!opt.stump;   /* a grove decides which of its trees lost a limb (opt.stump); a lone coral draws */
    if (segs.length && sb.count > 0 && want) {
      const { Fk, kids, gap, mid } = forkGap(segs);
      if (kids.length >= 2 && gap >= ((sb.min_gap_deg || 100) * Math.PI) / 180) for (let tries = 0; tries < 12 && !stubs.length; tries++) {
        const rk = kids.reduce((t, s) => t + s[6], 0) / kids.length, riseK = kids.reduce((t, s) => t + Math.atan2(s[5] - s[2], Math.hypot(s[3] - s[0], s[4] - s[1])), 0) / kids.length;
        const kind = Rs(0, 1) < 0.5 ? "broken" : "healed", r0 = Math.max(1.6 * cs, rk * Rs(0.5, 1.0)), az = mid + Rs(-0.2, 0.2) * gap, rise = riseK + (Rs(-18, 10) * Math.PI) / 180, L = Math.max(2 * cs, kind === "broken" ? r0 * Rs(0.9, 2.0) : r0 * Rs(0.4, 0.9));
        const far = (p, q, f) => Math.abs(p - q) / Math.max(1e-6, Math.abs(p), Math.abs(q)) >= f; if ((opt.others || []).some(q => (far(q.radius, r0, 0.2) ? 1 : 0) + (far(q.length, L, 0.2) ? 1 : 0) + (Math.abs(q.rise_deg - (rise * 180) / Math.PI) >= 8 ? 1 : 0) + (q.kind !== kind ? 1 : 0) < 2)) continue;   /* too like a stump on another tree of this grove: draw again */
        const o = [Fk[0], Fk[1], Fk[2] - Rs(0.1, 0.6) * rT], cr = Math.cos(rise), d = [Math.cos(az) * cr, Math.sin(az) * cr, Math.sin(rise)], rh = reach(o[2], az) / Math.max(0.5, cr);
        const e = [o[0] + d[0] * (rh + L), o[1] + d[1] * (rh + L), o[2] + d[2] * (rh + L)], tip = [e[0] + d[0] * (r0 + cs), e[1] + d[1] * (r0 + cs), e[2] + d[2] * (r0 + cs)];
        let clear = at(tip[0], tip[1], tip[2]) < -0.5 * cs && free(e[0], e[1], e[2]) && e[2] > gz(e[0], e[1]) + 0.6;
        for (const q of [[0, 0, 1], [0, 0, -1], [-d[1], d[0], 0], [d[1], -d[0], 0]]) clear = clear && at(e[0] + q[0] * (r0 + 2 * cs), e[1] + q[1] * (r0 + 2 * cs), e[2] + q[2] * (r0 + 2 * cs)) < 0;   /* open water all round the end: it never bridges to a limb */
        if (!clear) continue;
        const ra = (kind === "healed" ? 1.8 : 1.5) * r0, rEnd = kind === "healed" ? 0.7 * r0 : r0, m = ra + 0.8, dx = e[0] - o[0], dy = e[1] - o[1], dz = e[2] - o[2], L2 = dx * dx + dy * dy + dz * dz, kb = 1.2 * cs;
        // the break face: a plane tilted off the limb's axis, bowled and uneven, so the end is neither flat nor a round cap
        const tilt = (Rs(22, 48) * Math.PI) / 180, spin = Rs(0, 6.283), u1 = [-d[1], d[0], 0], ul = Math.hypot(u1[0], u1[1]) || 1, u = [u1[0] / ul, u1[1] / ul, 0], w = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]];
        const nrm = [0, 1, 2].map(c => d[c] * Math.cos(tilt) + (u[c] * Math.cos(spin) + w[c] * Math.sin(spin)) * Math.sin(tilt));
        for (let k = Math.max(0, Math.floor((Math.min(o[2], e[2]) - m - z0) / cs)); k <= Math.min(nz - 1, Math.ceil((Math.max(o[2], e[2]) + m - z0) / cs)); k++) for (let j = Math.max(0, Math.floor((Math.min(o[1], e[1]) - m - ya) / cs)); j <= Math.min(ny - 1, Math.ceil((Math.max(o[1], e[1]) + m - ya) / cs)); j++) for (let i = Math.max(0, Math.floor((Math.min(o[0], e[0]) - m - xa) / cs)); i <= Math.min(nx - 1, Math.ceil((Math.max(o[0], e[0]) + m - xa) / cs)); i++) {
          const x = X(i), y = Y(j), z = Z(k), t = clamp(((x - o[0]) * dx + (y - o[1]) * dy + (z - o[2]) * dz) / L2, 0, 1), rr = (rEnd + (ra - rEnd) * (1 - sm(t / 0.7)) ** 2) * (1 + 0.12 * lob(x, y, z, 2, seed + 71));
          const px = x - e[0], py = y - e[1], pz = z - e[2], along = px * d[0] + py * d[1] + pz * d[2], perp2 = px * px + py * py + pz * pz - along * along;
          let v = rr - Math.hypot(o[0] + dx * t - x, o[1] + dy * t - y, o[2] + dz * t - z);
          if (kind === "broken") v = Math.min(v, -(px * nrm[0] + py * nrm[1] + pz * nrm[2] + 0.3 * r0 - 0.3 * r0 * lob(x, y, z, 1.6, seed + 77) - 0.25 * perp2 / r0));   /* nothing of the limb is left beyond the face */
          else { const pl = -(px * nrm[0] + py * nrm[1] + pz * nrm[2] + 0.1 * r0 - 0.2 * r0 * lob(x, y, z, 1.2, seed + 77)), kh = 0.6 * r0, hh = Math.max(kh - Math.abs(v - pl), 0) / kh; v = Math.min(v, pl) - 0.25 * kh * hh * hh; }   /* healed: the old break face grown over, so the end is a lopsided shoulder with soft edges, never a round knob */
          const q = k * NXY + j * nx + i, hgt = Math.max(kb - Math.abs(v - V[q]), 0) / kb, un = Math.max(v, V[q]) + 0.25 * kb * hgt * hgt;
          if (v > -kb && un > V[q]) V[q] = un; }
        stubs.push({ on: "fork", kind, az: +az.toFixed(3), rise_deg: +((rise * 180) / Math.PI).toFixed(0), gap_deg: +((gap * 180) / Math.PI).toFixed(0), face_tilt_deg: kind === "broken" ? +((tilt * 180) / Math.PI).toFixed(0) : 0, base: o.map(v => +v.toFixed(2)), tip: e.map(v => +v.toFixed(2)), radius: +r0.toFixed(2), length: +L.toFixed(2), fallen_piece_m: +Rs(2, 6).toFixed(1) });
      }
    }

    // ---- 3 hollows: lobed openings at the base and up to the first fork; none goes deeper than 0.3 of the trunk radius (never through)
    const hw = rec.hollows, nh = Math.round(hw.count * Math.min(am, 1.6) * (hw.vary === 0 ? 1 : R(0.3, 1.6))), holes = [], band = [g + hw.band[0], g + Math.min(hw.band[1], 0.9 * (segs.length ? H * 0.3 : H * 0.5))];
    for (let n = 0; n < nh; n++) {
      const z = band[0] + (band[1] - band[0]) * (n + R(0.25, 0.75)) / nh, a = axis(z);
      let th = n === 0 ? thN + R(-0.25, 0.25) : thN + Math.PI * (n % 2 ? 0.55 : -0.6) + R(-0.5, 0.5); if (holes.some(h => Math.abs(Math.atan2(Math.sin(th - h.th), Math.cos(th - h.th))) < 0.9 && Math.abs(z - h.z) < 0.6)) th += 1.3;
      for (const st of stubs) { const d = Math.atan2(Math.sin(th - st.az), Math.cos(th - st.az)); if (Math.abs(d) < 1.25 && Math.abs(z - st.base[2]) < 1.9 * st.radius + 0.5 * hw.height[1] * k_ + 0.2) th = st.az + (d < 0 ? -1.25 : 1.25); }   // step aside from a stub's collar
      const w = Math.max(2 * cs, R(hw.width[0], hw.width[1]) * k_ * (0.7 + 0.3 * am)), hh = Math.max(2 * cs, R(hw.height[0], hw.height[1]) * k_ * (0.7 + 0.3 * am)), Rs = reach(z, th), dep = Math.min((hw.depth_of_width || 0.42) * w, (hw.depth_of_radius || 0.30) * a[2], Rs + reach(z, th + Math.PI) - 1.16 * a[2]);   /* and never so deep that less than 0.58 of the trunk's width stays behind it, whatever the worn foot already took */
      if (Rs < 0.4 * a[2] || dep < 0.6 * cs) continue;                                           // nothing solid there to hollow
      const c = [a[0] + Math.cos(th) * Rs, a[1] + Math.sin(th) * Rs, z], er = [Math.cos(th), Math.sin(th)], et = [-Math.sin(th), Math.cos(th)], mn = Math.min(dep, 0.5 * w, 0.5 * hh), m = Math.max(w, hh) * 0.7 + 0.3;
      for (let k = Math.max(0, Math.floor((z - m - z0) / cs)); k <= Math.min(nz - 1, Math.ceil((z + m - z0) / cs)); k++) for (let j = Math.max(0, Math.floor((c[1] - m - ya) / cs)); j <= Math.min(ny - 1, Math.ceil((c[1] + m - ya) / cs)); j++) for (let i = Math.max(0, Math.floor((c[0] - m - xa) / cs)); i <= Math.min(nx - 1, Math.ceil((c[0] + m - xa) / cs)); i++) {
        const q = k * NXY + j * nx + i; if (V[q] < -4) continue; const dx = X(i) - c[0], dy = Y(j) - c[1], dz = Z(k) - z, dr = dx * er[0] + dy * er[1], dt = dx * et[0] + dy * et[1];
        const lobe = 1 + 0.22 * lob(X(i), Y(j), Z(k), 2.3, seed + 31 + n), f = (lobe - Math.sqrt((dr / dep) ** 2 + (dt / (0.5 * w)) ** 2 + ((dz + 0.25 * dr) / (0.5 * hh)) ** 2)) * mn;   // +0.25 dr: the hollow climbs as it goes in, so its upper lip overhangs
        if (-f < V[q]) V[q] = -f; }
      holes.push({ x: +c[0].toFixed(2), y: +c[1].toFixed(2), z: +z.toFixed(2), above_sand: +(z - g).toFixed(2), th: +th.toFixed(3), width: +w.toFixed(2), height: +hh.toFixed(2), depth: +dep.toFixed(2), out: [+er[0].toFixed(3), +er[1].toFixed(3)], in_notch: n === 0 });
    }

    const stubAge = (x, y, z) => { for (const s of stubs) { const dx = s.tip[0] - s.base[0], dy = s.tip[1] - s.base[1], dz = s.tip[2] - s.base[2], t = clamp(((x - s.base[0]) * dx + (y - s.base[1]) * dy + (z - s.base[2]) * dz) / (dx * dx + dy * dy + dz * dz), 0, 1); if (t > 0.35 && Math.hypot(s.base[0] + dx * t - x, s.base[1] + dy * t - y, s.base[2] + dz * t - z) < 1.6 * s.radius + cs) return 0.9; } return 0; };
    return { amount: am, ageAt: (x, y, z) => Math.max(ageAt(x, y, z), stubAge(x, y, z)), holes, stubs,
      notch: { z0: +zA.toFixed(2), z1: +(g + hB).toFixed(2), depth_current: +dC.toFixed(2), depth_lee: +dL.toFixed(2), current_deg: +((thC * 180) / Math.PI).toFixed(0), side_deg: +((((thN * 180) / Math.PI) % 360 + 360) % 360).toFixed(0), strength: +str.toFixed(2), top_m: +hB.toFixed(2) },
      trunk: { ground: +g.toFixed(2), radius: +rT.toFixed(2), scale: +k_.toFixed(2), axis }, stats: { ms: Date.now() - t0, cells_carved: nCarved } };
  }

  // old skin on a finished mesh: a little darker, pink coralline crust on up-facing old wood, turf in the shade. Only darkens (nothing bleached).
  // mesh { pos, nor, col (0..255 or 0..1) }; writes mesh.age (Uint8, 0..255) for Textures and the macro layer.
  function tint(mesh, results, rec, opt) {   /* opt.colour === false: write mesh.age only and leave every colour as it is */
    const tT = Date.now(), P = mesh.pos, N = mesh.nor, C = mesh.col, n = P.length / 3, A = new Uint8Array(n), pt = rec.patina, hex = h => [1, 3, 5].map(q => parseInt(h.slice(q, q + 2), 16) / 255), cr = hex(pt.crust), tf = hex(pt.turf);
    let unit = true; for (let q = 0; q < Math.min(C.length, 3000); q++) if (C[q] > 1) { unit = false; break; }
    for (let v = 0; v < n; v++) { const x = P[3 * v], y = P[3 * v + 1], z = P[3 * v + 2]; let a = 0; for (const r of results) if (Math.hypot(x - r.box[0], y - r.box[1]) < r.box[2]) a = Math.max(a, r.ageAt(x, y, z)); if (a <= 0) continue; A[v] = Math.round(255 * a); if (opt && opt.colour === false) continue;
      const nl = Math.hypot(N[3 * v], N[3 * v + 1], N[3 * v + 2]) || 1, up = N[3 * v + 2] / nl, n1 = fbm(x * 0.9, y * 0.9, z * 0.9, 501), k = Math.min(results[0].amount, 1.3);
      const crust = sm((n1 + 0.15) / 0.4) * a * sm((up - 0.1) / 0.5) * 0.6 * k, turf = sm((-n1 + 0.05) / 0.4) * a * sm((0.35 - up) / 0.5) * 0.45 * k, dk = 1 - pt.darken * k * a;
      for (let e = 0; e < 3; e++) { const c = C[3 * v + e] * dk * (1 - crust * (1 - cr[e])) * (1 - turf * (1 - tf[e])); C[3 * v + e] = unit ? c : Math.round(c); } }
    mesh.age = A; mesh.age_ms = Date.now() - tT; return A;
  }
  return { field, tint, trunkChain, tipDist, trunkSize, forkGap };
})();
if (typeof module !== "undefined") module.exports = Age;
