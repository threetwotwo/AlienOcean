#!/usr/bin/env python3
"""Fetch the big files listed in assets.lock.json from the project files into the checkout, md5-checked.

Test audit 28 Nov 2026: cloud test runs and shot tools ran without the lagoon pieces, sand textures and fish export (they are
kept out of git), so the test level fell back to its stand-in floor and pictures showed an empty sea. This puts them in place.

Usage: python3 tools/fetch_assets.py [--root /mnt/project-files] [--check] [--relock PREFIX]
  --check   only report missing or wrong files (exit 1 if any), copy nothing.
  --relock PREFIX   rewrite md5 and bytes in assets.lock.json for every entry whose path starts with PREFIX from the copy IN
            THE STORE, then exit. Use it after uploading: the project files store re-encodes PNGs on upload (same pixels,
            different bytes; 28-29 Nov look refs), so an md5 taken from the local file never matches what fetch reads.
A store is written like "project files assets/world/lagoon_keyframe/": the part after "project files " is a folder under --root.
Files already present with the right md5 are left alone. Exit 0 = every file present and matching.
"""
import argparse, hashlib, json, os, shutil, sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def md5(p):
    h = hashlib.md5()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default="/mnt/project-files")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--relock", default="")
    a = ap.parse_args()
    lock_path = os.path.join(REPO, "assets.lock.json")
    lock = json.load(open(lock_path))
    if a.relock:
        n = 0
        for f in lock["files"]:
            if not f["path"].startswith(a.relock): continue
            store = f["store"][len("project files "):] if f["store"].startswith("project files ") else f["store"]
            src = os.path.join(a.root, store, os.path.basename(f["path"]))
            f["md5"], f["bytes"] = md5(src), os.path.getsize(src); n += 1
        with open(lock_path, "w") as fh:
            json.dump(lock, fh, indent=1); fh.write("\n")
        print("RELOCK %d entries under %s from the store" % (n, a.relock))
        sys.exit(0)
    copied = ok = bad = 0
    for f in lock["files"]:
        dst = os.path.join(REPO, f["path"])
        if os.path.exists(dst) and md5(dst) == f["md5"]:
            ok += 1
            continue
        store = f["store"]
        if store.startswith("project files "):
            store = store[len("project files "):]
        src = os.path.join(a.root, store, os.path.basename(f["path"]))
        if a.check or not os.path.exists(src):
            print("MISSING %s%s" % (f["path"], "" if a.check else " (no source at %s)" % src))
            bad += 1
            continue
        if md5(src) != f["md5"]:
            print("MD5 MISMATCH %s (source %s differs from the lock)" % (f["path"], src))
            bad += 1
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)
        copied += 1
    print("ASSETS %d present, %d copied, %d missing or wrong (of %d)" % (ok, copied, bad, len(lock["files"])))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
