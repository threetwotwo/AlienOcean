// World Maker lib (ported 11 Dec 2026 from project files world/, unchanged except require paths; see ../README.md).
// Height map in/out for the terrain generator (node; the lab has its own canvas reader). No dependencies beyond zlib.
// Reads:  .png (greyscale or RGB(A), 8 or 16 bit, as Gaea / World Machine / UE5 export), .r16 / .raw (UE5 little-endian
//         16-bit, square), .json ({ nx, ny, cell, x0, y0, h } erosion grid, heights in m).
// Writes: 16-bit greyscale PNG (height) and 8-bit greyscale PNG (masks: loose, hard, flow), plus .r16.
// Image row 0 is NORTH (top of the picture), grid row 0 is SOUTH (y0): rows are flipped on the way in and out, so
// north stays up in both. Pixel value v (0..max) maps to height zmin + v / max * (zmax - zmin).
const zlib = require("zlib"), fs = require("fs");
const HM = (() => {
  const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
  const crc = b => { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = CRC[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
  function decodePNG(buf) {
    if (buf.readUInt32BE(0) !== 0x89504e47) throw new Error("not a PNG");
    let p = 8, w, h, bd, ct, il; const idat = [];
    while (p < buf.length) { const len = buf.readUInt32BE(p), type = buf.toString("ascii", p + 4, p + 8), d = buf.subarray(p + 8, p + 8 + len); p += 12 + len;
      if (type === "IHDR") { w = d.readUInt32BE(0); h = d.readUInt32BE(4); bd = d[8]; ct = d[9]; il = d[12]; } else if (type === "IDAT") idat.push(d); else if (type === "IEND") break; }
    if (il) throw new Error("interlaced PNG: save without interlace");
    if (ct === 3) throw new Error("palette PNG: save as greyscale");
    const ch = { 0: 1, 2: 3, 4: 2, 6: 4 }[ct], bpp = Math.max(1, ch * bd / 8), stride = Math.ceil(w * ch * bd / 8), raw = zlib.inflateSync(Buffer.concat(idat));
    const out = Buffer.alloc(stride * h); let prev = Buffer.alloc(stride);
    for (let y = 0; y < h; y++) { const f = raw[y * (stride + 1)], s = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)), o = out.subarray(y * stride, (y + 1) * stride);
      for (let x = 0; x < stride; x++) { const a = x >= bpp ? o[x - bpp] : 0, b = prev[x], c = x >= bpp ? prev[x - bpp] : 0; let v = s[x];
        if (f === 1) v += a; else if (f === 2) v += b; else if (f === 3) v += (a + b) >> 1; else if (f === 4) { const pp = a + b - c, pa = Math.abs(pp - a), pb = Math.abs(pp - b), pc = Math.abs(pp - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
        o[x] = v & 255; }
      prev = o; }
    const max = (1 << bd) - 1, val = new Float32Array(w * h);   // first channel (grey, or red)
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let v;
      if (bd === 16) v = out.readUInt16BE(y * stride + x * ch * 2); else if (bd === 8) v = out[y * stride + x * ch]; else { const bit = x * bd; v = (out[y * stride + (bit >> 3)] >> (8 - bd - (bit & 7))) & max; }
      val[y * w + x] = v / max; }
    return { w, h, val, bits: bd };
  }
  function encodePNG(w, h, data, bits) {   // data: Uint16Array (bits 16) or Uint8Array (bits 8), row 0 = top
    const bpr = w * bits / 8, raw = Buffer.alloc((bpr + 1) * h);
    for (let y = 0; y < h; y++) { raw[y * (bpr + 1)] = 0; for (let x = 0; x < w; x++) { const v = data[y * w + x]; if (bits === 16) raw.writeUInt16BE(v, y * (bpr + 1) + 1 + 2 * x); else raw[y * (bpr + 1) + 1 + x] = v; } }
    const chunk = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, "ascii"); d.copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
    const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = bits; ih[9] = 0;
    return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ih), chunk("IDAT", zlib.deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]);
  }
  // read any supported file into an erosion grid. o: { size (m, the map's width) | cell (m), zmin, zmax (m), x0, y0 }
  function read(file, o) {
    o = o || {}; const ext = file.toLowerCase().split(".").pop();
    if (ext === "json") { const J = JSON.parse(fs.readFileSync(file)); return { nx: J.nx, ny: J.ny, cell: J.cell, x0: J.x0, y0: J.y0, h: Float32Array.from(J.h) }; }
    let w, hh, val;
    if (ext === "png") ({ w, h: hh, val } = decodePNG(fs.readFileSync(file)));
    else if (ext === "r16" || ext === "raw") { const b = fs.readFileSync(file), n = b.length / 2; w = o.width || Math.round(Math.sqrt(n)); hh = n / w; if (w * hh !== n) throw new Error("r16: give --width"); val = new Float32Array(n); for (let k = 0; k < n; k++) val[k] = b.readUInt16LE(2 * k) / 65535; }
    else throw new Error("height map must be .png, .r16/.raw or .json");
    if (o.zmin == null || o.zmax == null) throw new Error("give --zmin and --zmax (metres the darkest and brightest pixel stand for)");
    const cell = o.cell || (o.size ? o.size / w : 1), h = new Float32Array(w * hh);
    for (let j = 0; j < hh; j++) for (let i = 0; i < w; i++) h[j * w + i] = o.zmin + val[(hh - 1 - j) * w + i] * (o.zmax - o.zmin);
    return { nx: w, ny: hh, cell, x0: o.x0 != null ? o.x0 : -w * cell / 2, y0: o.y0 != null ? o.y0 : -hh * cell / 2, h };
  }
  // a 0..1 mask picture (white = 1) read onto a grid of the same pixel size
  function readMask(file, g) { const { w, h, val } = decodePNG(fs.readFileSync(file)); if (w !== g.nx || h !== g.ny) throw new Error(`mask ${w}x${h} must match the height map ${g.nx}x${g.ny}`); const m = new Float32Array(w * h); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) m[j * w + i] = val[(h - 1 - j) * w + i]; return m; }
  function writeHeight16(file, g, h, zmin, zmax) { const d = new Uint16Array(g.nx * g.ny); for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) d[(g.ny - 1 - j) * g.nx + i] = Math.max(0, Math.min(65535, Math.round((h[j * g.nx + i] - zmin) / (zmax - zmin) * 65535))); fs.writeFileSync(file, encodePNG(g.nx, g.ny, d, 16)); return d; }
  function writeR16(file, g, d16) { const b = Buffer.alloc(d16.length * 2); for (let k = 0; k < d16.length; k++) b.writeUInt16LE(d16[k], 2 * k); fs.writeFileSync(file, b); }
  function write8(file, g, a, scale) { const d = new Uint8Array(g.nx * g.ny); for (let j = 0; j < g.ny; j++) for (let i = 0; i < g.nx; i++) d[(g.ny - 1 - j) * g.nx + i] = Math.max(0, Math.min(255, Math.round(a[j * g.nx + i] * scale * 255))); fs.writeFileSync(file, encodePNG(g.nx, g.ny, d, 8)); }
  return { decodePNG, encodePNG, read, readMask, writeHeight16, writeR16, write8 };
})();
module.exports = HM;
