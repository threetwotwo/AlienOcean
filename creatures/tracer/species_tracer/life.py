"""One species, several lives: a whole new record for a young, an old and big, an egg-full or a rare-coloured fish, written from the grown one's record.

  python -m species_tracer.life young ADULT.json living/<species>_young.json OUT.json        # the young: its own shape, face, fins and coat, read off photos of young ones
  python -m species_tracer.life old   ADULT.json OUT.json [--seed 3]                         # the one old and big fish of a place
  python -m species_tracer.life full  ADULT.json OUT.json                                    # a female full of eggs, before she lays
  python -m species_tracer.life rare  ADULT.json OUT.json --coat gold|pale|dark              # the seldom ones
  python -m species_tracer.life male|female ADULT.json sexes/<species>_male.json OUT.json    # the other sex, where the two can be told apart

The maker builds what comes out like any other record: no stage of it knows about age. The grown fish's record is only read.

YOUNG. A young fish is no small grown one: a young longfin batfish stands three times as tall as it is long. So nothing about it is guessed from the grown one: it needs a living file of its own, and what that file
must hold is NEEDS below; without it there is no young (rule R32: an estimate never counts as finished). What a side photo cannot show (bones, lining, teeth) rides along at its share of the section, as it
does between a museum fish and a living one (living.py). The living file says how long the fish is: life {stage, SL_mm, from}.
OLD, FULL. The grown fish's own shape, bent along its own long curves by the same rule as a style's push (creature_maker.shape.push), under the limits of a life (LIFE_LIMIT) instead of a style's.
RARE. The same fish with a pigment missing or in excess: gold = the black pigment gone, the yellow left; pale = nearly all pigment gone, the eye's left (leucistic, not albino); dark = black pigment all over.
Its marks stay where they are and as they run, so that it is still seen to be its species."""
import copy, json, sys
import numpy as np
from . import living, read_coat

VERSION = '0.1.0'
STAGES = ('young', 'old', 'full', 'rare', 'male', 'female')
NEEDS = ('top', 'bot', 'eye', 'mouth', 'jaw_joint', 'cover', 'fins', 'ground_tone', 'marks_seen', 'fins_seen', 'iris', 'photos', 'life')      # what a young fish's living file must hold of its own
LIFE_LIMIT = dict(top=0.32, bot=0.42, width=0.42, eye=0.26, len=0.15, fan=0.15, sweep=0.15)      # how far an old or an egg-full fish may stand from the grown one (share)
# OLD: an old fish goes on deepening where the head meets the back; its eye, which grows slower than its body, looks smaller. Shares at stations along the body.
OLD = dict(grow=1.22, shape=dict(top=[[0, 0], [.05, .08], [.14, .24], [.28, .26], [.45, .16], [.7, .05], [1, .02]], bot=[[0, 0], [.1, .08], [.3, .16], [.55, .1], [.8, .04], [1, .02]], width=[[0, 0], [.15, .16], [.35, .22], [.7, .14], [1, .08]], eye=.82))      # (at a third of this, 2 Jan, an old snapper beside a grown one could not be told from it)
# FULL: the eggs lie behind the side fins, low: the belly's line sinks from the belly fins to the vent and the lower flank stands out. The head and the tail's stalk stay as they are.
FULL = dict(grow=1.0, shape=dict(bot=[[0, 0], [.09, 0], [.2, .05], [.3, .15], [.4, .25], [.5, .3], [.61, .23], [.73, .08], [.85, 0], [1, 0]], width=[[0, 0], [.18, 0], [.32, .16], [.48, .36], [.62, .24], [.78, 0], [1, 0]]))      # (the belly starts to sink from the throat on: begun at the belly fins, the throat went hollow)


def resize(D, SL_mm, why):
    """the fish at its own length; a shorter fish beats its tail faster and swims fewer metres a second (the record's own rule: speed in lengths falls as the root of the length)"""
    R = D['record']; z = R['size']; k = float(SL_mm) / float(z['SL_mm']); E = np.asarray(R['skeleton']['median']['caudal'].get('edge') or [[z['TL_over_SL'] * R['outline']['end'], 0]], float); ratio = round(float(E[:, 0].max()) / float(R['outline']['end']), 4)
    z.update(SL_mm=round(float(SL_mm), 1), TL_over_SL=ratio, TL_mm=round(float(SL_mm) * ratio, 1), mm_per_unit=round(float(SL_mm) / float(R['outline']['end']), 5), _origin=why); D['body']['L'] = z['TL_mm']
    m = D['body']['motion']
    for q in ('U', 'f'): m[q] = round(float(m[q]) * k ** -0.5, 3)
    m['src'] = f"{m.get('src', '')} | {k:.3f} x the grown fish's length: U and f x {k ** -0.5:.2f} (species_tracer.life)"; return D


