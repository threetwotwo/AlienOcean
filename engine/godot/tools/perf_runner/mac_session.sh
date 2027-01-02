#!/bin/bash
# Mac session 0.1.0 (60 fps thread, 23 Dec 2026): every open speed question in one go, the most important first. About 40 minutes, full screen.
# Each step is a run of its own and its files are kept as soon as it ends, so a session stopped half way still answers the first questions.
#   1 speed    Quality: six still views, each also at a quarter of the pixels and at the 6 Dec render size. How fast is it now, and is
#              the time in the pixels or in the processor and triangles? (IF ONLY ONE RUN IS DONE, THIS ONE)
#   2 swim     Quality, 3 minutes of free swimming: the 0.10.0 gate's own numbers (6 Dec: mean 35.7 ms, p99 52), GPU hangs, memory
#   3 parts    the key view and a close coral view: what each system and each of the December cuts costs, switched on and off
#   4 passes   three views on Vulkan: GPU time of each drawing pass (Metal gives none)
#   5 garden   the locked garden key frame as in play (lens off) and with its photo lens, and what each of its parts costs
#   6 picture  the key view as the cloud draws it, to lay beside the cloud's picture
#   7 fast     Performance, 2 minutes of free swimming
#   mirror     (only when named; second session) the water's mirror off, and as heavy as on 22 Dec, and the fish drawn twice as until 23 Dec: what each costs; and nothing of the world drawn, which leaves the fixed price of a frame,
#              with the slow and the fast frames apart (the mirror is drawn every second frame)
#   shade      (only when named; second session) what the sand's and the corals' own shading costs: drawn plain grey, the sand without its texture blend,
#              without the light net, without ripples (adapters/godot/test_level/cost_probes.gd); and the drifting specks. Says what to rewrite first
#   sea        (only when named; second session, asked by the water thread) the sea seen from below without one of its parts at a time (AO_SEA_PROF's bits)
#   empty      (only when named; third session) the key view with nothing of the world drawn: which part of the fixed price costs what
#   grain      (only when named; third session) the heaviest parts at coarser mesh levels, the picture without any shading (is it the triangles smaller than a pixel?), and each material drawn plain grey
#   cuts       (only when named; third session) what the cuts of 23 Dec bring: the sand's baked ripples, its small programs, the sun's light once a picture, the
#              depth pre-pass without materials, simple far fish, coarser sand, the water in smaller programs, block compressed textures, no slantwise reads; and what the water's veil costs. On Vulkan, so each drawing pass has its own GPU time
#   modes      (only when named; third session) other enlargers and picture sizes beside today's FSR 1 + TAA at 0.42: time and a picture of each
#   film       (only when named; third session) the same enlargers and sizes filmed in motion (tools/clean_film.sh), about 1 GB of pictures
#   swim_slots (only when named; third session) the swim again as before 23 Dec: the corals' buffers not made anew (AO_REEF_STILL=0: does their smoothing cost time?), the camera on the game's 60 steps (AO_VIEW_SMOOTH=0: how uneven was the motion?)
#   programs   (only when named; fourth session) the game stands still and each material's program is written anew with a part left out: where the shading time goes (tools/perf_runner/program_bench.gd)
#   garden_level (only when named; sixth session) the calm garden as a level: five views in Quality with what its parts cost, then in Performance, each with a swim along the way in; each pass on the card (Vulkan); without the corals' own life (tools/perf_runner/place_time.gd)
#   garden_now, garden_fast, garden_parts, garden_old, garden_net, garden_card, garden_sway, garden_next, swim_lagoon (only when named; seventh session, 27 Dec) the calm garden as in play in Quality, then in Performance; what each of its parts,
#              each thing that lives there and each cut costs; the same garden with every cut of 25 to 27 Dec off; with the light net of 24 Dec; each drawing pass; with bending sea fans; the garden still waiting for its yes (a build of its own beside this one, NEXT=dir); two minutes of the lagoon
# Usage: GODOT=.../Godot.app/Contents/MacOS/Godot tools/perf_runner/mac_session.sh OUT [step ...]     GARDEN=dir with the garden's files
#   DRY=1 only says what would run; WINDOWED=1 (rehearsal in the cloud) small windows, two views, short timings
# A step that fails is named at the end; the others still run. A step already done in OUT (OUT/<step>/DONE) is skipped: run it again to go on.
set -u
cd "$(dirname "$0")/../.."
. tools/perf_runner/godot_open.sh
OUT=${1:?where the results go}; shift; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
: "${GODOT:?set GODOT to the Godot binary}"; export GODOT
P="$PWD"; bad=""; W=${WINDOWED:-0}; GARDEN=${GARDEN:-}
[ -n "$GARDEN" ] && GARDEN="$(cd "$GARDEN" && pwd)"
MODES=${MODES:-fsr2:0.42,fsr2:0.42:smaa,metalfx_temporal:0.42,fsr2:0.5,fsr2:0.5:smaa,metalfx_temporal:0.5,fsr:0.59,fsr2:0.59,fsr2:0.59:smaa,metalfx_temporal:0.59}
ST=res://tools/perf_runner/stations_mac_session.json
if [ "$W" = 1 ]; then export PROFILES=960x540; T=(--settle 0.2 --measure 0.2 --toggle-measure 0.2); SWIM=0.1; SHORT=0.05; O1=(--only start,garden_close); O2=garden_close; O3=garden_close; NP=2; R5=1; R3=1; TG=shadow_copy_light,schools; else T=(--settle 8 --measure 4 --toggle-measure 2); SWIM=3; SHORT=2; O1=(); O3=keyframe_view,garden_close; NP=18; R5=2; R3=3
  TG=shadows,reef_light,god_rays,cortao,bloom,taa,sea,grass,schools,lagoon_reef,lagoon_dress,reef_fine_pick,sand_levels,shadow_copy_light,sun_2split; fi
