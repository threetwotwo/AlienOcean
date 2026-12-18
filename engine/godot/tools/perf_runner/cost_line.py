#!/usr/bin/env python3
"""Cost line 0.1.0 (60 fps thread, 13 Dec 2026): one comparable line of a build's render cost, made in the cloud, so any
candidate can carry it beside the last Mac-timed build (6e84fa7, 6 Dec: Quality 35.7 ms, Performance 17.5 ms over 10 min swims).

Inputs (written by tools/perf_runner/cost_line.sh): the perf runner's results.json (DRIVER=vulkan: per-pass GPU ms) and the
ws_cost.gd log (ground shader texture reads and noise hashes per floor pixel).
Deterministic columns: main tris, shadow tris, main draws, shadow draws per station, ground reads/hashes per floor pixel.
Relative column: the cloud GPU ms per render step (lavapipe; its proportions differ from the Mac, so only the RATIO to the
baseline's cloud run means anything: a step that grows x1.3 here is worth timing on the Mac).

  cost_line.py make <results.json> <ws_cost.log> --label L --sha S --out cost_line.json
  cost_line.py diff <base cost_line.json> <new cost_line.json> [--md out.md]   (exit 1 when a bar is crossed)
Bars for "diff": main tris +10 %, draws +10 %, shadow tris +10 %, ground hashes +10 %, any step's cloud GPU ms x1.25 and +2 ms.
"""
import argparse, json, re, sys

STEPS_KEEP = 14   # per station, the costliest steps of the baseline/new union


def make(a):
    r = json.load(open(a.results))
    out = {"label": a.label, "sha": a.sha, "stations": {}, "ground": {}}
    for s in r["stations"]:
        g = s.get("geometry", {})
        out["stations"][s["name"]] = {
            "main_tris": g.get("main_tris", s.get("triangles", 0)), "shadow_tris": g.get("shadow_tris", 0),
            "main_draws": g.get("main_draws", s.get("draw_calls", 0)), "shadow_draws": g.get("shadow_draws", 0),
            "cloud_gpu_ms": round(float(s.get("gpu_ms", 0.0)), 2),
            "steps": {k: round(float(v), 2) for k, v in s.get("gpu_passes", {}).items() if k != "_total"}}
    for line in open(a.wscost, errors="replace"):
        m = re.match(r"WSCOST (\S+) floor_px (\d+)% reads mean ([\d.]+) .*hashes mean ([\d.]+)", line)
        if m: out["ground"][m.group(1)] = {"floor_px_pct": int(m.group(2)), "reads": float(m.group(3)), "hashes": float(m.group(4))}
    json.dump(out, open(a.out, "w"), indent=1)
    print("COSTLINE wrote", a.out, "stations", len(out["stations"]), "ground views", len(out["ground"]))


def pct(n, b): return 0.0 if b == 0 else 100.0 * (n - b) / b


def diff(a):
    B = json.load(open(a.base)); N = json.load(open(a.new))
    rows, flags = [], []
    rows.append("# Cost line: %s (%s) vs %s (%s)\n" % (N["label"], N["sha"], B["label"], B["sha"]))
    rows.append("Deterministic counts, then cloud GPU ms per step (lavapipe: compare the ratio only).\n")
    rows.append("| station | main tris | shadow tris | main draws | shadow draws | cloud GPU ms |")
    rows.append("|---|---|---|---|---|---|")
    for st in sorted(set(B["stations"]) & set(N["stations"])):
        b, n = B["stations"][st], N["stations"][st]
        cell = lambda k: "%s -> %s (%+.0f%%)" % (f"{b[k]:,}", f"{n[k]:,}", pct(n[k], b[k]))
        rows.append("| %s | %s | %s | %s | %s | %.0f -> %.0f (x%.2f) |" % (st, cell("main_tris"), cell("shadow_tris"), cell("main_draws"),
                    cell("shadow_draws"), b["cloud_gpu_ms"], n["cloud_gpu_ms"], n["cloud_gpu_ms"] / max(b["cloud_gpu_ms"], 1e-3)))
        for k, lim in (("main_tris", 10), ("shadow_tris", 10), ("main_draws", 10)):
            if pct(n[k], b[k]) > lim: flags.append("%s %s +%.0f%%" % (st, k, pct(n[k], b[k])))
    rows.append("\n| ground view | reads/px | hashes/px |")
    rows.append("|---|---|---|")
    for v in sorted(set(B["ground"]) & set(N["ground"])):
        b, n = B["ground"][v], N["ground"][v]
        rows.append("| %s | %.1f -> %.1f | %.1f -> %.1f (%+.0f%%) |" % (v, b["reads"], n["reads"], b["hashes"], n["hashes"], pct(n["hashes"], b["hashes"])))
        if pct(n["hashes"], b["hashes"]) > 10: flags.append("ground %s hashes +%.0f%%" % (v, pct(n["hashes"], b["hashes"])))
    for st in sorted(set(B["stations"]) & set(N["stations"])):
        bs, ns = B["stations"][st]["steps"], N["stations"][st]["steps"]
        keys = sorted(set(bs) | set(ns), key=lambda k: -max(bs.get(k, 0), ns.get(k, 0)))[:STEPS_KEEP]
        rows.append("\n**%s** cloud GPU ms per step\n\n| step | base | new | ratio |\n|---|---|---|---|" % st)
        for k in keys:
            x, y = bs.get(k, 0.0), ns.get(k, 0.0)
            rows.append("| %s | %.1f | %.1f | %s |" % (k, x, y, "x%.2f" % (y / x) if x > 0.05 else "new"))
            if y > x * 1.25 and y - x > 2.0: flags.append("%s step '%s' %.1f -> %.1f ms (cloud)" % (st, k, x, y))
    rows.append("\n## Over a bar\n" + ("\n".join("- " + f for f in flags) if flags else "- none"))
    text = "\n".join(rows)
    if a.md: open(a.md, "w").write(text + "\n")
    print(text)
    print("COSTLINE %s: %d over a bar" % ("FLAG" if flags else "OK", len(flags)))
    return 1 if flags else 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser(); sp = ap.add_subparsers(dest="cmd", required=True)
    m = sp.add_parser("make"); m.add_argument("results"); m.add_argument("wscost")
    m.add_argument("--label", default=""); m.add_argument("--sha", default=""); m.add_argument("--out", required=True)
    d = sp.add_parser("diff"); d.add_argument("base"); d.add_argument("new"); d.add_argument("--md", default="")
    a = ap.parse_args()
    sys.exit(make(a) if a.cmd == "make" else diff(a))
