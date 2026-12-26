#!/usr/bin/env python3
"""Fetch the big files listed in assets.lock.json from the project files into the checkout, md5-checked.

Test audit 28 Nov 2026: cloud test runs and shot tools ran without the lagoon pieces, sand textures and fish export (they are
kept out of git), so the test level fell back to its stand-in floor and pictures showed an empty sea. This puts them in place.

Usage: python3 tools/fetch_assets.py [--root /mnt/project-files] [--check] [--relock PREFIX] [--only PREFIX]
  --check   only report missing or wrong files (exit 1 if any), copy nothing.
  --relock PREFIX   rewrite md5 and bytes in assets.lock.json for every entry whose path starts with PREFIX from the copy IN
            THE STORE, then exit. Use it after uploading: the project files store re-encodes PNGs on upload (same pixels,
            different bytes; 28-29 Nov look refs), so an md5 taken from the local file never matches what fetch reads.
A store is written like "project files assets/world/lagoon_keyframe/": the part after "project files " is a folder under --root.
Files already present with the right md5 are left alone. A PNG whose store copy only gained the store's C2PA provenance chunk
(caBX) is written without it, md5-checked against the lock. Exit 0 = every file present and matching.
"""
import argparse, hashlib, json, os, shutil, struct, tarfile, sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def md5(p):
    h = hashlib.md5()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def png_without_provenance(p):
    """The PNG's bytes with every C2PA provenance chunk (caBX) removed, or None if p is not a PNG or has none.

    13 Dec 2026 (fish thread, lever b): the project files store adds a C2PA chunk to every PNG uploaded to it (same pixels, +5770
    bytes), so a lock md5 taken from the maker's file never matched the store copy; fetch refused the file, the far LOD atlas was
    missing and the wrasse's LOD1/LOD2 drew white (glTF default albedo). Removing that chunk gives the maker's bytes back exactly
    (checked on all six caranx_melampygus_nemo and thalassoma_lunare far atlases)."""
    with open(p, "rb") as fh:
        b = fh.read()
    if b[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    out, i, cut = [b[:8]], 8, False
    while i + 8 <= len(b):
        n, t = struct.unpack(">I4s", b[i:i + 8])
        if t == b"caBX":
            cut = True
        else:
            out.append(b[i:i + 12 + n])
        i += 12 + n
    return b"".join(out) if cut else None


def from_pack(packs, pack, f):
    """The bytes of a locked file that the store holds inside one .tar (23 Dec 2026, reef thread: a coral library is 600 small files, and the
    project files may hold 50,000). The lock still has one line and one md5 a file; "store" names the pack, and the member is the end of "path"
    from the folder named like the pack: reef/lib_x.tar holds lib_x/meshes/a.res.
    A set of pieces that the game reads from a shared folder has no such folder in its path: pillars_v212.tar holds pillars_v212/<file name>."""
    if pack not in packs:
        if not os.path.exists(pack): return None
        packs[pack] = tarfile.open(pack)
    top = "/" + os.path.basename(pack)[:-len(".tar")] + "/"
    member = f["path"].split(top, 1)[1] if top in f["path"] else os.path.basename(f["path"])
    try:
        return packs[pack].extractfile(top[1:] + member).read()
    except KeyError:
        return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default="/mnt/project-files")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--relock", default="")
    ap.add_argument("--only", default="", help="only the files whose path starts so")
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
    packs = {}
    for f in [f for f in lock["files"] if f["path"].startswith(a.only)]:
        dst = os.path.join(REPO, f["path"])
        if os.path.exists(dst) and md5(dst) == f["md5"]:
            ok += 1
            continue
        store = f["store"]
        if store.startswith("project files "):
            store = store[len("project files "):]
        if store.endswith(".tar") and not a.check:
            raw = from_pack(packs, os.path.join(a.root, store), f)
            if raw is None or hashlib.md5(raw).hexdigest() != f["md5"]:
                print("%s %s (pack %s)" % ("MISSING" if raw is None else "MD5 MISMATCH", f["path"], store))
                bad += 1
                continue
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, "wb") as fh:
                fh.write(raw)
            copied += 1
            continue
        src = os.path.join(a.root, store, os.path.basename(f["path"]))
        if a.check or not os.path.exists(src):
            print("MISSING %s%s" % (f["path"], "" if a.check else " (no source at %s)" % src))
            bad += 1
            continue
        if md5(src) != f["md5"]:
            # the store's provenance chunk (see png_without_provenance): the maker's bytes back, md5-checked
            raw = png_without_provenance(src)
            if raw is not None and hashlib.md5(raw).hexdigest() == f["md5"]:
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                with open(dst, "wb") as fh:
                    fh.write(raw)
                copied += 1
                continue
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
