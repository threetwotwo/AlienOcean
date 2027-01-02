"""Family checks (sandboxes/grey_family/PASS.md, F1 to F8) over the runs of tests/run_grey_family.sh: python3 tests/family_check.py DIR"""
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
count = lambda r, what: sum(e[2] == what for e in r["events"])
def first(r, i, what, after=0.0): return next((e[0] for e in r["events"] if e[1] == i and e[2] == what and e[0] >= after), 1e9)
N, C, Q = runs("none"), runs("calm"), runs("rush")
say("F1", all(r["order"] >= 0.8 and 5 <= count(r, "yield") <= 40 for r in N), f"in the order of their size in {[round(100 * r['order']) for r in N]} % of the looks; a small one gives way {[count(r, 'yield') for r in N]} times in 10 minutes")
say("F2", all(count(r, "eggs") >= 8 and 1 / 6 <= r["eggs"] < 0.5 for r in N), f"father at the eggs {[count(r, 'eggs') for r in N]} times, {[round(100 * r['eggs']) for r in N]} % of his time")
say("F3", all(r["gap"] >= 1 and r["far"] <= 1.5 and r["low"] == 0 for r in R.values()), f"nearest to each other {min(r['gap'] for r in R.values()):.2f} x half a body; farthest from the anemone {max(r['far'] for r in R.values()):.2f} m; under its rim {max(r['low'] for r in R.values()):.1f} s")
ok = True; T = []
for r in C:
    c = r["came"]; w = first(r, 0, "warn", c); g = [first(r, i, "greet", c) for i in (1, 2, 3)]; ok &= w - c <= 8 and 1 <= count(r, "warn") <= 5 and w < g[0] < g[1] < g[2] and g[2] - c <= 120 and r["small"] <= 0.6 and r["side"] <= 0.4; T.append([round(x - c) for x in [w] + g])
say("F4", ok, f"she comes and stays: mother warns, then father, the third, the smallest come to her after {T} s; the smallest {max(r['small'] for r in C):.2f} m from her face, mother {max(r['side'] for r in C):.2f} m from it; warnings {[count(r, 'warn') for r in C]}")
outs = [[first(r, i, "out", 80) for i in range(4)] for r in Q]
say("F5", all(0 < r["hid"] - next(e[0] for e in r["events"] if e[2] == "gone") <= 1.5 for r in Q) and all(o == sorted(o) and 6 <= o[3] - o[0] < 60 for o in outs), f"she rushes in: all gone {[round(r['hid'] - next(e[0] for e in r['events'] if e[2] == 'gone'), 2) for r in Q]} s after they fled; out again after {[[round(x - r['hid'], 1) for x in o] for r, o in zip(Q, outs)]} s")
h = [first(R[n], 1, "greet") for n in ("calm_1", "hz60_1", "hz120_1")]; j = max(r["jump"] for r in R.values()); say("F6", max(h) - min(h) <= 1.5 and j <= 0.5, f"father comes to her at {[round(v, 1) for v in h]} s at 30, 60 and 120 steps a second; largest change of speed {j:.2f} m/s in 1/30 s")
if G:
    a, q = G["calm"], G["rushed"]; asked, took = a["asked"], a["took"]; acts = {w: [x[2] for x in G[w]["events"] if x[1] == "clip"] for w in G}
    say("F7", {"rival", "her", "food", "yield", "fright"} <= set(took) and sum(took.values()) >= 0.7 * sum(asked.values()) and len(set(acts["calm"])) >= 2 and len(acts["rushed"]) <= 1, f"near her the faces took {sum(took.values())} of {sum(asked.values())}: {took}; filmed calm {acts['calm']}, rushed {acts['rushed']}")
    say("F8", all(g["plug_ms"] < 0.4 and g["draw_ms"] - g["fish_ms"] < 0.2 and g["fish_ms"] < 0.8 for g in G.values()), f"the family takes {max(g['plug_ms'] for g in G.values()):.2f} ms a tick (its thinking alone {max(r['ms'] for r in R.values()):.3f}) and {max(g['draw_ms'] - g['fish_ms'] for g in G.values()):.2f} ms a drawn frame; beside it the four close fish as any school draws them {max(g['fish_ms'] for g in G.values()):.2f}")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
