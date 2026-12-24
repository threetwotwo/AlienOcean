"""A row where the skin bows: a cell whose edge cuts a chord deep under the form gets a row of its own along the swell.

The template has a fixed number of columns. A big eye takes more of them, and on a head where its block ends one column above the gill's lower leg no
column is left between the two: one cell spans the whole lower cheek, its middle a hundredth of the fish's length under the skin (bluestripe snapper with
its living eye). The cheek is flat there from afar, and the shade bake, whose rays start just outside the cage, starts inside the fish and paints a black
patch (blender/export_glb.py). The columns' places are the gill's and the eye's to give; the missing row is put in where it is missing.

A strip of cells that share their long edges is cut along those edges, at the point of each that stands farthest from its chord, and closes in a triangle
at both ends, as an edge loop is ended by hand."""
import numpy as np

SAG = 0.005            # DEFAULT (SL): the deepest a cell's edge may cut under the skin: under half of what the bake's rays clear (blender/export_glb.py, 0.012)
SAMPLES = 15           # points along an edge at which the skin is read


def bow(form, a, b):
    """the skin over the chord between two chart points [(x, theta)]: (depth of the chord's deepest point under the loft, the share of the way there)."""
    s = np.linspace(0, 1, SAMPLES + 2); x = a[0] + (b[0] - a[0]) * s; t = a[1] + (b[1] - a[1]) * s; P = np.asarray(form.loft_point(x, t), float)
    way = P[-1] - P[0]; L = float(np.linalg.norm(way)); q = P - P[0]; u = way / max(L, 1e-12); d = np.linalg.norm(q - (q @ u)[:, None] * u, axis=1)
    k = int(np.argmax(d)); return float(d[k]), float(s[k])


def close(B, sag=None):
    """cut the skin's bowed edges. Writes B.spans, the vertices added. Edges that carry a crease or touch the tail's
    welded edge stay whole."""
    sag = SAG if sag is None else sag; mesh, form = B.mesh, B.form; uv, B.spans = mesh.vuv, []
    edge = lambda f: [frozenset((f[i], f[(i + 1) % len(f)])) for i in range(len(f))]
    tags = {}
    for f, t in zip(mesh.faces, mesh.ftag):
        for e in edge(f): tags.setdefault(e, []).append(t)
    held = {frozenset(map(int, e)) for e in B.sharp}; tail = set(map(int, B.tail_ring)); cut = {}
    for e, t in tags.items():
        if t != ['body', 'body'] or e in held or e & tail: continue
        a, b = sorted(e); A, C = uv[a], uv[b]
        if not np.isfinite([*A, *C]).all(): continue
        if abs(A[1] - C[1]) > np.pi: A, C = ((x, th + 2 * np.pi * (th < np.pi)) for x, th in (A, C))      # the back's midline is 0 to the left flank and a full turn to the right one
        d, s = bow(form, A, C)
        if d > sag: cut[e] = (d, A, C, s)
    # a cell is cut through (two opposite edges) or ended (one): where two edges that meet are bowed, the shallower stays whole
    for f, t in zip(mesh.faces, mesh.ftag):
        E = edge(f); n = len(f)
        for i in range(n):
            p, q = E[i], E[(i + 1) % n]
            if p in cut and q in cut: cut.pop(min((p, q), key=lambda e: cut[e][0]))
    new = {}
    for e, (_, A, C, s) in cut.items():
        x, th = (A[k] + (C[k] - A[k]) * s for k in (0, 1)); new[e] = mesh.add_v(form.loft_point(np.array(x), np.array(th)), x, th); B.spans.append(new[e])
    faces, ftag = [], []
    for f, t in zip(mesh.faces, mesh.ftag):
        E = edge(f); n = len(f); at = [i for i in range(n) if E[i] in new]
        if not at: parts = [f]
        else:
            i = at[0]; f = list(f[i:]) + list(f[:i]); m = new[E[i]]                       # the cut edge first: f[0] - m - f[1]
            if len(at) == 2: k = new[E[at[1]]]; parts = [[f[0], m, k, f[3]], [m, f[1], f[2], k]]
            elif n == 4: parts = [[m, f[1], f[2]], [f[0], m, f[2], f[3]]]
            else: parts = [[f[0], m, f[2]], [m, f[1], f[2]]]
        for p in parts: faces.append(p); ftag.append(t)
    mesh.faces, mesh.ftag = faces, ftag
