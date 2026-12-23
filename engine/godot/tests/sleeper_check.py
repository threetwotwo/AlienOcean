"""sleeper_check.py dir: the pass numbers of sandboxes/grey_sleeper/PASS.md from the runs of tests/run_grey_sleeper.sh."""
import glob, json, os, sys
D = sys.argv[1]; bad = 0; n = 0
def runs(k): return [json.loads(l[4:]) for f in sorted(glob.glob(f"{D}/{k}_*.txt")) for l in open(f) if l.startswith("RES ")]
def say(k, ok, t):
    global bad, n; n += 1; bad += not ok; print("PASS" if ok else "FAIL", f"{k}: {t}")
N, C, E, L, F, R = (runs(k) for k in ("none", "calm", "early", "late", "follow", "rush")); H = runs("hz60") + runs("hz120"); r1 = lambda q: [round(x, 1) for x in q]
g = {k: json.load(open(f"{D}/game_{k}.json")) for k in ("calm", "rushed") if os.path.exists(f"{D}/game_{k}.json")}
clips = {k: [str(e[2]) for e in v["events"] if e[1] == "clip"] for k, v in g.items()}
say("Q1", all(8 <= d["first"] <= 16 for d in C) and (not g or g["calm"]["dark_ok"]), f"first light after {r1([d['first'] for d in C])} s of stillness" + (f"; before it the turtle {'cannot' if g['calm']['dark_ok'] else 'CAN'} be filmed" if g else ""))
say("Q2", all(0 < d["full"] <= 26 for d in C), f"all lit after {r1([d['full'] for d in C])} s")
say("Q3", all(d["peak"] < .02 for d in E) and all(0 <= d["out"] <= 3 for d in L), f"she leaves early: brightest {max(d['peak'] for d in E):.2f}; she swims off later: dark within {r1([max(d['out'], .1) for d in L])} s")
say("Q4", all(25 <= d["after"] <= 100 for d in C) and all(a["left"] < 0 or a["left"] > b["left"] for a, b in zip(N, C)), f"it goes {r1([d['after'] for d in C])} s after the lights are up; in its own time (from the start) {r1([d['left'] for d in N])}, with her there {r1([d['left'] for d in C])}")
say("Q5", all(d["head"] >= 3 and d["v10"] <= .7 and d["close"] >= 1.2 for d in C + F), f"head up {min(d['head'] for d in C):.1f} s before; {max(d['v10'] for d in C + F):.2f} m/s at most; never nearer than {min(d['close'] for d in C + F):.1f} m")
say("Q6", all(0 < d["top_d"] <= 6 and not d["hurry"] for d in F), f"she is {r1([d['top_d'] for d in F])} m from it at the skylight, {r1([d['top'] for d in F])} s after it left")
say("Q7", all(d["hurry"] and d["left"] > 0 for d in R) and not any(x.startswith("turtle") for x in clips.get("rushed", [])), f"rushed: it goes after {r1([d['left'] for d in R])} s" + (f"; filmed {clips['rushed']}" if g else ""))
Q = N + C + E + L + F + R + H
say("Q9", all(abs(d["left"] - C[0]["left"]) <= 1 for d in H) and max(d["acc"] for d in Q) <= 10, f"at 30, 60, 120 steps a second it leaves at {r1([C[0]['left']] + [d['left'] for d in H])} s; largest jump in speed {max(d['acc'] for d in Q):.0f} m/s2")
if len(g) == 2:
    say("Q8", not g["calm"]["rock"], f"rock on its way: {g['calm']['rock']}"); ms = g["calm"].get("plug_ms", 9)
    say("Q11", g["calm"]["off"] < 0.15, f"the drawn turtle is at most {g['calm']['off']:.2f} m from where it should be")
    say("Q7b", any("asleep" in x for x in clips["calm"]), f"calm filmed {sorted(set(clips['calm']))}")
    say("Q10", ms < 1, f"the level's animals take {ms:.2f} ms a tick")
print(f"{n - bad} of {n}"); sys.exit(bad > 0)
