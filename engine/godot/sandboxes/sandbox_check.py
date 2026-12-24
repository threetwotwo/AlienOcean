#!/usr/bin/env python3
"""Sandbox checks SB1-SB3 (sandboxes/README.md). Usage: python3 sandboxes/sandbox_check.py [--run] [--strict] [--selftest]
SB1 one-way references, SB2 no copied core code, SB3 (with --run and GODOT set) each registered sandbox's test passes.
Warn-only until 18 Dec 2026 unless --strict. --selftest plants a copied function and a back-reference; both must be caught."""
import hashlib, json, os, re, subprocess, sys, tempfile, shutil, datetime

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)                     # engine/godot
SHARED = ["core", "adapters", "look"]
STRICT_FROM = datetime.date(2026, 12, 18)

def gd_files(base):
    for d, _, fs in os.walk(base):
        if "/." in d or "/third_party" in d: continue
        for f in fs:
            if f.endswith((".gd", ".gdshader", ".gdshaderinc", ".tscn")): yield os.path.join(d, f)

def sb1(root):
    bad = []
    reg = os.path.join(root, "sandboxes", "registry.json")      # a test may name the sandbox it tests: its file name holds the id
    ids = [q["id"] for q in json.load(open(reg))["sandboxes"]] if os.path.exists(reg) else ["aquarium"]
    own = {f for q in json.load(open(reg))["sandboxes"] for f in q.get("files", [])} if os.path.exists(reg) else set()      # tests and makers of one sandbox whose names don't hold its id: the registry says whose they are; never game code
    for f in gd_files(root):
        rel = os.path.relpath(f, root)
        if rel.startswith("sandboxes" + os.sep) or (rel.startswith("tests" + os.sep) and any(i in rel for i in ids)): continue
        if rel.startswith("tests" + os.sep) and os.path.basename(rel).startswith("test_") and "sandbox" in rel: continue
        if rel in own and rel.startswith(("tests" + os.sep, "tools" + os.sep)): continue
        for i, line in enumerate(open(f, errors="ignore"), 1):
            if "res://sandboxes/" in line and not line.lstrip().startswith("##"): bad.append(f"{rel}:{i}")
    return bad

FUNC = re.compile(r"^(static\s+)?func\s+\w+.*?:\s*$|^(vec\d|float|int|void|bool|mat\d)\s+\w+\s*\(.*\)\s*\{\s*$")

def bodies(f):
    """normalised bodies of functions with >= 4 lines (gdscript indentation or glsl braces)"""
    lines = open(f, errors="ignore").read().split("\n"); out = []
    i = 0
    while i < len(lines):
        if FUNC.match(lines[i].strip()) and not lines[i].startswith(("\t", " ")):
            j = i + 1; body = []
            while j < len(lines) and (lines[j].startswith(("\t", " ")) or lines[j].strip() in ("", "}")):
                s = re.sub(r"#.*|//.*", "", lines[j]).strip()
                if s: body.append(re.sub(r"\s+", " ", s))
                j += 1
            if len(body) >= 4: out.append((i + 1, hashlib.md5("\n".join(body).encode()).hexdigest()))
            i = j
        else: i += 1
    return out

def sb2(root):
    shared = {}
    for d in SHARED:
        for f in gd_files(os.path.join(root, d)):
            for ln, h in bodies(f): shared.setdefault(h, f"{os.path.relpath(f, root)}:{ln}")
    bad = []
    for f in gd_files(os.path.join(root, "sandboxes")):
        for ln, h in bodies(f):
            if h in shared: bad.append(f"{os.path.relpath(f, root)}:{ln} copies {shared[h]}")
    return bad

def sb3(root):
    g = os.environ.get("GODOT")
    if not g: return None
    reg = json.load(open(os.path.join(root, "sandboxes", "registry.json")))
    bad = []
    for s in reg["sandboxes"]:
        t = os.path.join(root, s["test"])
        if not os.path.exists(t): bad.append(f"{s['id']}: no test {s['test']}"); continue
        r = subprocess.run(["bash", t], cwd=root, capture_output=True, text=True)
        if r.returncode != 0: bad.append(f"{s['id']}: {s['test']} failed")
    return bad

def report(root, run):
    res = {"SB1": sb1(root), "SB2": sb2(root)}
    if run: res["SB3"] = sb3(root)
    return res

def selftest():
    tmp = tempfile.mkdtemp()
    try:
        for d in SHARED + ["sandboxes/x", "scenes"]: os.makedirs(os.path.join(tmp, d), exist_ok=True)
        body = "func f(a):\n\tvar b = a + 1\n\tvar c = b * 2\n\tvar d = c - 3\n\treturn d\n"
        open(os.path.join(tmp, "core", "m.gd"), "w").write(body)
        open(os.path.join(tmp, "sandboxes", "x", "s.gd"), "w").write("# copy\n" + body)
        open(os.path.join(tmp, "scenes", "g.gd"), "w").write('const S := preload("res://sandboxes/x/s.gd")\n')
        r = report(tmp, False)
        ok = len(r["SB1"]) == 1 and len(r["SB2"]) == 1
        os.remove(os.path.join(tmp, "scenes", "g.gd")); open(os.path.join(tmp, "sandboxes", "x", "s.gd"), "w").write("func g():\n\tpass\n")
        r2 = report(tmp, False)
        ok = ok and not r2["SB1"] and not r2["SB2"]
        print("sandbox_check selftest", "PASS (planted copy + back-reference caught, clean tree clean)" if ok else f"FAIL {r} {r2}")
        return 0 if ok else 1
    finally: shutil.rmtree(tmp)

if __name__ == "__main__":
    if "--selftest" in sys.argv: sys.exit(selftest())
    res = report(ROOT, "--run" in sys.argv)
    strict = "--strict" in sys.argv or datetime.date.today() >= STRICT_FROM
    fails = 0
    for k, v in res.items():
        if v is None: print(f"SKIP {k} (set GODOT to run)"); continue
        print(f"{'PASS' if not v else ('FAIL' if strict else 'WARN')} {k} {len(v)}" + ("".join(f"\n  {x}" for x in v[:10])))
        fails += bool(v)
    sys.exit(1 if (fails and strict) else 0)
