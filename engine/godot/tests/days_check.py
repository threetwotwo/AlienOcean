"""Measures the runs of tests/run_grey_days.sh against sandboxes/grey_days/PASS.md. Usage: days_check.py FOLDER"""
import glob, json, os, sys
O = sys.argv[1]; bad = 0
def load(pat):
    out = []
    for f in sorted(glob.glob(os.path.join(O, pat + '_*.txt'))):
        r = [l for l in open(f) if l.startswith('RES ')]
        if not r: print('no result in', f); sys.exit(1)
        out.append(json.loads(r[0][4:]))
    return out
def say(k, ok, text):
    global bad; bad += not ok; print('%s %-4s %s' % ('PASS' if ok else 'FAIL', k, text))
day, trust, scared, move, back = (load(k) for k in ('day', 'trust', 'scared', 'move', 'back'))
night = [r for d in day for r in d['rows'] if r['l'] == 'dark']
gi = sum(r['home'] < 0.8 for r in night) / len(night); mo = sum(r['mhome'] > 1.5 for r in night) / len(night)
say('Q1', gi >= .8 and mo >= .4, 'dark hours: the grouper in its hole %.0f %%, the moray out %.0f %%' % (100 * gi, 100 * mo))
WANT = {'sleeps': ['bed'], 'rests': ['bed'], 'hunts': ['roam', 'stalk', 'rush', 'wait', 'ask', 'guide', 'point', 'strike', 'join'], 'asks': None, 'goes its round': ['roam', 'queue', 'cleaned'], 'is cleaned': ['queue', 'cleaned', 'roam'], 'waits its turn': ['queue', 'cleaned', 'roam'], 'waits for': ['meet']}
TWO = ['stalk', 'rush', 'wait', 'ask', 'guide', 'point', 'strike', 'join', 'hide', 'cleaned']
ok = n = 0
for d in day:
    since = 0; was = None
    for r in d['rows']:
        since = since + 2 if r['act'] == was else 0; was = r['act']
        if r['l'] == 'dark' or since < 40 or r['state'] in TWO or WANT.get(r['act']) is None: continue
        n += 1; ok += r['state'] in WANT[r['act']]
say('Q2', ok / n >= .8, 'the body does what its day says %.0f %% of the daylight' % (100 * ok / n))
half = sum(any(r['l'] == 'half' and r['state'] in WANT['hunts'][1:] for r in d['rows']) for d in day); clean = sum(any(e[2] == 'is cleaned by' for e in d['near']) for d in day)
shade = sum(any('shade' in r['doing'] and 10 <= r['h'] % 24 <= 14 for r in d['rows']) for d in day)
say('Q3', half >= 4 and shade >= 4 and clean >= 5, 'of %d days: hunts in the half light on %d, rests in the shade about noon on %d, at the cleaners\' on %d' % (len(day), half, shade, clean))
def met(d): return [e[0] for e in d['near'] if e[2] == 'meets']
def led(d): return bool(met(d)) and any(e[2] == 'stalks' and e[0] > met(d)[0] for e in d['near'])      # a hunt after the greeting
def asked(d): return any(e[2] == 'asks' and e[3] == 'her' for e in d['near'])                           # and when it missed: her help
m = [met(d)[0] for d in trust if met(d)]
say('Q4', sum(x <= 60 for x in m) >= 7 and sum(led(d) for d in trust) >= 6 and not any(met(d) for d in scared), 'one that trusts her meets her in %d of %d (after %s s), then leads her to a hunt in %d, and asks for her help in %d (else it caught it alone); one she has scared: %d of %d' % (len(m), len(trust), [round(x) for x in m], sum(led(d) for d in trust), sum(asked(d) for d in trust), sum(bool(met(d)) for d in scared), len(scared)))
mv = [(d['start']['home'], d['end']['home'], [r['home'] for r in d['rows'] if r['hole'] == d['end']['home'] and r['state'] == 'bed' and r['act'] in ('sleeps', 'rests') and r['l'] == 'dark'][-1:]) for d in move]
say('Q5', all(a != b and h and h[0] < .7 for a, b, h in mv), 'moved, and asleep in the new hole: %s' % mv)
al = [r for k in (day, trust, scared, move) for r in k]; w = lambda k: max(al, key=lambda r: r['worst'][k])['worst']
g, s, a = w('ground'), w('solid'), w('acc')
say('Q6', g['ground'] < .02 and s['solid'] < .2 and a['acc'] < 45, 'in the ground %.2f m (%s), in a coral %.2f m (%s), largest jump in speed %.0f m/s2 (%s)' % (g['ground'], g.get('ground_at'), s['solid'], s.get('solid_at'), a['acc'], a.get('acc_at')))
b = [(p[0]['start']['day'], p[1]['start']['day'], round(p[0]['end']['her'], 2), round(p[1]['start']['her'], 2)) for p in back]
say('Q7', all(y == x + 1 and abs(h - k) < .05 for x, y, h, k in b), 'left and came back (day, next, what it thinks of her then, now): %s' % b)
ms = sorted(d['ms'] for d in al)[len(al) // 2]; say('Q8', ms < .05, 'the days %.3f ms a tick, the near brains %.2f' % (ms, sorted(d['ms_lives'] for d in al)[len(al) // 2]))
print('ALL PASS' if not bad else '%d FAILED' % bad); sys.exit(bad)
