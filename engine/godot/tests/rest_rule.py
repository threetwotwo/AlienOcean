"""White space: how a visit alternates between busy and calm. Gary, 22 Dec 2026: "white spaces are important too, for contemplation and rest between more
complex areas". Before this every grey level had the opposite rule (never 12 s without an animal), and it filled the places that should rest.
Reads "rest" of a run (tests/test_grey_garden.gd, once a second: [t, kinds of animals, separate things] within 18 m of her with nothing in between).
Calm = one kind at most and four things at most. A gap under 4 s joins its neighbours. Numbers with * are our own guess; plans/open_world_map/WHITE_SPACE.md.
Usage as a script: rest_rule.py name=run.json ..."""
import json, sys
KINDS, THINGS, JOIN, REST, BUSY = 1, 4, 4, 12, 90      # s: a calm stretch counts from REST*, a busy one may last BUSY*

def stretches(rest):
    """[[calm?, from, to], ...] over the visit"""
    out = []
    for t, k, n in rest:
        c = k <= KINDS and n <= THINGS
        if out and out[-1][0] == c: out[-1][2] = t
        else: out.append([c, out[-1][2] if out else 0.0, t])
    while len(out) > 1:
        i = min(range(len(out)), key=lambda q: out[q][2] - out[q][1])
        if out[i][2] - out[i][1] >= JOIN: break
        a, b = max(i - 1, 0), min(i + 1, len(out) - 1); out[a:b + 1] = [[not out[i][0], out[a][1], out[b][2]]]
    return out

def measure(run):
    s = stretches(run["rest"]); calm = [q for q in s if q[0] and q[2] - q[1] >= REST]; busy = max([q[2] - q[1] for q in s if not q[0]] or [0])
    return {"stretches": s, "calm": calm, "longest_busy": busy, "share": sum(q[2] - q[1] for q in calm) / max(run["secs"], 1)}

def calm_in(run, a, b):
    """longest calm stretch, s, inside the time a..b"""
    return max([min(q[2], b) - max(q[1], a) for q in stretches(run["rest"]) if q[0]] or [0])

if __name__ == "__main__":
    for q in sys.argv[1:]:
        n, f = q.split("="); m = measure(json.load(open(f))); print(n, "longest busy %.0f s, calm %.0f %% of the visit:" % (m["longest_busy"], 100 * m["share"]), " ".join("%s %.0f-%.0f" % ("calm" if c else "BUSY", a, b) for c, a, b in m["stretches"]))
