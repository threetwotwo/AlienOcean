#!/usr/bin/env python3
"""tools/sound/mix_check.py finds the fault that is put in, and lets a calm mix pass. python3 tests/test_mix_check.py"""
import os, sys
import numpy as np
from scipy.signal import butter, sosfilt
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools", "sound"))
import mix_check as M

SR = M.SR; rng = np.random.default_rng(3); T = 24


def low(n, hz):      # (two thirds the same left and right)
    a = rng.standard_normal((n, 3)); return sosfilt(butter(2, hz, "low", fs=SR, output="sos"), np.stack([a[:, 0] + 0.45 * a[:, 1], a[:, 0] + 0.45 * a[:, 2]], 1), axis=0)


def calm():      # a soft sea that breathes, nothing twice
    n = T * SR; t = np.arange(n) / SR; x = (low(n, 50) + 0.06 * low(n, 500)) * (10 ** ((-3 + 5 * np.sin(2 * np.pi * t / 7)) / 20))[:, None]
    return x * 10 ** ((-22 - M.measure(x)["loudness_lufs"]) / 20)


def fails(x, quiet_ok=False): return {r[0] for r in M.judge(M.measure(x), "phone", quiet_ok) if not r[3]}


base = calm(); bad = []


def check(name, got, want):
    ok = want <= got if want else not got
    print("MIXTEST", "ok  " if ok else "FAIL", name, sorted(got)); bad.append(not ok)


check("a calm mix passes", fails(base), set())
s = np.sin(2 * np.pi * 997 * np.arange(10 * SR) / SR) * 10 ** (-23 / 20)
got = M.measure(np.stack([s, s], 1))["loudness_lufs"]; print("MIXTEST", "ok  " if abs(got + 23) < 0.15 else "FAIL", "EBU's tone of -23 dBFS reads %.2f LUFS" % got); bad.append(abs(got + 23) >= 0.15)
x = base.copy(); x[14 * SR:14 * SR + SR // 2] *= 9.0; check("a bang", fails(x), {"MX3"})
check("too quiet", fails(base * 0.3), {"MX1"})
x = base.copy(); x[5000] = 1.4; check("a peak over the top", fails(x), {"MX2"})
x = base + sosfilt(butter(4, [2500, 4500], "band", fs=SR, output="sos"), rng.standard_normal(base.shape), axis=0) * 0.25; check("a sharp band", fails(x), {"MX5"})
x = base + sosfilt(butter(4, 9000, "high", fs=SR, output="sos"), rng.standard_normal(base.shape), axis=0) * 0.1; check("hiss", fails(x), {"MX6"})
x = base.copy(); x[10 * SR:12 * SR] = 0; check("dead air", fails(x), {"MX7"}); check("a silence on purpose", fails(x, True) & {"MX7"}, set())
n = T * SR; x = low(n, 500); x *= 10 ** ((-18 - M.measure(x)["loudness_lufs"]) / 20); check("a flat wall of sound", fails(x), {"MX8", "MX11"})
x = base.copy(); x[15 * SR:17 * SR] = base[4 * SR:6 * SR] * 0.8; check("the same thing twice", fails(x), {"MX9"})
x = np.repeat(base.mean(1, keepdims=True), 2, 1); check("one speaker's worth", fails(x), {"MX10"})
x = base.copy(); q = low(6 * SR, 500); x[9 * SR:15 * SR] = q * (np.sqrt((base ** 2).mean() / (q ** 2).mean()) * 1.6); check("six seconds that stand still", fails(x), {"MX12"})
x = base + low(T * SR, 700) * np.sqrt((base ** 2).mean()) * 0.9; check("no room for music", fails(x), {"MX13"})
x = base.copy(); q = sosfilt(butter(2, [2500, 6000], "band", fs=SR, output="sos"), rng.standard_normal((240, 2)), axis=0) * np.exp(-np.arange(240) / 40)[:, None]
for k in rng.integers(0, len(x) - 300, 5 * T): x[k:k + 240] += q / np.abs(q).max() * 0.12
check("a crackling sea", fails(x), {"MX14"})
sys.exit(1 if any(bad) else 0)