def stamp(D, stage, of, **more):
    """the record says what it is and whose"""
    D['record']['life'] = dict(stage=stage, of=of, by=f'species_tracer.life {VERSION}', **more); D['record']['name'] = f"{D['record']['name'].split(', ')[0]}, {stage}"; D['species'] = f'{of}_{stage}' + (f"_{more['coat']}" if more.get('coat') else ''); return D


# where along the body a record writes: numbers, and lists whose first number it is (creature_maker.reseat's own walk, which moves the heights; this one moves the lengths)
U_ONE = {'u', 'u0', 'u1', 'end', 'rictus', 'ring', 'occiput', 'girdle', 'coverEnd', 'girdleGroove', 'myoFrom'}; U_STEP = {'du'}; U_RANGE = {'coverEase'}
U_PAIRS = {'seam', 'floor', 'innerTop', 'tri', 'margin', 'opening', 'maxPlate', 'groove', 'dentDepth', 'mandibleWidth', 'braincase', 'edge', 'base_line'}


def longer_head(R, joint, gill):
    """a young fish's head is the longer part of it: everything in front of the gill opening is drawn out to where the living file has the jaw's joint and the cover's edge (shares of the length), what lies behind is
    pushed together, the tail's root stays. Heights and widths are not touched here: each place keeps its share of the section it was on, and living.apply lays that on the young one's outline."""
    SL = float(R['outline']['end']); a = [0.0, float(R['skeleton']['jawJoint'][0]), float(R['gill']['u']), SL]; b = [0.0, joint * SL, gill * SL, SL]; w = lambda u: round(float(np.interp(u, a, b)) if 0 < u < SL else float(u), 3); num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)

    def walk(x, key=None, at=None):
        if isinstance(x, dict):
            here = next((x[k] for k in ('u', 'u0', 'u1', 'end') if num(x.get(k))), at)
            return {k: v if k[0] == '_' or k in ('eye', 'teeth', 'flare', 'span', 'sweep', 'gaze', 'axis') else w(v) if k in U_ONE and num(v) else round(v * (w(here + 1) - w(here)), 3) if k in U_STEP and num(v) and here else [w(q) for q in v] if k in U_RANGE else walk(v, k, here) for k, v in x.items()}
        if isinstance(x, list):
            if len(x) == 3 and all(map(num, x)) and key != 'pts': return [w(x[0]), *x[1:]]
            if len(x) == 4 and x[0] == 's': return ['s', w(x[1]), *x[2:]]
            if key == 'at' and len(x) == 2: return [w(x[0]), x[1]]
            if key in U_PAIRS and x and all(isinstance(p, list) for p in x): return [[w(p[0]), *p[1:]] for p in x]
            return [walk(v, key, at) for v in x]
        return x
    O = R['outline']
    for k in ('top', 'bot', 'hw', 'nUp', 'nLo'): O[k] = [[w(p[0]), *p[1:]] for p in O[k]]
    for k in ('jaw', 'mouth', 'lips', 'cavity', 'nostrilA', 'nostrilP', 'gill', 'muscles'):
        if isinstance(R.get(k), dict): R[k] = walk(R[k])
    sk = R['skeleton']; sk['jawJoint'] = [w(sk['jawJoint'][0]), *sk['jawJoint'][1:]]; sk['eye']['u'] = w(sk['eye']['u'])
    for k in ('skull', 'gills', 'pectoral', 'pelvic'):
        if isinstance(sk.get(k), dict): sk[k] = walk(sk[k])
    for k in ('d1', 'd2', 'd', 'an'):
        m = sk['median'].get(k)
        if m: m['u'] = [w(v) for v in m['u']]; m['edge'] = [[w(p[0]), p[1]] for p in m.get('edge') or []]


