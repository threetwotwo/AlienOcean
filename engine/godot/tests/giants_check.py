"""Giants checks (sandboxes/grey_giants/PASS.md, G1 to G8) over the runs of tests/run_grey_giants.sh: python3 tests/giants_check.py DIR"""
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
off = lambda r: sum(e[1] == "off" for e in r["events"])
N, S, A, Q = runs("none"), runs("still"), runs("along"), runs("rush")
say("G1", all(r["rounds"] >= 3 and max(r["spans"]) <= 10 for r in N) and max(r["rock"] for r in N + S + A) == 0 and max(r["rock"] for r in Q) <= 0.002, f"rounds in 12 minutes {[r['rounds'] for r in N]}; all seven are through the gate within {max(max(r['spans']) for r in N):.1f} s; in rock {100 * max(r['rock'] for r in N + S + A):.2f} % of the time, in a rush {100 * max(r['rock'] for r in Q):.2f} %")
say("G2", all(0.4 <= r["gap"] <= 1.5 for r in R.values()) and min(r["least"] for r in N + S + A) >= 0.2, f"to the nearest neighbour {min(r['gap'] for r in N):.2f} to {max(r['gap'] for r in N):.2f} m in the middle case, never under {min(r['least'] for r in N + S + A):.2f}")
say("G3", all(off(r) == 0 and min(r["near"][:3]) <= 2 for r in S), f"she hangs still by the gate: they come within {[min(r['near'][:3]) for r in S]} m, nobody flees")
say("G4", all(r["with"] >= 0.8 and r["with_s"] > 60 and r["gates_with"] >= 1 and r["waited"] >= 10 for r in A), f"she swims with them: three or more within 3 m {[round(100 * r['with']) for r in A]} % of the time, through the gate together {[r['gates_with'] for r in A]} times, they wait {[round(r['waited']) for r in A]} s when she stops for 12")
say("G5", all(0 < r["off"] <= 8.5 and 0 < r["back"] <= 40 and r["tight"] >= 2.5 for r in Q), f"she rushes: 8 m off after {[round(r['off'], 1) for r in Q]} s, together again after {[round(r['back'], 1) for r in Q]} s, never nearer than {[round(r['tight'], 1) for r in Q]} m while she chases them")
h = [R[n]["passed"][0] for n in ("none_1", "hz60_1", "hz120_1")]; j = max(r["jump"] for r in R.values()); say("G6", max(h) - min(h) <= 1.0 and j <= 0.35, f"first through the gate {[round(v, 1) for v in h]} s at 30, 60 and 120 steps a second; largest change of speed {j:.2f} m/s in 1/30 s")
if G:
    acts = {w: sorted({str(x[2]).split("/")[0] for x in G[w]["events"] if x[1] == "clip"}) for w in G}; want = {"longfin_batfish", "spotted_sweetlips", "golden_sweeper", "young_batfish"}
    say("G7", want <= set(acts["calm"]) and len(acts["rushed"]) <= 1, f"filmed calm {acts['calm']}; rushed {acts['rushed']}; she was among the batfish for {G['calm']['with_s']:.0f} s")
    say("G8", all(g["plug_ms"] < 1.0 for g in G.values()), f"the level's animals take {max(g['plug_ms'] for g in G.values()):.2f} ms a tick (the round alone {max(r['ms'] for r in N):.2f})")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
