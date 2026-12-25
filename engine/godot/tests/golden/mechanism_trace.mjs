// Golden trace from Gary's Thalassa v20.19 core/mechanism-rig.js. Usage: node mechanism_trace.mjs <thalassa core dir> <out.json>
import { pathToFileURL } from 'url';
import fs from 'fs';
const { ParametricMechanismRig } = await import(pathToFileURL(process.argv[2] + '/mechanism-rig.js').href);
const rec = { joints: [
  { id: 'hatch', space: 'sub', kind: 'hinge', origin: [0, 1.2, -0.3], axis: [1, 0, 0], min: 0, max: 1.9, half: [0.4, 0.05, 0.4], offset: [0, 0.05, 0.42] },
  { id: 'arm', space: 'sub', kind: 'hinge', origin: [0.5, 0.2, -0.8], axis: [0.2, 1, 0.1], min: -0.6, max: 1.4, half: [0.08, 0.08, 0.3], offset: [0, 0, -0.35] },
  { id: 'tray', space: 'sub', kind: 'slider', origin: [0, 0, -0.5], axis: [0, 0, -2], min: 0, max: 0.55, half: [0.2, 0.04, 0.2], offset: [0, -0.1, 0] } ],
  pistons: [
  { id: 'hatch_l', joint: 'hatch', barrel: [-0.3, 0.7, -0.1], rod: [-0.3, 1.22, 0.1], barrel_len: 0.5, rod_len: 0.5, overlap: 0.04 },
  { id: 'arm_p', joint: 'arm', barrel: [0.35, 0.1, -0.6], rod: [0.5, 0.2, -1.05], barrel_len: 0.34, rod_len: 0.32, overlap: 0.04 } ],
  still: [ { id: 'seat', space: 'sub', min: [-0.3, 0.9, 0.55], max: [0.3, 1.9, 0.9] }, { id: 'bow', space: 'sub', min: [-0.3, -0.3, -1.6], max: [0.3, 0.1, -1.1] }, { id: 'far', space: 'haven', min: [-9, -9, -9], max: [9, 9, 9] } ] };
const rot = (v, k, a) => { const c = Math.cos(a), s = Math.sin(a), d = k[0]*v[0]+k[1]*v[1]+k[2]*v[2]; const x = [k[1]*v[2]-k[2]*v[1], k[2]*v[0]-k[0]*v[2], k[0]*v[1]-k[1]*v[0]]; return v.map((q, i) => q*c + x[i]*s + k[i]*d*(1-c)); };
const rig = new ParametricMechanismRig();
for (const j of rec.joints) rig.registerJoint({ ...j, minVal: j.min, maxVal: j.max, partHalfExtents: j.half, partLocalOffset: j.offset });
for (const p of rec.pistons) {
  const j = rig.joints.get(p.joint);
  rig.registerActuator({ id: p.id, jointId: p.joint, barrelAnchor: p.barrel, barrelLength: p.barrel_len, rodLength: p.rod_len, minOverlap: p.overlap,
    getRodAnchor: (t) => rot(p.rod.map((q, i) => q - j.origin[i]), j.axis, rig.getValue(p.joint, t)).map((q, i) => q + j.origin[i]) });
}
const rows = [];
for (let s = 0; s <= 20; s++) { const t = s / 20; const r = { t, value: {}, box: {}, piston: {} };
  for (const j of rec.joints) { r.value[j.id] = rig.getValue(j.id, t); r.box[j.id] = rig._getJointAABBAt(rig.joints.get(j.id), t); }
  for (const p of rec.pistons) { const q = rig.solveActuator(p.id, t); r.piston[p.id] = { tip: q.barrelTip, pin: q.pRod, tail: q.rodTail, overlap: q.overlap, ok: q.valid }; }
  rows.push(r); }
const a = rig.auditSweep({ volumes: new Map(rec.still.map(s => [s.id, s])) }, 10);
fs.writeFileSync(process.argv[3], JSON.stringify({ record: rec, rows, audit: { passed: a.passed, bad: a.violations.map(v => [v.type === 'actuator_stroke' ? 'piston' : 'clash', v.id || v.jointId, v.t]) } }));
console.log('audit', a.passed, a.violations.length);
