// Minimal glTF binary reader (level design, world rules R1-R3, 13 Dec 2026): every triangle of a .glb in its scene's frame
// (node TRS / matrix applied down the hierarchy). Positions only; enough for plan cover, heights and ledges.
"use strict";
const fs = require("fs");

function mat4(n) {
  if (n.matrix) return n.matrix.slice();
  const [qx, qy, qz, qw] = n.rotation || [0, 0, 0, 1], [sx, sy, sz] = n.scale || [1, 1, 1], [tx, ty, tz] = n.translation || [0, 0, 0];
  const xx = qx * qx, yy = qy * qy, zz = qz * qz, xy = qx * qy, xz = qx * qz, yz = qy * qz, wx = qw * qx, wy = qw * qy, wz = qw * qz;
  return [(1 - 2 * (yy + zz)) * sx, 2 * (xy + wz) * sx, 2 * (xz - wy) * sx, 0, 2 * (xy - wz) * sy, (1 - 2 * (xx + zz)) * sy, 2 * (yz + wx) * sy, 0,
    2 * (xz + wy) * sz, 2 * (yz - wx) * sz, (1 - 2 * (xx + yy)) * sz, 0, tx, ty, tz, 1];
}
function mul(a, b) { const o = new Array(16).fill(0); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) for (let k = 0; k < 4; k++) o[c * 4 + r] += a[k * 4 + r] * b[c * 4 + k]; return o; }

// -> { pos: Float32Array (x, y, z per vertex, glTF frame: y up), idx: Uint32Array }
function read(file) {
  const b = fs.readFileSync(file);
  if (b.readUInt32LE(0) !== 0x46546c67) throw new Error("glb: " + file + " is not binary glTF");
  let o = 12, json = null, bin = null;
  while (o < b.length) { const len = b.readUInt32LE(o), type = b.readUInt32LE(o + 4), chunk = b.subarray(o + 8, o + 8 + len);
    if (type === 0x4e4f534a) json = JSON.parse(chunk.toString("utf8")); else if (type === 0x004e4942) bin = chunk; o += 8 + len; }
  const acc = i => { const a = json.accessors[i], v = json.bufferViews[a.bufferView], comps = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 }[a.type], off = (v.byteOffset || 0) + (a.byteOffset || 0);
    const size = { 5126: 4, 5125: 4, 5123: 2, 5121: 1 }[a.componentType], stride = v.byteStride || comps * size, out = new Float64Array(a.count * comps);
    for (let k = 0; k < a.count; k++) for (let c = 0; c < comps; c++) { const p = off + k * stride + c * size;
      out[k * comps + c] = a.componentType === 5126 ? bin.readFloatLE(p) : a.componentType === 5125 ? bin.readUInt32LE(p) : a.componentType === 5123 ? bin.readUInt16LE(p) : bin.readUInt8(p); }
    return out; };
  const P = [], I = [];
  const walk = (ni, parent) => { const n = json.nodes[ni], M = mul(parent, mat4(n));
    if (/_COL_|-colonly$|_col$/i.test(n.name || "")) return;   // collision hulls (<piece>_COL_NN, Godot -colonly) are not visible form: their flat tops read as fake shelves (surfaces, 13 Dec)
    if (n.mesh !== undefined) for (const pr of json.meshes[n.mesh].primitives) { if (pr.mode !== undefined && pr.mode !== 4) continue;
      const pos = acc(pr.attributes.POSITION), base = P.length / 3, nv = pos.length / 3;
      for (let v = 0; v < nv; v++) { const x = pos[3 * v], y = pos[3 * v + 1], z = pos[3 * v + 2]; P.push(M[0] * x + M[4] * y + M[8] * z + M[12], M[1] * x + M[5] * y + M[9] * z + M[13], M[2] * x + M[6] * y + M[10] * z + M[14]); }
      const ix = pr.indices !== undefined ? acc(pr.indices) : Float64Array.from({ length: nv }, (_, k) => k);
      for (const k of ix) I.push(base + k); }
    for (const c of n.children || []) walk(c, M); };
  const scene = json.scenes[json.scene || 0];
  for (const ni of scene.nodes) walk(ni, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  return { pos: Float32Array.from(P), idx: Uint32Array.from(I) };
}
module.exports = { read };
