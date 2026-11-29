"""J56 limb reflexes, rate independence: the B90+ cases run at 20 and 120 Hz must have the same reflexes, starting
within 3 frames of 20 Hz (0.15 s) of each other, and reaching the same place within 3 cm: a palm where it first lands,
on the same spot of the surface or at the same reach from her shoulder (the nearer of the two: where the walk stops her
differs up to 3 cm between rates, B92 / B93, and gliding past a wall she moves 5 cm a 20 Hz frame, B90); a balance,
catch or stumble hand against her shoulder 0.25 s after its onset.
Usage: python3 compare_reflex.py <a.json> <b.json>   (test_body_stress.gd --out files, e.g. --tick 20 and --tick 120)"""
import json, sys, math

ONSET_TOL = 0.15
PEAK_TOL = 0.03


def load(p):
    return {x['name']: x for x in json.load(open(p))['results'] if x['name'][:3] >= 'B90' and x['name'][:3] <= 'B98'}


a, b = load(sys.argv[1]), load(sys.argv[2])
bad, worst_on, worst_pk, n = [], 0.0, 0.0, 0
for name, ra in sorted(a.items()):
    rb = b.get(name)
    if rb is None:
        bad.append(f"{name}: missing from {sys.argv[2]}")
        continue
    fa, fb = ra.get('reflex') or {}, rb.get('reflex') or {}
    oa, ob = fa.get('onset', {}), fb.get('onset', {})
    for k in sorted(set(oa) | set(ob)):
        if k not in oa or k not in ob:
            bad.append(f"{name}: {k} only at {'the first' if k in oa else 'the second'} rate")
            continue
        n += 1
        dt = abs(oa[k] - ob[k])
        worst_on = max(worst_on, dt)
        if dt > ONSET_TOL:
            bad.append(f"{name}: {k} starts {oa[k]:.2f} s vs {ob[k]:.2f} s")
    pa, pb = fa.get('peak', {}), fb.get('peak', {})
    ra_, rb_ = fa.get('peak_rel', {}), fb.get('peak_rel', {})
    for k in sorted(set(pa) & set(pb)):
        d = math.dist(pa[k], pb[k])
        if k in ra_ and k in rb_:
            d = min(d, math.dist(ra_[k], rb_[k]))
        worst_pk = max(worst_pk, d)
        if d > PEAK_TOL:
            bad.append(f"{name}: {k} lands {d * 100:.1f} cm apart")
print(f"J56 reflex rate independence: {n} onsets, worst {worst_on * 1000:.0f} ms, peaks worst {worst_pk * 100:.1f} cm"
      + ("" if not bad else "\n  " + "\n  ".join(bad)))
sys.exit(1 if bad else 0)