note() { [ "$(uname)" = Darwin ] || return 0; { date -u +%H:%M:%SZ; pmset -g therm; pmset -g batt; uptime; ps -Aceo pcpu,comm -r | head -6; } >> "$OUT/machine.txt" 2>&1; }

speed() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --no-toggles --scales 0.21,0.5 ${O1[@]+"${O1[@]}"} "${T[@]}"; }
swim() { OUT="$D" bash tools/perf_runner/run_free_swim.sh quality $SWIM $([ "$W" = 1 ] && echo --windowed --warmup-s 1); [ -f "$D/quality/free_swim.json" ]; }
parts() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --ab-rounds 2 "${T[@]}" --toggles $TG; }
# cause (after the first session, 23 Dec): every heavy part hidden in turn, coarser mesh levels, and the game's own steps paused
cause() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --ab-rounds $R5 "${T[@]}" --details 2,4 --part-times $NP --toggles game_steps; }
mirror() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --ab-rounds $R3 "${T[@]}" --toggles world_seen,mirror,mirror_light,mirror_sand,fish_once,eye_reef_coarse,eye_fish_coarse; }
shade() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --ab-rounds $R3 "${T[@]}" --toggles plain_ground,ground_noblend,ground_nonet,ground_noripple,plain_seabed,motes,motes_quads,snow_far; }
sea() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only ${O2:-keyframe_view,open_ocean_level} --ab-rounds $R3 "${T[@]}" --toggles sea_flat,sea_no_slope,sea_no_above,sea_no_foam,sea_no_shafts,sea_own_shafts,sea_no_image,sea_one_facet; }
empty() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only key_empty --ab-rounds $R3 "${T[@]}" --scales 0.21 --toggles mirror,god_rays,bloom,taa,cortao,caustics,shadows,game_steps,eye_veil,eye_effects,shade_map,sea_steps,schools,grass; }
grain() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --ab-rounds $R5 "${T[@]}" --part-coarser $((NP > 10 ? 10 : NP)) --toggles overdraw,light_only,eye_reef_coarse,caustics,plain_ground,plain_rock,plain_seabed,plain_fish,plain_grass; }
cuts() { AO_PRESET=quality OUT="$D" DRIVER=${DRIVER-vulkan} bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --ab-rounds $R3 "${T[@]}" --toggles sand_bake,ground_split,sun_once,ao_own_normal,fish_far,sand_coarse,tex_packed,aniso_off,eye_veil; }
programs() { AO_TIMEOUT=2700 AO_PRESET=quality OUT="$D" PERF_SCRIPT=res://tools/perf_runner/program_bench.gd bash tools/perf_runner/run_perf.sh --stations $ST --only ${O2:-keyframe_view,garden_close} --no-toggles --settle $([ "$W" = 1 ] && echo 0.2 || echo 8) --measure 1.5 --toggle-measure $([ "$W" = 1 ] && echo 0.2 || echo 1.5) --part-times 1; }
garden_level() {      # card: on Vulkan, what each drawing pass takes on the card; plain: Quality without the corals' own life (tones, relief, velvet, polyps); grey: with the grey stand-in, so the difference is what the girl costs
  local p ok=0; for p in ${GARDEN_RUNS:-quality performance card plain}; do local e=(AO_UNCAPPED=1 AO_PRESET=quality) f=() q=(--questions none)
    case $p in quality) q=(--ride 1.5);; performance) e=(AO_UNCAPPED=1 AO_PRESET=performance); q=(--questions none --ride 1.5);; card) e+=(AO_GPU_MARKS=1); f=(--rendering-driver vulkan --gpu-profile);; plain) e+=(AO_CORAL_LIFE=0);; grey) e+=(AO_GIRL_BODY=grey);;
      now) q=(--questions none --ride 1.5);; fast) e=(AO_UNCAPPED=1 AO_PRESET=performance); q=(--questions none --ride 1.5);; parts) q=();; programs) q=(--questions programs --only ${PROGRAM_VIEWS:-arrival,ledge,way_in} --ride 1.5);; next) q=(--questions none --ride 1.5);; next_plain) q=(--questions none --only arrival,ledge --water gap_dark=0,sand_seam=0);;
      today) q=(--questions today --only start,arrival,ledge,way_in --ride 1.5);; now29) q=(--questions now29 --only start,arrival,ledge,way_in,ship_near,ship_far,seated,scan --ride 1.5);;
      now30) q=(--questions now30 --only start,arrival,ledge,way_in,ship_near,seated,scan --ride 1.5 --night 1);; fast30) e=(AO_UNCAPPED=1 AO_PRESET=performance); q=(--questions none --only start,arrival,ledge,way_in,polyps_close,life_garden,life_school,ship_near,seated,domes_glass --ride 1.5 --night 1);;
      fastcard) e=(AO_UNCAPPED=1 AO_PRESET=performance AO_GPU_MARKS=1); f=(--rendering-driver vulkan --gpu-profile); q=(--questions none --only start,arrival,ledge,ship_near);; fastnet) e=(AO_UNCAPPED=1 AO_PRESET=performance AO_NET_EVERY=2); q=(--questions none --only arrival,ledge --ride 1.5);;
      now31) q=(--questions none --only start,arrival,ledge,way_in,ship_near,scan --ride 1.5 --night 1);; new31) q=(--questions crab,foxfaces,soft_corals --only start_rock,wave,anemone,carpet,shrimp,life_school,foxes,cowfish,triggerfish,her,tall_rock,rock_arch,end_wall);; sand31) q=(--questions none --only sand_close);; sand31off) q=(--questions none --only sand_close); e+=(AO_SAND_CLOSE=0);;
      fast31) e=(AO_UNCAPPED=1 AO_PRESET=performance); q=(--questions none --only start,arrival,ledge,way_in,ship_near --ride 1.5 --night 1);;
      first) mkdir -p "$D/home_first/Library/Application Support"; q=(--questions none --only start,arrival --ride 1.5); e+=(HOME="$D/home_first");;
      lazy|lazyagain) mkdir -p "$D/home_lazy/Library/Application Support"; q=(--questions none --only start,arrival --ride 1.5); e+=(HOME="$D/home_lazy" GODOT_MTL_SHADER_LOAD_STRATEGY=lazy);;
      was30) q=(--questions none --only start,arrival,ledge,way_in,ship_near --ride 1.5); e+=(AO_OWN_LIGHT=0 AO_KNOBS=0 AO_LAMP_COUNTS=0 AO_REEF_JUMPS=0);;
      was29) q=(--questions none --only start,arrival,ledge,way_in --ride 1.5); e+=(AO_CORAL_BIG=1 AO_KEPT_SHADE=0 AO_CORNER_ORDER=0 AO_STILL_ROWS=0 AO_HAZE_PROGRAMS=0 AO_REEF_FAR_PROGRAM=0 AO_VIEW_SMOOTH=0);; shade) e+=(AO_KEPT_SHADE=1); q=(--questions none --only arrival,ledge,way_in --ride 1.5);;
      net) q=(--questions none --only arrival,ledge --water net_long=0,net_soft=1,net_knots=0,net_dark=1,net_hue=0);; sway) e+=(AO_REEF_SWAY=1);; bare) q=(--questions none --ride 1.5); e+=(AO_SUIT_CLOTH=0 AO_GIRL_PACK=0 AO_FISH_SHADE=0);;
      old) q=(--questions none --ride 1.5); e+=(AO_REEF_BEHIND=0 AO_ROCK_SHADOW_SHAPE=0 AO_MAP_COPIES=0 AO_REEF_EYE_TIGHT=0 AO_REEF_GLASS_TIGHT=0 AO_SAND_TILES=0 AO_QUALITY_LINES=0);; esac
    mkdir -p "$D/$p"; AO_LAST="PLACE done" AO_TIMEOUT=${PLACE_TIMEOUT:-900} ao_godot_open "$D/$p/godot.log" "${e[@]}" -- --path "$P" ${f[@]+"${f[@]}"} $([ "$W" = 1 ] && echo --windowed --resolution 960x540) --script res://tools/perf_runner/place_time.gd -- \
      --record res://sandboxes/calm_garden/profile.json --views res://tools/perf_runner/views_calm_garden.json --out "$D/$p" --secs $([ "$W" = 1 ] && echo 0.2 || echo 3) ${q[@]+"${q[@]}"} $([ "$W" = 1 ] && echo --windowed ${REHEARSE:---count --only arrival})
    grep "^PLACE\|^GRAPHICS" "$D/$p/godot.log"; grep -q "^PLACE done" "$D/$p/godot.log" || ok=1; done; return $ok
}
garden_now() { GARDEN_RUNS=now garden_level; }
garden_fast() { GARDEN_RUNS=fast garden_level; }
garden_parts() { GARDEN_RUNS=parts PLACE_TIMEOUT=${PLACE_TIMEOUT:-1500} garden_level; }
garden_old() { GARDEN_RUNS=old garden_level; }
garden_programs() { GARDEN_RUNS=programs PLACE_TIMEOUT=${PLACE_TIMEOUT:-1500} garden_level; }      # the corals' and the sand's own programs, piece by piece
garden_today() { GARDEN_RUNS=today PLACE_TIMEOUT=${PLACE_TIMEOUT:-1200} garden_level; }      # the short session of 28 Dec: what the big parts cost and what each cut of the day brings
garden_now29() { GARDEN_RUNS=now29 PLACE_TIMEOUT=${PLACE_TIMEOUT:-2400} garden_level; }      # the run of 29 Dec: how fast it is, what each cut of the day before brings, the ship near and far and from its seat
garden_now30() { GARDEN_RUNS=now30 PLACE_TIMEOUT=${PLACE_TIMEOUT:-2400} garden_level; }      # the run of 30 Dec: how fast it is since the corals, rock and sand carry their own light, what each part costs, the ship, Atlas's scan, and the glowing night at the end
garden_fast30() { GARDEN_RUNS=fast30 PLACE_TIMEOUT=${PLACE_TIMEOUT:-1500} garden_level; }      # the same in Performance, the night too
garden_fastcard() { GARDEN_RUNS=fastcard PLACE_TIMEOUT=${PLACE_TIMEOUT:-2700} garden_level; }      # the next run: where Performance's time goes, pass by pass (the run of 30 Dec: 15 of its 25 ms stay whatever is drawn)
garden_fastnet() { GARDEN_RUNS=fastnet garden_level; }      # and Performance with the nets of light drawn every second picture
garden_now31() { GARDEN_RUNS=now31 PLACE_TIMEOUT=${PLACE_TIMEOUT:-2400} garden_level; }      # the next run: how long the first start takes (905 s on 30 Dec), no stop at nightfall (2.8 s), Atlas's scan with the foxfaces there
garden_new31() { GARDEN_RUNS=new31 garden_level; }      # what the porcelain crab costs from 1 m, the great anemone under it and its like (PR 1060), the foxface pair, the cowfish, the triggerfish, her hair from .9 m, and the new rocks from the start to the garden's end: a picture of each
garden_first() { GARDEN_RUNS="lazy first lazyagain" PLACE_TIMEOUT=${PLACE_TIMEOUT:-2400} garden_level; }      # the first start as on a new Mac (a HOME of its own, so none of Godot's kept programs), only the used kinds of every program built against all of them, then the lazy one started again
garden_sand31() { GARDEN_RUNS="sand31 sand31off" garden_level; }      # what the sand's close ripples cost, looking down at open sand (PR 1048)
garden_fast31() { GARDEN_RUNS=fast31 PLACE_TIMEOUT=${PLACE_TIMEOUT:-1200} garden_level; }      # Performance, the night swim too (2.5 s)
garden_was30() { GARDEN_RUNS=was30 garden_level; }      # the same garden with the cuts since the run of 29 Dec off, in one
storm30() {      # the storm over deep water beside the calm sea there, from above and from below, in both settings (tools/perf_runner/storm_time.gd)
  local p ok=0; for p in quality performance; do mkdir -p "$D/$p"
    AO_LAST="PLACE done" AO_TIMEOUT=${PLACE_TIMEOUT:-600} ao_godot_open "$D/$p/godot.log" AO_UNCAPPED=1 AO_PRESET=$p -- --path "$P" $([ "$W" = 1 ] && echo --windowed --resolution 960x540) --script res://tools/perf_runner/storm_time.gd -- --out "$D/$p" --secs $([ "$W" = 1 ] && echo 0.2 || echo 4) $([ "$W" = 1 ] && echo --windowed)
    grep "^PLACE" "$D/$p/godot.log"; grep -q "^PLACE done" "$D/$p/godot.log" || ok=1; done; return $ok
}
garden_was29() { GARDEN_RUNS=was29 garden_level; }      # the same garden with those cuts off, in one
garden_shade() { GARDEN_RUNS=shade garden_level; }      # the same garden with the sun's shadows drawn once and kept (AO_KEPT_SHADE=1): its time and its pictures beside garden_today's
garden_net() { GARDEN_RUNS=net garden_level; }
garden_card() { GARDEN_RUNS=card garden_level; }
garden_bare() { GARDEN_RUNS=bare garden_level; }      # without her loose suit, her backpack and the shade that the fish seek
garden_sway() { GARDEN_RUNS=sway garden_level; }
garden_next() {      # another build's folder beside this one: its own files, the same questions
  local up; up="$(cd "$P/../../.." && pwd)"
  if [ -z "${NEXT:-}" ] && [ -d "$up/next_files" ]; then      # made here and not before: a clone of this build, with all that Godot has read in for it, and the next garden's own files over it
    [ -d "$up/AlienOcean_c" ] && mv "$up/AlienOcean_c" "$up/parts/old_c_$(date +%s)"
    { cp -Rc "$up/AlienOcean_b" "$up/AlienOcean_c" || cp -R "$up/AlienOcean_b" "$up/AlienOcean_c"; } && cp -R "$up/next_files/." "$up/AlienOcean_c/"
  fi
  local P=${NEXT:-$up/AlienOcean_c/engine/godot}; [ -f "$P/project.godot" ] || { echo "no next garden beside this build"; return 1; }
  P="$(cd "$P" && pwd)"; ao_import "$P" "$D/import.log" || { echo "the next garden could not be read in"; return 1; }; GARDEN_RUNS="next next_plain fast" garden_level
}
swim_lagoon() { OUT="$D" bash tools/perf_runner/run_free_swim.sh quality $SHORT $([ "$W" = 1 ] && echo --windowed --warmup-s 1); [ -f "$D/quality/free_swim.json" ]; }
modes() { AO_PRESET=quality OUT="$D" bash tools/perf_runner/run_perf.sh --stations $ST --only $O3 --no-toggles "${T[@]}" --modes $MODES --mode-frames $([ "$W" = 1 ] && echo 2 || echo 60); }
film() { WINDOWED=$W AO_TIMEOUT=2400 bash tools/clean_film.sh "$D"; }
swim_slots() { SWIM_ENV="AO_REEF_STILL=0 AO_VIEW_SMOOTH=0" OUT="$D" bash tools/perf_runner/run_free_swim.sh quality $SHORT $([ "$W" = 1 ] && echo --windowed --warmup-s 1); [ -f "$D/quality/free_swim.json" ]; }
passes() { AO_PRESET=quality OUT="$D" DRIVER=vulkan bash tools/perf_runner/run_perf.sh --stations $ST --no-toggles --only start,keyframe_view,garden_close,open_ocean_level "${T[@]}"; }
garden() {
  [ -n "$GARDEN" ] && [ -f "$GARDEN/pack/scene.json" ] || { echo "no garden files"; return 1; }
  local g=$GARDEN w=(--fullscreen) e=(); [ "$W" = 1 ] && { w=(--windowed --resolution 960x540); e=(AO_WINDOWED=1 SECS=0.2); }
  grep -q _cast_light tools/keyframe_stage.gd && e+=(CAST=1 CAST_FAR=160)      # the lighter shadows of plans/look/keyframe_in_game/lighter_dec23, where its patch is in: timed as one switch
  local l; l=$(ls "$g"/lists/*.json | tr '\n' ','); l=${l%,}      # every swap list that came with the garden; its light is the level's own (LIGHT), as run.txt beside them says
  ao_godot_open "$D/godot.log" ${e[@]+"${e[@]}"} AO_STYLE=nemo AO_TAA=1 PARTS=1 STAGE=pack LEVELS=0 LIGHT=garden_keyframe CAMS=key BOX="play:lens=0,clock=600.4;photo:lens=3,clock=600.4" W=1440 HH=810 OUT="$D" PACK="$g/pack" \
    GIRL="$g/girl/girl.bin" SAND=lag PLANTS=game SWAP="$l" SWAP_DIR="$g/swap" -- --path "$P" "${w[@]}" --script res://tools/perf_runner/garden_time.gd
  grep "^GARDEN\|^STAGE frame" "$D/godot.log"; [ -f "$D/garden_time.json" ]
}
picture() {
  ao_godot_open "$D/godot.log" AO_FULL_RES=1 AO_STYLE=nemo AO_TAA=1 AO_HOUR=12 AO_COH_SWIM=6 AO_COH_SETTLE=48 AO_COH_SS=1 AO_COH_VIEWS=key -- \
    --path "$P" --fixed-fps 5 --script res://tools/coherence_shots.gd -- assets/world/lagoon_base assets/world/worldtex assets/world/lagoon_keyframe "$D" 1440 810
  [ -f "$D/key.png" ]
}
fast() { OUT="$D" bash tools/perf_runner/run_free_swim.sh performance $SHORT $([ "$W" = 1 ] && echo --windowed --warmup-s 1); [ -f "$D/performance/free_swim.json" ]; }

[ "${DRY:-0}" = 1 ] || { command -v caffeinate > /dev/null && { caffeinate -dims -w $$ & }; { git rev-parse HEAD 2> /dev/null || cat ../../BUILD.txt; date -u; uname -a; } > "$OUT/build.txt"; }
# Godot is opened once for a few seconds before anything is timed: through macOS's own launcher, or else directly. Neither works: stop here.
if [ "${DRY:-0}" != 1 ]; then
  echo "Checking that Godot opens (a few seconds) ..."; rm -f "$OUT/launch.txt"
  for way in "" 1; do
    export AO_NO_OPEN=$way; L=(); [ "$W" = 1 ] && L=(--windowed)
    AO_TIMEOUT=60 ao_godot_open "$OUT/launch.log" -- --path "$P" --script res://tools/perf_runner/launch_check.gd -- --out "$OUT/launch.txt" ${L[@]+"${L[@]}"}
    [ -s "$OUT/launch.txt" ] && break
  done
  if [ -s "$OUT/launch.txt" ]; then echo "Godot opens: $(cat "$OUT/launch.txt")"
  else echo; echo "STOPPED: Godot did not open or did not fill the screen, so nothing was measured. Nothing more to do; tell Claude \"it stopped\"."; tail -3 "$OUT/launch.log"; exit 3; fi
fi
todo=("$@"); [ ${#todo[@]} -gt 0 ] || todo=(speed swim parts passes garden picture fast cause)
n=0; for s in "${todo[@]}"; do
  n=$((n+1)); D="$OUT/$s"; echo; echo "== $n of ${#todo[@]}: $s  $(date +%H:%M)"
  [ "${DRY:-0}" = 1 ] && { declare -f "$s"; continue; }
  [ -f "$D/DONE" ] && { echo "   already done"; continue; }
  mkdir -p "$D"; note
  if "$s" > "$D/step.log" 2>&1; then touch "$D/DONE"; grep -h "^PERF \|^SCALE\|^TOGGLE\|^PART\|^BENCH\|^FREE_SWIM\|^GARDEN\|^PLACE" "$D/step.log" "$D"/*/godot.log 2>/dev/null | sort -u | cut -c1-150
  else echo "   $s did not finish: $(tail -1 "$D/step.log" | cut -c1-160)"; bad="$bad $s"; fi
  [ "$W" = 1 ] || sleep 15      # the chip cools a little, so one step does not slow the next
done
[ "${DRY:-0}" = 1 ] || note
echo; echo "MAC SESSION $([ -z "$bad" ] && echo complete || echo "done, except:$bad") -> $OUT"
[ -z "$bad" ]
