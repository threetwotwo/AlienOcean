"""Heard check 1.0.0 (29 Dec 2026): is each thing that sounds really heard through all the rest? For every kind of sound the mix is made twice, that kind alone and all but it
(tools/sound/play_track.gd ONLY= and WITHOUT=). In the ear's own bands (24 of them), a moment counts as heard when the sound alone is stronger than all the rest together in two bands or
more: by 2 dB for a twelfth of a second, or, being short, by 5 dB for a twenty-fifth or 8 dB for a fiftieth (the ear adds up what comes within a fifth of a second: half as long needs 3 dB more).
   python3 -I tools/sound/heard_check.py EVENTS.json name=alone.wav,rest.wav ...        name: the cues told apart by +, e.g. "gulp" or "stroke+kick"; "breath in<1.5": only while she goes slower than 1.5 m/s;
   "gulp~1.2": what comes within 1.2 s of the last counts as one (the gulps of one breath, the fish of one school), and is heard when one of them is """
import sys, json, numpy as np
from scipy.signal import stft
import soundfile as sf
NEED = ((2.0, 0.08), (5.0, 0.04), (8.0, 0.02)); EDGE = [100, 200, 300, 400, 510, 630, 770, 920, 1080, 1270, 1480, 1720, 2000, 2320, 2700, 3150, 3700, 4400, 5300, 6400, 7700, 9500, 12000]
def bands(f):
    x, sr = sf.read(f, always_2d=True); F, T, Z = stft(x.mean(1), sr, nperseg=1200, noverlap=1200 - 480); P = abs(Z) ** 2      # a hundredth of a second a step
    return np.array([P[(F >= a) & (F < b)].sum(0) for a, b in zip([40] + EDGE[:-1], EDGE)]) + 1e-13
def heard(alone, rest, when, reach=0.9):
    A, R = bands(alone), bands(rest); n = min(A.shape[1], R.shape[1]); D = 10 * np.log10(A[:, :n] / R[:, :n]); loud = 10 * np.log10(A[:, :n]) > -78; oks = [(((D > over) & loud).sum(0) >= 2, dur) for over, dur in NEED]; out = []
    for t in when:
        a = int(max(t - 0.02, 0) * 100); full = 0.0
        for ok, dur in oks:
            w = ok[a:a + int(reach * 100)]; run = best = 0
            for v in w: run = run + 1 if v else 0; best = max(best, run)
            full = max(full, best / 100 / dur)
        out.append((full, float(D[:, a:a + int(reach * 100)].max()) if len(w) else -99))
    return out
if __name__ == '__main__':
    E = json.load(open(sys.argv[1])); bad = 0
    for q in sys.argv[2:]:
        name, _, f = q.partition('='); a, r = f.split(','); name, _, slow = name.partition('<'); name, _, near = name.partition('~'); cues = name.split('+'); when = [t for t, c, v, *_ in E if c in cues and v < float(slow or 99)]; near = float(near or 0)
        if not when: print(f'  HC -- {name}: never said'); continue
        h = heard(a, r, when); one = np.cumsum([1] + [int(b - a > near or near == 0) for a, b in zip(when, when[1:])]); hit = np.array([b >= 1 for b, _ in h]); share = np.mean([hit[one == k].any() for k in set(one)]); ok = share >= 0.8; bad += not ok
        print(f"  HC {'ok  ' if ok else 'FAIL'} {name:22s} {len(set(one)):4d} times, plainly heard {100 * share:3.0f} % (80 the least), over the rest by {np.median([d for _, d in h]):.0f} dB at best")
    sys.exit(1 if bad else 0)
