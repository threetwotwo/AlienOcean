# Route A lever 1: the girl's measured lengths (MPFB 2)

Source: MPFB 2 (https://github.com/makehumancommunity/mpfb2, commit 0bf1118, manifest 2.0.18). Its assets (base mesh,
targets, rigs) are CC0 (repo LICENSE.md section C, LICENSE.ASSETS.md); MPFB claims nothing on what it exports (section D).

Setup (extensions.blender.org and static.makehumancommunity.org were blocked from the build box, so MPFB comes from git):

    python3 -m venv bpyenv && bpyenv/bin/pip install bpy==5.3.0
    git clone https://github.com/makehumancommunity/mpfb2 && (cd mpfb2 && git checkout 0bf1118)
    mkdir -p ~/.config/blender/5.3/extensions/user_default
    ln -s "$PWD/mpfb2/src/mpfb" ~/.config/blender/5.3/extensions/user_default/mpfb

Build and measure (outputs are checked in under assets/girl/route_a/; the .blend is kept outside the repo, in
plans/girl_body/route_a/ on the project share):

    bpyenv/bin/python -I mpfb_girl.py ../../assets/girl/route_a --stature 1.45 --blend /some/dir/girl_route_a.blend
    python3 -I measure_lengths.py      # -> assets/girl/route_a/girl_route_a_lengths.json

The girl is 11 (docs/DESIGN.md 1.1): age macro 0.2083, gender 0, other macros at defaults; height macro searched to a
1.45 m stature (WHO 2007 height-for-age median, girls 11:0 = 145.0 cm). core/m04_body/body_lengths.gd loads the table;
bone_map.json maps the GameEngine bones onto ours.

## Lever 2: the body itself on our skeleton (export_body.py)

    bpyenv/bin/pip install meshoptimizer==0.2.30a0        # the creature export stage's LOD step (creatures/maker/.../lods.py)
    bpyenv/bin/python -I export_body.py /some/dir/girl_route_a.blend OUT_DIR --blend OUT_DIR/girl_body.blend

Writes OUT_DIR/girl_body.glb (LOD0 26,756 tris + eyes 720, LOD1 ~12k, LOD2 ~4k; armature with OUR bone names, COLOR_0 region
masks, eye closure and mouth open shape keys on LOD0) and OUT_DIR/girl_body_bind.json (each bone's rest frame in our rig's
conventions). The bind json is checked in under assets/girl/route_a/; the .glb is kept out of git: it lives on the project
share (plans/girl_body/route_a/lever2/) and is listed in assets.lock.json (python3 tools/fetch_assets.py puts it in place).
The game loads it under AO_GIRL_BODY=mpfb (adapters/godot/body_model.gd); unset keeps the stand-in. The export is
deterministic (same input, same bytes). See plans/girl_body/route_a/lever2/lever2.md.

## Lever 3a: feet fitted to the rig, face basics (export_body.py)

The same export now also measures the foot plate the rig stands on from this mesh (bind json "foot_plate": ankle 58.3 mm
over the sole, heel 34.7 mm behind and toe end 148.7 mm ahead of the ankle, ball 94.3 mm; the stand-in's 52 / 26 / 142 /
110), which body_rig.gd and foot_placer.gd take under AO_GIRL_BODY=mpfb (body_lengths.gd foot_plate). The stress test's J121
holds the skinned mesh's sole to the rig's contact points (5 mm), on the ground (1 cm) and not sliding (1.5 cm).
The face gets shape keys brow_raise, brow_knit, smile, squint, lips_close (MakeHuman expression units, CC0), the lips
closed at rest, and a "face" mesh (upper lashes, simple teeth, a mouth bag). The rig computes the face channels from the
brain's mood, exertion and focus (body_rig.gd _head_upgrade, skel["face"]); body_model.gd drives the keys. The .glb is
on the project share in place of lever 2's (plans/girl_body/route_a/lever2/), listed in assets.lock.json. See plans/girl_body/route_a/lever3a/lever3a.md.
