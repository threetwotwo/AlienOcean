#!/bin/bash
# World Maker self-test (headless, cloud). Usage: tools/worldmaker/test/run_tests.sh [--godot BIN]
#   W1 same manifest, two uncached builds -> the same bytes and world stamp (T1)
#   W2 the atoll_b29 profile reproduces bake 29 byte for byte; W2b/P1 the atoll profile with record v18 gives the pinned v18 ground
#   Q1-Q5 the reef flat grown (R12, test/reef_flat_checks.js)
#   P2-P6 the Gate pass (R9, record v19): footprint, sill, width, route, fan (test/pass_checks.js)
#   W3 `check` passes on a fresh export; full build time <= 90 s (T4)
#   K1/K3-K10 S3 rock (the Wall face): deterministic, seam, roofs, ledges, buttresses, triangle budgets, time (test/rock_checks.js)
#   CV1-CV5 S3c caves (R19, the Caves thread's locked set): files, seam vs drawn ground, no ground inside rooms, budget, stamp (test/caves_checks.js on the cached full build)
#   H1-H8 S3 heads (the Giant Heads forest, R5): cached build + test/heads_checks.js; RUN_HEADS=1 adds two uncached builds (H1, ~17 min)
#   Planted faults (each must be caught): stale input pin, changed exported byte, truncated ground grid, unknown root, ground through a notch
#   G1 (with --godot) the game loads the stamped world and refuses a changed byte (tests/test_world_stamp.gd, T6)
set -u
cd "$(dirname "$0")/.."
T=${TMPDIR:-/tmp}/wm_test; rm -rf "$T"; mkdir -p "$T"; rc=0
M=profiles/atoll_b29/world.json
ok() { echo "PASS $1"; }; bad() { echo "FAIL $1"; rc=1; }
s=$(date +%s%N)
node worldmaker.js build $M --out "$T/a" --no-cache > "$T/a.txt" || bad "build a"
e=$(( ($(date +%s%N) - s) / 1000000 ))
node worldmaker.js build $M --out "$T/b" --no-cache > "$T/b.txt" || bad "build b"
if cmp -s "$T/a/island.json" "$T/b/island.json" && diff -rq "$T/a" "$T/b" >/dev/null; then ok "W1 deterministic ($(grep -o 'world [0-9a-f]*' "$T/a.txt"))"; else bad "W1 two builds differ"; fi
want="3fb07929199a9bd7d311702c35efc965 2658aa4fb962745fd08f42d57156c430 38593ae04c47cb9120d292fde26d7a3a"
got="$(md5sum "$T/a/island_1m_cm.i16" "$T/a/flank_8m_dm.i16" "$T/a/substrate_1m.rgba" | cut -d' ' -f1 | tr '\n' ' ' | sed 's/ $//')"
[ "$got" = "$want" ] && ok "W2 reproduces the game's world files" || bad "W2 got $got"
# W2b / P1 identity (R9): the atoll profile with the v18_roof record (no passes[0].inner) gives the pinned v18 ground byte for byte
python3 -I - profiles/atoll/world.json "$T/v18.json" <<'PY'
import json,sys,os; d=json.load(open(sys.argv[1])); d['record']={'path':'pf:world/erosion/handover/standins/rec_flawless_proposal_v18_roof.json','md5':'9ec1523be0c2084eba8b9195144f839b'}
d['roots']={k:(v if not v.startswith('.') else os.path.abspath(os.path.join(os.path.dirname(sys.argv[1]),v))) for k,v in d['roots'].items()}; json.dump(d,open(sys.argv[2],'w'))
PY
node worldmaker.js build "$T/v18.json" --out "$T/v18" --no-rock --no-heads --no-reef-flat > /dev/null || bad "build v18"
want18="ce77a89cd2f2c1e319dc564eb117a647 9ef86de40862e83aeffbd18b69d33420"
got18="$(md5sum "$T/v18/island_1m_cm.i16" "$T/v18/substrate_1m.rgba" | cut -d' ' -f1 | tr '\n' ' ' | sed 's/ $//')"
[ "$got18" = "$want18" ] && ok "W2b/P1 atoll with record v18 (no inner, before S3) gives the pinned v18 ground, drift $(grep -o '"drift_cells": [0-9]*' "$T/v18/island.json")" || bad "W2b/P1 got $got18"
# R9 pass checks P2-P6: the atoll profile (record v19, the Gate's inner reach + fan) against v18
node worldmaker.js build profiles/atoll/world.json --out "$T/v" --no-rock --no-heads --no-reef-flat > /dev/null || bad "build v19"
# R12 reef flat checks Q1-Q5 (the full atoll build below carries the reef_flat block)
node worldmaker.js build profiles/atoll/world.json --out "$T/rf" --no-rock --no-heads > /dev/null || bad "build reef flat"
node test/reef_flat_checks.js "$T/rf" || bad "reef flat checks Q1-Q5"
node test/pass_checks.js "$T/v" "$T/v18" || bad "pass checks P2-P6"
python3 -I - "$T/v/island.json" /mnt/project-files/world/erosion/handover/standins/rec_flawless_proposal_v21_reach.json <<'PY' && ok "W4 descriptor lists every record place" || bad "W4 places"
import json,sys; d=json.load(open(sys.argv[1])); r=json.load(open(sys.argv[2]))
want=[p['place'] for p in r['pins'] if p.get('place') and p['place']!='spawn']; got=[p['name'] for p in d.get('places',[])]
sys.exit(0 if want==got and len(got)>0 else 1)
PY
node worldmaker.js check "$T/a" >/dev/null && ok "W3a check on fresh export" || bad "W3a check"
# S3 rock (R4): two uncached builds with rock -> same bytes (K1); measures held to the pass numbers; build time (K10)
s3=$(date +%s%N); node worldmaker.js build profiles/atoll/world.json --out "$T/k1a" --no-cache --no-heads --no-caves > /dev/null || bad "rock build a"; e3=$(( ($(date +%s%N) - s3) / 1000000 ))
node worldmaker.js build profiles/atoll/world.json --out "$T/k1b" --no-cache --no-heads --no-caves > /dev/null || bad "rock build b"
diff -rq "$T/k1a" "$T/k1b" >/dev/null && ok "K1 rock build deterministic" || bad "K1 rock builds differ"
[ $e3 -le 90000 ] && ok "K10 build with rock ${e3} ms (<= 90000)" || bad "K10 ${e3} ms"
node test/rock_checks.js "$T/k1a" || bad "rock checks"
node worldmaker.js check "$T/k1a" >/dev/null && ok "W3c check with rock" || bad "W3c check with rock"
[ $e -le 90000 ] && ok "W3b full uncached build ${e} ms (<= 90000)" || bad "W3b build ${e} ms"
# S3 heads (R5): the forest takes ~8 min uncached, so the default run uses the cache; RUN_HEADS=1 proves determinism uncached
NODE_OPTIONS=--max-old-space-size=12000 node worldmaker.js build profiles/atoll/world.json --out "$T/h" > /dev/null || bad "heads build"
node test/heads_checks.js "$T/h" || bad "heads checks"
node worldmaker.js check "$T/h" >/dev/null && ok "W3d check with heads" || bad "W3d check with heads"
NODE_OPTIONS=--max-old-space-size=8000 node test/caves_checks.js "$T/h" || bad "caves checks CV1-CV5"
cmp -s "$T/h/rock_wall.bin" "$T/k1a/rock_wall.bin" && ok "H5 the heads stage leaves the Wall's bytes alone" || bad "H5 rock_wall.bin changed with heads"
if [ "${RUN_HEADS:-0}" = 1 ]; then
  node worldmaker.js build profiles/atoll/world.json --out "$T/h1a" --no-cache --no-caves > /dev/null; node worldmaker.js build profiles/atoll/world.json --out "$T/h1b" --no-cache --no-caves > /dev/null
  cmp -s "$T/h1a/coral_heads.bin" "$T/h1b/coral_heads.bin" && ok "H1 heads build deterministic" || bad "H1 heads builds differ"
