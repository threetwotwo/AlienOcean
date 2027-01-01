"""The coat of the built ship in another colour, without building it again (29 Dec 2026, Gary: "How about painting the ship closer to the girl orange suit instead of yellow").
  python recoat.py OLD NEW OUT_DIR FILE.glb ...        python recoat.py '#fbd020' '#ee9f12' /tmp/new ../../assets/vessel/small_sub_?.glb
The colour stands in the model's points (COLOR_0 = square root of the linear colour, sub_b.py), one colour to a point: those that wear OLD get NEW, everything else stays byte for byte. It stops if a file has no such point.
build.py makes the same with COAT=NEW; this is for trying coats, and for changing one without touching a single form.
  python recoat.py number .42 OUT_DIR FILE.glb ...     the painted 03 on the engines as rough as the coat (UV = roughness), so that it chips with it; build.py does the same when the hull is built anew."""
import json, os, struct, sys
import numpy as np
root = lambda h: np.sqrt([(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))])
SORT = {5121: ('u1', 255), 5123: ('<u2', 65535), 5126: ('<f4', 1)}
def main(old, new, out, files):
    old, new = root(old), root(new); os.makedirs(out, exist_ok=True)
    for path in files:
        d = bytearray(open(path, 'rb').read()); n = struct.unpack_from('<I', d, 12)[0]; j = json.loads(d[20:20 + n]); start = 28 + n; done = set(); hit = 0; near = 0
        for q in (q for m in j['meshes'] for q in m['primitives'] if 'COLOR_0' in q['attributes']):
            i = q['attributes']['COLOR_0']
            if i in done: continue
            done.add(i); a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t, top = SORT[a['componentType']]; k = {'VEC3': 3, 'VEC4': 4}[a['type']]
            step = v.get('byteStride', 0) or k * np.dtype(t).itemsize; at = start + v.get('byteOffset', 0) + a.get('byteOffset', 0)
            c = np.ndarray((a['count'], k), t, d, at, (step, np.dtype(t).itemsize)); far = np.abs(c[:, :3] / top - old).max(1); on = far < .012; near += int(((far >= .012) & (far < .05)).sum()); hit += int(on.sum())
            c[on, :3] = np.round(new * top) if top > 1 else new
        if not hit: sys.exit(f'{path}: nothing wears that colour')
        open(os.path.join(out, os.path.basename(path)), 'wb').write(d); print(f'{os.path.basename(path)}: {hit} points painted, {near} close to the old colour left as they are')
def number(rough, out, files):
    os.makedirs(out, exist_ok=True)
    for path in files:
        d = bytearray(open(path, 'rb').read()); n = struct.unpack_from('<I', d, 12)[0]; j = json.loads(d[20:20 + n]); start = 28 + n; hit = []
        def see(i):
            a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5121: 'u1', 5123: '<u2', 5126: '<f4', 5122: '<i2'}[a['componentType']]; k = {'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
            return np.ndarray((a['count'], k), t, d, start + v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride', 0) or k * np.dtype(t).itemsize, np.dtype(t).itemsize))
        for x in j['nodes']:
            if x['name'][:4] != 'pod_' or 'mesh' not in x: continue
            for q in j['meshes'][x['mesh']]['primitives']:
                A = q['attributes']
                if 'TEXCOORD_0' not in A or see(A['TEXCOORD_0']).dtype != '<f4': continue
                P, U = see(A['POSITION']), see(A['TEXCOORD_0']); on = (np.abs(U[:, 0] - .65) < .004) & (P[:, 0] * (-1 if x['name'] == 'pod_l' else 1) > .15) & (np.abs(P[:, 2] - .62) < .16)      # (the rubber round the jet is as dark, and stays rubber)
                if on.any(): hit.append((x['name'], int(on.sum()), np.round(P[on].min(0), 2).tolist(), np.round(P[on].max(0), 2).tolist())); U[on, 0] = rough
        open(os.path.join(out, os.path.basename(path)), 'wb').write(d); print(os.path.basename(path), hit)
if __name__ == '__main__' and sys.argv[1] == 'number': number(float(sys.argv[2]), sys.argv[3], sys.argv[4:])
elif __name__ == '__main__': main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:])
