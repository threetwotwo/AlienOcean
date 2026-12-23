"""night_check.py dir: the pass numbers of sandboxes/grey_night/PASS.md from the runs of tests/run_grey_night.sh."""
import glob, json, os, sys
D = sys.argv[1]; bad = 0; n = 0
def runs(k): return [json.loads(l[4:]) for f in sorted(glob.glob(f"{D}/{k}_*.txt")) for l in open(f) if l.startswith("RES ")]
def say(k, ok, t):
    global bad, n; n += 1; bad += not ok; print("PASS" if ok else "FAIL", f"{k}: {t}")
N, R, C, X, H = runs("none"), runs("rush"), runs("calm"), runs("nosmell"), runs("hz30") + runs("hz60") + runs("hz120")
mean = lambda q: sum(q) / max(len(q), 1)
share = lambda q: sum(q) >= 5 / 6 * len(q)
opened = lambda d: sum(x == "open bubble" for x in d["found"])
say("N1", all(.40 <= d["away"] <= .95 for d in N), f"the eel is out {[round(d['away'], 2) for d in N]} of the time")
say("N2", share([d["passes"] > 0 for d in N]), f"goes past a finished bubble {[d['passes'] for d in N]} times")
first = sorted(d["first"][0] if d["first"] else 999 for d in N)
say("N3", share([d["finds"] > 0 for d in N]) and first[len(first) // 2] > 20, f"finds {[d['finds'] for d in N]}; first one after (s) {[round(x) for x in first]}")
beds = [b for d in N + R for b in d["beds"]]; spun = [b for d in R for b in d["spun"]]
say("N4", max(beds) <= 25 and spun and 60 <= min(spun) and max(spun) <= 120, f"in a new bed after {min(beds)} to {max(beds)} s ({len(beds)} times); bubble finished after {min(spun)} to {max(spun)} s")
say("N5", mean([d["finds"] for d in X]) < mean([d["finds"] for d in N]) / 3, f"finds a run: {mean([d['finds'] for d in N]):.1f}, and {mean([d['finds'] for d in X]):.1f} when sleepers smell of nothing")
say("N6", all(d["her_wakes"] == 0 for d in C) and all(d["her_wakes"] >= 2 for d in R), f"calm wakes {[d['her_wakes'] for d in C]} (nearest {min(d['closest'] for d in C):.1f} m), rushed {[d['her_wakes'] for d in R]}")
say("N7", mean([opened(d) for d in R]) > mean([opened(d) for d in N]) and sum(opened(d) > 0 for d in R) >= 3, f"finds one whose bubble is not finished in {sum(opened(d) > 0 for d in R)} of {len(R)} runs after a rush, {sum(opened(d) > 0 for d in N)} of {len(N)} with nobody there")
A = N + R + C + H; w = lambda k: max(d["worst"][k] for d in A)
say("N8", w("ground") <= .1 and w("coral") <= .1 and w("acc") <= 30, f"in the ground {w('ground'):.2f} m, in a coral {w('coral'):.2f} m, largest jump in speed {w('acc'):.0f} m/s2")
say("N9", len({json.dumps(d["order"]) + str(d["first"]) for d in N}) == len(N) and all(sum(d["finds"] for d in runs(k)) and sum(d["passes"] for d in runs(k)) for k in ("hz30", "hz60", "hz120")), f"{len(N)} runs, all different; at 30, 60, 120 a second (two runs each) finds {[d['finds'] for d in H]}, passes {[d['passes'] for d in H]}")
c = runs("cost"); say("N10", c[0]["ms"] < .35, f"{c[0]['ms']:.2f} ms a step")
g = {k: json.load(open(f"{D}/game_{k}.json")) for k in ("calm", "rushed") if os.path.exists(f"{D}/game_{k}.json")}
if len(g) == 2:
    f = {k: sorted({str(e[2]) for e in v["events"] if e[1] == "clip"}) for k, v in g.items()}; ms = g["calm"].get("plug_ms", 9)
    ok = any(x.startswith("moray") and "hole" not in x for x in f["calm"]) and any("asleep in its bubble" in x for x in f["calm"]) and not any(x.startswith("parrotfish") and "asleep" in x for x in f["rushed"])
    say("N11", ok and ms < 1, f"calm filmed {f['calm']}, rushed {f['rushed']}; the level's animals take {ms:.2f} ms a tick")
print(f"{n - bad} of {n}"); sys.exit(bad > 0)