fi
# planted faults
sed 's/"md5": "\([0-9a-f]\{31\}\)[0-9a-f]"/"md5": "\10"/' $M > "$T/stale.json"; sed -i 's#"repo": "../../../.."#"repo": "'"$PWD"'/../.."#; s#"pf": #"pf": #' "$T/stale.json"
node worldmaker.js build "$T/stale.json" --out "$T/s" 2>&1 | grep -q "STALE INPUT" && echo "planted fault stale_input caught" || bad "planted stale_input NOT caught"
cp -r "$T/a" "$T/p"; printf '\x07' | dd of="$T/p/substrate_1m.rgba" bs=1 seek=4321 conv=notrunc 2>/dev/null
node worldmaker.js check "$T/p" >/dev/null 2>&1 && bad "planted changed_byte NOT caught" || echo "planted fault changed_byte caught"
head -c 1000 /mnt/project-files/assets/world/island/island_1m_cm.i16 > "$T/short.i16"
python3 -I - "$M" "$T/short.json" "$T/short.i16" <<'PY'
import json,sys,hashlib; m=json.load(open(sys.argv[1])); m["roots"]["here2"]="/"; b=open(sys.argv[3],'rb').read()
m["ground"]["height"]={"path":"here2:"+sys.argv[3].lstrip('/'),"md5":hashlib.md5(b).hexdigest()}; m["roots"]["repo"]=sys.argv[1].rsplit('/',3)[0]+"/../.."
json.dump(m,open(sys.argv[2],'w'))
PY
node worldmaker.js build "$T/short.json" --out "$T/sh" --root pf=/mnt/project-files 2>&1 | grep -q "ground height has" && echo "planted fault short_grid caught" || bad "planted short_grid NOT caught"
node worldmaker.js build $M --out "$T/r" --root pf=/nonexistent 2>&1 | grep -q "ERROR" && echo "planted fault missing_root caught" || bad "planted missing_root NOT caught"
# K13 planted: ground raised 3 m (a stale grid) through the -22 m notch at the Wall (y 20) must fail the seam
cp -r "$T/k1a" "$T/pk"; python3 -I - "$T/pk/island_1m_cm.i16" <<'PY'
import sys,struct; f=sys.argv[1]; b=bytearray(open(f,'rb').read())
for y in range(14,27):
  for x in range(238,246):
    i=(int(round(-y+299.5)))*600+int(round(x+299.5)); v=struct.unpack_from('<h',b,2*i)[0]; struct.pack_into('<h',b,2*i,v+300)
