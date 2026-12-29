"""Far LODs (bpy): one mesh, one atlas, mouth closed (EXP-LOD-1).

A far fish was 9-15 meshes on 3-6 materials, each LOD glb re-embedding the full 2048 maps, and LOD2 still carried the mouth's
lining (EXP-LOD-1, 27 Nov). From LOD1 on a fish is drawn far enough that its mouth, gill passages and eyes are a few pixels:
- the lining is cut off and every opening it leaves (mouth, gill slits) is closed by a flat-shaded cap on the skin, coloured the
  passage's shade (the lining's darkest quarter times its occlusion) from a patch of the atlas, so nothing shows through the head
  at any gape (FL2: the closed skin has no open edge; FL4: the cap is as dark as the full mesh's open mouth);
- the three eye shells become one flat disc an eye on the rim plane, coloured from the atlas' eye patch (iris round its pupil),
  over a socket lifted to just under that plane (FL2), so no socket wall shows past the disc;
- skin and fins share one atlas (base RGBA, normal, ORM) at FAR_TEX, and one mesh with two surfaces: 'body_far' (opaque, back
  faces culled) and 'fins_far' (alpha mask, both faces, the fin backlight extras): at most two draws a far fish (FL1);
- both far LOD glbs point at the same atlas files (glbpatch.externalize), so the engine loads one texture set for them (FL3);
  the files also ride in the far materials' extras (alien_ocean.textures) for loaders that build their own materials.
"""
import os
import numpy as np
import bpy, bmesh
from PIL import Image
from creature_maker import ao_style as AS

FAR_TEX = 1024        # DEFAULT: atlas width (px); height FAR_TEX / 2. At LOD1's first distance (reach0, about 3.6 m for a 52 cm
                      # trevally) the fish is ~135 px long on a 1920 px screen, so the skin's 512 px half is ~4 texels a pixel
PATCH, GUTTER = 32, 16 # DEFAULT (px): a patch of the strip and the margin of its own edge colours all round it. A far eye is 1-6 px on the
                      # screen, so its patch is read from mips 1-4, where a texel spans 2-16 px: with no margin the ring round the pupil
                      # was averaged with the black beside the patch (trevally: 7 % of its light lost at mip 2, 12 % at mip 3)
STRIP = PATCH + 2 * GUTTER    # the patch strip under the fins' half: the eye's colour and the closed mouth's shade
EYE_PATCH = (GUTTER, GUTTER + PATCH)   # columns of the strip (inside the fins' half) for the eye colour
CAP_PATCH = (3 * GUTTER + PATCH, 3 * GUTTER + 2 * PATCH)  # columns of the strip for the closed openings' shade
FILES = ('fish_far_base.png', 'fish_far_normal.png', 'fish_far_orm.png')
SOCKET_FLOOR = 0.1    # DEFAULT (x eye radius): a far eye socket is lifted to this depth under the rim plane, so the flat disc on the
                      # plane covers it with no shared depth (on the plane itself the disc and the socket's cap z-fight: r3 speckle)


def _uv_body(u, v):           # the skin's [0,1]^2 -> left half
    return 0.5 * u, v


def _uv_fins(u, v):           # the fins' [0,1]^2 -> right half above the strip
    h = STRIP / (FAR_TEX / 2)
    return 0.5 + 0.5 * u, h + (1 - h) * v


def _uv_patch(cols, u, v):    # a patch of the strip ([0,1]^2 inside it)
    W, H = FAR_TEX, FAR_TEX / 2
    x0, x1 = (W / 2 + cols[0] + 2) / W, (W / 2 + cols[1] - 2) / W
    y0, y1 = (GUTTER + 2) / H, (GUTTER + PATCH - 2) / H
    return x0 + (x1 - x0) * u, y0 + (y1 - y0) * v


