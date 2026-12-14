#!/bin/bash
# coral_scene.sh 0.1.0 (lagoon surfaces thread, 12 Dec 2026): render the lagoon key frame with its coral pieces re-grown by colony.js.
# Usage: coral_scene.sh <colony.js> <detail: mid|view|hero> <out_dir> [piece ...]   (default pieces: all five lagoon corals)
# Env: GODOT (binary), BPY (python with bpy 5.x), SHOTS (default 09,10), CAMS (extra cams json, AO_DRESS_CAMS format)
# Needs node, the lagoon assets (tools/fetch_assets.py) and a Vulkan device (cloud: lavapipe). See coral_scene.py for what it changes.
set -e
COLONY=$1; DETAIL=${2:-mid}; OUT=$3; shift 3 || true
PIECES=${@:-kf_boulder_1 kf_brain_2 kf_table_5 kf_staghorn_3 kf_finger_4}
HERE=$(cd "$(dirname "$0")" && pwd); GD=$(cd "$HERE/../.." && pwd)
GODOT=${GODOT:-godot}; BPY=${BPY:-python3}
OLD=$GD/assets/world/lagoon_keyframe; BAKED=$GD/assets/world/lagoon_baked
mkdir -p "$OUT/grown" "$OUT/painted" "$OUT/pieces" "$OUT/baked" "$OUT/frames"
EXP=$OUT/export_one.js
cat > "$EXP" <<'EOF'
// node export_one.js colony.js kind id scale detail out.glb -> GLB at one detail level (colony.js toGLB, linear COLOR_0); prints tris + bbox
const path = require('path'), fs = require('fs'); const C = require(path.resolve(process.argv[2]));
const [kind, id, scale, detail, out] = process.argv.slice(3);
const g = C.grown(kind, id, { hero: true, scale: +scale }); const m = C.build(g.rec, g.place, { detail });
fs.writeFileSync(out, Buffer.from(C.toGLB(m)));
const P = m.pos, lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
for (let i = 0; i < P.length; i += 3) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], P[i + k]); hi[k] = Math.max(hi[k], P[i + k]); }
console.log(JSON.stringify({ kind, id, detail, version: C.VERSION, tris: m.idx.length / 3, lo, hi }));
EOF
for p in $PIECES; do
  kind=$(echo $p | cut -d_ -f2)
  # size: the old piece's plan extent (glTF y up: x and z) over the colony's at scale 1
  old=$($BPY -c "import trimesh,sys; s=trimesh.load('$OLD/$p.glb'); g=s.geometry['$p']; e=g.bounds[1]-g.bounds[0]; print(max(e[0],e[2]))")
  new=$(node "$EXP" "$COLONY" $kind $p 1 $DETAIL "$OUT/grown/$p.glb" | node -e "let s='';process.stdin.on('data',d=>s+=d).on('end',()=>{const j=JSON.parse(s.trim().split('\n').pop());console.log(Math.max(j.hi[0]-j.lo[0],j.hi[1]-j.lo[1]))})")
  sc=$(python3 -c "print($old/$new)")
  node "$EXP" "$COLONY" $kind $p $sc $DETAIL "$OUT/grown/$p.glb" | tee -a "$OUT/export_log.jsonl"
done
$BPY "$HERE/coral_scene.py" paint "$OUT/grown" "$OLD" "$OUT/painted"
# piece and bake folders: links to the originals, the swapped coral pieces replaced (and left unbaked)
for f in "$OLD"/*.glb "$OLD"/*.json; do ln -sf "$f" "$OUT/pieces/"; done
for f in "$BAKED"/*; do case "$f" in *.import) ;; *) ln -sf "$f" "$OUT/baked/";; esac; done
for p in $PIECES; do rm -f "$OUT/pieces/$p.glb" "$OUT/baked/$p.glb" "$OUT/baked/T_${p}_N.png" "$OUT/baked/T_${p}_ORM.png"; cp "$OUT/painted/$p.glb" "$OUT/pieces/"; done
FLOOR=$OUT/floor; mkdir -p "$FLOOR"; for f in "$GD"/assets/world/lagoon_base/LG_floor_*_L0.glb; do ln -sf "$f" "$FLOOR/"; done   # the lagoon floor tiles only (lagoon_shots arg 1)
cd "$GD"
env AO_DRESS=res://world_dress/lagoon_keyframe.json AO_DRESS_PIECES="$OUT/pieces" AO_SURF_BAKE="$OUT/baked" AO_WORLDTEX=res://assets/world/worldtex \
  AO_SHOTS=${SHOTS:-09,10} AO_CAUS_T=37 ${CAMS:+AO_DRESS_CAMS=$CAMS} \
  xvfb-run -a "$GODOT" --path . --rendering-driver vulkan --script res://tools/lagoon_shots.gd -- "$FLOOR" none.glb "$OUT/frames" 960 540
ls "$OUT/frames"
