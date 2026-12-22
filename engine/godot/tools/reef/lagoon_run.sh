#!/bin/bash
# lagoon v8 run: skin from manifest -> grow -> top view -> build cells -> pack. Usage: lagoon_run.sh <tag> [preset]
set -e
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
LIB=${LIB:-lib}; GLB_LEVEL=${GLB_LEVEL:-1}     # GLB_LEVEL=near: rig GLB, level 0 within 8 m of a manifest camera, 1 within 20 m, else 2; LIB=lib_v8: the candidate lagoon lib (assets/world/reef/lib_v8; reef.tres made by build_cells)
TAG=$1; PRE=${2:-lagoon_v8}; GD=/home/user/alienocean/engine/godot; G=/home/user/godot/Godot_v4.7-stable_linux.x86_64
W=/home/user/work/reef/lagoon; PF=/mnt/project-files/plans/reef_life/lagoon_v8; mkdir -p $W
cd $GD
timeout 400 $G --headless --path . --script res://tools/reef/reef_skin_dress.gd -- --manifest /mnt/project-files/plans/look/v8/lagoon_v8.json --pieces /mnt/project-files/assets/world/lagoon_keyframe/style_nemo --out $W/skin_$TAG.json --bounds "-16,-4,16,38" --keep "${KEEP:-}" --accent "${ACCENT:-}" 2>&1 | grep REEF_SKIN
(cd tools/reef && node grow_cells.js $W/skin_$TAG.json $PRE $W/grow_$TAG.json 2>&1 | grep -E 'REEF_V8|REEF_GROW' | cut -c1-400)
python3 /home/user/work/reef/tools/plot_top.py $W/skin_$TAG.json $W/grow_$TAG.json $PF/top_$TAG.png "lagoon $TAG ($PRE)"
rm -rf assets/world/reef/lagoon_v8; mkdir -p assets/world/reef/lagoon_v8
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json timeout 900 xvfb-run -a $G --path . --rendering-driver vulkan --script res://tools/reef/build_cells.gd -- --grow $W/grow_$TAG.json --world flat --skin $W/skin_$TAG.json --lib res://assets/world/reef/$LIB --out res://assets/world/reef/lagoon_v8 --lift_skirt 1 --glb /tmp/reef_v8_$TAG.glb --glb_level $GLB_LEVEL --drape "${DRAPE:-}" --manifest /mnt/project-files/plans/look/v8/lagoon_v8.json > /tmp/build_lag_$TAG.log 2>&1
grep -c REEF_CELL /tmp/build_lag_$TAG.log; grep REEF_GLB /tmp/build_lag_$TAG.log; grep "no classes" /tmp/build_lag_$TAG.log | sort | uniq -c || true
python3 - <<PY
import re,glob
refs=set()
for f in glob.glob('assets/world/reef/lagoon_v8/*.scn'):
    b=open(f,'rb').read(); refs|=set(m.decode().replace('res://','') for m in re.findall(rb'res://assets/world/reef/lib[A-Za-z0-9_]*/[A-Za-z0-9_/\.]+',b))
refs|=set(glob.glob('assets/world/reef/lagoon_v8/*')); refs.add('assets/world/reef/$LIB/reef.tres')
open('/tmp/lagpack.txt','w').write('\n'.join(sorted(refs))+'\n')
PY
tar czf /tmp/lagoon_v8_reef_pack.tgz -T /tmp/lagpack.txt
# storage (coordinator 13 Dec: project files near the 10 GB cap cut a 537 MB GLB short): big outputs go to Firebase, only stubs land here
python3 /mnt/project-files/tools/storage/offload.py put /tmp/reef_v8_$TAG.glb plans/reef_life/lagoon_v8/reef_v8_$TAG.glb
python3 /mnt/project-files/tools/storage/offload.py put /tmp/lagoon_v8_reef_pack.tgz plans/reef_life/lagoon_v8/lagoon_v8_reef_pack_$TAG.tgz
rm -f /tmp/reef_v8_$TAG.glb /tmp/lagoon_v8_reef_pack.tgz
cp $W/grow_$TAG.json $PF/grow_$TAG.json
echo DONE $TAG
