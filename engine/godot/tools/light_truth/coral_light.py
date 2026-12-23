#!/usr/bin/env python3
"""The light on single corals of a scene, followed ray by ray on the processor (no renderer, seconds a coral): what the game's short cuts are measured against, and
which way a place should lie to the sun.

  turn    how much sun the parts that the camera sees catch, for the sun turned round the place (degrees, seen from above, anticlockwise) and at other heights
          (z of the way to the sun, in the water: .83 = 15.1 h, .77 = 15.8 h)
  hollow  the light that falls from one branch to the next: the traced truth beside the game's formula (look/reef_light.gdshaderinc ao_own)

  moment  when the long waves' gathered sun (look/sun_map.gdshader, a level's "sun": "waves", "wave_m") stands on the spots marked + and not on those marked -: seconds of the
          sea's clock (it comes round every 1000 s), best first. A picture is taken at such a moment; nothing in the light is moved for it

  python3 tools/light_truth/coral_light.py turn   PACK_DIR piece[@x,y,z] ... [--turn=-30,0,30] [--z=.83,.77]
  python3 tools/light_truth/coral_light.py hollow PACK_DIR piece[@x,y,z] ...
  python3 tools/light_truth/coral_light.py moment PACK_DIR +face@.45,-.68,1.05 -anemone@-.76,-.1,.38 ... [--turn=30] [--z=.77] [--waves=.2] [--wave_m=3.5] [--depth=6]
PACK_DIR: scene.json (camera, sun, pieces with their places) + mesh/*.glb, as tools/keyframe_stage.gd reads it. @x,y,z picks the place nearest to that point.
Found with it (23 Dec 2026): two thirds of what the camera saw of the garden's left reef lay in its own shade, because the sun stood too far to the side; the hollow
formula is within .011 of the truth on six corals; sun that falls from branch to branch is small (.004 to .027 of the sun straight on)."""
import ctypes, json, os, struct, subprocess, sys, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)); LUM = np.array([.2126, .7152, .0722])
f4 = lambda x: np.ascontiguousarray(x, 'f4')


