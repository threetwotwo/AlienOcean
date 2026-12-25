// Golden trace from Gary's Thalassa v20.19 submersible-physics.js. Usage: node sub_trace.mjs <thalassa core dir> <out.json>
// Same scripted input as tests/test_golden_sub.gd; a floor at y -14 the hull slides along.
import { pathToFileURL } from 'url'; import fs from 'fs';
const { SubmersibleLocomotion } = await import(pathToFileURL(process.argv[2] + '/submersible-physics.js').href);
const FLOOR = -14;
const env = { resolveCollisions: (p, v, r) => { const d = FLOOR + r - p[1]; if (d <= 0) return { impact: 0, contact: false, slideSpeed: 0 }; p[1] += d; const impact = Math.max(0, -v[1]); if (v[1] < 0) v[1] = 0; return { impact, contact: true, slideSpeed: Math.hypot(v[0], v[2]), material: 'sand' }; } };
export const input = {
  turn: (t) => ({ forward: t < 9 ? 1 : (t < 11 ? -1 : 0), right: t > 5 && t < 6 ? 1 : 0, up: 0, boost: t > 2 && t < 7, yawDelta: t > 1 && t < 4 ? 0.02 : (t > 7 && t < 8 ? -0.04 : 0), pitchDelta: 0 }),
  floor: (t) => ({ forward: 0.8, right: 0, up: t > 9 ? 1 : 0, boost: false, yawDelta: 0.004, pitchDelta: t < 1 ? -0.012 : (t > 8 && t < 9 ? 0.02 : 0) }),
  surface: (t) => ({ forward: 0.4, right: t > 6 ? -0.7 : 0, up: t < 8 ? 1 : 0, boost: t > 3 && t < 4, yawDelta: 0, pitchDelta: t < 0.5 ? 0.02 : 0 }) };
const res = {};
for (const k of Object.keys(input)) {
  const s = new SubmersibleLocomotion({ startPos: [0, -9, 0], startYaw: 0.3, startPitch: 0 }), tr = [];
  for (let i = 0; i < 900; i++) { s.updatePiloted(1 / 60, input[k](i / 60), env); if (i % 10 === 9) tr.push([...s.pos, s.yaw, s.pitch, s.roll, s.boost, s.propAngle, s.hullScrape]); }
  res[k] = tr;
}
fs.writeFileSync(process.argv[3], JSON.stringify(res)); console.log('wrote', process.argv[3]);
