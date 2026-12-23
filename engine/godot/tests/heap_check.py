"""Heap checks (sandboxes/grey_heap/PASS.md, H1 to H12) over the runs of tests/run_grey_heap.sh: python3 tests/heap_check.py DIR"""
import glob, json, os, statistics as st, sys
R = {}
for f in glob.glob(sys.argv[1] + "/*.txt"):
    l = [x for x in open(f) if x.startswith("RES ")]
    if l: R[os.path.basename(f)[:-4]] = json.loads(l[0][4:])
    else: print("NO RESULT", f)
G = {w: json.load(open(p)) for w in ("calm", "rushed") for p in [f"{sys.argv[1]}/game_{w}.json"] if os.path.exists(p)}
bad = 0
def say(k, ok, text):
    global bad; bad += not ok; print(f"{'PASS' if ok else 'FAIL'} {k:4s} {text}")
runs = lambda k: [R[n] for n in sorted(R) if n.rsplit("_", 1)[0] == k]
ev = lambda r, what, who=None: [e for e in r["events"] if e[2] == what and who in (None, e[1])]
N = runs("none"); OLD, PALE, SMALL = N[0]["names"]
say("H1", all(r["spread"] <= 1.7 for r in N), f"while all sleep none is further than {max(r['spread'] for r in N):.2f} m from the middle of the heap")
first = sum(ev(r, "goes out")[0][1] == OLD for r in N)
def leave(r): return [next(e[0] for e in r["events"] if e[2] == "goes out" and e[1] == n) for n in r["names"]]
last = sum(max(leave(r)) == leave(r)[2] and leave(r)[2] > sorted(leave(r))[1] for r in N)
say("H2", first >= 0.75 * len(N) and last >= 0.75 * len(N), f"the boldest goes first in {first} of {len(N)}, the shyest last in {last}")
sp = lambda q: st.median(max(leave(r)) - min(leave(r)) for r in q)
a, b = sp(N), sp(runs("notouch")); say("H3", a <= 60 and b >= 1.5 * a, f"first to last out {a:.0f} s in the middle case; when they cannot feel each other {b:.0f} s")
food = lambda q: sum(len(ev(r, "puts its head in a hole")) for r in q) / len(q); empty = lambda q: sum(len(ev(r, "looks into an empty hole")) for r in q) / len(q)
f, e, g = food(N), empty(N), food(runs("nonose")); say("H4", f / (f + e) >= 0.65 and g <= 0.7 * f, f"{100 * f / (f + e):.0f} % of the holes had something ({f:.1f} finds a night walk); without a nose {g:.1f}")
H = [next(h for h in r["homes"] if h[0] == n) for r in N for n in r["names"] if any(h[0] == n for h in r["homes"])]; ok = sum(h[2] <= 0.5 and h[3] <= 420 for h in H)
say("H5", ok >= 0.9 * 3 * len(N), f"{ok} of {3 * len(N)} walks end in the shark's own place within 7 minutes")
C = runs("rest"); n = sum(r["near"][1] <= 2.0 for r in C); m = min(r["near"][2] for r in C)
say("H6", n * 6 >= 5 * len(C) and all(not ev(r, "looks at her", SMALL) for r in C), f"she rests: the curious one within 2 m in {n} of {len(C)}; the shy one never comes to look (nearest in passing {m:.1f} m)")
Q = runs("rush"); say("H7", all(0 < r["gone"] <= 8 and not [e for e in ev(r, "looks at her") if e[0] < 80] and (r["back"] < 0 or r["back"] > 60) for r in Q), f"she rushes in: bed empty after {max(r['gone'] for r in Q):.1f} s, first back after {[round(r['back']) for r in Q]} s (-1: not in the run)")
F = runs("follow"); k = [len([e for e in r["events"] if "hole" in e[2] and e[1] == r["star"]]) for r in F]; fl = sum(len(ev(r, "flees")) for r in F)
say("H8", sum(x >= 3 for x in k) * 6 >= 5 * len(F) and fl == 0, f"she follows one: holes searched {k}, flights {fl}")
h = [ev(R[n], "wakes")[0][0] for n in ("none_1", "hz60_1", "hz120_1")]; j = max(r["jump"] for q in R.values() for r in [q]); say("H9", max(h) - min(h) <= 0.15 and j <= 1.2, f"first waking {h} s at 30, 60, 120 steps a second; largest jump in speed {j:.2f} m/s")
w = max(R.items(), key=lambda q: q[1]["rock"]); say("H10", w[1]["rock"] <= 0.01, f"in rock at most {100 * w[1]['rock']:.1f} % of the time ({w[0]})")
if G:
    acts = {w: sorted({str(x[2]).split("/")[1] for x in G[w]["events"] if x[1] == "clip" and str(x[2]).startswith("nurse_shark/")}) for w in G}; say("H11", len(acts["calm"]) >= 3 and len(acts["rushed"]) <= 1, f"filmed calm {acts['calm']}; rushed {acts['rushed']}")
    say("H12", all(g["plug_ms"] < 1.0 for g in G.values()), f"the level's animals take {max(g['plug_ms'] for g in G.values()):.2f} ms a tick (three sharks alone {max(r['ms'] for r in N):.2f})")
    o = max(g["off"] for g in G.values()); say("H13", o <= 0.1, f"the drawn sharks are where their brains are, to {o:.2f} m")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
