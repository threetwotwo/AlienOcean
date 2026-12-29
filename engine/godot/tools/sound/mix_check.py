#!/usr/bin/env python3
"""mix_check.py 0.3.0 (sound thread, 29 Dec 2026): is a mix calm on the ears? Measures a film or a recording of the game and says pass or fail.

Gary, 29 Dec: "10/10 sound mixing with checks that maintain atmosphere without ear fatigue/ big jumps in decibel".

  python3 -I tools/sound/mix_check.py FILE [--target phone|home] [--music] [--quiet-ok] [--json OUT]        --music: there is music in it already

MX1 loudness      whole piece no more than 2 LU over the target, 4 under (a calm scene may be softer than a story): with music home -24, phone -18 LUFS (Sony's figures as given by Audiokinetic; phone is the handheld one); the sea without
                  music 4 LU under that: the music needs that room (Gary, 29 Dec: "make room for music")
MX2 true peak     never over -1 dBTP (the same source)
MX3 big jumps     the loudness of 0.4 s never rises more than 12 LU over the calm just before it (middle of the 3 s before), a hard splash included       (our number)
MX4 loud share    no more than a tenth of the time is over 8 LU louder than the whole piece                                                          (our number)
MX5 sharp band    2 to 5 kHz, where the ear is most sensitive, stays 6 dB or more under the rest of the sound, in any 3 s that can be heard            (our number)
MX6 hiss          what is over 8 kHz stays 12 dB or more under the rest, over the whole piece                                                          (our number)
MX7 atmosphere    it never drops dead: no more than 0.6 s in a row lies over 30 LU under the piece (a silence on purpose: --quiet-ok)                  (our number)
MX8 range         loudness range between 4 and 15 LU: under 4 is a wall (tiring), over 15 is lost on a phone (IESD: 10 to 15 on handhelds, 20 the most at home)
MX9 same again    no half second comes back as an exact copy within 60 s (the "copy paste" ear catch)                                                  (our number)
MX10 width       what differs left and right lies 3 to 11 dB under what is the same: under that a flat picture, over it a phone's one speaker loses it      (our number)
MX11 rest         at least a twelfth of the time lies 6 LU or more under the whole: the ear gets its rests (a scene that is soft all through is one)                                               (our number)
MX12 wall         nothing loud (1 LU over the whole) stands still, inside 5 LU, for more than 3 s: it tires and hides everything                              (our number)
MX13 room         what goes on all the time (there seven tenths of it, band by band from 120 Hz to 4 kHz) lies under where our own music has its body in that band: 5 dB or more from 250 Hz up, where the
                  tune is, 0 under that; the desk takes 5 more off once there is music (recipes.json, "music")                                                            (our number)
MX14 calm         in the usual 5 s no more than one small sharp tick a second over 1.5 kHz (a splash has its drops) (Gary, 29 Dec: "reduce /soften the crackling sound", "calm, inviting")                               (our number)
(MX10 to MX12 after a blind critic's notes, 29 Dec: a nearly mono picture, no silence, five seconds of jets as one wall.)
"Our number" = chosen by us, to be set right by Gary's ear. Loudness after ITU-R BS.1770 (K weighting, gates of -70 and -10). Exit 0 = all pass.
"""
import argparse, json, subprocess, sys
import numpy as np
from scipy.signal import lfilter, resample_poly, butter, sosfilt

SR = 48000
BAND = [120, 250, 500, 1000, 2000, 4000]; MUSIC = [-36.8, -28.8, -31.5, -35.4, -42.6]; ROOM = [0, 5, 5, 5, 5]      # dB of our Wonder, Curiosity and Home in these bands when they play at -20 LUFS (score_studio/hq/motifs, 29 Dec), their mean


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-vn", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def k_weight(x):      # BS.1770's two filters at 48 kHz
    y = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585], x, axis=0)
    return lfilter([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621], y, axis=0)


def blocks(k, win, hop):
    p = np.concatenate([[0.0], np.cumsum((k ** 2).sum(1))]); n = int(win * SR); h = int(hop * SR)
    i = np.arange(0, max(len(k) - n, 0) + 1, h)
    return i / SR, -0.691 + 10 * np.log10((p[np.minimum(i + n, len(k))] - p[i]) / n + 1e-12)


def gated(l, rel):
    a = l[l > -70.0]
    if len(a) == 0: return -70.0, a
    lin = 10 ** (a / 10); g = a[a > 10 * np.log10(lin.mean()) + rel]
    return 10 * np.log10((10 ** (g / 10)).mean()), g


