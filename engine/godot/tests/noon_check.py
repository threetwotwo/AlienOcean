"""Cave noon checks (sandboxes/cave_noon/PASS.md) over the runs of tests/run_cave_noon.sh: python3 tests/noon_check.py DIR"""
import glob, json, os, sys
R = {}
for f in glob.glob(sys.argv[1] + "/*.txt"):
    for l in open(f):
        if l.startswith("RES "): d = json.loads(l[4:]); R[d["run"]] = d
G = {w: json.load(open(p)) for w in ("calm", "rushed") for p in [f"{sys.argv[1]}/game_{w}.json"] if os.path.exists(p)}
bad = 0; OLD, CUR, SMALL = "the old one", "the curious one", "the small one"
def say(k, ok, text):
    global bad; bad += not ok; print(f"{'PASS' if ok else 'FAIL'} {k:4s} {text}")
def runs(who, hz="30", sun="1", touch="1", night="0"): return [d for k, d in sorted(R.items()) for c in [k.split(" ")] if c[1:] == [who, hz, sun, touch, night]]
def at(d, what, who=None): return [e[0] for e in d["events"] if what in e[2] and who in (None, e[1])]
N = runs("none"); assert len(N) >= 6, "too few runs: %s" % sorted(R)
first = [[at(d, "rises", s)[0] if at(d, "rises", s) else 1e9 for s in (OLD, SMALL, CUR)] for d in N]
say("N1", all(o <= 40 and o < min(a, c) and max(a, c) <= 330 for o, a, c in first), f"the old one rises first, after {max(f[0] for f in first):.0f} s at most, the last of the others after {max(max(f[1:]) for f in first):.0f} s at most")
dark = runs("none", sun="0"); say("N2", all(any(e[1] == OLD and "the sun" in e[2] for e in d["events"]) for d in N) and dark and not any(at(d, "the sun is") for d in dark), "the old one wakes with the sun on its face; without sun nobody wakes for it")
def left(d):      # how long the last one stays in the first bed once the second has left it
    a, b = sorted(at(d, "rises", s)[0] for s in (SMALL, CUR)); return b - a
nt = runs("none", touch="0"); w = [left(d) for d in N]; follow = [left(d) for d in nt]
say("N3", nt and min(follow) > 60 and max(w) < 60, f"the last one goes after the second within {max(w):.0f} s; {min(follow):.0f} s or more when it cannot feel that it is alone")
say("N4", all(x[1] == 1 and not (x[0].startswith("asleep") and x[3]) for d in N for x in d["lie"]) and max(d["sunny"] for d in N) <= .05, f"at the end all three have moved to the shade, no sun on a sleeping face; of their backs {100 * max(d['sunny'] for d in N):.0f} % at most ever lay in the sun there")
H = [d for f in glob.glob(sys.argv[1] + "/hour*.log") for l in open(f) if l.startswith("RES ") for d in [json.loads(l[4:])]]
def gaps(d, what): x = [0.] + [e[0] for e in d["events"] if any(k in e[2] for k in what)] + [3600.]; return max(b - a for a, b in zip(x, x[1:]))
say("N13", len(H) > 0 and len(H) == len(glob.glob(sys.argv[1] + "/hour*.log")) and all(gaps(d, ["rises"]) <= 330 and gaps(d, ["rises", "yawns", "asleep again", "goes to lie"]) <= 180 and len(at(d, "rises")) >= 24 for d in H) and (any(at(d, "moves house") for d in H) or all(d["dark_beds"] < 2 for d in H)), f"an hour that stands still: {[len(at(d, 'rises')) for d in H]} rounds, {[len(at(d, 'yawns')) for d in H]} yawns, {[len(at(d, 'moves house')) for d in H]} times the heap moves house ({[d['dark_beds'] for d in H]} beds without sun to choose from); never longer than {max(gaps(d, ['rises']) for d in H):.0f} s without a round, {max(gaps(d, ['rises', 'yawns', 'asleep again', 'goes to lie']) for d in H):.0f} s without something to see")
C = runs("rest"); say("N5", len(C) >= 6 and all(d["near"][CUR] <= 2 and d["near"][SMALL] >= 1.0 and min(d['near'].values()) >= 0.9 and not at(d, "flees") for d in C), f"she hangs still: the curious one to {max(d['near'][CUR] for d in C):.1f} m at worst and never nearer than {min(d['near'][CUR] for d in C):.1f} m, the small one never nearer than {min(d['near'][SMALL] for d in C):.1f} m, the old one {min(d['near'][OLD] for d in C):.1f} m; flights {sum(len(at(d, 'flees')) for d in C)}")
Q = runs("rush"); say("N6", Q and all(0 < d["gone"] <= 8 and 60 <= d["back"] <= 180 for d in Q), f"she rushes in: bed empty after {max(d['gone'] for d in Q):.1f} s, the first asleep again after {min(d['back'] for d in Q):.0f} s")
h = [at(runs("none", hz=z)[0], "stirs")[0] for z in ("30", "60", "120")]; j = max(d["jump"] for d in R.values()); say("N7", max(h) - min(h) <= .2 and j <= 1.2, f"first stirring {h} s; largest jump in speed {j:.2f} m/s")
r = max(R.values(), key=lambda d: d["rock"]); say("N8", r["rock"] <= .01, f"in rock at most {100 * r['rock']:.1f} % of the time ({r['run']})")
b = max(d["bent"] for d in N + C); q = max(d["high"] for d in N + C); say("N12", b <= 60 and q <= .12, f"asleep in the shade no body is bent more than {b:.0f} degrees from head to tail, none hangs more than {q:.2f} m off the line of the sand")
M = runs("none", night="1"); holes = [sum("hole" in e[2] and e[1] == s for e in d["events"]) for d in M for s in (OLD, SMALL, CUR)]; say("N9", M and min(holes) >= 2 and all(at(d, "asleep again", s) for d in M for s in (OLD, SMALL, CUR)), f"by night each searches {min(holes)} holes or more, all come home, the last after {max(max(at(d, 'asleep again') or [1e9]) for d in M):.0f} s")
if G:
    acts = {w: sorted({str(x[2]).split("/")[1] for x in G[w]["events"] if x[1] == "clip" and str(x[2]).startswith("nurse_shark/")}) for w in G}; t0 = min([x[0] for x in G["rushed"]["events"] if x[1] == "clip"] + [1e9]); say("N10", len(acts["calm"]) >= 3 and t0 >= 60, f"filmed calm {acts['calm']}; one who rushes films nothing before {t0:.0f} s")
    o = max(g["off"] for g in G.values()); say("N11", all(g["lives_ms"] - g["atlas_ms"] < 1 for g in G.values()) and o <= .1, f"the level's animals take {max(g['lives_ms'] - g['atlas_ms'] for g in G.values()):.2f} ms a tick, with her bubbles, sand, sky and Atlas {max(g['plug_ms'] for g in G.values()):.2f} (the three sharks' minds {max(d['ms'] for d in R.values()):.2f}); drawn bodies off by {o:.2f} m at most")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
