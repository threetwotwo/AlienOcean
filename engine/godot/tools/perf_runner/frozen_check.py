#!/usr/bin/env python3
"""Frozen-frame check 0.1.0 (Mac test thread, 28 Nov 2026) for perf_runner results.json.

A Metal GPU that stops drawing mid-run leaves frames at one short fixed time (~6.9-7.4 ms: the CPU loop alone), often with
no "timeout waiting for fence" line in the log (4bab603's full run: keyframe_yaw_90 median 7.20 ms over 435 frames while the
real stations read 34-40 ms). The same rule as the test level bench (_bench_invalid): a station or toggle side whose median
frame is under FROZEN_MS and under half the run's median is not a real cost.
Usage: frozen_check.py <results.json> [...]   prints one INVALID line per frozen item; exit 1 if any, 0 if none.
Planted fault: frozen_check.py --self-test (must catch the 4bab603 shape and pass a clean shape).
"""
import json, statistics, sys

FROZEN_MS = 9.0   # full-screen frames on the M1 Pro are never this short with the lagoon on (all effects off: ~14 ms)


def check(d):
    meds = {}
    for s in d.get("stations", []):
        f = s.get("frame_ms") or []
        if f:
            meds[s.get("station", {}).get("name", "?") if isinstance(s.get("station"), dict) else str(s.get("station"))] = statistics.median(f)
    sides = {}
    for t in d.get("toggles", []):
        for k in ("base_mean_ms", "flipped_mean_ms"):
            if k in t:
                sides["%s %s %s" % (t.get("station", "?"), t.get("toggle", "?"), k[:-8])] = float(t[k])
    allv = list(meds.values()) + list(sides.values())
    if not allv:
        return ["no frames in results"]
    run_med = statistics.median(allv)
    bad = []
    for name, v in list(meds.items()) + list(sides.items()):
        if v < FROZEN_MS and v < 0.5 * run_med:
            bad.append("frozen GPU frames: %s at %.2f ms against the run median %.2f ms" % (name, v, run_med))
    return bad


def self_test():
    froze = {"stations": [{"station": {"name": n}, "frame_ms": [m] * 50} for n, m in
                          (("start", 38.9), ("keyframe_view", 33.9), ("keyframe_yaw_90", 7.2), ("keyframe_yaw_180", 39.4))]}
    clean = {"stations": [{"station": {"name": n}, "frame_ms": [m] * 50} for n, m in
                          (("start", 38.9), ("keyframe_view", 33.9), ("lagoon_off", 15.1), ("keyframe_yaw_180", 39.4))]}
    ok = len(check(froze)) == 1 and not check(clean)
    print("FROZEN CHECK self-test: %s" % ("planted fault caught, clean run passes" if ok else "FAILED"))
    return 0 if ok else 1


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        sys.exit(self_test())
    rc = 0
    for p in sys.argv[1:]:
        for line in check(json.load(open(p))):
            print("INVALID %s: %s" % (p, line)); rc = 1
    sys.exit(rc)
