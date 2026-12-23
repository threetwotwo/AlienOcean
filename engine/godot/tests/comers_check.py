"""Measures the runs of tests/run_grey_comers.sh against sandboxes/grey_days/PASS.md, round 2. Usage: comers_check.py FOLDER"""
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
morn, night, move, still, rush, room = (load(k) for k in ('morn', 'night', 'move', 'still', 'rush', 'room')); al = morn + night + move + still + rush + room
ok = n = 0
for d in morn + night:
    for who in ('turtle', 'shark'):
        since = 999; was = None
        for r in d['rows']:
            act, here, st = r[who][:3]; since = since + 1 if here == was or was is None else 0; was = here
            if since < 150 or r['t'] < 150: continue
            n += 1; ok += here == (st != 0)
say('R1', ok / n >= .8, 'here when its day is here, gone when it is not: %.0f %% of the time' % (100 * ok / n))
def cleaned(d): return any(e[1] == 'is cleaned' for e in d['big']['turtle'])
def meets(d): return any(e[2] == 'makes room for' or e[2] == 'gives up its turn' for e in d['near']) or any(r['g'] in ('queue', 'cleaned') and r['wants'] for r in d['rows'])
say('R2', sum(map(cleaned, morn)) >= 9 and sum(map(meets, morn)) >= 3, 'of %d mornings the turtle came to the cleaners on %d, and the grouper was there too on %d' % (len(morn), sum(map(cleaned, morn)), sum(map(meets, morn))))
gaps = [g for d in al for g in d['gaps']]; ends = []
for d in al:
    for i, e in enumerate(d['near']):
        if e[2] == 'makes room for': ends.append(next((x[2] for x in d['near'][i + 1:] if x[1] == 'grouper' and x[2] in ('is cleaned by', 'gives up its turn', 'flees')), None if d['rows'][-1]['t'] - e[0] > 90 else 'still waiting'))
told = sum(any(e[2] == 'makes room for' for e in d['life']) for d in al if d['gaps'])
say('R3', len(gaps) >= 3 and min(gaps) >= 1.5 and None not in ends and told == sum(bool(d['gaps']) for d in al), 'made room %d times: %s m aside after 6 s, then: %s; its life knows of %d of %d' % (len(gaps), gaps, ends, told, sum(bool(d['gaps']) for d in al)))
came = [d for d in night if any(e[1] == 'puts its head in' for e in d['big']['shark'])]
holes = [sum(e[1] == 'puts its head in' for e in d['big']['shark']) for d in night]
at = [(d['near'], d['worth'], d['rows']) for d in night + move if any(e[1] == 'shark' and e[3] == 'grouper' for e in d['near'])]
back = 0
for near, worth, rows in at:
    t = [e[0] for e in near if e[1] == 'shark' and e[3] == 'grouper'][0]; back += any('back of its hole' in r['gdo'] for r in rows if t - 1 <= r['t'] <= t + 8) and worth[1] < worth[0]
say('R4', sorted(holes)[len(holes) // 2] >= 3 and len(at) >= 2 and back == len(at), 'heads in holes, a night: %s; the grouper was in %d times, drew back and thinks less of its hole %d times' % (holes, len(at), back))
say('R5', sum(d['home'][0] != d['home'][1] for d in move) >= 3, 'moved house at dawn: %s' % [d['home'] for d in move])
fl = lambda d: sum(e[1] == 'flees' for e in d['big']['shark'])
round_ = [any(e[1] == 'puts its head in' or e[1] == 'has calmed down' for e in d['big']['shark'][[e[1] for e in d['big']['shark']].index('flees'):]) for d in rush if fl(d)]
say('R6', not any(map(fl, still)) and all(map(fl, rush)) and all(round_), 'she keeps still: it fled in %d of %d, looked at her in %d; she rushes: %d of %d, and it went on in %d' % (sum(bool(fl(d)) for d in still), len(still), sum(any(e[1] == 'looks at her' for e in d['big']['shark']) for d in still), sum(bool(fl(d)) for d in rush), len(rush), sum(round_)))
pops = [p[2] for d in still + rush for p in d['pops'] if p[2] < 1e5]; w = [(d['worst'][k]['ground'], d['worst'][k]['acc'], d['worst'][k].get('acc_at'), k) for d in al for k in d['worst']]
say('R7', (not pops or min(pops) >= 40) and max(x[0] for x in w) < .05 and max(x[1] for x in w) < 45, 'came or went at %.0f m from her or more; in the ground %.2f m %s; largest jump in speed %s' % (min(pops or [999]), max(x[0] for x in w), max((d['worst'][k]['ground'], d['worst'][k].get('ground_at')) for d in al for k in d['worst'])[1], max(w, key=lambda x: x[1])[1:]))
ms = sorted(d['ms'] for d in al)[len(al) // 2]; say('R8', ms < .1, 'days and both bodies %.3f ms a tick' % ms)
print('ALL PASS' if not bad else '%d FAILED' % bad); sys.exit(bad)
