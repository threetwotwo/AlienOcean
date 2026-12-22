#!/usr/bin/env python3
"""Measures sandboxes/grey_lives/PASS.md from the runs of tests/run_grey_lives.sh.
Usage: lives_check.py DIR   (files none_*.txt calm_*.txt off_*.txt rush_*.txt ask_*.txt hz60_*.txt hz120_*.txt senses.txt cost.txt)"""
import glob, json, math, os, sys

D = sys.argv[1]


def runs(tag):
    out = []
    for f in sorted(glob.glob(os.path.join(D, tag + "_*.txt"))):
        for line in open(f):
            if line.startswith("RES "):
                out += json.loads(line[4:])
    return out


def count(rs, who, verb, whom=None):
    return sum(1 for r in rs for e in r["events"] if e[1] == who and e[2] == verb and (whom is None or e[3] == whom))


# an act between two: how it shows in the chronicle
ACTS = {"asks the moray": ("grouper", "asks", "moray"), "hunts with it": ("grouper", "leads", "moray"), "joins it": ("grouper", "joins", "moray"),
        "asks her": ("grouper", "asks", "her"), "is cleaned": ("grouper", "is cleaned by", "cleaner"), "chases": ("grouper", "stalks", None),
        "eel searches": ("moray", "searches", None), "is bitten": ("grouper", "is bitten by", "cleaner"), "helped by her": ("grouper", "is helped by", "her")}


def kinds(r):
    return {k for k, (a, v, w) in ACTS.items() if any(e[1] == a and e[2] == v and (w is None or e[3] == w) for e in r["events"])}


DULL = {"rest", "roam", "home", "back", "hide"}


def gaps(r):  # longest time (s) with neither animal in an act, and its share of the run
    n = best = tot = 0
    for s in r["path"]:
        n = n + 1 if s[1] in DULL and s[2] in DULL else 0
        tot += n > 0
        best = max(best, n)
    return best, tot / max(1, len(r["path"]))


def same(k1, n1, k2, n2):  # two shares, difference in standard errors
    if min(n1, n2) == 0:
        return 0.0
    p = (k1 + k2) / (n1 + n2)
    se = math.sqrt(max(p * (1 - p), 1e-9) * (1 / n1 + 1 / n2))
    return abs(k1 / n1 - k2 / n2) / se


none, calm, off, rush, h60, h120, ask = (runs(x) for x in ("none", "calm", "off", "rush", "hz60", "hz120", "ask"))
every = none + calm + off + h60 + h120
PAIR = ("grouper", "moray")
rows = []


def row(i, ok, text):
    rows.append(ok)
    print(f"{'PASS' if ok else 'FAIL'} {i}: {text}")


yes, no = count(ask, "moray", "comes out for"), count(ask, "moray", "stays in")      # one run a seed: runs that share a seed share answers
row("L1", 0.45 <= yes / max(1, yes + no) <= 0.70, f"comes out for {yes} of {yes + no} ({100 * yes / max(1, yes + no):.0f} %)")
k = [len(kinds(r)) for r in none]
row("L2", min(k) >= 2, f"kinds of act with nobody there, each run: {k}")
k = [len(kinds(r)) for r in calm]; g = [gaps(r)[0] for r in calm]
row("L3", min(k) >= 3 and max(g) <= 60, f"kinds of act: {k}; longest time without one (s): {g}")
fled = all(count([r], a, "flees", "her") >= 1 for r in rush for a in ("grouper", "moray")); acts = [len(kinds(r)) for r in rush]
row("L4", fled and max(acts) == 0 and min(r["trust"] for r in calm) > 0.9, f"both flee in every rushed run: {fled}, acts {acts}; trust of the calm one {[round(r['trust'], 1) for r in calm]}")
seq = [tuple((e[1], e[2], e[4]) for e in r["events"]) for r in none + calm + h60]      # one run a seed and visitor: "off" repeats the seeds of "calm" and hz120 those of hz60, on purpose
row("L5", len(set(seq)) == len(seq), f"{len(set(seq))} different orders in {len(seq)} runs")
out_ = found = lost = 0
for r in every:
    trail = False
    for e in r["events"]:
        if e[1] != "moray":
            continue
        if e[2] == "leaves its hole after":
            trail = True; out_ += 1
        elif trail and e[2] == "searches":
            trail = False; found += 1
        elif trail and e[2] in ("loses", "flees"):
            trail = False; lost += 1
