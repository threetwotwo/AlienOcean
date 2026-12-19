#!/bin/bash
# v065.sh <floor tag r3|r40> [build]
set -e; F=$1; W=/home/user/work/reef/lagoon; L=/mnt/project-files/plans/reef_life/lagoon_v8; GD=/home/user/alienocean/engine/godot; cd $GD/tools/reef
REGION_DENS="-1.9,2.2,0.8,4;-4.6,3.6,1.0,3" node --max-old-space-size=12000 grow_cells.js $W/skin_v065_$F.json lagoon_v8 $W/grow_v065a_$F.json 2>&1 | grep -E "REEF_PAVE" | cut -c1-200
ADDS=""; for p in "0.95,1.66" "0.74,1.72" "1.06,1.47" "-1.0,0.55" "0.0,1.2" "-0.4,6.6" "0.4,5.9" "-0.01,5.05" "-3.75,6.57"; do ADDS="$ADDS --add $W/grow_v065a_$F.json:$p,0.3:crust"; done
python3 compose_regions.py $W/grow_v065_$F.json $W/grow_v065a_$F.json --region focal:-1.1,4.3,1.6:$L/grow_v051.json --region gate:-2.9,9.6,3.0:$L/grow_v053b.json --clear 6.6,4.8,0.75 --add $L/grow_v057_vert.json:-1.1,4.3,3 $ADDS \
  --thin -2.9,9.6,3.0:0.33:0.5:0.6 --scale -1.1,4.3,1.7:0.85:1.25 --scale -2.9,10.6,3.5:0.9:1.25 --grass /home/user/work/floor/$F/fields.npz --skin $W/skin_v065_$F.json | cut -c1-700
python3 substrate.py $W/skin_v065_$F.json $W/grow_v065_$F.json | tail -1
python3 region_cover.py $W/skin_v065_$F.json $W/grow_v065_$F.json -1.9,2.2,0.8 -4.6,3.6,1.2
[ "$2" = build ] || exit 0
cd $GD; rm -rf assets/world/reef/lagoon_v8; mkdir -p assets/world/reef/lagoon_v8
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json timeout 1500 xvfb-run -a /home/user/godot/Godot_v4.7-stable_linux.x86_64 --path . --rendering-driver vulkan --script res://tools/reef/build_cells.gd -- --grow $W/grow_v065_$F.json --world flat --skin $W/skin_v065_$F.json --lib res://assets/world/reef/lib_v8e --out res://assets/world/reef/lagoon_v8 --lift_skirt 1 --glb /tmp/reef_v8_v065.glb --glb_level near --drape crust,cup_coral,wall_plates --manifest /home/user/work/floor/man_noknoll.json > /tmp/build_v065.log 2>&1
grep REEF_GLB /tmp/build_v065.log | cut -c1-120
python3 -c "import struct,os;f='/tmp/reef_v8_v065.glb';print('header ok', struct.unpack('<III',open(f,'rb').read(12))[2]==os.path.getsize(f))"
cd $W && SIGNED=1 python3 $GD/tools/reef/buried.py skin_v065_$F.json /tmp/reef_v8_v065.glb 6000 0.92806851863861 24 20 2>&1 | tail -1
cd /mnt/project-files && python3 tools/storage/offload.py put /tmp/reef_v8_v065.glb plans/reef_life/lagoon_v8/reef_v8_v065.glb | tail -1; grep -E "md5|bytes" plans/reef_life/lagoon_v8/reef_v8_v065.glb.offloaded.json
cp $W/grow_v065_$F.json $L/grow_v065.json; cp $W/accent_v065.txt $L/; rm -f /tmp/reef_v8_v065.glb
