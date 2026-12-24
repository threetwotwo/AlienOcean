"""Heir checks (sandboxes/grey_heir/PASS.md, M1 to M7) over the runs of tests/run_grey_heir.sh: python3 tests/heir_check.py DIR"""
import glob, json, os, sys
R = {}
for f in glob.glob(sys.argv[1] + "/*.txt"):
    l = [x for x in open(f) if x.startswith("RES ")]
    if l: R[os.path.basename(f)[:-4]] = json.loads(l[0][4:])
    else: print("NO RESULT", f); R = None; sys.exit(1)
D = (1, 4, 12, 30, 75); S = (1, 2, 3, 4); bad = 0
def say(k, ok, text):
    global bad; bad += not ok; print(f"{'PASS' if ok else 'FAIL'} {k:3s} {text}")
def first(r, i, what): return next((e[0] for e in r["events"] if e[1] == i and e[2] == what and e[0] >= r["came"]), 1e9)
count = lambda r, what: sum(e[2] == what for e in r["events"])
mean = lambda v: sum(v) / len(v)
N = {d: [R[f"none_{d}_{s}"] for s in S] for d in D}; C = {d: [R[f"calm_{d}_{s}"] for s in S] for d in D}; O = [R[f"none_-1_{s}"] for s in S]
w = {d: [round(first(r, 0, "warn") - r["came"], 1) for r in C[d]] for d in D}; un = [count(r, "unsure") for r in C[1]]
say("M1", all(count(r, "warn") == 0 for r in C[1]) and min(un) >= 1 and all(8 >= b for b in w[75]) and all(a > b for a, b in zip(w[12], w[75])), f"day 1: {[count(r, 'warn') for r in C[1]]} warnings, half way and back {un} times; first warning after {w[12]} s on day 12, {w[30]} on day 30, {w[75]} on day 75")
o = [mean([r["out"][0] for r in N[d]]) for d in D]; mum, dad = mean([r["out"][0] for r in O]), mean([r["out"][1] for r in O]); L = [N[d][0]["len"] for d in D]
say("M2", all(a < b for a, b in zip(o, o[1:])) and o[0] <= dad + 0.25 * (mum - dad) and o[-1] >= 0.9 * mum and all(x[i] < y[i] for x, y in zip(L, L[1:]) for i in range(3)) and all(r["order"] >= 0.8 for d in D for r in N[d]) and all(x[i] >= 1.15 * x[i + 1] for x in L for i in range(len(x) - 1)), f"the first hangs {[round(v, 2) for v in o]} m out (the old mother {mum:.2f}, the father {dad:.2f}); lengths {[[round(1000 * v) for v in x] for x in L]} mm; in order in {[round(100 * min(r['order'] for r in N[d])) for d in D]} % of the looks")
e = {d: [mean([r["eggs"][i] for r in N[d]]) for i in (0, 1)] for d in D}
say("M3", e[1][0] >= 0.15 and 0.03 <= e[75][0] < e[1][0] and e[1][1] == 0 and e[75][1] >= 0.12, f"at the stone, the first and the third: {[[round(100 * v) for v in e[d]] for d in D]} % of the time")
g = [[first(r, i, "greet") for i in (1, 2, 3)] for r in C[75]]
say("M4", all(r["n"] == (4 if d >= 45 else 3) for d in D for r in N[d]) and N[75][0]["len"][3] < 0.030 and all(q[2] < 1e9 and q[2] == max(q) for q in g) and all((r["age"] >= 0) == (d >= 70) for d in D for r in N[d]), f"they are {[N[d][0]['n'] for d in D]}; the newcomer {1000 * N[75][0]['len'][3]:.0f} mm, greets after {[round(q[2] - r['came']) for q, r in zip(g, C[75])]} s, the last; eggs {[N[d][0]['age'] for d in D]} days old")
A = [r for r in R.values() if "gap" in r]; h = [[first(R[f"{k}_{d}_1"], -2, "") if 0 else next(x[0] for x in R[f"{k}_{d}_1"]["events"] if x[2] in ("unsure", "warn") ) for k in ("calm", "hz60", "hz120")] for d in (1, 75)]
say("M5", all(r["gap"] >= 1 and r["far"] <= 1.5 and r["jump"] <= 0.5 for r in A) and all(max(x) - min(x) <= 1.5 for x in h), f"nearest {min(r['gap'] for r in A):.2f} x half a body, farthest {max(r['far'] for r in A):.2f} m, largest change of speed {max(r['jump'] for r in A):.2f}; first meets her at {h} s at 30, 60, 120 steps")
v = R["visits"]
say("M6", v["before"] == [-1] * 6 and v["after"] == [1, 4, 12, 30, 75, 75, 75] and v["short"] == [1, 4, 4, 12] and v["odd"] == [-1] * 5 + [1, 1, 75, -1], f"visits find day {v['after']} after that night; with a short one between {v['short']}; odd saves {v['odd']}")
for f in sorted(glob.glob(sys.argv[1] + "/game_*.json")):
    G = json.load(open(f)); acts = [x[2] for x in G["events"] if x[1] == "clip"]
    say("M7", len(acts) >= 1 and G["plug_ms"] < 0.4 and G["draw_ms"] < 0.6, f"{os.path.basename(f)}: filmed {acts}; {G['plug_ms']:.2f} ms a tick, {G['draw_ms']:.2f} ms a drawn frame")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