def young(A, LV):
    lack = [k for k in NEEDS if not LV.get(k)]
    if lack: raise ValueError(f"a young fish needs its own {', '.join(lack)}, read off photos of young ones")
    B = copy.deepcopy(A); R = B['record']; was = R['outline'].get('_before_living'); R.pop('_hand', None); (R.get('style') or {}).pop('shape', None); R['paint']['marks'] = []; R['paint']['fins'] = {'all': R['paint']['fins']['all']} if 'all' in (R['paint'].get('fins') or {}) else {}
    for q in ('pectoral', 'pelvic', 'caudal', 'dorsal2', 'anal'): R['paint']['fins'].setdefault(q, {k: v for k, v in (A['record']['paint']['fins'].get(q) or {}).items() if k == 'cells'} or {})      # (the style's pigment cells of a fin are no reading of its colour)
    longer_head(R, LV['jaw_joint'], max(p[0] for p in LV['cover']['rear'])); D = living.apply(B, LV); D = read_coat.dress(D, read_coat.by_reader(LV)); D['record']['paint']['as_seen'] = True
    if was: D['record']['outline']['_before_living'] = was          # what the silhouettes are bent from stays the traced specimen (creature_maker.shape.reference)
    return stamp(resize(D, LV['life']['SL_mm'], LV['life']['from']), 'young', A['species'], photos=[p['id'] for p in LV['photos']])


def hang(D, A, k='an'):
    """the lower fin goes with a belly that has sunk: every point of it stands as far off the belly's line as on the grown fish `A`, square to that line, so the fin turns with it. (Carried straight down, as
    the maker's small pushes are, the belly behind the eggs grew steep and ate half the depth of a surgeonfish's fin.)"""
    M, M0 = (q['record']['skeleton']['median'].get(k) or {} for q in (D, A))
    if not M0.get('edge'): return D
    E = np.array(M0['edge'], float); SL = float(A['record']['outline']['end']); u = np.linspace(E[0, 0] - .02 * SL, E[-1, 0] + .02 * SL, 400); line = []
    for q in (A, D):
        B = np.array(q['record']['outline']['bot'], float); y = np.interp(u, B[:, 0], B[:, 1]); w = np.hanning(61); w /= w.sum(); y_ = np.convolve(np.pad(y, 30, mode='reflect', reflect_type='odd'), w, 'valid'); t = np.gradient(y_, u); n = np.c_[t, -np.ones_like(t)]; line.append((np.c_[u, y], n / np.linalg.norm(n, axis=1)[:, None]))
    (B0, n0), (B1, n1) = line; d = E[:, None] - B0[None]; at = np.abs(d[..., 0] * n0[None, :, 1] - d[..., 1] * n0[None, :, 0]).argmin(1)      # (the place on the belly's line whose square line goes through the point)
    at = np.maximum.accumulate(at); off = ((E - B0[at]) * n0[at]).sum(1); P = B1[at] + n1[at] * off[:, None] + (E - B0[at] - n0[at] * off[:, None]); P[[0, -1]] = np.c_[E[[0, -1], 0], np.interp(E[[0, -1], 0], u, B1[:, 1]) + E[[0, -1], 1] - np.interp(E[[0, -1], 0], u, B0[:, 1])]
    M['edge'] = [[round(float(a), 2), round(float(b), 2)] for a, b in P]; return D


def bend(D, S):
    """shape.push under a life's limits; the grown fish's own style push stays in the record and is laid on at the build as ever"""
    from creature_maker import shape
    was, O = shape.LIMIT, D['record']['outline']; at = {k: [p[0] for p in O[k]] for k in ('top', 'bot')}
    try: shape.LIMIT = LIFE_LIMIT; shape.push(D['record'], S)
    finally: shape.LIMIT = was
    for k, u in at.items():      # (on the grown fish's own stations again: push adds its own between them, and the style's push would then start from points a hundredth of a unit apart: an old snapper's outline could not be faired)
        P = np.array([p[:2] for p in O[k]], float); O[k] = [[a, round(float(np.interp(a, P[:, 0], P[:, 1])), 3)] for a in u]
    return D