def atlas(out):
    """Write the far atlas maps; returns the closed openings' shade (linear RGB) for the stats."""
    W, H = FAR_TEX, FAR_TEX // 2; half = W // 2; fh = H - STRIP
    L = lambda n: Image.open(os.path.join(out, n))
    # closed openings: the lining as the gap shows it, the mean of the lining's darkest quarter (its deep passage), in the colour map
    ib = np.asarray(L('interior_base.png').convert('RGB'), float); io = np.asarray(L('interior_orm.png').convert('RGB'), float)[..., 0]
    used = io > 0; deep = used & (io <= np.quantile(io[used], 0.25)) if used.any() else None
    lin = lambda c: np.where(c <= 10.31, c / 255 / 12.92, ((c / 255 + 0.055) / 1.055) ** 2.4)
    srgb = lambda l: 255 * np.where(l <= 0.0031308, 12.92 * l, 1.055 * l ** (1 / 2.4) - 0.055)
    # the passage's occlusion goes into the colour (linear): the engine's AO darkens ambient light only, and a cap facing the lamps
    # would show the lining lit where the full mesh shows it in its own shade (EXP-LOD-1 r2: lit brown caps in an open mouth)
    # (squared: colour x map is the light the passage has under ambient alone, and the cap stands in the lamps as well)
    cap = srgb(lin(ib[deep].mean(0)) * (io[deep].mean() / 255) ** 2) if deep is not None else np.array([30, 22, 21.0])
    eye = np.asarray(L('eye_far.png' if os.path.exists(os.path.join(out, 'eye_far.png')) else 'eye_base.png').convert('RGB').resize((PATCH, PATCH), Image.LANCZOS))
    body_ok = np.load(os.path.join(out, 'body_mask.npy'))[::-1]      # image rows: the texels the skin covers
    # every map goes in with its empty texels filled from the skin or fin beside them (AS.scaled), as the near maps do: the far fish is
    # read from mips, and unfilled they mixed black into the back and belly lines (8 % of the light at mip 3) and the fins' edges
    part = lambda n, size, ok=None: AS.scaled(L(n), size, ok if ok is not None and ok.shape == L(n).size[::-1] else None)
    base = Image.new('RGBA', (W, H), (0, 0, 0, 0)); nrm = Image.new('RGB', (W, H), (128, 128, 255)); orm = Image.new('RGB', (W, H), (255, 128, 0))
    base.paste(part('body_base.png', (half, H), body_ok).convert('RGBA'), (0, 0))
    nrm.paste(part('body_normal.png', (half, H), body_ok), (0, 0))
    orm.paste(part('body_orm.png', (half, H), body_ok), (0, 0))
    base.paste(part('fin_base.png', (half, fh)), (half, 0))
    nrm.paste(L('fin_normal.png').convert('RGB').resize((half, fh), Image.LANCZOS), (half, 0))
    # fins: their own map where the skin runs out on to them with its silver (maps.join_coat; without it a far fish's fin foot had the silver's pale
    # colour and no mirror: a white dot on every flank, 22 Dec), else occlusion 1, roughness 0.5 (the fins material's own constant), no metal
    orm.paste(part('fin_orm.png', (half, fh)).convert('RGB') if os.path.exists(os.path.join(out, 'fin_orm.png')) else Image.new('RGB', (half, fh), (255, 128, 0)), (half, 0))
    st = np.zeros((STRIP, half, 3), np.float32); ok = np.zeros((STRIP, half), bool); rows = slice(GUTTER, GUTTER + PATCH)
    for cols, c in ((EYE_PATCH, eye), (CAP_PATCH, np.clip(cap, 0, 255).astype(int))): st[rows, slice(*cols)] = c; ok[rows, slice(*cols)] = True
    strip = Image.fromarray(AS.fill_empty(st, ok).astype(np.uint8)).convert('RGBA')
    base.paste(strip, (half, fh))
    so = Image.new('RGB', (half, STRIP), (255, 200, 0)); so.paste(Image.new('RGB', (half, STRIP), (255, 255, 0)), (CAP_PATCH[0] - GUTTER, 0))
    orm.paste(so, (half, fh))      # the cap: its occlusion is already in its colour (occlusion 1 here, not counted twice), fully rough
    base.save(os.path.join(out, FILES[0])); nrm.save(os.path.join(out, FILES[1])); orm.save(os.path.join(out, FILES[2]))
    return [round(float(c), 1) for c in cap]


def _cap(bm, faces, uvl):
    """Triangulate new cap faces and give them the shade patch. Flat shaded: a smooth cap would bend the rim's skin normals toward
    itself (the shared vertices average both), a bright line round every closed opening (EXP-LOD-1 r2, the cover's lower edge)."""
    if faces: faces = bmesh.ops.triangulate(bm, faces=faces, quad_method='BEAUTY', ngon_method='BEAUTY')['faces']
    # every cap triangle takes the whole shade patch as its own triangle. A cap is one tone; whole UVs keep a valid tangent on its
    # slivers (a shut mouth's cap is slivers along the lips), and their seams keep the simplifier from folding the cap away
    for f in faces:
        f.material_index = 0; f.smooth = False
        for l, (u, v) in zip(f.loops, ((0.1, 0.1), (0.9, 0.1), (0.5, 0.9))): l[uvl].uv = _uv_patch(CAP_PATCH, u, v)
    return faces


