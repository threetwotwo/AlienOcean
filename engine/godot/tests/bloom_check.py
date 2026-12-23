"""Bloom checks (sandboxes/grey_bloom/PASS.md, B1 to B14) over the runs of tests/run_grey_bloom.sh: python3 tests/bloom_check.py DIR"""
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
gave = lambda r: [a for a in r["at"] if a >= 0]
ev = lambda r, w: [e[0] for e in r["events"] if e[2] == w]
C, F, N = runs("rest"), runs("full"), runs("none")
say("B1", all(not gave(r) for r in F) and all(len(gave(r)) >= 9 for r in N), f"full moon night ({F[0]['dark_h']:.1f} h dark before the moon): {max(len(gave(r)) for r in F)} trees; three nights later ({N[0]['dark_h']:.1f} h): {min(len(gave(r)) for r in N)} or more of {N[0]['trees']}")
a, b = [min(gave(r)) for r in C], [min(gave(r)) for r in N]
say("B2", all(20 <= x <= 90 for x in a) and all(y > x for x, y in zip(a, b)) and C[0]["swell_s"] >= 12, f"she rests: first beads after {[round(x) for x in a]} s, let go {C[0]['swell_s']:.0f} s later; nobody there {[round(x) for x in b]} s")
sp = lambda q: st.median(max(gave(r)) - min(gave(r)) for r in q)
x, y = sp(N), sp(runs("notaste")); say("B3", x <= 180 and y >= 1.4 * x, f"from the first tree to the last {x:.0f} s in the middle case; when they cannot taste each other {y:.0f} s")
eggs = lambda r: min(ev(r, "gives eggs") or [1e9])
ok = sum(0 < r["came"] - eggs(r) <= 240 for r in C); no = sum(r["came"] > 0 for r in runs("nonose"))
say("B4", not any(r["early"] for r in C + N) and ok >= 5 and no <= 2, f"the giant is over the hole {[round(r['came'] - eggs(r)) if r['came'] > 0 else 'never' for r in C]} s after the first eggs, never before; without a nose in {no} of {len(runs('nonose'))}")
L = runs("long"); say("B5", all(r["passes"] >= 3 and 0 < r["gone"] and r["gone"] - r["last_egg"] < 240 for r in L), f"passes through the eggs {[r['passes'] for r in L]}, back on its round {[round(r['gone'] - r['last_egg']) for r in L]} s after the last egg")
W, Q = runs("wait"), runs("rush")
say("B6", all(1.2 <= r["near"] <= 4 and "flees" not in [e[2] for e in r["events"]] for r in W) and all(0 < r["off"] <= 15 and (r["back"] < 0 or r["back"] > 60) for r in Q), f"she waits in the stream: nearest {[round(r['near'], 1) for r in W]} m; she rushes: 20 m off after {[round(r['off']) for r in Q]} s, back after {[round(r['back']) for r in Q]} (-1: not in the run)")
H = runs("rushfish"); say("B7", all(r["out"] >= 0.6 * r["fish"] and r["out_early"] == 0 for r in C) and all(r["home10"] >= 0.8 * r["fish"] for r in H), f"soldierfish that came out {[r['out'] for r in C]} of {C[0]['fish']}, {max(r['out_early'] for r in C)} before the eggs; she rushes in: {[r['home10'] for r in H]} home after 10 s")
h = [min(gave(R[n])) for n in ("rest_1", "hz60_1", "hz120_1")]; j = max(r["jump"] for r in R.values()); say("B8", max(h) - min(h) <= 0.3 and j <= 1.2, f"first beads {[round(v, 1) for v in h]} s at 30, 60, 120 steps a second; largest jump in the giant's speed {j:.2f} m/s")
say("B9", max(r["rock"] for r in R.values()) == 0 and C[0]["free"] >= 0.95, f"the giant in rock {100 * max(r['rock'] for r in R.values()):.1f} % of the time; {100 * C[0]['free']:.0f} % of the branches have free water over them")
q = [x for r in C + N for x in r["told"]]; say("B13", all(r["gmin"] == r["gmax"] == 0.3 for r in F) and all(r["gmax"] > 0.95 and r["gmin"] < 0.15 for r in N) and max(r["quick"] for r in R.values()) <= 0.12,
    f"glow: {F[0]['gmin']:.1f} all through the full moon night; on theirs up to {max(r['gmax'] for r in N):.2f} and down to {min(r['gmin'] for r in N):.2f}, never faster than {max(r['quick'] for r in R.values()):.2f} a second")
say("B14", sum(0 <= x <= 1 for x in q) >= 0.8 * len(q), f"the brightest closed tree is the next to open, or the one after, {100 * sum(0 <= x <= 1 for x in q) / max(1, len(q)):.0f} % of {len(q)} looks")
if G:
    acts = {w: sorted({str(x[2]) for x in G[w]["events"] if x[1] == "clip"}) for w in G}; say("B10", len(acts["calm"]) >= 3 and len(acts["rushed"]) <= 1, f"filmed calm {acts['calm']}; rushed {acts['rushed']}")
    say("B11", all(g["plug_ms"] < 1.0 for g in G.values()), f"the level's animals take {max(g['plug_ms'] for g in G.values()):.2f} ms a tick (the bloom alone {max(r['ms'] for r in C):.2f})")
    say("Y1b", G["calm"]["saw"] and not G["rushed"]["saw"], f"she saw them let go: resting {G['calm']['saw']}, tearing through {G['rushed']['saw']} (so a young tree will stand there only after the first)")
    o = max(g["off"] for g in G.values()); say("B12", o <= 0.1, f"the drawn giant is where its brain is, to {o:.2f} m")
print("ALL PASS" if not bad else f"{bad} FAILED"); sys.exit(bad > 0)
