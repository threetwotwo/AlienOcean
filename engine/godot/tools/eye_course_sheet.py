"""Eye course, the films and the numbers (light thread, 1 Jan 2027): reads what tools/eye_course.gd wrote.
python3 tools/eye_course_sheet.py DIR CASE [CASE ...] --out OUT --fps 24   ->  OUT/CASE.mp4 (the ways side by side, 2 x 2) and a table: how bright (L*) each way is over time.
What it says of each way: the largest jump between two pictures (L*), how long more than half the picture is near black (L* < 12), how long over 5 % burns (L* > 97), and how often its stops turn round (pumping)."""
import argparse, glob, json, os, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont
NAMES = {"off": "1  No adjusting (today)", "out": "2  Way out only", "both": "3  Both ways, by place", "meter": "4  Both ways, by what she sees"}
def lstar(a):
    a = a / 255.0; lin = np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4); y = lin @ [0.2126, 0.7152, 0.0722]
    return np.where(y > .008856, 116 * np.cbrt(y) - 16, 903.3 * y)
def main():
    p = argparse.ArgumentParser(); p.add_argument("dir"); p.add_argument("cases", nargs="+"); p.add_argument("--out", required=True); p.add_argument("--fps", type=float, default=24); p.add_argument("--nofilm", action="store_true"); o = p.parse_args(); os.makedirs(o.out, exist_ok=True)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 17) if os.path.exists("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf") else ImageFont.load_default(); res = {}
    for c in o.cases:
        ev = {}
        for l in open(f"{o.dir}/{c}.log"):
            if l.startswith("EYE "): q = l.split(); ev.setdefault(q[1], []).append(float(q[4]))
        ways = [w for w in NAMES if w in ev]; n = min(len(glob.glob(f"{o.dir}/{c}/{w}_*.jpg")) for w in ways); ff = None
        L = {w: [] for w in ways}; stat = {w: [] for w in ways}
        for i in range(n):
            ims = [Image.open(f"{o.dir}/{c}/{w}_{i:04d}.jpg").convert("RGB") for w in ways]; W, H = ims[0].size
            for w, im in zip(ways, ims): l = lstar(np.asarray(im.resize((160, 90), Image.BOX), float)); L[w].append(l.mean()); stat[w].append((np.median(l), (l < 12).mean(), (l > 97).mean()))
            if o.nofilm: continue
            sheet = Image.new("RGB", (2 * W + 6, (2 * H + 6) if len(ways) > 2 else H))
            for k, (w, im) in enumerate(zip(ways, ims)): d = ImageDraw.Draw(im); d.text((12, 9), NAMES[w], fill=(255, 255, 255), font=font, stroke_width=2, stroke_fill=(0, 0, 0)); sheet.paste(im, ((k % 2) * (W + 6), (k // 2) * (H + 6)))
            if ff is None: ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{sheet.width}x{sheet.height}", "-r", str(o.fps), "-i", "-", "-c:v", "libx264", "-crf", "21", "-pix_fmt", "yuv420p", "-movflags", "+faststart", f"{o.out}/{c}.mp4"], stdin=subprocess.PIPE)
            ff.stdin.write(sheet.tobytes())
        if ff: ff.stdin.close(); ff.wait()
        print(f"\n{c}: {n} pictures"); res[c] = {}
        for w in ways:
            a = np.array(L[w]); s = np.array(stat[w]); e = np.array(ev[w][:n]); d = np.abs(np.diff(a)); st = np.diff(e); st = st[np.abs(st) > .004]; turns = int((np.sign(st[1:]) != np.sign(st[:-1])).sum()) if len(st) > 1 else 0
            r = {"jump": round(float(d.max()), 1), "jump_at": int(d.argmax()), "black_s": round(float((s[:, 1] > .5).sum() / o.fps), 1), "burn_s": round(float((s[:, 2] > .05).sum() / o.fps), 1), "L_min": round(float(a.min()), 1), "L_max": round(float(a.max()), 1), "stops": [round(float(e.min()), 2), round(float(e.max()), 2)], "turns": turns}
            res[c][w] = r; print(f"  {w:6s}", r)
    json.dump(res, open(f"{o.out}/numbers.json", "w"), indent=1)
main()