def library():
    so = os.path.join(tempfile.gettempdir(), 'coral_light_%d.so' % os.getuid()); src = os.path.join(HERE, 'trace.c')
    if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(src):
        subprocess.run(['cc', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-shared', '-fPIC', src, '-o', so, '-lm'], check=True)
    lib = ctypes.CDLL(so); p = np.ctypeslib.ndpointer('f4', flags='C'); i = ctypes.c_int
    lib.light.argtypes = [i, p, p, p, i, p, p, p, i, i, ctypes.c_float, p]
    return lib


def read_glb(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); data = b[28 + n:]

    def column(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype({5126: '<f4', 5121: 'u1', 5123: '<u2', 5125: '<u4'}[a['componentType']])
        c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; at = v.get('byteOffset', 0) + a.get('byteOffset', 0); step = v.get('byteStride', 0) or t.itemsize * c
        x = np.ndarray((a['count'], c), t, data, at, (step, t.itemsize)).astype(float)
        return x / np.iinfo(t).max if a.get('normalized') else x
    V, N, C, I, k = [], [], [], [], 0
    for mesh in j['meshes']:
        for q in mesh['primitives']:
            a = q['attributes']; v = column(a['POSITION']); V.append(v); N.append(column(a['NORMAL']))
            C.append(column(a['COLOR_0'])[:, :3] if 'COLOR_0' in a else np.full_like(v, .4)); I.append(column(q['indices']).astype(int).reshape(-1, 3) + k); k += len(v)
    return [np.vstack(x) for x in (V, N, C, I)]


class Coral:
    def __init__(s, pack, scene, name):
        name, _, at = name.partition('@'); piece = [p for p in scene['pieces'] if p['piece'] == name][0]; M = np.array(piece['places']).reshape(-1, 3, 4)
        m = M[np.argmin(np.linalg.norm(M[:, :, 3] - np.array(at.split(','), float), axis=1)) if at else 0]
        V, N, s.C, s.I = read_glb(os.path.join(pack, piece['file'])); s.name = name; s.V = V @ m[:, :3].T + m[:, 3]; N = N @ m[:, :3].T; s.N = N / np.linalg.norm(N, axis=1, keepdims=True)
        e = s.V[s.I]; a = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1); s.area = np.bincount(s.I.ravel(), np.repeat(a, 3), len(V)); s.size = np.linalg.norm(np.ptp(s.V, 0))
        to_eye = np.array(scene['camera']['position']) - s.V.mean(0); to_eye /= np.linalg.norm(to_eye)
        s.seen = s.area * np.maximum(s.N @ to_eye, 0) * s.light(to_eye, 0, 1)[:, 1]   # how much of the picture each point fills

    def light(s, sun, rays=192, bounces=5):
        o = np.zeros((len(s.V), 8), 'f4')
        LIB.light(len(s.I), f4(s.V[s.I].reshape(-1, 9)), f4(s.N[s.I].reshape(-1, 9)), f4(s.C[s.I].reshape(-1, 9)), len(s.V), f4(s.V), f4(s.N), f4(sun), rays, bounces, 1e-4 * s.size, o)
        return o


def turn(corals, sun, turns, heights):
    print('sun on what the camera sees: mean (1 = straight on) / share in the sun\n turn    z  ' + ''.join('%-22s' % c.name for c in corals)); az = np.arctan2(sun[1], sun[0])
    for z in heights or [sun[2]]:
        for t in turns:
            h, a = np.sqrt(1 - z * z), az + np.radians(t); d = np.array([h * np.cos(a), h * np.sin(a), z]); r = []
            for c in corals: q = np.maximum(c.N @ d, 0) * c.light(d, 0, 1)[:, 1]; r.append('%-22s' % ('%.2f / %2.0f %%' % (np.average(q, weights=c.seen), 100 * np.average(q > .05, weights=c.seen))))
            print('%5.0f  %.2f  ' % (t, z) + ''.join(r))


def hollow(corals, sun):
    print('light from the coral itself in an even light all round, as a share of that light: traced, formula; and from its sunlit parts (x the sun straight on)')
    for c in corals:
        o = c.light(sun); a = o[:, :1]; k = c.C * (1 - a); form = a * k / (1 - k); w = c.seen; mean = lambda x: np.average(x @ LUM, weights=w)
        print('%-24s open %.2f   traced %.3f   formula %.3f   sunlit parts %.3f' % (c.name, np.average(a[:, 0], weights=w), mean(o[:, 5:8]), mean(form), mean(o[:, 2:5])))


WAVES = np.array([[4.728, 1.005, 384, 0], [3.095, -2.418, 346, 1.7], [1.077, 3.127, -317, 4.1], [.474, -2.690, 288, 2.6], [1.768, 1.382, -261, 5.3], [1.756, -.373, 234, .4]])   # look/sun_map.gdshader K


def moment(spots, sun, turn, z, waves, wave_m, depth):
    h, a = np.sqrt(1 - z * z), np.arctan2(sun[1], sun[0]) + np.radians(turn); d = np.array([h * np.cos(a), h * np.sin(a), z]); t = np.arange(0, 1000, .25); names, F, score = [], [], 0
    for s in spots:
        name, _, at = s[1:].partition('@'); p = np.array(at.split(','), float); e = (p[:2] + d[:2] * (depth - p[2]) / d[2]) * 2.1 / wave_m   # where its light came through the surface
        x = sum(np.sin(k[:2] @ e + k[2] * t * .0062831853 + k[3]) for k in WAVES); f = 1 + waves * (np.minimum(np.exp(.52 * x - .405), 3.2) - .97)
        score = score + (np.minimum(f, 1.35) if s[0] == '+' else -np.maximum(f - .95, 0)); names.append(name); F.append(f)
    best = []
    for i in np.argsort(-score):
        if all(abs(t[i] - b) > 12 for b in best): best.append(t[i]); print('clock %7.2f   ' % t[i] + '  '.join('%s %.2f' % (n, f[i]) for n, f in zip(names, F)))
        if len(best) == 6: return


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]; opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--'))
    if len(args) < 3 or args[0] not in ('turn', 'hollow', 'moment'): sys.exit(__doc__)
    LIB = library(); scene = json.load(open(os.path.join(args[1], 'scene.json'))); sun = np.array(scene['sun']['to_sun_in_water'], float); sun /= np.linalg.norm(sun)
    one = lambda k, d: float(opt.get(k, d))
    if args[0] == 'moment': moment(args[2:], sun, one('turn', 0), one('z', sun[2]), one('waves', .2), one('wave_m', 3.5), one('depth', scene['water']['depth_m'])); sys.exit()
    corals = [Coral(args[1], scene, n) for n in args[2:]]; numbers = lambda k, d: [float(x) for x in opt.get(k, d).split(',') if x]
    if args[0] == 'turn': turn(corals, sun, numbers('turn', '-30,-15,0,15,30,45,60'), numbers('z', ''))
    else: hollow(corals, sun)
