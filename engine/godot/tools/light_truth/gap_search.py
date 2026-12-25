#!/usr/bin/env python3
"""Where the broad gaps of sun must lie so that every named thing of a level stands in the sun or in the shade at its moment.
  python3 tools/light_truth/gap_search.py sandboxes/calm_garden/profile.json [SEED] [--sun -0.55,-0.50,0.67]
Reads the profile's "sun_on" and "sun_off" ([x right, y away, m over the sea, s from, s to]) and prints cloud_at, cloud_m, cloud_t with what each
thing gets (1 = full sun). --sun: the sun in the level's frame, in the air, as place_keyframe.gd prints it. About a minute a seed; try a few.
The waves are read from look/sun_map.gdshader, the edge from the level's light ("cloud_edge"; left out = the shader's own). tests/test_level_light.gd T12 checks the result; a new goal = add it there, search again."""
import json, re, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parents[2]
CODE = (HERE / "look/sun_map.gdshader").read_text()
WAVES = np.array([[float(v) for v in m] for m in re.findall(r"vec3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)", CODE.split("const vec3 C[5]")[1].split(";")[0])])
LOW, HIGH = (float(v) for v in re.search(r"cloud_edge = vec2\((-?[\d.]+), (-?[\d.]+)\)", CODE).groups())


def slant(sun):
    """metres to the side for each metre of depth, under water"""
    flat = np.hypot(sun[0], sun[1]) / np.linalg.norm(sun) / 1.33
    return np.array(sun[:2]) / np.hypot(sun[0], sun[1]) * flat / np.sqrt(1 - flat * flat)


def gap(d, m, dt):
    d = d / m[:, None]
    x = np.cos(2 * np.pi * (WAVES[:, 0] * d[:, 0, None] - WAVES[:, 1] * d[:, 1, None] - WAVES[:, 2] * dt[:, None] / 1000)).sum(-1) / len(WAVES)
    u = np.clip((x - LOW) / (HIGH - LOW), 0, 1)
    return u * u * (3 - 2 * u)


def main():
    global LOW, HIGH
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    sun = [float(v) for v in sys.argv[sys.argv.index("--sun") + 1].split(",")] if "--sun" in sys.argv else [-0.55, -0.50, 0.67]
    args = [a for a in args if "," not in a]
    rng = np.random.default_rng(int(args[1]) if len(args) > 1 else 0)
    profile = json.loads(Path(args[0]).read_text()); level = profile["sun"]
    light = json.loads((HERE / f"world_dress/light/{profile['light']}.json").read_text())["sun"] if "light" in profile else {}
    LOW, HIGH = level.get("cloud_edge", light.get("cloud_edge", [LOW, HIGH]))
    side = slant(sun); depth = float(level["cloud_at"][2])
    spots = lambda key: [(np.array(q[:2]) - side * (q[2] - depth), t) for q in level.get(key, []) for t in sorted({q[3], q[4]})]
    on, off = spots("sun_on"), spots("sun_off")

    def score(p):   # p: rows of x, y, m apart, s
        a = np.stack([gap(q - p[:, :2], p[:, 2], t - p[:, 3]) for q, t in on], 1)
        b = np.stack([gap(q - p[:, :2], p[:, 2], t - p[:, 3]) for q, t in off], 1) if off else np.zeros((len(p), 1))
        return 2.0 * a.min(1) + a.mean(1) - 0.8 * b.max(1) - 0.5 * b.mean(1), a, b

    keep = []
    for _ in range(40):
        p = rng.uniform([-60, -60, 6.5, 0], [60, 60, 14, 1000], (60000, 4)); v = score(p)[0]; i = v.argsort()[-20:]; keep.append(np.c_[v[i], p[i]])
    best = np.concatenate(keep); best = best[best[:, 0].argsort()[-60:], 1:]
    for step in (2, 0.8, 0.3, 0.1):
        p = np.concatenate([best, (best[:, None] + rng.normal(size=(len(best), 1500, 4)) * step * [1, 1, 0.3, 4]).reshape(-1, 4)])
        p[:, 2] = p[:, 2].clip(6.5, 14); best = p[score(p)[0].argsort()[-60:]]
    p = best[-1:].round(2); v, a, b = score(p)
    print('"cloud_at": [%.2f, %.2f, %.1f], "cloud_t": %.2f, "cloud_m": %.2f   score %.2f' % (p[0, 0], p[0, 1], depth, p[0, 3] % 1000, p[0, 2], v[0]))
    print("in the sun  ", a[0].round(2)); print("in the shade", b[0].round(2))


main()
