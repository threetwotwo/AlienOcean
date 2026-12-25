"""How far each species' record is from a close-up: what is still not read off the species itself.

  python -m species_tracer.ready RECORD.json|DIR ... [--built DIR] [--json OUT.json]

One row per species, one column per step of the way from photos to a close-up fish. A step is
  own      read off the species itself (its record says MEASURED, or names the living photos)
  part     some of it is
  none     drafted, borrowed from another species or missing: a close-up shows it
--built DIR adds what the maker's own checks say (DIR/<species>/checks.json, written by `creature_maker check`): a fish is READY when every step is its own and
no check fails. Nothing here is a matter of taste: a READY fish still goes to the judges.
"""
import glob, json, os, sys

STEPS = ('shape', 'eye', 'fins', 'face', 'colours', 'fin colours', 'marks', 'iris')
WHAT = {'shape': "back and belly line off several living adults (living.py), not off one dead one", 'eye': "size and place of the eye off living adults", 'fins': "every fin's own edge",
        'face': "mouth line, lips, cheek, gill cover (faces.py)", 'colours': "the skin's ground colours", 'fin colours': "each fin's own colour", 'marks': "bars, lines, spots read off the species (coats.py)",
        'iris': "the look of the iris"}
FINS_OF_COLOUR = ('caudal', 'anal', 'pectoral', 'pelvic')
own = lambda t: any(w in str(t or '') for w in ('MEASURED', 'living'))


def three(have, want):
    return 'own' if want and have >= want else 'part' if have else 'none'


def steps(D):
    """-> {step: (own | part | none, what is missing)}"""
    from .faces import unread
    R = D['record']; O = R.get('outline') or {}; sk = R.get('skeleton') or {}; P = R.get('paint') or {}; S = {}
    lv = set(((D.get('_trace') or {}).get('living') or {}).get('parts') or ())
    ln = [k for k in ('outline.top', 'outline.bot') if k not in lv]; S['shape'] = (three(2 - len(ln), 2), ', '.join(k.split('.')[1] for k in ln))
    e = sk.get('eye') or {}; S['eye'] = ('own' if 'skeleton.eye' in lv or own(e.get('_origin_living')) else 'part' if own(e.get('_origin_traced')) else 'none', '')
    M = sk.get('median') or {}; F = {k: M[k] for k in ('d1', 'd2', 'd', 'an', 'caudal') if isinstance(M.get(k), dict)}; F.update({k: sk[k] for k in ('pectoral', 'pelvic') if isinstance(sk.get(k), dict)})
    no = [k for k, v in F.items() if not v.get('edge')]; S['fins'] = (three(len(F) - len(no), len(F)), ', '.join(no))
    try: un = unread(R)
    except (KeyError, TypeError): un = ['mouth', 'lips', 'cheek', 'gill cover']
    S['face'] = (three(4 - len(un), 4), ', '.join(un))
    g = P.get('ground') or {}; no = [k for k in ('back', 'belly') if not (isinstance(g.get(k), dict) and g[k].get('lab'))]; S['colours'] = (three(2 - len(no), 2), ', '.join(no))
    f = P.get('fins') or {}; lab = lambda k: isinstance(f.get(k), dict) and f[k].get('lab'); K = [k for k in FINS_OF_COLOUR if k != 'pelvic' or 'pelvic' in F] + ['dorsal']
    no = [k for k in K if not (lab(k) or (k == 'dorsal' and (lab('dorsal1') or lab('dorsal2'))))]; S['fin colours'] = (three(len(K) - len(no), len(K)), ', '.join(no))
    m = P.get('marks') or []; bad = [x.get('kind', '?') for x in m if not (x.get('kind') == 'grown' or x.get('lab') or any(own(v) for k, v in x.items() if k.startswith('_origin')))]
    S['marks'] = (three(len(m) - len(bad), len(m)) if m else 'own' if own(P.get('_origin_marks')) else 'none', 'drafted: ' + ', '.join(sorted(set(bad))) if bad else '' if m else 'none stated')
    E = P.get('eye') or {}; S['iris'] = ('own' if len(E.get('look') or {}) >= 2 else 'part' if E.get('look') or E.get('iris') else 'none', '')
    return S


def failed(path):
    """the maker's checks that do not pass, by their ids"""
    if not path or not os.path.exists(path): return None
    return sorted(k[:-5] for k, v in json.load(open(path)).items() if k.endswith('_pass') and v is False)


def table(paths, built=None):
    out = {}
    for p in sorted(q for a in paths for q in (glob.glob(os.path.join(a, '*.json')) if os.path.isdir(a) else [a])):
        D = json.load(open(p)); n = os.path.splitext(os.path.basename(p))[0]
        if not isinstance(D.get('record'), dict) or 'skeleton' not in D['record'] or 'paint' not in D['record']: continue
        S = steps(D); f = failed(os.path.join(built, n, 'checks.json')) if built else None
        out[n] = dict(steps={k: v[0] for k, v in S.items()}, missing={k: v[1] for k, v in S.items() if v[1]}, checks_failed=f, own=sum(v[0] == 'own' for v in S.values()),
                      ready=all(v[0] == 'own' for v in S.values()) and f == [])
    return out


def show(T):
    print('species'.ljust(22) + ''.join(k.ljust(13) for k in STEPS) + 'own')
    for n, r in sorted(T.items(), key=lambda x: -x[1]['own']): print(n.ljust(22) + ''.join(r['steps'][k].ljust(13) for k in STEPS) + f"{r['own']}/{len(STEPS)}" + (f"  fails {', '.join(r['checks_failed'])}" if r['checks_failed'] else ''))
    print(f"{sum(r['own'] == len(STEPS) for r in T.values())} of {len(T)} species are their own in every step; " + ', '.join(f"{k} {sum(r['steps'][k] == 'own' for r in T.values())}" for k in STEPS))


if __name__ == '__main__':
    a = sys.argv[1:]; opt = {k: a[a.index(k) + 1] for k in ('--built', '--json') if k in a}; T = table([x for i, x in enumerate(a) if not x.startswith('--') and (i == 0 or a[i - 1] not in opt)], opt.get('--built'))
    if '--json' in opt: json.dump(T, open(opt['--json'], 'w'), indent=1)
    show(T)