def measure(x):
    k = k_weight(x); tm, mom = blocks(k, 0.4, 0.05); _, m100 = blocks(k, 0.4, 0.1); _, sho = blocks(k, 3.0, 0.1)
    whole, _ = gated(m100, -10.0); _, g = gated(sho, -20.0)
    lra = float(np.percentile(g, 95) - np.percentile(g, 10)) if len(g) > 1 else 0.0
    peak = 20 * np.log10(max(np.abs(resample_poly(x[:, c], 4, 1)).max() for c in (0, 1)) + 1e-12)
    # jumps: against the calm of the 3 s before, which ends as this 0.4 s begins; what cannot be heard anyway counts as 30 LU under the piece
    m = np.maximum(mom, whole - 30.0); jump, at = 0.0, 0.0
    for i in range(20, len(m)):
        d = m[i] - np.median(m[max(0, i - 60):i - 7])
        if d > jump: jump, at = float(d), float(tm[i])
    loud = float((mom > whole + 8.0).mean())
    mono = x.mean(1)

    def band(lo, hi):
        s = butter(4, [lo, hi], "band", fs=SR, output="sos") if hi else butter(4, lo, "high", fs=SR, output="sos")
        return sosfilt(s, mono) ** 2
    e = mono ** 2; sharp = band(2000, 5000); air = band(8000, None)
    n = 3 * SR; worst, where = -99.0, 0.0
    for i in range(0, max(len(e) - n, 0) + 1, SR // 2):
        a, b = e[i:i + n].mean(), sharp[i:i + n].mean()
        j = min(int(i / SR / 0.1), len(sho) - 1)
        if sho[j] < whole - 20.0: continue
        r = 10 * np.log10(b / max(a - b, 1e-14) + 1e-12)
        if r > worst: worst, where = float(r), i / SR
    hiss = 10 * np.log10(air.mean() / max(e.mean() - air.mean(), 1e-14) + 1e-12)
    side = low_cut((x[:, 0] - x[:, 1]) / 2); mid = low_cut(mono); width = float(10 * np.log10((side ** 2).mean() / max((mid ** 2).mean(), 1e-14) + 1e-9))
    rest = float((mom < whole - 6.0).mean()); wall = 0.0
    i = 0
    for j in range(len(mom)):      # the longest stretch that is loud and stays inside 5 LU
        if mom[j] < whole + 1.0: i = j + 1; continue
        while mom[i:j + 1].max() - mom[i:j + 1].min() > 5.0: i += 1
        wall = max(wall, (j - i) * 0.05 + 0.4)
    dead = best = 0
    for v in mom < whole - 30.0:
        dead = dead + 1 if v else 0; best = max(best, dead)
    return {"seconds": len(x) / SR, "loudness_lufs": whole, "true_peak_dbtp": float(peak), "jump_lu": jump, "jump_at_s": at, "loud_share": loud, "sharp_db": worst, "sharp_at_s": where,
            "hiss_db": float(hiss), "dead_s": best * 0.05 + (0.35 if best else 0.0), "range_lu": lra, "width_db": width, "rest_share": rest, "wall_s": wall, "usual_db": usual(mono), "ticks_s": ticks(mono, whole), "copies": copies(mono)}


def usual(mono):      # what each band holds at least seven tenths of the time, dB: that is what "goes on"
    y = np.lib.stride_tricks.sliding_window_view(mono, 8192)[::4096] * np.hanning(8192); P = np.abs(np.fft.rfft(y, axis=1)) ** 2 * 2 / (8192 * (np.hanning(8192) ** 2).sum()); f = np.fft.rfftfreq(8192, 1 / SR)
    return [float(10 * np.log10(np.percentile(P[:, (f >= a) & (f < b)].sum(1), 30) + 1e-14)) for a, b in zip(BAND, BAND[1:])]


def ticks(mono, whole):      # short rises (5 ms) of 9 dB and more over the 0.15 s about them, that stick out (their peak, in that band alone, no more than 18 dB under the whole piece)
    e = sosfilt(butter(4, [1500, 9000], "band", fs=SR, output="sos"), mono) ** 2; h = SR // 1000; e = e[:len(e) // h * h].reshape(-1, h).mean(1); s = np.convolve(e, np.ones(5) / 5, "same")
    from scipy.ndimage import median_filter
    d = 10 * np.log10((s + 1e-13) / (median_filter(s, 151) + 1e-13)); hot = (d > 9.0) & (10 * np.log10(s + 1e-13) > whole - 18.0); t = np.flatnonzero(np.diff(hot.astype(int)) == 1) / 1000
    return float(np.median([((t >= a) & (t < a + 5)).sum() / 5 for a in np.arange(0, max(len(mono) / SR - 5, 0) + 0.01, 1.0)]))


def low_cut(x): return sosfilt(butter(2, 120, "high", fs=SR, output="sos"), x)      # (what is very low has no side)


def copies(mono):
    """half seconds that come back sample for sample (at any gain) within a minute: their outline at 6 kHz is matched"""
    y = resample_poly(mono, 1, 8); r = SR // 8; n = r // 2; found = 0
    if len(y) < 3 * n: return 0
    p = np.concatenate([[0.0], np.cumsum(y ** 2)]); floor = 1e-4 * (y ** 2).mean() * n
    for i in range(0, len(y) - 2 * n, n):
        a = y[i:i + n]; ea = (a ** 2).sum()
        if ea < floor: continue
        b = y[i + n:min(len(y), i + 60 * r)]
        if len(b) < n: break
        size = 1 << int(np.ceil(np.log2(len(b) + n)))
        c = np.fft.irfft(np.fft.rfft(b, size) * np.conj(np.fft.rfft(a, size)), size)[:len(b) - n + 1]
        eb = p[i + n + n:i + n + n + len(c)] - p[i + n:i + n + len(c)]
        if np.abs(c / np.sqrt(ea * np.maximum(eb, floor))).max() > 0.97: found += 1
    return found


def judge(m, target, quiet_ok, music=False):
    goal = {"home": -24.0, "phone": -18.0}[target] - (0.0 if music else 4.0); lift = 0.0 if target == "phone" else -6.0; room = [b + lift - a for a, b in zip(m["usual_db"], MUSIC)]; worst = int(np.argmin(np.array(room) - ROOM))
    rows = [("MX1", "loudness", "%.1f LUFS (goal %.0f)" % (m["loudness_lufs"], goal), -4.0 <= m["loudness_lufs"] - goal <= 2.0),
            ("MX2", "true peak", "%.1f dBTP (-1 the most)" % m["true_peak_dbtp"], m["true_peak_dbtp"] <= -1.0),
            ("MX3", "biggest jump", "%.1f LU at %.1f s (12 the most)" % (m["jump_lu"], m["jump_at_s"]), m["jump_lu"] <= 12.0),
            ("MX4", "loud share", "%.0f %% (10 the most)" % (100 * m["loud_share"]), m["loud_share"] <= 0.10),
            ("MX5", "sharp band", "%.1f dB at %.1f s (-6 the most)" % (m["sharp_db"], m["sharp_at_s"]), m["sharp_db"] <= -6.0),
            ("MX6", "hiss", "%.1f dB (-12 the most)" % m["hiss_db"], m["hiss_db"] <= -12.0),
            ("MX7", "dead air", "%.1f s (0.6 the most)" % m["dead_s"], quiet_ok or m["dead_s"] <= 0.6),
            ("MX8", "range", "%.1f LU (4 to 15)" % m["range_lu"], 4.0 <= m["range_lu"] <= 15.0),
            ("MX9", "copies", "%d (none)" % m["copies"], m["copies"] == 0),
            ("MX10", "width", "%.1f dB (-11 to -3)" % m["width_db"], -11.0 <= m["width_db"] <= -3.0),
            ("MX11", "rest", "%.0f %% of the time (8 at least)" % (100 * m["rest_share"]), m["rest_share"] >= 0.08 or m["loudness_lufs"] < goal - 1.5),
            ("MX12", "wall", "%.1f s (3 the most)" % m["wall_s"], m["wall_s"] <= 3.0)]
    if not music: rows += [("MX13", "room", "%.0f dB at %d to %d Hz (%d at least)" % (room[worst], BAND[worst], BAND[worst + 1], ROOM[worst]), room[worst] >= ROOM[worst]), ("MX14", "calm", "%.1f ticks a second (1 the most)" % m["ticks_s"], m["ticks_s"] <= 1.0)]
    return rows


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("file", nargs="+"); a.add_argument("--target", default="phone", choices=["phone", "home"])
    a.add_argument("--quiet-ok", action="store_true"); a.add_argument("--music", action="store_true"); a.add_argument("--json"); o = a.parse_args(); bad = 0; out = {}
    for f in o.file:
        m = measure(load(f)); rows = judge(m, o.target, o.quiet_ok, o.music); out[f] = m; print("MIX", f, "%.1f s" % m["seconds"])
        for r in rows: print("  %-4s %-4s %-13s %s" % (r[0], "ok" if r[3] else "FAIL", r[1], r[2])); bad += not r[3]
    if o.json: json.dump(out, open(o.json, "w"), indent=1)
    sys.exit(1 if bad else 0)
