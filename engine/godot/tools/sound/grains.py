"""Grain cutter 1.0.0 (29 Dec 2026): cuts the game's sounds out of real recordings, small pieces of one kind to a pack.
   python3 -I tools/sound/grains.py RAW OUT      RAW: the recordings, OUT: assets/sound (packs and grains.json)
What is cut from where is tools/sound/cuts.json. Nothing is made up and nothing is shifted in pitch: a piece is cut, cleaned of rumble and hiss, faded at its
ends and set to one loudness (REF, the loudest 100 ms), so a level in a recipe means the same for every piece. Real loudness lives in the recipes."""
import sys, os, json, glob, subprocess, numpy as np
from scipy import signal as S
SR = 32000; REF = -20.0
HERE = os.path.dirname(os.path.abspath(__file__)); RAW, OUT = sys.argv[1], sys.argv[2]; CUT = json.load(open(HERE + '/cuts.json'))

def load(ref):
    name, _, span = ref.partition('@'); p = [q for q in glob.glob(glob.escape(os.path.join(RAW, name)) + '.*')]
    if not p: raise SystemExit('no recording: ' + ref)
    x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', p[0], '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True).stdout, np.float32).astype(np.float64)
    if span: a, b = map(float, span.split('-')); x = x[int(a * SR):int(b * SR)]
    return x - x.mean()
def clean(x, c):
    if 'hp' in c: x = S.sosfiltfilt(S.butter(1, c['hp'], 'high', fs=SR, output='sos'), x)      # (there and back: 12 dB an octave and no smear)
    if 'lp' in c: x = S.sosfiltfilt(S.butter(1, c['lp'], fs=SR, output='sos'), x)
    if 'lp2' in c: x = S.sosfiltfilt(S.butter(2, c['lp2'], fs=SR, output='sos'), x)
    return x
