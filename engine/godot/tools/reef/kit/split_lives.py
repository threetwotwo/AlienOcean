#!/usr/bin/env python3
"""split_lives.py 0.1.0 (hero corals thread, 24 Dec 2026): the places of one coral shared among several colonies of its kind, so that no coral stands beside its twin (Gary 24 Dec: "They look copy").
usage: split_lives.py <scene.json> <lives.json> <out scene.json> <out list.json>
lives.json: {scene piece: [{"piece": .., "fit": .., "start_m_at_scale_1": [..], "triangles": [..]}, ..]}. Each place takes the colony least seen round it (weight 1 / distance squared), ties go to the
one used least; the same scene always gives the same answer. Places, turns and sizes stay as they were set. The colonies come out as pieces named <scene piece>~0, ~1 .."""
import json, sys
import numpy as np

s, L = (json.load(open(p)) for p in sys.argv[1:3]); out, names = [], {}
for p in s["pieces"]:
    v = L.get(p["piece"])
    if not v or not p["places"]: out.append(p); continue
    X = np.array([[m[3], m[7], m[11]] for m in p["places"]]); own = np.full(len(X), -1); used = np.zeros(len(v)); d = ((X[:, None] - X[None]) ** 2).sum(-1) + 1e-4
    for i in np.argsort(X[:, 0] + .37 * X[:, 1]):
        w = np.array([(1 / d[i][own == k]).sum() for k in range(len(v))]) + 1e-3 * used; own[i] = int(w.argmin()); used[own[i]] += 1
    np.fill_diagonal(d, np.inf); near = d.argmin(1); print(p["piece"], len(X), "places,", used.astype(int).tolist(), "twins side by side: %d" % (own[near] == own).sum())
    for k, q in enumerate(v): n = "%s~%d" % (p["piece"], k); names[n] = q; pl = [m for m, o in zip(p["places"], own) if o == k]; out.append({**p, "piece": n, "places": pl, "count": len(pl)})
s["pieces"] = out; json.dump(s, open(sys.argv[3], "w")); json.dump(names, open(sys.argv[4], "w"), indent=1)
