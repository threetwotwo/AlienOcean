#!/usr/bin/env python3
"""When does a line of the deep light net run over the things a picture is about? (key frame lead, 24 Dec 2026)
Nothing in the light is moved for a picture: the sea is followed for some minutes and the picture is taken when its light falls well.
  python3 -I tools/light_truth/net_moment.py NET.bin +fish@-.12,-1.36,.93,.2 +face@.5,-.85,1.15,.1 -anemone@-.76,-.1,.38,.25 ... [--depth=9] [--net=-.25]
NET.bin: from net_moment.gd (600 s in steps of half a second: 10 to 20 minutes, 630 MB). Spots in the picture's frame (x right, y away, z up, sand at 0): middle and radius, m.
+ wants the light on it: near plain sun or over it, with a line in it; - must not burn (pale coral tips, pale stone). Then level file: "moment": {"clock": ...}.
Checked against the drawn garden: fish .92 alike, face .85, sleeve .85, sand .65, and only at the right second."""
import json, sys
import numpy as np

args = [a for a in sys.argv[1:] if not a.startswith('--')]; opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--'))
if len(args) < 2: sys.exit(__doc__)
depth, gain = float(opt.get('depth', 9)), .9 * (1 + float(opt.get('net', -.25))); head = open(args[0], 'rb').readline(); says = json.loads(head); sun = np.array(says['sun'])
seas = np.memmap(args[0], 'u1', 'r', len(head)); seas = seas[:len(seas) // 524288 * 524288].reshape(-1, 512, 512, 2); rng = np.random.default_rng(1); spots = []
for s in args[1:]:
    name, _, at = s[1:].partition('@'); x, y, z, r = [float(v) for v in at.split(',')]; p = rng.normal(size=(400, 3)) * r * .6 + (x, y, z); d = depth - p[:, 2]
    e = (p[:, :2] + sun[:2] * (d / sun[2])[:, None]) / says['tile'] * 512 - .5; i = np.floor(e).astype(int); spots.append((s[0], name, i, e - i, np.clip(np.log2(d / 5) / np.log2(1.6), 0, 1)))      # where its light came through the surface


def light(sea, i, f, k):      # x plain sun, as look/caustics.gdshaderinc reads it
    out = 0
    for a in (0, 1):
        for b in (0, 1):
            t = sea[(i[:, 1] + b) % 512, (i[:, 0] + a) % 512] / 40.; out = out + np.where(a, f[:, 0], 1 - f[:, 0]) * np.where(b, f[:, 1], 1 - f[:, 1]) * ((1 - k) * t[:, 0] + k * t[:, 1])
    return np.maximum(1 + gain * (out - 1), 0)


rows = []
for m, sea in enumerate(seas):
    score, words = 0, []
    for sign, name, i, f, k in spots:
        v = light(sea, i, f, k); mean, swing, top = v.mean(), v.std(), np.percentile(v, 95); words.append('%s %.2f, line %.1f' % (name, mean, top))
        score += min(swing, .5) - 3 * max(1 - mean, 0) - 3 * max(mean - 1.4, 0) if sign == '+' else -max(top - 1.8, 0)
    rows.append((score, says['from'] + m * says['step'], words))
best = []
for score, t, words in sorted(rows, key=lambda r: -r[0]):
    if all(abs(t - b) > 1.4 for b in best): best.append(t); print('clock %6.1f   %s' % (t, '   '.join(words)))
    if len(best) == 8: break
