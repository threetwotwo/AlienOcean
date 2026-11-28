#!/usr/bin/env python3
"""Silent GPU freeze check for a perf runner results.json (28 Nov 2026, Mac run of 4bab603: keyframe_yaw_90 read a flat 6.9 ms,
yaw_270 9.6 ms with a 375 ms worst frame, and no "timeout waiting for fence" line was logged).

A run is INVALID when any of these holds (exit 1, one line per reason):
  F1 a station's worst frame is over --worst-max ms (default 250): the GPU stalled mid-measure.
  F2 a station sits at the CPU-loop floor: p50 in 6.5-7.6 ms with p95 - p50 under 0.15 ms (Metal stopped drawing; frames are
     the CPU loop alone), while the median station of the run is over twice as long.
  F3 two or more stations within 0.12 ms of the shortest station's p50 while the median station is over twice as long
     (the same rule as the test level bench's frozen-rows check, _bench_invalid).
Usage: check_frozen.py results.json [--worst-max 250]
"""
import json, statistics, sys

def main():
    args = sys.argv[1:]
    wmax = 250.0
    if "--worst-max" in args:
        i = args.index("--worst-max"); wmax = float(args[i + 1]); del args[i:i + 2]
    r = json.load(open(args[0]))
    st = r.get("stations", [])
    bad = []
    if not st:
        print("INVALID no stations measured"); sys.exit(1)
    p50s = [float(s.get("p50_ms", s.get("mean_ms", 0))) for s in st]
    med = statistics.median(p50s); lo = min(p50s)
    for s, p in zip(st, p50s):
        if float(s.get("worst_ms", 0)) > wmax:
            bad.append("F1 %s worst frame %.0f ms (GPU stall)" % (s["name"], s["worst_ms"]))
        if 6.5 <= p <= 7.6 and float(s.get("p95_ms", p)) - p < 0.15 and med > 2 * p:
            bad.append("F2 %s flat %.2f ms at the CPU-loop floor (frozen GPU) against a run median of %.1f ms" % (s["name"], p, med))
    stuck = [s["name"] for s, p in zip(st, p50s) if p <= lo + 0.12]
    if len(st) > 3 and len(stuck) >= 2 and med > 2 * lo:
        bad.append("F3 frozen rows: %s at %.2f ms against a median of %.1f ms" % (", ".join(stuck), lo, med))
    for b in bad: print("INVALID " + b)
    sys.exit(1 if bad else 0)

if __name__ == "__main__":
    main()