def closed_body(body, int_idx, sockets=()):
    """A copy of the skin with the lining cut off and its openings capped (no new vertices: the caps' corners are rim vertices, so
    they keep the rim's skin weights and follow the gape). sockets = [(centre, axis, radius, vertex ids)]: each eye patch's vertices
    deeper than SOCKET_FLOOR under its rim plane are lifted to that depth, and its open edge is laid at it, since a far fish has no eyeball to fill the socket and its
    flat disc lies on the plane (EXP-LOD-1 r2: a simplified socket wall showed past the disc at LOD2). Returns (object, cap face count, open edges left, {old vertex: new vertex})."""
    me = body.data.copy(); me.name = body.name + '_closed'
    ob = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(ob)
    for g in body.vertex_groups: ob.vertex_groups.new(name=g.name)
    for v in body.data.vertices:
        for ge in v.groups: ob.vertex_groups[body.vertex_groups[ge.group].name].add([v.index], ge.weight, 'REPLACE')
    for md in body.modifiers:
        if md.type == 'ARMATURE': m2 = ob.modifiers.new('rig', 'ARMATURE'); m2.object = md.object
    ob.matrix_world = body.matrix_world.copy()
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
    uvl = bm.loops.layers.uv['UV0']
    orig = {v: v.index for v in bm.verts}
    for c, n, r, ids in sockets:
        c, n = np.asarray(c, float), np.asarray(n, float) / np.linalg.norm(n)
        for i in ids:
            co = np.array(bm.verts[i].co); h = float((co - c) @ n)
            # (the socket's own edge, which the cap is hung on, goes to that depth from above too: under a brow it stands proud of the rim plane, and the dark cap lay
            # over half of the flat eye: a red pupil on every boxfish under 120 pixels, 29 Dec)
            edge = any(sum(f.material_index != int_idx for f in e.link_faces) == 1 for e in bm.verts[i].link_edges)
            if (h < -SOCKET_FLOOR * r or edge) and np.linalg.norm(co - c - h * n) <= 1.1 * r: bm.verts[i].co = co - (h + SOCKET_FLOOR * r) * n
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == int_idx], context='FACES')
    for f in bm.faces:                         # the skin's own UVs -> the atlas' left half
        for l in f.loops: l[uvl].uv = _uv_body(*l[uvl].uv)
    before = set(bm.faces)
    holes = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.holes_fill(bm, edges=holes, sides=0)
    caps = _cap(bm, [f for f in bm.faces if f not in before], uvl)
    open_edges = sum(1 for e in bm.edges if e.is_boundary)
    bm.verts.index_update(); remap = {orig[v]: v.index for v in bm.verts}
    bm.to_mesh(me); bm.free(); me.update()
    while len(me.materials) > 1: me.materials.pop(index=len(me.materials) - 1)
    return ob, len(caps), open_edges, remap


