"""grotto_check.py dir: the pass numbers of sandboxes/grey_grotto/PASS.md from the runs of tests/run_grey_grotto.sh."""
import glob, json, os, sys
D = sys.argv[1]; bad = 0; n = 0
def runs(k): return [json.loads(l[4:]) for f in sorted(glob.glob(f"{D}/{k}_*.txt")) for l in open(f) if l.startswith("RES ")]
def say(k, ok, t):
    global bad, n; n += 1; bad += not ok; print("PASS" if ok else "FAIL", f"{k}: {t}")
N, R, S, W, X, B, A = (runs(k) for k in ("none", "rush", "still", "warn", "nocall", "blind", "again")); H = {k: runs(k) for k in ("hz60", "hz120")}
mean = lambda q: sum(q) / max(len(q), 1); r1 = lambda q: [round(x, 1) for x in q]
say("L1", all(80 <= d["bpm"] <= 130 and d["low"] <= .5 for d in N), f"{r1([d['bpm'] for d in N])} blinks a minute; longest with under 3 lights open {max(d['low'] for d in N):.2f} s")
a, b = mean([d["nn"] for d in N]), mean([d["nn"] for d in B])
say("L2", max(d["nn"] for d in N) < .8 and b >= 1.6 * a, f"nearest other {a:.2f} m off, {b:.2f} m when they cannot see lights")
m, x = [q for d in N for q in d["meals"]], [q for d in X for q in d["meals"]]
say("L3", len(m) > 12 and mean([q >= 8 for q in m]) >= .5 and mean(x) <= mean(m) * 2 / 3, f"{len(m)} clouds found, 8 or more fish at {100 * mean([q >= 8 for q in m]):.0f} %; {mean(m):.1f} come on average, {mean(x):.1f} when the long light says nothing ({len(x)} clouds)")
rush = lambda q: all(d["left_near"] <= 4 and .3 <= d["wave"] <= 3 for d in q); back = lambda q: all(3 <= d["first_back"] <= 15 and 0 < d["back80"] <= 45 for d in q)
say("L4", rush(R), f"still lit within 6 m {[d['left_near'] for d in R]}; from the first light out to nine in ten {r1([d['wave'] for d in R])} s")
say("L5", back(R) and all(d["most_lit"] <= .2 * 44 for d in A), f"first light back after {r1([d['first_back'] for d in R])} s, eight in ten after {r1([d['back80'] for d in R])}; while she goes on at most {[d['most_lit'] for d in A]} of 44")
say("L6", sum(d["face"] >= 5 for d in S) >= 5, f"at most {[d['face'] for d in S]} lit fish within 1.6 m of her, 5 or more for {[round(d['face_s']) for d in S]} s of 180")
say("L7", all(d["warn"] >= .7 for d in W), f"fast blinking {r1([d['warn'] for d in W])} s before the first light goes out")
Q = N + R + S + W + X + B + A + H["hz60"] + H["hz120"]
say("L8", max(d["out"] for d in Q) <= .15 and max(d["acc"] for d in Q) <= 30, f"out of the room {max(d['out'] for d in Q):.2f} m, largest jump in speed {max(d['acc'] for d in Q):.0f} m/s2")
say("L9", all(rush(q) and back(q) for q in H.values()) and len({json.dumps([d["bpm"], d["meals"]]) for d in N}) == len(N), "at 60 and 120 steps a second: first light " + str([r1([d["first_back"] for d in q]) for q in H.values()]) + f"; {len(N)} runs, all different")
c = runs("cost")[0]["ms"]; say("L10", c < .3, f"{c:.2f} ms a step")
g = {k: json.load(open(f"{D}/game_{k}.json")) for k in ("calm", "rushed") if os.path.exists(f"{D}/game_{k}.json")}
if len(g) == 2:
    f = {k: sorted({str(e[2]) for e in v["events"] if e[1] == "clip"}) for k, v in g.items()}; ms = g["calm"].get("plug_ms", 9)
    say("L10b", ms < 1, f"the level's animals take {ms:.2f} ms a tick")
    say("L11", any(q.startswith("flashlight") for q in f["calm"]) and not any(q.startswith("flashlight") for q in f["rushed"]), f"calm filmed {f['calm']}, rushed {f['rushed']}")
    say("L12", g["calm"]["rock_in_room"] == [], f"spheres of the room that touch rock: {g['calm']['rock_in_room']}")
print(f"{n - bad} of {n}"); sys.exit(bad > 0)
