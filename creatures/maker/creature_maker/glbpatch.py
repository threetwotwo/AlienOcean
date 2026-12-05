"""Add structured extras to a written GLB (pure Python): Blender's exporter only writes flat custom properties, and the engine wants
nested data (the swim settings). Rewrites the JSON chunk, keeps the binary chunk byte for byte."""
import json, struct


def read(path):
    b = open(path, 'rb').read(); assert b[:4] == b'glTF'
    n0 = struct.unpack('<I', b[12:16])[0]; js = json.loads(b[20:20 + n0].decode().rstrip(' \0')); rest = b[20 + n0:]
    return js, rest


def write(path, js, rest):
    j = json.dumps(js, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    total = 12 + 8 + len(j) + len(rest)
    open(path, 'wb').write(b'glTF' + struct.pack('<II', 2, total) + struct.pack('<I', len(j)) + b'JSON' + j + rest)


def patch(path, scene_extras=None, node_extras=None, anim_extras=None, material_extras=None):
    """scene_extras: dict merged into scenes[0].extras; node_extras: {node name: dict}; anim_extras: {animation name: dict};
    material_extras: {material name: dict} (Godot's glTF importer puts a material's extras in its meta "extras")."""
    js, rest = read(path)
    for m in js.get('materials', []):
        if material_extras and m.get('name') in material_extras: m.setdefault('extras', {}).update(material_extras[m['name']])
    if scene_extras:
        for s in js.get('scenes', []): s.setdefault('extras', {}).update(scene_extras)
    for n in js.get('nodes', []):
        if node_extras and n.get('name') in node_extras: n.setdefault('extras', {}).update(node_extras[n['name']])
    for a in js.get('animations', []):
        if anim_extras and a.get('name') in anim_extras: a.setdefault('extras', {}).update(anim_extras[a['name']])
    write(path, js, rest); return js


def externalize(path, uris):
    """Point images at files beside the GLB instead of embedding them: uris = {image name: file name}. The image's buffer view and
    its bytes are dropped and the binary chunk is repacked (4-byte aligned), so several GLBs can share one texture set (the engine
    imports each file once). Returns the names moved."""
    js, rest = read(path)
    n1, kind = struct.unpack('<I4s', rest[:8]); assert kind == b'BIN\0'; binb = rest[8:8 + n1]
    drop = {}; moved = []
    for im in js.get('images', []):
        if im.get('name') in uris and 'bufferView' in im:
            drop[im.pop('bufferView')] = True; im.pop('mimeType', None); im['uri'] = uris[im['name']]; moved.append(im['name'])
    if not drop: return []
    views = js['bufferViews']; keep = [i for i in range(len(views)) if i not in drop]; remap = {o: n for n, o in enumerate(keep)}
    out = bytearray()
    for i in keep:
        v = views[i]; a = v.get('byteOffset', 0); chunk = binb[a:a + v['byteLength']]
        out += b'\0' * (-len(out) % 4); v['byteOffset'] = len(out); out += chunk
    out += b'\0' * (-len(out) % 4)
    js['bufferViews'] = [views[i] for i in keep]; js['buffers'][0]['byteLength'] = len(out)
    def fix(o):
        if isinstance(o, dict):
            for k, val in o.items():
                if k == 'bufferView' and isinstance(val, int): o[k] = remap[val]
                else: fix(val)
        elif isinstance(o, list):
            for x in o: fix(x)
    for sect in ('accessors', 'images'):
        fix(js.get(sect, []))
    for a in js.get('accessors', []):
        sp = a.get('sparse')
        if sp: fix(sp)
    write(path, js, struct.pack('<I', len(out)) + b'BIN\0' + bytes(out)); return moved
