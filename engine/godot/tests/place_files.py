#!/usr/bin/env python3
"""Every wall, floor and stone tile a place's record names is in the lock (28 Dec 2026).

A merge dropped the First Cave's stone tile (canyons/eaten_c.png, eaten_n.png) from assets.lock.json. fetch_assets.py said "0 missing",
the level loaded, and the cave's rock was drawn without its stone. A record names its walls and tiles by parts ("dir" + part, "stone" +
_c.png), so a search for whole paths does not find them; this puts them together as blockout_level.gd _ledges does.

Usage: python3 tests/place_files.py [--lock FILE] [--fault]     (from engine/godot; --fault takes one tile out of the lock: must fail)
"""
import argparse, glob, json, os, re, subprocess, sys

a = argparse.ArgumentParser(); a.add_argument("--lock", default="../../assets.lock.json"); a.add_argument("--fault", action="store_true"); a = a.parse_args()
have = {e["path"].removeprefix("engine/godot/") for e in json.load(open(a.lock))["files"]}
have |= set(subprocess.run(["git", "ls-files", "assets"], capture_output=True, text=True, check=True).stdout.split("\n"))


def named(q):
    """All files one "ledges" block asks for, by its own naming."""
    d = q["dir"].rstrip("/"); stone = q.get("stone", d).rstrip("/")
    out = [f"{stone}/stone_{k}.png" for k in "cn"]
    out += [f"{stone}/{o['stone']}_{k}.png" for o in q.get("other", []) for k in "cn"]
    return out + [f"{d}/{p}{s}.res" for p in q["parts"] for s in ("", "_shade", "_col")]


def ledges(x):
    if isinstance(x, dict):
        if "dir" in x and isinstance(x.get("parts"), list) and all(isinstance(p, str) for p in x["parts"]): yield x
        for v in x.values(): yield from ledges(v)
    elif isinstance(x, list):
        for v in x: yield from ledges(v)


bad, seen, planted = [], 0, False
for f in sorted(glob.glob("sandboxes/*/*.json")):
    text = open(f).read(); want = {p for q in ledges(json.loads(text)) for p in named(q)}
    want |= {p for p in re.findall(r'"(res://assets/[^"\s]+\.[a-z0-9]+)"', text)}
    if a.fault and not planted:
        tile = next((p for p in sorted(want) if p.endswith("_c.png")), None)
        if tile: have.discard(os.path.normpath(tile[6:])); planted = True
    seen += len(want); bad += [f"{f} names {p}" for p in sorted(want) if os.path.normpath(p[6:]) not in have]      # (a record may step sideways: coral_trees/../coral_trees_bed_r4)
for b in bad: print("FAIL", b)
print(f"PLACE FILES {seen} named by {len(glob.glob('sandboxes/*/*.json'))} records, {len(bad)} not in the lock")
sys.exit(1 if bad else 0)
