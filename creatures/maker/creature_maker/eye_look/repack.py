"""An eye's outlines laid on a finished pack: no build and no Blender, a few seconds a fish.

  python3 -m creature_maker.eye_look.repack PACK OUT RECORD.json      (PACK = a folder with fish_near.glb, fish.glb, fish_LOD1.glb, fish_LOD2.glb)

RECORD's skeleton.eye.outline and paint.eye.look.hole are what a full export would read (outline.py). The eye's own maps are drawn out from
their round pupil to the new one, the iris's strands and rings with it; the opening goes on by outline.opened, the export's own field; the
engine's numbers go into the eye's extras. A pack that already carries an outline is refused: take the one it was made from."""
import io, json, os, shutil, struct, sys
import numpy as np
from PIL import Image
from . import iris_marks, outline
from .. import glbpatch

def eyes_of(js, blob):
    """the eyes of a near level in the pack's own frame (x tailward, y up, -z the fish's left, metres): rows c, n, r as outline.opened takes them, read off the domes."""
    dome = next(m for m in js['materials'] if m['name'] == 'eye')['extras']['alien_ocean']['eye']['dome']; out = []
    for m in js['meshes']:
        if not m['name'].startswith('eye_dome'): continue
        P = _points(js, blob, m['primitives'][0]['attributes']['POSITION'])[0]; UV = _points(js, blob, m['primitives'][0]['attributes']['TEXCOORD_0'])[0] - 0.5; s = np.hypot(*UV.T) * 2
        n = np.array(dome['axis_gltf'], float); n[2] = abs(n[2]) * np.sign(P[:, 2].mean()); n /= np.linalg.norm(n); e = P[s > 0.98]; c = e.mean(0); d = e - c; r = np.linalg.norm(d - (d @ n)[:, None] * n, axis=1).mean() * dome['rim_uv']
        out.append(dict(c=c, n=n, r=float(r)))
    return out


def _points(js, blob, i):
    a = js['accessors'][i]; v = js['bufferViews'][a['bufferView']]; w = dict(VEC3=3, VEC2=2)[a['type']]; assert a['componentType'] == 5126 and v.get('byteStride', 4 * w) == 4 * w
    at = v.get('byteOffset', 0) + a.get('byteOffset', 0); return np.frombuffer(blob, np.float32, w * a['count'], at).reshape(-1, w).astype(float), at


def pack(src, dst, record):
    R = record.get('record', record); opening = outline.form((R['skeleton']['eye'] or {}).get('outline'), outline.OPENING); hole = outline.form(((R.get('paint') or {}).get('eye') or {}).get('look', {}).get('hole'), outline.PUPIL)
    look = ((R.get('paint') or {}).get('eye') or {}).get('look', {}); share, marks, lip = look.get('share'), look.get('marks'), float(look.get('lip') or 0.0)      # (how far out the iris goes: only a number to the engine)
    if os.path.abspath(src) != os.path.abspath(dst): shutil.copytree(src, dst, dirs_exist_ok=True)
    js, rest = glbpatch.read(os.path.join(src, 'fish_near.glb')); eyes = eyes_of(js, rest[8:]); dome = next(m for m in js['materials'] if m['name'] == 'eye')['extras']['alien_ocean']['eye']['dome']
    if tuple(dome.get('hole') or outline.ROUND) != outline.ROUND: raise ValueError(f'{src}: this pack has an outline already')
    r0 = (dome['foil_in'] - 0.005) / 1.03; hole = (min(hole[0], (0.86 / r0) ** 2),) + hole[1:]; stats = {}
    for name in ('fish_near', 'fish', 'fish_LOD1', 'fish_LOD2'):
        p = os.path.join(src, name + '.glb')
        if not os.path.exists(p): continue
        js, rest = glbpatch.read(p); blob = bytearray(rest[8:]); done = set()
        for m in js['meshes']:
            for q in m['primitives']:
                i = q['attributes']['POSITION']
                if i in done: continue
                done.add(i); P, at = _points(js, blob, i); W = outline.opened(P, eyes, opening).astype(np.float32); blob[at:at + W.nbytes] = W.tobytes(); a = js['accessors'][i]; a['min'], a['max'] = [float(v) for v in W.min(0)], [float(v) for v in W.max(0)]
                stats[name] = max(stats.get(name, 0.0), float(np.linalg.norm(W - P, axis=1).max() / eyes[0]['r']))
        new = {}
        for im in js.get('images', []):
            if im.get('name') not in ('eye_base', 'eye_normal', 'eye_orm') or 'bufferView' not in im: continue
            v = js['bufferViews'][im['bufferView']]; a = v.get('byteOffset', 0); pic = np.asarray(Image.open(io.BytesIO(bytes(blob[a:a + v['byteLength']]))).convert('RGB')); b = io.BytesIO()
            drawn = outline.redraw(pic, r0, dome.get('point'), hole) if hole != outline.ROUND else pic.astype(float)
            if im['name'] == 'eye_base' and marks: c = drawn / 255; c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4); c = np.clip(iris_marks.grown(c, r0, hole, marks, '_'.join(os.path.basename(os.path.normpath(src)).split('_')[:2])), 0, 1); drawn = 255 * np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055)
            Image.fromarray((drawn + 0.5).clip(0, 255).astype(np.uint8)).save(b, 'PNG'); new[im['bufferView']] = b.getvalue()
        for m in js['materials']:
            e = ((m.get('extras') or {}).get('alien_ocean') or {}).get('eye') or {}
            if m['name'] == 'eye' and 'dome' in e: e['dome'].update(lip=lip, hole=outline.engine(hole), **({'point': None} if hole != outline.ROUND else {}), **({'iris_share': float(share)} if share else {}), **({'lip_to': float(look['lip_to'])} if look.get('lip_to') is not None else {}))
        out = bytearray()
        for i, v in enumerate(js['bufferViews']):
            a = v.get('byteOffset', 0); part = new.get(i, bytes(blob[a:a + v['byteLength']])); out += b'\0' * (-len(out) % 4); v['byteOffset'], v['byteLength'] = len(out), len(part); out += part
        out += b'\0' * (-len(out) % 4); js['buffers'][0]['byteLength'] = len(out); glbpatch.write(os.path.join(dst, name + '.glb'), js, struct.pack('<I4s', len(out), b'BIN\0') + bytes(out))
    return dict(hole=hole, opening=opening, moved=stats, r0=r0)


if __name__ == '__main__': print(json.dumps(pack(sys.argv[1], sys.argv[2], json.load(open(sys.argv[3])))))