def nicks(D, seed, n=3):
    """healed tears in the rear edges of the back fin, the lower fin and the tail: bays steep on one side and drawn out on the other, with the tips of the torn rays standing in them, never a clean cut; the same seed gives the same fish for ever"""
    g = np.random.default_rng(seed); M = D['record']['skeleton']['median']; SL = float(D['record']['outline']['end']); names = [k for k in ('d2', 'd', 'an', 'caudal') if (M.get(k) or {}).get('edge')]; out = []
    if not names: return out
    for i in range(60 * n):
        if len(out) == n: break
        k = names[int(g.integers(len(names)))]; E = np.asarray(M[k]['edge'], float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))]; at = L[-1] * (g.uniform(.3, .7) if k == 'caudal' else g.uniform(.5, .85)); w, deep, lop, ray = g.uniform(.013, .022) * SL, g.uniform(.03, .055) * SL, g.choice([-.45, .45]), g.uniform(0, 6.28)
        if any(k == q[0] and abs(at / L[-1] - q[1]) * L[-1] < 4.5 * w for q in out): continue      # (two bays in one place cut through each other)
        root = np.interp(at, L, E[:, 0]), np.interp(at, L, E[:, 1]); s_ = np.linspace(0, 1, 60)[:, None]; deep = min(deep, .3 * float(np.linalg.norm(E[0] * (1 - s_) + E[-1] * s_ - root, axis=1).min()))      # (no deeper than a third of the fin there)
        s = np.unique(np.r_[L, np.linspace(at - 2.4 * w, at + 2.4 * w, 29).clip(0, L[-1])]); P = np.c_[np.interp(s, L, E[:, 0]), np.interp(s, L, E[:, 1])]; t = np.gradient(P, axis=0); t /= np.linalg.norm(t, axis=1)[:, None] + 1e-9; m = int(np.argmin(abs(s - at))); near = abs(s - at) <= 2.5 * w; inward = np.array([t[m, 1], -t[m, 0]])
        if (t[near] @ t[m]).min() < .75: continue      # (not where the edge turns a corner: a bay there folds over itself)
        if (E[[0, -1]].mean(0) - P[m]) @ inward < 0: inward = -inward
        far = np.linspace(0, L[-1], 400); far = far[abs(far - at) > 4 * w]; room = np.linalg.norm(np.c_[np.interp(far, L, E[:, 0]), np.interp(far, L, E[:, 1])] - P[m], axis=1).min()
        if room < 2.5 * deep: continue      # (a thread, as a threadfin butterflyfish's: a bay would cut it off)
        P = P + inward * (deep * np.exp(-((s - at) / (w * (1 + lop * np.sign(s - at)))) ** 2) * (.86 + .14 * np.cos(ray + 6.28 * (s - at) / (.8 * w))) * near)[:, None]; M[k]['edge'] = [[round(float(a), 2), round(float(b), 2)] for a, b in P]; out.append([k, round(float(at / L[-1]), 3), round(float(deep / SL), 4)])
        if M[k].get('corners'): old = E[[c_ for c_ in M[k]['corners'] if c_ < len(E)]]; M[k]['corners'] = [int(np.linalg.norm(P - c_, axis=1).argmin()) for c_ in old]
    return out


def tones(D, turn):
    """every colour of the coat, its marks, scales and fins through one rule"""
    def go(q):
        if isinstance(q, dict):
            for k, v in q.items():
                if k in ('lab', 'tip_lab', 'ray') and isinstance(v, list) and len(v) == 3 and all(isinstance(c, (int, float)) for c in v): q[k] = [round(float(c), 1) for c in turn(np.asarray(v, float))]
                elif k != 'eye': go(v)
        elif isinstance(q, list):
            for v in q: go(v)
    P = D['record']['paint']; go(P); g = P['ground']
    if not g.get('back', {}).get('lab'): raise ValueError("this record's skin colours are not read yet (paint.ground.back.lab): nothing to turn")
    if 'shade' in g: g['shade'] = dict(back_L=g['back']['lab'][0], belly_L=g['belly']['lab'][0])
    return D


def old(A, seed=3):
    D = bend(copy.deepcopy(A), OLD['shape']); n = nicks(D, seed); tones(D, lambda c: np.r_[c[0] * .9, c[1:] * .82])
    return stamp(resize(D, float(A['record']['size']['SL_mm']) * OLD['grow'], f"{OLD['grow']} x the grown fish of the record (DEFAULT, species_tracer.life)"), 'old', A['species'], seed=seed, nicks=n)


def full(A): return stamp(hang(bend(copy.deepcopy(A), FULL['shape']), A), 'full', A['species'])