def close_holes(ob):
    """Cap any open edge loop the simplifier left (a collapse across the eye patch's seam can open a few edges): same rule as the
    openings' caps. Returns the open edges found."""
    me = ob.data; bm = bmesh.new(); bm.from_mesh(me); uvl = bm.loops.layers.uv['UV0']
    holes = [e for e in bm.edges if e.is_boundary]; n = len(holes)
    if n:
        before = set(bm.faces); bmesh.ops.holes_fill(bm, edges=holes, sides=0)
        _cap(bm, [f for f in bm.faces if f not in before], uvl)
        # a lone triangle the simplifier left hanging off an edge (one vertex of its own, both its edges open) is no hole a fill can
        # close: its loop runs back over an edge with faces on it (grouper, head round 5: 2 open edges at LOD2). It is cut off, and
        # what opens behind it is filled like any other hole
        for _ in range(3):
            flap = [v for v in bm.verts if len(v.link_edges) == 2 and all(e.is_boundary for e in v.link_edges)]
            if not flap: break
            bmesh.ops.delete(bm, geom=flap, context='VERTS')
            before = set(bm.faces); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
            _cap(bm, [f for f in bm.faces if f not in before], uvl)
        # a hole whose loop runs over an edge twice (the simplifier dropped a cap sliver between two seam copies of one lip vertex) is
        # filled across faces that are already there: edges with three faces, and the rest of the loop left open (trevally LOD2, the
        # shut mouth's cap along the upper lip with the lower lip in columns of its own: 3 open edges, 11 edges of three faces). The
        # faces on every such edge are cut out with those on any edge still open, and the hole that leaves is filled again
        for _ in range(4):
            bad = [e for e in bm.edges if e.is_boundary or len(e.link_faces) > 2]
            if not bad: break
            bmesh.ops.delete(bm, geom=list(set(f for e in bad for f in e.link_faces)), context='FACES_ONLY')
            # (only faces: the vertices keep their indices, which the socket depth and the remap read)
            before = set(bm.faces); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
            _cap(bm, [f for f in bm.faces if f not in before], uvl)
        bm.to_mesh(me); me.update()
    bm.free(); return n


def socket_lid(ob, sockets):
    """how far the caps of the eye sockets stand out over their rim planes, where the flat eyes lie (x eye radius; under 0 = behind them)."""
    me = ob.data; uv = me.uv_layers['UV0'].data; u0 = _uv_patch(CAP_PATCH, 0, 0)[0]; W = np.array([v.co[:] for v in me.vertices]); top = -np.inf
    lids = [list(p.vertices) for p in me.polygons if all(uv[li].uv[0] >= u0 - 1e-6 and uv[li].uv[1] < STRIP / (FAR_TEX / 2) for li in p.loop_indices)]
    for c, n, r, _ in sockets:
        n = np.asarray(n, float) / np.linalg.norm(n)
        for f in lids:
            q = W[f] - np.asarray(c, float); h = q @ n
            if np.linalg.norm(q.mean(0) - h.mean() * n) <= r and abs(h.mean()) < 0.5 * r: top = max(top, float(h.max()) / r)
    return round(top, 3) if np.isfinite(top) else None


def eye_upright(discs):
    """how well the flat eyes' map stands: v with the height, u with the way to the snout (-x here), the worse of the two over both eyes (1 = upright, -1 = on its head)."""
    out = []
    for d in discs:
        uv = np.array([l.uv[:] for l in d.data.uv_layers['UV0'].data]); q = np.array([d.data.vertices[l.vertex_index].co[:] for l in d.data.loops])
        out += [np.corrcoef(uv[:, 1], q[:, 2])[0, 1], np.corrcoef(uv[:, 0], -q[:, 0])[0, 1]]
    return round(float(min(out)), 3) if out else None


def eye_discs(discs, lod):
    """Copies of the far eye discs (one per LOD, since join consumes them), UVs into the atlas' eye patch."""
    out = []
    for d in discs:
        o = d.copy(); o.data = d.data.copy(); o.name = f'{d.name}_LOD{lod}'; bpy.context.scene.collection.objects.link(o)
        uv = o.data.uv_layers['UV0'].data
        for li in range(len(uv)): uv[li].uv = _uv_patch(EYE_PATCH, *uv[li].uv)
        out.append(o)
    return out


def merged(name, body_lo, fin_los, body_mat, fin_mat, extra_body=()):
    """Join a closed-skin LOD, its fin LODs and the eye discs into one object with surfaces [body_far, fins_far], UVs in the atlas."""
    for ob in extra_body:
        ob.data.materials.clear(); ob.data.materials.append(body_mat)
        for p in ob.data.polygons: p.material_index = 0
    for ob, is_body in [(body_lo, True)] + [(f, False) for f in fin_los]:
        if not is_body:                        # the skin's UVs were moved into the atlas by closed_body
            uv = ob.data.uv_layers['UV0'].data
            for li in range(len(uv)): uv[li].uv = _uv_fins(*uv[li].uv)
        ob.data.materials.clear(); ob.data.materials.append(body_mat if is_body else fin_mat)
        for p in ob.data.polygons: p.material_index = 0
    for o in bpy.context.scene.objects: o.select_set(False)
    objs = [body_lo] + list(fin_los) + list(extra_body)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = body_lo
    bpy.ops.object.join()
    body_lo.name = name; body_lo.data.name = name
    return body_lo