row("L6", out_ > 0 and found / max(1, found + lost) >= 0.6 and lost > 0, f"{out_} trails: {found} led to a coral, {lost} were lost")
s = [json.loads(x[7:]) for x in open(os.path.join(D, "senses.txt")) if x.startswith("SENSES ")][0]
row("L7", s["seen"] and not s["hidden"] and not s["behind_still"] and s["behind_rush"] and not s["far"], json.dumps(s))
A = [(count(q, "moray", "comes out for"), count(q, "moray", "comes out for") + count(q, "moray", "stays in")) for q in (off, calm)]
B = [(count(q, "grouper", "eats"), count(q, "grouper", "eats") + count(q, "grouper", "misses")) for q in (off, calm)]
z1, z2 = same(*A[0], *A[1]), same(*B[0], *B[1]); q0, q1 = (sum(gaps(r)[1] for r in q) / len(q) for q in (off, calm))
row("L8", z1 < 2 and z2 < 2 and q1 < q0, f"answered {A[0]} off, {A[1]} on; strikes landed {B[0]} off, {B[1]} on (differences {z1:.1f} and {z2:.1f} standard errors); time with nothing going on {100 * q0:.0f} % off, {100 * q1:.0f} % on")
w = {k: max(r["worst"][k] for r in every) for k in ("ground", "solid", "acc")}
row("L9", w["ground"] <= 0 and w["solid"] <= 0 and w["acc"] < 45, f"in the ground {w['ground']:.2f} m, in a coral {w['solid']:.2f} m past the allowance, largest jump in speed {w['acc']:.0f} m/s2")
ks = [set().union(*[kinds(r) for r in q]) for q in (none, h60, h120)]
row("L10", len(ks[0] - ks[1]) <= 1 and len(ks[0] - ks[2]) <= 1, f"kinds of act at 30 / 60 / 120 a second: {[len(x) for x in ks]}")
c = [json.loads(x[4:]) for x in open(os.path.join(D, "cost.txt")) if x.startswith("RES ")][0][0]["ms"]
row("L11", c < 0.5, f"{c:.2f} ms a step")
# ---- the ray's table ----
import statistics as S
tb = runs("table"); tr = runs("trush"); st = runs("stir")
med = lambda q: S.median(q) if q else -1.0
digs = [count([r], "ray", "digs") for r in tb]; row("T1", min(digs) >= 4, f"digs in 5 minutes, each run: {digs}")
b = [x for r in tb + none for x in r["table"]["bouts"] if x > 0]; n = [max(len(x[3]) for x in r["table"]["rows"]) for r in tb]
row("T2", 40 <= med(b) <= 84 and min(n) >= 4, f"a small one stays {med(b):.0f} s (median of {len(b)}); most at once: {n}")
wait = [next((e[0] for e in r["events"] if e[1] == "wrasse" and e[3] == "ray" and e[0] >= d[0]), 999) - d[0] for r in tb for d in [next(e for e in r["events"] if e[1] == "ray" and e[2] == "digs")]]
row("T3", all(1.5 <= w <= 30 for w in wait), f"first small one after the first dig (s): {[round(w) for w in wait]}")
big = [count([r], "trevally", "takes over at") for r in tb]; near = [d for r in tb for x in r["table"]["rows"] if x[2] != "table" and len(x[3]) > 2 for d in x[3]]; far = [d for r in tb for x in r["table"]["rows"] if x[2] == "table" and len(x[3]) > 2 for d in x[3]]
row("T4", sum(k > 0 for k in big) >= 6 and med(far) > med(near) + 0.6, f"the trevally takes over {big} times; small ones {med(near):.1f} m from the ray without it, {med(far):.1f} m with it")
back = sum(any(x[2] != "table" and len(x[3]) > 2 and x[0] > t for x in r["table"]["rows"]) for r in tb for t in [next((e[0] for e in r["events"] if e[1] == "trevally" and e[2] == "leaves"), 1e9)])
row("T5", back >= 5, f"after it has left, three or more small ones are close again in {back} of {len(tb)} runs")
row("T6", all(count([r], "ray", "flees") for r in tr) and max(len(x[3]) for r in tr for x in r["table"]["rows"] if x[0] > 25) == 0 and sum(count([r], "wrasse", "comes to", "her") for r in tr) == 0, "in a rush the ray flees, nobody is at the table, and nobody comes to her")
hop = [math.dist(p[:2], q[:2]) for r in tb for p, q in zip(r["table"]["pits"], r["table"]["pits"][1:])]; row("T7", min(len(r["table"]["pits"]) for r in tb) >= 4 and max(hop) < 10, f"pits left: {[len(r['table']['pits']) for r in tb]}, from one to the next {med(hop):.1f} m, at most {max(hop):.1f}")
row("T8", sum(count([r], "wrasse", "comes to", "her") > 0 for r in st) >= 3, f"she stirs the sand: small ones come to look in {sum(count([r], 'wrasse', 'comes to', 'her') > 0 for r in st)} of {len(st)} runs")
row("T9", all(r["worst"]["low_ray"] <= 0 and r["worst"]["low_small"] <= 0 and r["worst"]["low_trevally"] <= 0 and r["worst"]["acc_ray"] < 8 and r["worst"]["acc_trevally"] < 12 for r in tb), f"none in the ground; largest jump in speed: ray {max(r['worst']['acc_ray'] for r in tb):.1f}, trevally {max(r['worst']['acc_trevally'] for r in tb):.1f} m/s2")
print(f"{sum(rows)} of {len(rows)}")
sys.exit(0 if all(rows) else 1)