def sex(A, S):
    """the other sex of a species whose two can be told apart by eye: what differs, and only that, out of its own small file (sexes/): length, outline, reach of the tail's tips, colours. Every part says where it was
    read; a species whose sexes look alike gets no such file (rule R32)."""
    for k in ('sex', 'seen', 'life', 'from'):
        if not S.get(k): raise ValueError(f'the file of this sex says no `{k}`')
    if S['sex'] not in ('male', 'female') or S['species'] != A['species']: raise ValueError(f"{S['species']} {S['sex']} laid over {A['species']}")
    D = copy.deepcopy(A); R = D['record']; P = R['paint']; C = R['skeleton']['median']['caudal']
    if S.get('shape'): bend(D, {k: v for k, v in S['shape'].items() if k != 'from'})
    if S.get('tail'):      # (only what lies behind the hollow of the tail grows: the root and the web between the lobes stay)
        E = np.array(C['edge'], float); SL = float(R['outline']['end']); mid = float(E[:, 1].mean()); hollow = float(E[np.abs(E[:, 1] - mid).argsort()[:4], 0].max()); far = np.clip((E[:, 0] - hollow) / (E[:, 0].max() - hollow), 0, 1)
        E[:, 0] += (E[0, 0] + S['tail']['reach'] * SL - E[:, 0].max()) * far ** 1.15; E[:, 1] = mid + (E[:, 1] - mid) * (1 + .14 * far); C['edge'] = [[round(float(a), 2), round(float(b), 2)] for a, b in E]
    [P['ground'][k].update(lab=list(v)) for k, v in S.get('ground', {}).items()]; by = {m.get('name'): m for m in P['marks']}
    for k, v in S.get('marks', {}).items(): by[k].update(copy.deepcopy(v))      # (a name the grown fish has not is a fault in the file)
    for q in S.get('more_marks', []):
        m = {**copy.deepcopy(by[q['like']]), **{k: v for k, v in q.items() if k not in ('like', 'before')}, '_origin': S['from']}; at = [k for k, o in enumerate(P['marks']) if o.get('name') == q.get('before')]; P['marks'].insert(at[0] if at else len(P['marks']), m)
    for k, v in S.get('fins', {}).items(): P['fins'][k].update(copy.deepcopy(v))
    resize(D, S['life']['SL_mm'], S['life']['from']); P['_origin_sex'] = S['from']; return stamp(D, S['sex'], A['species'], seen=S['seen'])


COATS = {          # Lab to Lab. A mark keeps a share of its own lightness against its neighbours, so the pattern is still read
    'gold': lambda c: np.r_[58 + .38 * c[0], 6 + .25 * c[1] + .10 * (60 - c[0]), 42 + .22 * c[2] + .18 * (60 - c[0])],
    'pale': lambda c: np.r_[74 + .22 * c[0], .25 * c[1], 4 + .25 * c[2]],
    'dark': lambda c: np.r_[6 + .26 * c[0], .3 * c[1], .3 * c[2] - 2]}


MARK_SEEN, MARK_LEAST = 15.0, 12.0      # a mark that stood this far (Lab) off the back's colour on the grown fish stands at least so far off it on a rare one


def rare(A, coat):
    D = tones(copy.deepcopy(A), COATS[coat]); P0, P = A['record']['paint'], D['record']['paint']; g0, g = (np.array(q['ground']['back']['lab'], float) for q in (P0, P))
    for m0, m in zip(P0['marks'], P['marks']):
        if not m.get('lab') or np.linalg.norm(np.subtract(m0['lab'], g0)) < MARK_SEEN: continue
        d = np.subtract(m['lab'], g); far = float(np.linalg.norm(d))
        if far < MARK_LEAST: m['lab'] = [round(float(v), 2) for v in g + (d / far if far > .5 else np.array([np.sign(m0['lab'][0] - g0[0]) or 1.0, 0, 0])) * (MARK_LEAST + .1)]
    return stamp(D, 'rare', A['species'], coat=coat)


def main(a):
    o = {a[i][2:]: a[i + 1] for i in range(len(a) - 1) if a[i].startswith('--')}; f = [q for i, q in enumerate(a) if not q.startswith('--') and not (i and a[i - 1].startswith('--'))]
    if not f or f[0] not in STAGES: print(__doc__); return 2
    A = json.load(open(f[1])); D = young(A, json.load(open(f[2]))) if f[0] == 'young' else old(A, int(o.get('seed', 3))) if f[0] == 'old' else full(A) if f[0] == 'full' else sex(A, json.load(open(f[2]))) if f[0] in ('male', 'female') else rare(A, o['coat'])
    json.dump(D, open(f[-1], 'w'), indent=1); print(f[-1], D['species'], D['record']['size']['SL_mm'], 'mm'); return 0


if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
