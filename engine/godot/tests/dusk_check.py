"""Grey dusk: the runs in DIR against sandboxes/grey_dusk/PASS.md. Usage: dusk_check.py DIR"""
import glob, json, os, statistics as st, sys
D = sys.argv[1]; R = {}
for f in glob.glob(os.path.join(D, "*.txt")):
    l = [x for x in open(f) if x.startswith("RES ")]
    if not l: sys.exit(f"no result in {f}")
    R[os.path.basename(f)[:-4]] = json.loads(l[0][4:])
bad = 0; tot = 0
def row(k, ok, s):
    global bad, tot
    bad += not ok; tot += 1; print("PASS" if ok else "FAIL", f"{k}: {s}")
def when(r, c, lim, up):                       # first minute at which column c is past lim
    for x in r["rows"]:
        if (x[c] >= lim) if up else (x[c] <= lim): return x[0]
    return None
N = lambda r: r["n"]
def times(r):
    n = N(r)
    return {"small": when(r, 1, .5, 0), "mid": when(r, 2, .5, 0), "big": when(r, 3, .5, 0), "last": when(r, 3, .1, 0), "door": when(r, 5, .5 * n, 1),
            "first": when(r, 6, 1, 1), "t10": when(r, 6, .1 * n, 1), "t90": when(r, 6, .9 * n, 1), "out": r["rows"][-1][6] / n}
none = [R[f"none_{s}"] for s in range(1, 6)]; T = [times(r) for r in none]
col = lambda k: [round(t[k], 1) for t in T]
row("D1", all(-20 <= t["small"] <= -10 and -8 <= t["mid"] <= 4 and 5 <= t["big"] <= 15 for t in T), f"half in at {col('small')} (small), {col('mid')} (middle), {col('big')} (big)")
q = [round(t["t10"] - t["last"], 1) for t in T]; row("D2", all(12 <= x <= 25 for x in q), f"quiet for {q} min")
b = [round(t["t90"] - t["t10"], 1) if t["t90"] else 99 for t in T]; g = [round(t["first"] - t["door"], 1) for t in T]
row("D3", all(x >= 6 for x in g) and all(27 <= t["first"] <= 36 for t in T) and all(x <= 8 for x in b), f"half at the door {g} min before the first goes; first out at {col('first')}; a tenth to nine tenths in {b} min")
h = times(R["half_1"]); e = {k: round(T[0][k] - h[k], 1) for k in ("small", "mid", "big", "first")}; a = R["hold_1"]["rows"]
row("D4", all(v > 0 for v in e.values()) and min(min(x[1:4]) for x in a) >= .999 and all(x[4] == R["hold_1"]["n"] for x in a), f"half the light: earlier by {e} min; sun held at 5 pm: nobody moves")
s = [times(R[f"solo_{k}"]) for k in range(1, 6)]; sb = [round((t["t90"] or R["solo_1"]["rows"][-1][0]) - t["t10"], 1) for t in s]
row("D5", all(y >= 1.5 * x for x, y in zip(b, sb)), f"each for itself it takes {sb} min")
w = [R["still_1"], R["still_2"]]; row("D6", all(times(r)["out"] >= .8 and r["w"]["close"] > 0 and r["w"]["her"] >= .25 for r in w), f"out {[round(times(r)['out'], 2) for r in w]}, within 1.6 m of her {[r['w']['close'] for r in w]}, nearest {[round(r['w']['her'], 2) for r in w]} m")
c = [R["calmed_1"], R["calmed_2"]]; during = [max(x[6] for x in r["rows"] if x[0] <= 42) / N(r) for r in c]; after = [max(x[6] for x in r["rows"] if x[0] <= 54) / N(r) for r in c]
row("D7", max(during) < .25 and min(after) >= .8, f"out while she rushes {[round(x, 2) for x in during]}, 12 min after she hangs still {[round(x, 2) for x in after]}")
d = [R["dawn_1"], R["dawn_2"]]; home = [when(r, 4, .8 * N(r), 1) for r in d]; big = [when(r, 3, .5, 1) for r in d]; small = [when(r, 1, .5, 1) for r in d]
row("D8", all(x is not None and y is not None and z is not None and x < y < z for x, y, z in zip(home, big, small)), f"minutes from sunrise: night fish home {home}, big day fish out {big}, small ones {small}")
rays = [r for r in R.values() if r["o"]["rays"] == 1]; every = list(R.values())
row("D9", sum(r["w"]["rock"] for r in rays) == 0 and max(r["w"]["acc"] for r in every) < 14 and max(r["w"]["acc_scared"] for r in every) < 40, f"in rock {[r['w']['rock'] for r in rays]} times; largest jump in speed {max(r['w']['acc'] for r in every):.1f}, frightened {max(r['w']['acc_scared'] for r in every):.1f} m/s2")
z = [T[0], times(R["hz30_1"]), times(R["hz120_1"])]; df = {k: round(max(t[k] for t in z) - min(t[k] for t in z), 2) for k in ("small", "mid", "big", "first", "t90")}
row("D10", max(df.values()) <= 1.0, f"60 / 30 / 120 steps a second differ by {df} min")
row("D11", R["cost"]["w"]["ms"] < .5, f"{R['cost']['w']['ms']:.2f} ms a step")
if os.path.exists(os.path.join(D, "game_calm.json")):
    G = {k: json.load(open(os.path.join(D, f"game_{k}.json"))) for k in ("calm", "rushed")}
    c = {k: [e[2] for e in G[k]["events"] if e[1] == "clip" and str(e[2]).startswith("soldierfish")] for k in G}
    row("D12", any("waiting" in str(x) for x in c["calm"]) and any("streaming" in str(x) for x in c["calm"]) and not any("waiting" in str(x) or "streaming" in str(x) for x in c["rushed"]), f"calm filmed {c['calm']}, rushed {c['rushed']}")
print(f"{tot - bad} of {tot}"); sys.exit(bad > 0)
