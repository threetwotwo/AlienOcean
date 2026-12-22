#!/bin/bash
# spire_try.sh <tag> "<accent groups>" : skin+grow on v0.4.18 (no floor), spires-only GLB, visibility on key/wide/player
set -e; T=$1; W=/home/user/work/reef/lagoon; GD=/home/user/alienocean/engine/godot; G=/home/user/godot/Godot_v4.7-stable_linux.x86_64
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
ACC="$(cat /mnt/project-files/plans/reef_life/lagoon_v8/accent_v057.txt);$2"; echo "$ACC" > $W/accent_$T.txt
cd $GD; timeout 900 $G --headless --path . --script res://tools/reef/reef_skin_dress.gd -- --manifest /mnt/project-files/plans/look/v8/lagoon_v8.json --pieces /mnt/project-files/assets/world/lagoon_keyframe/style_nemo --out $W/skin_$T.json --bounds "-16,-4,16,38" --keep "-1.15,4.35,1.45,0.3" --accent "$ACC" >/dev/null 2>&1
cd tools/reef; node grow_cells.js $W/skin_$T.json lagoon_v8 $W/grow_${T}a.json 2>&1 | grep ACCENT_SEAT | cut -c1-80
python3 compose_regions.py $W/grow_$T.json $W/grow_v058.json --add $W/grow_${T}a.json:-1.1,4.3,1.6:cathedral_spire --skin $W/skin_v058.json | cut -c1-200
python3 - $T <<'PY'
import json,sys,math
T=sys.argv[1]; W='/home/user/work/reef/lagoon/'
a=json.load(open(W+'grow_v058.json')); b=json.load(open(W+f'grow_{T}.json'))
A=set(map(tuple,[x for k in a['cells'] for x in a['cells'][k]]))
g=dict(b); g['cells']={k:[x for x in v if tuple(x) not in A] for k,v in b['cells'].items()}; g['cells']={k:v for k,v in g['cells'].items() if v}
json.dump(g,open(W+f'grow_sp_{T}.json','w'))
YAW, AX, AZ = 0.92806851863861, 24.0, 20.0
def lay(X, Y):
    gx, gz = X - AX, -Y - AZ; c, s = math.cos(-YAW), math.sin(-YAW)
    return c * gx + s * gz, -(-s * gx + c * gz)
for v in g['cells'].values():
  for c in v: x,y=lay(c[1],c[2]); print('  spire',round(x,2),round(y,2),'base',round(c[3]+2.4,2),'top',round(c[3]+2.4+3.51*c[7]*c[6],2))
PY
cd $GD; rm -rf assets/world/reef/lagoon_v8; mkdir -p assets/world/reef/lagoon_v8
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json timeout 900 xvfb-run -a $G --path . --rendering-driver vulkan --script res://tools/reef/build_cells.gd -- --grow $W/grow_sp_$T.json --world flat --skin $W/skin_v058.json --lib res://assets/world/reef/lib_v8e --out res://assets/world/reef/lagoon_v8 --lift_skirt 1 --glb /tmp/sp_$T.glb --glb_level near --manifest /mnt/project-files/plans/look/v8/lagoon_v8.json 2>&1 | grep -E "REEF_GLB" | cut -c1-80
cd /tmp; timeout 900 python3 $GD/tools/reef/accent_vis.py /mnt/project-files/plans/look/v8/lagoon_v8.json /mnt/project-files/assets/world/lagoon_keyframe/style_nemo /tmp/v058/plans/reef_life/lagoon_v8/reef_v8_v058.glb /tmp/sp_$T.glb key,wide,player 2>&1 | grep ACCENT_VIS
