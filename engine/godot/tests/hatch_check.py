"""Hatching checks (sandboxes/grey_hatch/PASS.md, E1 to E7) over the runs of tests/run_grey_hatch.sh: python3 tests/hatch_check.py DIR"""
import glob, json, os, sys
R = {}
for f in glob.glob(sys.argv[1] + "/*.txt"):
    l = [x for x in open(f) if x.startswith("RES ")]
    if l: R[os.path.basename(f)[:-4]] = json.loads(l[0][4:])
    else: print("NO RESULT", f)
G = {w: json.load(open(p)) for w in ("calm", "rushed") for p in [f"{sys.argv[1]}/game_{w}.json"] if os.path.exists(p)}
bad = 0
def say(k, ok, text):
    global bad; bad += not ok; print(f"{'PASS' if ok else 'FAIL'} {k:3s} {text}")
runs = lambda k: [R[n] for n in sorted(R) if n.rsplit("_", 1)[0] == k]
N, S, Q, one, seven = (runs(k) for k in ("none", "still", "rush", "one", "seven")); pc = lambda v: round(100 * v)
say("E1", all(0 < r["bed"][3] < r["bed"][2] < r["bed"][1] < r["bed"][0] <= 60 and 0 < r["up"][0] == min(r["up"]) and r["up"][3] == max(r["up"]) for r in N), f"in bed (mother, father, third, smallest) {[[round(x) for x in r['bed']] for r in N]} s after sunset, up again {[[round(x) for x in r['up']] for r in N]} s after it gets light")
say("E2", all(r["night"][0] >= 0.05 and r["day"][0] == 0 and r["night"][1] >= 2 * r["day"][1] for r in N) and all(a["night"][1] < b["night"][1] for a, b in zip(one, seven)), f"father at the eggs {[pc(r['day'][1]) for r in N]} % of the day and {[pc(r['night'][1]) for r in N]} % of the night, mother {[pc(r['night'][0]) for r in N]} % of the night; one day old {[pc(r['night'][1]) for r in one]} %, seven {[pc(r['night'][1]) for r in seven]} %")
say("E3", all(60 <= r["hatch"] <= 150 and r["both"] >= 0.8 and r["out"] == 420 and 60 <= r["going"] <= 120 and r["beats"] >= 8 for r in N + S) and all(r["out"] == 0 and r["hatch"] < 0 for r in one + seven), f"begins {[round(r['hatch']) for r in N]} s after dark, takes {[round(r['going']) for r in N]} s in {[r['beats'] for r in N]} beats, {[r['out'] for r in N]} out; both parents there {[pc(r['both']) for r in N]} % of it; younger eggs: {sum(r['out'] for r in one + seven)} out")
back = []
for r in Q:
    g = [e[0] for e in r["events"] if e[2] == "gone" and e[0] > r["hatch"] + 330]; b = [e[0] for e in r["events"] if e[2] == "beat"]
    back.append(min(x for x in b + [1e9] if x > g[-1]) - g[-1] if g else -1)
say("E4", all(r["out"] == 420 for r in S + Q) and all(0 < b <= 25 for b in back), f"beside a still visitor {[r['out'] for r in S]} out in {[round(r['going']) for r in S]} s; after a rush they are at it again in {[round(b) for b in back]} s, and {[r['out'] for r in Q]} out in the end")
h = [R[n]["hatch"] for n in ("none_1", "hz60_1", "hz120_1")]
say("E5", all(r["gap"] >= 1 and r["rock"] == 0 and r["jump"] <= 0.5 for r in R.values()) and max(h) - min(h) <= 1.5, f"nearest to each other {min(r['gap'] for r in R.values()):.2f} x half a body, in the stone {max(r['rock'] for r in R.values()):.1f} s, largest change of speed {max(r['jump'] for r in R.values()):.2f} m/s in 1/30 s; begins at {[round(v, 1) for v in h]} s at 30, 60 and 120 steps a second")
if G:
    acts = {w: [x[2] for x in G[w]["events"] if x[1] == "clip"] for w in G}; want = [("clownfish/fanning the eggs with all it has"), ("clownfish_young/going up toward the moon")]
    say("E6", all(w in acts["calm"] for w in want) and not any(w in acts["rushed"] for w in want) and all(g["out"] == 420 for g in G.values()), f"filmed calm {acts['calm']}, rushed {acts['rushed']}")
    say("E7", all(g["plug_ms"] < 0.4 and g["draw_ms"] < 0.6 for g in G.values()), f"{max(g['plug_ms'] for g in G.values()):.2f} ms a tick and {max(g['draw_ms'] for g in G.values()):.2f} ms a drawn frame")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
