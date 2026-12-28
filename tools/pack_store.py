#!/usr/bin/env python3
"""Put the loose files of one store folder into a few .tar stores, so that the project files hold ten entries instead of a thousand
(they hold at most 50,000; 28 Dec 2026, storage thread).

Usage: python3 tools/pack_store.py --store assets/world/lagoon_keyframe/style_nemo/ --name loose_dec28 --out /tmp/packs [--root /mnt/project-files]
       [--max-mb 260] [--write-lock]
Takes every entry of assets.lock.json whose store is exactly that folder, in path order, and writes <out>/<store><name>_01.tar, _02.tar ...
Each member is <name>_01/<file name>, the layout tools/fetch_assets.py reads. The bytes in a pack are checked against the lock's md5
(a PNG that the store stamped gets its own bytes back); one wrong or missing file stops the run before anything is written to the lock.
--write-lock changes only the "store" of those entries. The loose files are never touched here: move them only when no open branch, and no
pinned build, still carries the old lock."""
import argparse, hashlib, io, json, os, sys, tarfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fetch_assets import REPO, png_without_provenance

PRE = "project files "


def locked_bytes(src, want):
    """The file's bytes as the lock names them, or None."""
    if not os.path.exists(src): return None
    with open(src, "rb") as fh: raw = fh.read()
    if hashlib.md5(raw).hexdigest() == want: return raw
    raw = png_without_provenance(src)
    return raw if raw is not None and hashlib.md5(raw).hexdigest() == want else None


def groups(files, max_bytes):
    out, size = [[]], 0
    for f in files:
        if out[-1] and size + f["bytes"] > max_bytes: out.append([]); size = 0
        out[-1].append(f); size += f["bytes"]
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default="/mnt/project-files")
    ap.add_argument("--store", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--max-mb", type=float, default=260)
    ap.add_argument("--write-lock", action="store_true")
    a = ap.parse_args()
    store = a.store.rstrip("/") + "/"
    lock_path = os.path.join(REPO, "assets.lock.json")
    with open(lock_path) as fh: lock = json.load(fh)
    files = sorted((f for f in lock["files"] if f["store"].removeprefix(PRE) == store), key=lambda f: f["path"])
    names = [os.path.basename(f["path"]) for f in files]
    if not files: sys.exit("no entries with store " + store)
    twice = sorted({n for n in names if names.count(n) > 1})
    if twice: sys.exit("two locked files share a name, a pack can hold only one: " + ", ".join(twice[:5]))
    os.makedirs(os.path.join(a.out, store), exist_ok=True)
    bad = []
    for i, group in enumerate(groups(files, a.max_mb * 1e6), 1):
        top = "%s_%02d" % (a.name, i)
        with tarfile.open(os.path.join(a.out, store, top + ".tar"), "w") as tf:
            for f in group:
                raw = locked_bytes(os.path.join(a.root, store, os.path.basename(f["path"])), f["md5"])
                if raw is None: bad.append(f["path"]); continue
                m = tarfile.TarInfo(top + "/" + os.path.basename(f["path"])); m.size = len(raw)
                tf.addfile(m, io.BytesIO(raw))
                f["store"] = PRE + store + top + ".tar"
        print("PACK %s%s.tar: %d files, %.0f MB" % (store, top, len(group), sum(f["bytes"] for f in group) / 1e6), flush=True)
    if bad: sys.exit("NOT PACKED, missing or not the locked bytes: %d, e.g. %s" % (len(bad), ", ".join(bad[:5])))
    if a.write_lock:
        with open(lock_path, "w") as fh: json.dump(lock, fh, indent=1); fh.write("\n")
        print("LOCK store changed for %d entries" % len(files))


if __name__ == "__main__":
    main()
