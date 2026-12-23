#!/usr/bin/env python3
"""One row of the key frame's cost table from a picture run (60 fps thread, 22 Dec 2026).

tools/coherence_shots.gd writes cost.json beside its pictures: what each view takes to draw. This adds a run to the table as a new row and
says whether it costs more than the row above. Counts depend on the picture's size, so every row must be shot at 1440 x 810
(or 960 x 540 with AO_COH_SS=1.5) with the same settle frames.

  cost_row.py <run folder or cost.json> <COST.md> --step "what changed" --sha <commit> [--views key,r137_garden_003] [--dry]
Exit: 0 = no view dearer than the last row (2 % slack), 1 = a view is dearer, 2 = a view is missing.
"""
import argparse, json, os, sys

COLS = [("main_tris", "camera"), ("shadow_tris", "shadow"), ("main_draws", "draws"), ("shadow_draws", "shadow draws")]
SLACK = 1.02


def main():
    a = argparse.ArgumentParser()
    a.add_argument("run"); a.add_argument("table"); a.add_argument("--step", required=True); a.add_argument("--sha", required=True)
    a.add_argument("--views", default="key,r137_garden_003"); a.add_argument("--dry", action="store_true")
    a = a.parse_args()
    cost = json.load(open(os.path.join(a.run, "cost.json") if os.path.isdir(a.run) else a.run))
    views = a.views.split(",")
    miss = [v for v in views if v not in cost]
    if miss:
        print("COST missing views: " + ", ".join(miss)); return 2
    new = [cost[v][k] for v in views for k, _ in COLS]
    text = open(a.table).read() if os.path.exists(a.table) else ""
    if "| step |" not in text:
        text += "| step | commit | " + " | ".join(f"{v}: {n}" for v in views for _, n in COLS) + " |\n|" + "---|" * (2 + len(new)) + "\n"
    lines = text.rstrip("\n").splitlines()      # only the step table: others may stand below it
    at = next(i for i, l in enumerate(lines) if l.startswith("| step |")) + 2
    first = at
    while at < len(lines) and lines[at].startswith("|"): at += 1
    rows = lines[first:at]
    row = f"| {a.step} | {a.sha} | " + " | ".join(f"{x:,}" for x in new) + " |"
    dearer = []
    if rows:
        old = [int(c.strip().replace(",", "")) for c in rows[-1].strip("|").split("|")[2:]]
        for i, (o, n) in enumerate(zip(old, new)):
            if n > o * SLACK:
                dearer.append(f"{views[i // len(COLS)]} {COLS[i % len(COLS)][1]} {o:,} -> {n:,}")
    if not a.dry:
        lines.insert(at, row)
        open(a.table, "w").write("\n".join(lines) + "\n")
    print(row)
    print("COST " + ("DEARER: " + "; ".join(dearer) if dearer else "no higher than the row above" if rows else "first row"))
    return 1 if dearer else 0


if __name__ == "__main__":
    sys.exit(main())