open(f,'wb').write(b)
PY
node test/rock_checks.js "$T/pk" "$T/v" profiles/atoll/world.json 2>&1 | grep -q "FAIL K3" && echo "planted fault ground_through_notch caught" || bad "planted ground_through_notch NOT caught"
# planted: one index past its piece's vertex count in the coral file must fail H6
cp -r "$T/h" "$T/ph"; node -e 'const f=process.argv[1],fs=require("fs"),b=fs.readFileSync(f);b.writeUInt32LE(0x7fffffff,8+20+24*b.readUInt32LE(8+12));fs.writeFileSync(f,b)' "$T/ph/coral_heads.bin"
node test/heads_checks.js "$T/ph" 2>&1 | grep -q "FAIL H6" && echo "planted fault coral_index caught" || bad "planted coral_index NOT caught"
if [ "${1:-}" = "--godot" ]; then
  G=$2; (cd ../../engine/godot && "$G" --headless --path . --script res://tests/test_world_stamp.gd 2>&1 | grep -E "^(WS|RESULT)") | tee "$T/g.txt"
  grep -q "RESULT PASS" "$T/g.txt" && ok "G1 game honours the stamp" || bad "G1"
  (cd ../../engine/godot && "$G" --headless --path . --script res://tests/test_coral_pieces.gd 2>&1 | grep -E "^(CP|RESULT)") | tee "$T/gc.txt"
  grep -q "RESULT PASS" "$T/gc.txt" && ok "G2 game loads the heads with collision" || bad "G2"
fi
# World rules (v8 WORLD_RULES R1-R3, R8, R9, R12, R13 geometry): the checker runs on today's lagoon and catches planted layout faults
n=$(node rules.js ../../engine/godot/world_dress/lagoon_keyframe.json 2>&1 | grep -cE '^(PASS|FAIL) R(1|2|3|8|9|12|13) ')
[ "$n" = 7 ] && ok "WR0 rules checker prints R1 R2 R3 R8 R9 R12 R13 on lagoon_keyframe" || bad "WR0 rules checker ($n lines)"
python3 -I - ../../engine/godot/world_dress/lagoon_keyframe.json "$T/wr_halo.json" "$T/wr_lane.json" <<'PY'
import json,sys,copy
m=json.load(open(sys.argv[1])); a=copy.deepcopy(m); b=copy.deepcopy(m)
rock=[i for i in m['items'] if i['p'].startswith('SB_Bommie_2')][0]
t=copy.deepcopy([i for i in m['items'] if i['p']=='kf_LG_seagrass_m2_1_2_r'][0]); t['at']=[t['at'][0]+2.6,t['at'][1]+4.0,t['at'][2]]; a['items'].append(t)   # a meadow tile slid onto SB_Bommie_2's sand halo
t=copy.deepcopy(rock); t.pop('with',None); t['at']=[rock['at'][0]+3.3,rock['at'][1],0.0]; b['items'].append(t)   # a second head jammed 0.5-0.8 m beside SB_Bommie_2: one more lane under 3 m
json.dump(a,open(sys.argv[2],'w')); json.dump(b,open(sys.argv[3],'w'))
PY
node rules.js "$T/wr_halo.json" ../../engine/godot/assets/world/lagoon_keyframe 2>&1 | grep -q "^FAIL R8" && echo "planted fault grass_in_halo caught" || bad "planted grass_in_halo NOT caught"
l0=$(node rules.js ../../engine/godot/world_dress/lagoon_keyframe.json | grep -o '([0-9]* under 3 m)' | grep -o '[0-9]*' | head -1); l1=$(node rules.js "$T/wr_lane.json" ../../engine/godot/assets/world/lagoon_keyframe | grep -o '([0-9]* under 3 m)' | grep -o '[0-9]*' | head -1)
[ "${l1:-0}" -gt "${l0:-0}" ] && echo "planted fault jammed_head caught (lanes under 3 m $l0 -> $l1)" || bad "planted jammed_head NOT caught ($l0 -> $l1)"
node test/r3_calib.js | tee "$T/r3cal.txt" | tail -1; grep -q "all cases right" "$T/r3cal.txt" && ok "WR3 ledge detector right on 10 synthetic rocks (tiered pass, dome/step/tall tiers fail)" || bad "WR3 ledge calibration"
node rules.js --rules v0.2 2>&1 | grep -q "hero H up to 16 m" && ok "WR1b R1 v0.2 draft (join 1 m, one hero massif per 40 m cell)" || bad "WR1b R1 v0.2 option"
# Roam (22 Dec): the layout from random swimmer places; a layout with its rocks taken out on one side must read emptier from the same places; growth is repeatable and keeps rule 1's lanes
LV=../../engine/godot/world_dress/lagoon_v8.json; PC=../../engine/godot/assets/world/lagoon_keyframe
python3 -I -c 'import json,sys; m=json.load(open(sys.argv[1])); m["items"]=[i for i in m["items"] if i["at"][1]<12 or "seagrass" in i["p"]]; json.dump(m,open(sys.argv[2],"w"))' $LV "$T/ro_cut.json"
e() { node rules.js "$1" $PC --roam 3:garden:40 --zone_of $LV | grep -o 'EMPTY [0-9]*' | grep -o '[0-9]*'; }
e0=$(e $LV); e1=$(e "$T/ro_cut.json"); [ -n "$e0" ] && [ "${e1:-0}" -gt "$((e0 + 10))" ] && echo "planted fault half_the_garden_gone caught (empty views $e0 % -> $e1 %)" || bad "planted half_the_garden_gone NOT caught ($e0 -> $e1)"
node grow_islands.js $LV $PC "$T/gi_a.json" --yaw 53.1744 --seed 4 > /dev/null; node grow_islands.js $LV $PC "$T/gi_b.json" --yaw 53.1744 --seed 4 > /dev/null
cmp -s "$T/gi_a.json" "$T/gi_b.json" && ok "GI1 outer islands repeat from their seed" || bad "GI1 outer islands differ"
l0=$(node rules.js $LV $PC | grep -o '([0-9]* under 3 m)' | grep -o '[0-9]*' | head -1); l1=$(node rules.js "$T/gi_a.json" $PC | grep -o '([0-9]* under 3 m)' | grep -o '[0-9]*' | head -1)
[ "${l1:-99}" -le "${l0:-0}" ] && ok "GI2 outer islands add no lane under 3 m ($l0 -> $l1)" || bad "GI2 outer islands add narrow lanes ($l0 -> $l1)"
echo "== worldmaker result: $([ $rc = 0 ] && echo ALL GREEN || echo FAILURES)"; exit $rc
