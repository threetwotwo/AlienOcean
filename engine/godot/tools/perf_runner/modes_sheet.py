#!/usr/bin/env python3
"""The enlargers side by side, for Gary's pick (step `modes` of mac_session.sh): the same piece of the picture, dot for dot, from
every enlarger and picture size, with what the frame cost, one row an enlarger and one column a size.
Usage: modes_sheet.py <modes step's folder with results.json> <out folder> [station:x,y ...]     x, y = the piece's middle, 0 to 1
Makes <station>_<n>.jpg for each piece (480 x 360 dots of the screen's own, never scaled)."""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
D, OUT = Path(sys.argv[1]), Path(sys.argv[2])
SPOTS = sys.argv[3:] or ["keyframe_view:0.3,0.6", "keyframe_view:0.65,0.45", "garden_close:0.5,0.6"]
W, H, BAR = 480, 360, 34
NAMES = {"fsr": "FSR 1 + TAA", "fsr2": "FSR 2", "fsr2_smaa": "FSR 2 + SMAA", "metalfx_temporal": "MetalFX (Apple)", "metalfx": "MetalFX flat + TAA"}
res = json.loads((D / "results.json").read_text())
OUT.mkdir(parents=True, exist_ok=True)
font = ImageFont.load_default(20)
n = {}
for spot in SPOTS:
    st, at = spot.split(":"); x, y = map(float, at.split(","))
    rows = [r for r in res["modes"] if r["station"] == st and not r.get("missing")]
    if not rows: print("no pictures of", st); continue
    own = res["render_scale"] if "render_scale" in res else 0.42
    cell = {("fsr", round(own, 2)): ("today", sum(r["own_ms"] for r in rows) / len(rows), next(f for f in (D / f"{st}_today.png", D / f"{st}.png") if f.exists()))}
    for r in rows: cell[(r["mode"], round(r["scale"], 2))] = ("", r["ms"], D / f"{st}_{r['mode']}_{r['scale']:.2f}.png")
    kinds = [k for k in NAMES if any(c[0] == k for c in cell)]; sizes = sorted({c[1] for c in cell})
    sheet = Image.new("RGB", (W * len(sizes), (H + BAR) * len(kinds)), "black"); dr = ImageDraw.Draw(sheet)
    for (k, s), (tag, ms, f) in cell.items():
        if not f.exists(): print("missing", f.name); continue
        im = Image.open(f).convert("RGB"); w, h = min(W, im.width), min(H, im.height)
        l, t = [int(min(max(c * full - part / 2, 0), full - part)) for c, full, part in ((x, im.width, w), (y, im.height, h))]
        px, py = sizes.index(s) * W, kinds.index(k) * (H + BAR)
        sheet.paste(im.crop((l, t, l + w, t + h)), (px, py + BAR))
        dr.text((px + 8, py + 5), f"{NAMES[k]}, {s * 100:.0f} % a side, {ms:.0f} ms{' = ' + tag if tag else ''}", fill="white", font=font)
    n[st] = n.get(st, 0) + 1; f = OUT / f"{st}_{n[st]}.jpg"; sheet.save(f, quality=92); print(f, sheet.size)
