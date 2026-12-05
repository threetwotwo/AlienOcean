// iris_bridge.js: runs the old Eyes work's iris designer (iris_designer.js) and iris shine parameter set (eye_shine.js), both copied
// unchanged, on a square grid for the maker's eye maps (eye_look/maps.py). usage: node iris_bridge.js job.json out.bin
// job: { n, span, taps, look, pupil, indiv }: n x n texels; span = designer radius (1 = the iris edge) at the grid's edge; taps = samples
//       per texel side (antialiasing); look, pupil, indiv = iris_designer.make()'s three arguments.
// out.bin: float32, 8 planes of n x n, row 0 = top (y up): pigment r, g, b (sRGB, the designer's own output), pupil (1 inside), r (0 pupil
//       edge .. 1 iris edge), shine mirror, shine spark, shine film. out.bin.json: { riO, shine: eye_shine.params(look), look }.
process.env.EYESHINE = '1';     // v11 EYESHINE: the designer returns pure pigment and hands the mirror out as .shine (handover/eyes.md)
const fs = require('fs'), path = require('path');
const D = require(path.join(__dirname, 'iris_designer.js')), S = require(path.join(__dirname, 'eye_shine.js'));
const job = JSON.parse(fs.readFileSync(process.argv[2], 'utf8')), n = job.n, T = Math.max(1, job.taps | 0), span = job.span;
const look = D.style(job.look, job.style || 0), des = D.make(look, job.pupil, job.indiv);
const out = new Float32Array(8 * n * n), N2 = n * n;
for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
  const acc = [0, 0, 0, 0, 0, 0, 0, 0];
  for (let b = 0; b < T; b++) for (let a = 0; a < T; a++) {
    const x = ((i + (a + 0.5) / T) / n * 2 - 1) * span, y = (1 - (j + (b + 0.5) / T) / n * 2) * span, q = des.at(x, y);
    acc[0] += q.rgb[0]; acc[1] += q.rgb[1]; acc[2] += q.rgb[2]; acc[3] += q.pupil; acc[4] += q.r; acc[5] += q.shine[0]; acc[6] += q.shine[1]; acc[7] += q.shine[2];
  }
  for (let k = 0; k < 8; k++) out[k * N2 + j * n + i] = acc[k] / (T * T);
}
fs.writeFileSync(process.argv[3], Buffer.from(out.buffer));
fs.writeFileSync(process.argv[3] + '.json', JSON.stringify({ riO: des.riO, shine: S.params(look), look }));
