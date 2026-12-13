#!/bin/bash
# grow-only try: lag_try.sh <tag> '<json patch merged into lagoon_v8 (deep for run/seat)>'
cd /home/user/alienocean/engine/godot/tools/reef
node -e '
const fs=require("fs");const P=JSON.parse(fs.readFileSync("presets.json"));const b=P.lagoon_v8;const d=JSON.parse(process.argv[1]);
const m=(a,o)=>{for(const k in o){if(o[k]&&typeof o[k]=="object"&&!Array.isArray(o[k])&&a[k]&&typeof a[k]=="object")m(a[k],o[k]);else a[k]=o[k];}return a};
P.lagoon_try=m(JSON.parse(JSON.stringify(b)),d);fs.writeFileSync("/tmp/presets_try.json",JSON.stringify(P));' "$2"
cp presets.json /tmp/presets_keep.json; cp /tmp/presets_try.json presets.json
node grow_cells.js /home/user/work/reef/lagoon/skin_${SKIN:-v041}.json lagoon_try /home/user/work/reef/lagoon/grow_$1.json 2>&1 | grep -E 'REEF_V8|REEF_SEATFIT|REEF_SAND|REEF_CLUMPS|REEF_CLUMPS_HELD|REEF_FACES' | cut -c1-900
cp /tmp/presets_keep.json presets.json
python3 -c "
import json;g=json.load(open('/home/user/work/reef/lagoon/grow_$1.json'));print('$1',g['total'],g['kinds'],{k:g['seat'][k] for k in ['in','shrunk_to_fit','dropped_astride_edge']})"