_k = None
def weigh(x):      # ITU-R BS.1770's ear
    f0, G, Q = 1681.974450955533, 3.999843853973347, 0.7071752369554196; K = np.tan(np.pi * f0 / SR); Vh = 10 ** (G / 20); Vb = Vh ** 0.4996667741545416; a0 = 1 + K / Q + K * K
    x = S.lfilter([(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0], [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0], x)
    f0, Q = 38.13547087602444, 0.5003270373238773; K = np.tan(np.pi * f0 / SR); a0 = 1 + K / Q + K * K
    return S.lfilter([1, -2, 1], [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0], x)
def loud(x, win=0.1):      # the loudest window; a shorter piece counts as if it filled one (that is how short things sound: quieter)
    p = np.concatenate([[0], np.cumsum(weigh(np.pad(x, (0, int(0.05 * SR)))) ** 2)]); n = int(win * SR)
    return -0.691 + 10 * np.log10(((p[n:] - p[:-n]).max() if len(p) > n else p[-1]) / n + 1e-12)
def fade(x, i, o):
    n = len(x); a = min(int(i * SR), n // 2) if i >= 0 else int(-i * n); b = min(int(o * SR), n - a) if o >= 0 else int(-o * n); y = x.copy()
    if a > 0: y[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    if b > 0: y[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return y
def env(x, ms): n = int(ms * SR / 1000); w = np.hanning(n * 2 + 1); return np.sqrt(S.fftconvolve(x * x, w / w.sum(), 'same').clip(1e-16))
def calm(x, over):      # single snaps far over the rest are brought down: a snap a hand from the hydrophone is no sound of a reef heard from a swimmer's place, and it tires the ear
    e = env(x, 1.5); lim = np.median(env(x, 40)) * 10 ** (over / 20); return x * np.minimum(1, lim / e)
def even(x, db):      # the slow swings of the level (a boat far away, a hand on the cable) held inside db
    e = env(x, 700)[::320]; e = np.repeat(e, 320)[:len(x)]; e = np.pad(e, (0, len(x) - len(e)), 'edge'); m = np.median(e); g = np.clip(e / m, 10 ** (-db / 20), 10 ** (db / 20)) / (e / m); return x * S.sosfiltfilt(S.butter(1, 1.0, fs=SR, output='sos'), g)
def hush(x, db):      # the recording's own steady noise, learnt from its quietest moments, is taken down by at most db (never out: what is left hides the seam)
    F, T, Z = S.stft(x, SR, nperseg=1024, noverlap=768); P = abs(Z) ** 2; q = P.sum(0); N = P[:, q <= np.percentile(q, 12)].mean(1, keepdims=True); G = np.sqrt(np.clip(1 - 1.6 * N / (P + 1e-20), 10 ** (-db / 10), 1))
    G = S.fftconvolve(np.pad(G, ((2, 2), (2, 2)), 'edge'), np.outer(np.hanning(5)[1:4] / 2, np.hanning(7)[1:6] / 3), 'same')[2:-2, 2:-2]; y = S.istft(Z * G.clip(0, 1), SR, nperseg=1024, noverlap=768)[1]; return np.pad(y, (0, max(0, len(x) - len(y))))[:len(x)]
def pieces(x, lo, hi, most):      # where the sound itself comes and goes: from one lull to the next
    e = 20 * np.log10(env(x, 12 if hi < 0.3 else 30)); h = int(0.005 * SR); e = e[::h]; top = np.percentile(e, 98); out = []; pk = S.find_peaks(e, distance=max(1, int(lo * 0.6 / 0.005)), prominence=2.0)[0]
    for k in pk[np.argsort(-e[pk])]:
        if e[k] < top - 22: continue
        a = k; b = k
        while a > 0 and (k - a) * 0.005 < hi * 0.45 and (e[a - 1] < e[a] + 0.4 or (k - a) * 0.005 < lo * 0.25): a -= 1
        while b < len(e) - 1 and (b - k) * 0.005 < hi * 0.6 and (e[b + 1] < e[b] + 0.4 or (b - k) * 0.005 < lo * 0.6): b += 1
        if (b - a) * 0.005 < lo or any(a < q[1] and b > q[0] for q in out): continue
        out.append((a, b))
        if len(out) >= most: break
    return [x[a * h:b * h] for a, b in sorted(out)]
def rings(x, lo=180, hi=3200):      # single bubbles: a short ring at one pitch (what is far below and above that pitch is not the bubble's)
    F, T, Z = S.stft(x, SR, nperseg=768, noverlap=768 - 64); P = abs(Z) ** 2; b = (F >= lo) & (F <= hi); P, F = P[b], F[b]; E = P.sum(0); med = np.median(E); out = []; last = -99
    d = np.log10(E[4:] + 1e-15) - np.log10(E[:-4] + 1e-15)
    for i in range(8, len(E) - 60):
        if d[i - 4] < 0.45 or E[i] < 5 * med or i - last < 24: continue
        j = i + int(E[i:i + 10].argmax()); s = P[:, j:j + 8].sum(1); k = int(s.argmax()); tone = s[max(0, k - 2):k + 3].sum() / s.sum(); last = j
        if tone < 0.6: continue
        n = 1
        while n < 70 and j + n < len(E) and E[j + n] > 0.03 * E[j] and E[j + n] < 1.6 * E[j]: n += 1      # until it has died away, or the next one begins
        if n < 8: continue
        c = int((T[j] - 0.010) * SR); y = x[max(c, 0):c + int((0.014 + n * 64 / SR) * SR)]; fk = np.arange(int(F[k] * 0.8), int(F[k] * 1.25)); w = np.exp(-2j * np.pi * fk[:, None] * np.arange(min(len(y), 1200)) / SR)
        out.append((float(fk[abs(w @ y[:1200]).argmax()]), float(tone), 10 * np.log10(E[j] / med), y))
    return out

os.makedirs(OUT, exist_ok=True); BANK = {'version': 1, 'rate': SR, 'ref_db': REF, 'grains': {}, 'beds': {}}
def pack(fam, G):
    import soundfile as sf
    at = 0; rows = []; gap = np.zeros(64)
    for y, more in G:
        g = 10 ** ((REF - loud(y)) / 20); pk = abs(y).max() * g; g *= min(1, 0.97 / pk); w = weigh(y); f, P = S.welch(y, SR, nperseg=min(1024, len(y)))
        rows.append({'at': at, 'n': len(y), 'bright': int((P * f).sum() / P.sum()), **({'short': round(float(20 * np.log10(0.97 / pk)), 1)} if pk > 0.97 else {}), **more}); more['_y'] = y * g; at += len(y) + 64
    sf.write(f'{OUT}/{fam}.wav', np.concatenate([np.concatenate([m['_y'], gap]) for _, m in G]), SR, 'PCM_16')
    for r in rows: r.pop('_y', None)
    BANK['grains'][fam] = rows; print(f"{fam:10s} {len(rows):4d} pieces {at / SR:6.1f} s  {min(r['n'] for r in rows) / SR:.2f} to {max(r['n'] for r in rows) / SR:.2f} s, bright {min(r['bright'] for r in rows)} to {max(r['bright'] for r in rows)} Hz")
for fam, c in CUT['grains'].items():
    G = []
    for ref in c['from']:
        x = clean(hush(load(ref), c['hush']) if 'hush' in c else load(ref), c)
        if 'slice' in c: lo, hi = c['slice']; P = pieces(x, lo, hi, c.get('each', 60)); i, o = -0.12, -0.45      # (less than 0: a share of the piece's own length: water that is stirred comes and dies away, it does not switch on)
        elif 'snaps' in c:      # a shrimp's snap: a click far over the sea about it, with nothing near it
            e = np.sqrt(S.sosfiltfilt(S.butter(1, 400, fs=SR, output='sos'), x ** 2).clip(0) + 1e-16); q, h = S.find_peaks(e, height=10 ** (c['snaps'] / 20) * np.median(e), distance=int(0.045 * SR)); w = h['peak_heights']
            P = [x[k - int(0.002 * SR):k + int(0.034 * SR)] for k in sorted(q[np.argsort(-w)[:c['each']]]) if 100 < k < len(x) - 0.05 * SR]; i, o = 0.0008, -0.85
        elif 'peaks' in c:
            e = env(x, 3); q = S.find_peaks(e, height=e.max() * 0.25, distance=int(c['peaks'] * SR))[0]; P = [x[max(0, k - int(0.012 * SR)):k + int(c['peaks'] * SR)] for k in q]; i, o = c['in'], c['out']
        else: P = [x]; i, o = c['in'], c['out']
        if 'crop' in c: P = [y[max(0, int(env(y, 60)[:int(len(y) * c['crop'])].argmax()) - int(0.05 * SR)):] for y in P]      # it begins where it is at its strongest
        if 'dies' in c: P = [y * np.exp(-np.arange(len(y)) / SR / c['dies'] / max(1, len(y) / SR / 3)) for y in P]      # a blow and what is left of it: a wave that broke goes on, a plunge is over
        G += [(fade(y, i, o), {'src': ref, 'raw': round(loud(y), 1)}) for y in P if len(y) > 0.03 * SR]
    m = c.get('most', 60)
    if len(G) > m: G = [G[k] for k in np.unique(np.linspace(0, len(G) - 1, m).astype(int))]
    pack(fam, G)
c = CUT['bubbles']; B = []
for ref in c['from']:
    for hz, tone, over, y in rings(clean(load(ref), c)): y = S.sosfiltfilt(S.butter(1, [0.6 * hz, min(3.5 * hz, 12000)], 'band', fs=SR, output='sos'), np.pad(y, 64))[64:-64]; B.append((fade(y, 0.004, -0.4), {'src': ref, 'hz': round(hz), 'tone': round(tone, 2), 'raw': round(over, 1)}))
B.sort(key=lambda q: q[1]['hz']); keep = []
for lo, hi in zip(np.geomspace(180, 3200, 16)[:-1], np.geomspace(180, 3200, 16)[1:]):      # (as even over the sizes as the recordings give)
    q = sorted([b for b in B if lo <= b[1]['hz'] < hi], key=lambda b: -b[1]['raw'] * b[1]['tone']); keep += q[:c['most'] // 15]
keep.sort(key=lambda q: q[1]['hz']); pack('bubble', keep); print('bubble pitches', [b[1]['hz'] for b in keep][::6], 'of', len(B), 'found')
for bed, c in CUT['beds'].items():
    rows = []
    for k, ref in enumerate(c['from']):
        x = load(ref); x = clean(x, c); x = calm(x, c['calm']) if 'calm' in c else x; x = even(x, c['even']) if c['even'] else x
        x = fade(x, 0.05, 0.05); x *= 10 ** ((c['lufs'] - (-0.691 + 10 * np.log10((weigh(x) ** 2).mean()))) / 20); pk = abs(x).max(); x = np.clip(x, -0.97, 0.97) if pk > 0.97 else x
        f = f'{bed}_{k}.ogg'; p = subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-fflags', '+bitexact', '-map_metadata', '-1', f'{OUT}/{f}'], input=x.astype(np.float32).tobytes()); assert p.returncode == 0
        rows.append({'file': f, 's': round(len(x) / SR, 2), 'src': ref, 'peak': round(float(20 * np.log10(pk)), 1)})
    BANK['beds'][bed] = rows; print(f"{bed:14s} {len(rows)} stretches {sum(r['s'] for r in rows):6.1f} s, peaks {[r['peak'] for r in rows]}")
json.dump(BANK, open(OUT + '/grains.json', 'w'), indent=0); print(round(sum(os.path.getsize(q) for q in glob.glob(OUT + '/*')) / 1e6, 1), 'MB')
