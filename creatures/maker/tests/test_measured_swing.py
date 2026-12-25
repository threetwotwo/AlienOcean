"""The swing measured on a living fish (record body.motion.sway) is what the swim engine draws: motion/swim.js hRaw, headTurn. Run with node, on the engine alone."""
import json, math, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); MOTION = os.path.join(HERE, '..', 'creature_maker', 'motion')
SWINGS = json.load(open(os.path.join(HERE, '..', '..', 'tracer', 'swim', 'swings.json')))['species']

JS = """
const S = require(process.argv[1]); const P = S.Swimmer.prototype, a = JSON.parse(process.argv[2]);
const me = { U: a.M.U, M: a.M, sRigid: a.sr, amp: () => a.M.A, waveW: () => 1, alpha: () => a.M.alpha, yawRate: 0, g: { bendK: 0, rMin: 1 }, kSkin: 1, wind: { w: 0 }, sc: 0.4, phase: 0 };
const out = a.s.map(s => { let m = 0; for (let k = 0; k < 96; k++) { me.phase = k / 96; m = Math.max(m, Math.abs(P.hRaw.call(me, s))); } return m; });
console.log(JSON.stringify(out));
"""


def drawn(M, s, sr=0.34):
    p = subprocess.run(['node', '-e', JS, os.path.abspath(os.path.join(MOTION, 'swim.js')), json.dumps(dict(M=M, s=s, sr=sr))], capture_output=True, text=True)
    assert p.returncode == 0, p.stderr[-600:]
    return json.loads(p.stdout)


def test_the_drawn_swing_is_the_measured_one():
    s = [0.0, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
    for like in ('Lutjanus_griseus', 'Caranx_hippos', 'Haemulon_aurolineatum'):
        y = SWINGS[like]['swing']; n = len(y) - 1; sway = [[i / n, v / 2] for i, v in enumerate(y)]
        M = dict(A=0.1, alpha=3.4, lam=0.93, U=1.5); got = drawn(dict(M, sway=sway), s); want = [y[round(x * n)] / 2 for x in s]
        assert max(abs(g - w) for g, w in zip(got, want)) < 0.004, (like, got, want)
        if like == 'Lutjanus_griseus':      # planted: the formula's swing is not a snapper's (it comes within 0.4 % of the length of a grunt's, so it would not be caught on that one)
            assert max(abs(g - w) for g, w in zip(drawn(M, s), want)) > 0.004


if __name__ == '__main__': test_the_drawn_swing_is_the_measured_one(); print('ok')
