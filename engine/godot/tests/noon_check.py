"""Cave noon checks (sandboxes/cave_noon/PASS.md, N1 to N11) over the runs of tests/run_cave_noon.sh: python3 tests/noon_check.py DIR"""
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
say("N1", all(a < b < c and c - 0 <= 240 for a, b, c in first), f"they rise after {first[0]} s (old, small, curious); in order in {sum(a < b < c for a, b, c in first)} of {len(N)}")
dark = runs("none", sun="0"); say("N2", all(any(e[1] == s and "the sun" in e[2] for e in d["events"]) for d in N for s in (OLD, SMALL)) and dark and not any(at(d, "the sun is") for d in dark) and all(x[1] == 0 for d in dark for x in d["lie"]), "the old and the small one wake with the sun on their faces; without sun nobody does, and all still lie in their own bed at the end")
nt = runs("none", touch="0"); follow = [min([x for x in at(d, "stirs", CUR) if x > at(d, "rises", SMALL)[0]] + [1e9]) - at(d, "rises", SMALL)[0] for d in nt]; w = [at(d, "stirs", CUR)[0] - at(d, "rises", SMALL)[0] for d in N]
say("N3", nt and min(follow) > 60 and max(w) < 60, f"the curious one stirs {max(w):.0f} s after the small one has left; {min(follow):.0f} s when it cannot feel that")
say("N4", all(x[1] == 1 and x[3] == 0 and x[0].startswith("asleep") for d in N for x in d["lie"]) and max(d["sunny"] for d in N) <= .05, f"at the end all three lie in the shade, no sun on a face; of their backs {100 * max(d['sunny'] for d in N):.0f} % at most ever lay in the sun there")
C = runs("rest"); say("N5", len(C) >= 6 and all(d["near"][CUR] <= 2 and d["near"][SMALL] >= 1.0 and min(d['near'].values()) >= 0.9 and not at(d, "flees") for d in C), f"she hangs still: the curious one to {max(d['near'][CUR] for d in C):.1f} m at worst and never nearer than {min(d['near'][CUR] for d in C):.1f} m, the small one never nearer than {min(d['near'][SMALL] for d in C):.1f} m, the old one {min(d['near'][OLD] for d in C):.1f} m; flights {sum(len(at(d, 'flees')) for d in C)}")
Q = runs("rush"); say("N6", Q and all(0 < d["gone"] <= 8 and 60 <= d["back"] <= 180 for d in Q), f"she rushes in: bed empty after {max(d['gone'] for d in Q):.1f} s, the first asleep again after {min(d['back'] for d in Q):.0f} s")
h = [at(runs("none", hz=z)[0], "stirs")[0] for z in ("30", "60", "120")]; j = max(d["jump"] for d in R.values()); say("N7", max(h) - min(h) <= .2 and j <= 1.2, f"first stirring {h} s; largest jump in speed {j:.2f} m/s")
r = max(R.values(), key=lambda d: d["rock"]); say("N8", r["rock"] <= .01, f"in rock at most {100 * r['rock']:.1f} % of the time ({r['run']})")
b = max(d["bent"] for d in N + C); q = max(d["high"] for d in N + C); say("N12", b <= 60 and q <= .12, f"asleep in the shade no body is bent more than {b:.0f} degrees from head to tail, none hangs more than {q:.2f} m off the line of the sand")
M = runs("none", night="1"); holes = [sum("hole" in e[2] and e[1] == s for e in d["events"]) for d in M for s in (OLD, SMALL, CUR)]; say("N9", M and min(holes) >= 2 and all(at(d, "asleep again", s) for d in M for s in (OLD, SMALL, CUR)), f"by night each searches {min(holes)} holes or more, all come home, the last after {max(max(at(d, 'asleep again') or [1e9]) for d in M):.0f} s")
if G:
    acts = {w: sorted({str(x[2]).split("/")[1] for x in G[w]["events"] if x[1] == "clip" and str(x[2]).startswith("nurse_shark/")}) for w in G}; t0 = min([x[0] for x in G["rushed"]["events"] if x[1] == "clip"] + [1e9]); say("N10", len(acts["calm"]) >= 3 and t0 >= 60, f"filmed calm {acts['calm']}; one who rushes films nothing before {t0:.0f} s")
    o = max(g["off"] for g in G.values()); say("N11", all(g["plug_ms"] < 1 for g in G.values()) and o <= .1, f"the level's animals take {max(g['plug_ms'] for g in G.values()):.2f} ms a tick (the three sharks' minds {max(d['ms'] for d in R.values()):.2f}); drawn bodies off by {o:.2f} m at most")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
