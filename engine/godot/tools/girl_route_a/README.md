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
