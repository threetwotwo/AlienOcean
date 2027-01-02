#!/bin/bash
# Nightly run (test audit, 28 Nov 2026; the 1.0.0 soak added 4 Dec): every cloud suite on the current checkout, one summary line per suite and a final
# NIGHTLY GREEN / NIGHTLY RED line. Cloud only (lavapipe Vulkan + xvfb for the GPU checks). Fetches Godot 4.7 if GODOT is unset.
# Usage: tests/nightly.sh [out_dir]        exit 0 = green.  Speed checks report only here (AO_TIMING_GATE unset).
set -u
export GALLIVM_PERF=${GALLIVM_PERF:-no_aos_sampling}   # cloud renderer: without it Godot loses most of the bounce light (CHANGELOG 22 Dec); no effect on a real GPU
cd "$(dirname "$0")/.."
OUT=${1:-/tmp/ao_nightly_$(date -u +%Y%m%dT%H%M%SZ)}
mkdir -p "$OUT"
if [ -z "${GODOT:-}" ]; then
  GD=${GODOT_DIR:-/tmp/ao_godot}
  if [ ! -x "$GD/Godot_v4.7-stable_linux.x86_64" ]; then
    mkdir -p "$GD"
    curl -sSL -o "$GD/g.zip" https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip && (cd "$GD" && unzip -o -q g.zip)
  fi
  GODOT="$GD/Godot_v4.7-stable_linux.x86_64"
fi
export GODOT
[ -x "$GODOT" ] || { echo "NIGHTLY RED: no Godot binary"; exit 2; }
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
export XVFB=${XVFB:-"xvfb-run -a"}
G="$GODOT"
# Swap for the cloud box (test thread, 19 Dec): the waterline render's first frame builds every lagoon pipeline on lavapipe
# (LLVM on the CPU) and peaks at ~13.6 GB RSS on a 15 GB box with no swap, so the kernel killed it (nightly a7ef8ed: no
# waterline frames for LC1/LC3). Bisect: 9.8 GB on 12 Dec ead20e4, creeping up with each merge, over the edge at #314.
# Godot's own counters stay ~2.4 GB: the rest is the CPU driver's compile memory, which a GPU (the Mac) doesn't spend.
# 8 GB of swap lets it finish (main c69d34e: 6 frames, 14 min, ~2 GB swapped). Only when root and no swap is on; removed
# at exit. AO_NIGHTLY_SWAP_GB=0 turns it off.
SWAP_GB=${AO_NIGHTLY_SWAP_GB:-8}; SWAPF=/tmp/ao_nightly_swap
if [ "$SWAP_GB" -gt 0 ] && [ "$(id -u)" = 0 ] && [ -z "$(swapon --show --noheadings 2>/dev/null)" ]; then
  if fallocate -l "${SWAP_GB}G" "$SWAPF" && chmod 600 "$SWAPF" && mkswap "$SWAPF" > /dev/null && swapon "$SWAPF"; then
    trap 'swapoff "$SWAPF" 2>/dev/null; rm -f "$SWAPF"' EXIT
    echo "swap: ${SWAP_GB} GB on for the cloud render"
  else rm -f "$SWAPF"; echo "swap: could not add ${SWAP_GB} GB (the waterline render may run out of memory)"; fi
fi
# Python modules the judges import (made_vs_drawn.py needs scipy; a fresh cloud container has numpy + PIL but not scipy, 23 Dec)
for m in numpy PIL scipy numba; do python3 -c "import $m" 2>/dev/null || pip install -q "$([ $m = PIL ] && echo pillow || echo $m)" > /dev/null 2>&1 || echo "python: could not install $m"; done
# Vulkan headers for the handover suite's counting layer (27 Dec: handover_count/run.sh compiles layer.c against vk_layer.h)
if [ ! -f /usr/include/vulkan/vk_layer.h ] && [ "$(id -u)" = 0 ]; then
  (apt-get install -y -q libvulkan-dev > /dev/null 2>&1 || { apt-get update -q > /dev/null 2>&1 && apt-get install -y -q libvulkan-dev > /dev/null 2>&1; }) || echo "apt: could not install libvulkan-dev"
fi
ASSETS_OK=1
python3 ../../tools/fetch_assets.py --root "${ASSET_ROOT:-/mnt/project-files}" > "$OUT/assets.txt" 2>&1 || { ASSETS_OK=0; echo "assets: $(tail -1 "$OUT/assets.txt")"; }
"$G" --headless --path . --import > "$OUT/import.log" 2>&1
rc=0; lines=()
suite() {   # suite NAME command...   (output to OUT/NAME.txt; records the time and result)
  local name=$1; shift; local t0=$SECONDS
  # one hung suite must not eat the night (23 Dec: lagoon_reef printed all PASS, then its Godot slept at quit for 80 min):
  # each suite gets AO_SUITE_TIMEOUT s (default 3 h; run_all ~1.7 h and soak ~1.1 h are the longest), then any Godot left is stopped
  local st=0; timeout -k 60 "${AO_SUITE_TIMEOUT:-10800}" "$@" > "$OUT/$name.txt" 2>&1 || st=$?
  # a kill well before the limit is not a hang: 2 Jan place_speed was "Killed" after 255 s (out of memory), not hung
  if [ $st = 124 ] || [ $st = 137 ]; then
    if [ $((SECONDS - t0)) -ge "${AO_SUITE_TIMEOUT:-10800}" ]; then echo "FAIL $name TIMED OUT after ${AO_SUITE_TIMEOUT:-10800} s (hung)" >> "$OUT/$name.txt"
    else echo "FAIL $name KILLED after $((SECONDS - t0)) s (exit $st; out of memory?)" >> "$OUT/$name.txt"; fi
    pkill -f "$(basename "$G") --path" 2>/dev/null; sleep 2; fi
  if [ $st = 0 ]; then lines+=("PASS $name ($((SECONDS - t0)) s)"); else lines+=("FAIL $name ($((SECONDS - t0)) s): $(grep -E "FAIL|NOT CAUGHT" "$OUT/$name.txt" | head -3 | tr '\n' ' ' | cut -c1-300)"); rc=1; fi
}
# run_all grew past 3 h on 2 Jan (cut in M31 fish schools, nothing hung): it gets AO_RUN_ALL_TIMEOUT (default 4.5 h)
AO_SUITE_TIMEOUT=${AO_RUN_ALL_TIMEOUT:-16200} suite run_all env OUT="$OUT/run_all" bash -c 'mkdir -p "$OUT"; bash tests/run_all.sh 2 60'
suite sky_map $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sky_map.gd
suite star_field $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_star_field.gd
suite no_nought_power "$G" --headless --path . --script res://tests/test_no_nought_power.gd
suite sheen_under_roof "$G" --headless --path . --script res://tests/test_sheen_under_roof.gd
suite plankton $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_plankton.gd
suite plankton_numb $XVFB bash -c '"$0" --path . --rendering-driver vulkan --script res://tests/test_plankton.gd -- numb | tee /dev/stderr | grep -q "FAIL P2"' "$G"
suite sleep_fade $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_sleep_fade.gd
suite sky_pass_0 env CASE=0 $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sky_pass.gd
suite sky_pass_1 env CASE=1 $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sky_pass.gd
suite sky_pass_2 env CASE=2 $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sky_pass.gd
suite sky_pass_3 env CASE=3 $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sky_pass.gd
suite fft_sea $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_fft_sea.gd
suite leaf_chain $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_leaf_chain.gd
suite leaf_chain_fault $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_leaf_chain.gd -- late
suite grass_wake $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_grass_wake.gd
suite grass_wake_fault $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_grass_wake.gd -- dry
suite grass_rocks $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_grass_rocks.gd
suite grass_rocks_fault $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_grass_rocks.gd -- norock
suite grass_rocks_low $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_grass_rocks.gd -- low
suite bloom env OUT="$OUT" bash tests/run_bloom.sh
suite reef_light env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_reef_light.gd
suite reef_light_moving env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_reef_light_moving.gd
suite reef_light_world env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_reef_light_world.gd
suite sun_map env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sun_map.gd
suite sun_width env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sun_width.gd
suite sun_width_fault bash -c 'GALLIVM_PERF=no_aos_sampling "$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL W1"' _ $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sun_width.gd -- --fault
suite sand_bake "$G" --headless --path . --script res://tests/test_sand_bake.gd
suite sun_screen env GODOT="$G" bash tests/run_sun_screen.sh
suite kept_shade env GODOT="$G" bash tests/run_kept_shade.sh
suite ground_split env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_ground_split.gd
suite ground_split_fault bash -c 'GALLIVM_PERF=no_aos_sampling "$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL GS7"' _ $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_ground_split.gd -- --fault cold
suite clear_sky_surface env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_clear_sky_surface.gd
suite level_light "$G" --headless --path . --script res://tests/test_level_light.gd
suite look_film env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_look_film.gd
suite look_film_cut bash -c 'GALLIVM_PERF=no_aos_sampling "$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL F5"' _ $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_look_film.gd -- --fault-cut
suite grey_far env GODOT="$G" bash tests/run_grey_far.sh
suite school_gpu env GODOT="$G" bash tests/run_school_gpu.sh
suite school_gpu_fault env GODOT="$G" FAULT=1 bash tests/run_school_gpu.sh
suite far_belong env GODOT="$G" bash tests/run_far_belong.sh
suite far_belong_fault env GODOT="$G" FAULT=1 bash tests/run_far_belong.sh
suite fish_in_water env GODOT="$G" bash tests/run_fish_in_water.sh
suite belly_fins "$G" --headless --path . --script res://tests/test_belly_fins.gd
suite true_mirror env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_true_mirror.gd
suite sea_programs env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sea_programs.gd
suite sea_programs_fault bash -c 'GALLIVM_PERF=no_aos_sampling "$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL SP3"' _ $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sea_programs.gd -- --fault own
suite haze_programs env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_haze_programs.gd
suite haze_programs_fault bash -c 'GALLIVM_PERF=no_aos_sampling HOURS=12.0 "$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL HP2"' _ $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_haze_programs.gd -- --fault short
suite graphics env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_graphics.gd
suite still_corals env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_still_corals.gd
suite still_corals_fault bash -c '"$@" 2>&1 | tee /dev/stderr | grep -q "keeps its store: FAIL"' _ env AO_STILL_ROWS=0 GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_still_corals.gd
suite fsr2_history env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_fsr2_history.gd
suite water_light_table env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_water_light_table.gd
suite shader_numbers env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_shader_numbers.gd
suite foam_grains env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 20 --script res://tests/test_foam_grains.gd
suite her_foam env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 20 --script res://tests/test_her_foam.gd
suite splash_look $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_splash_look.gd
suite program_fit "$G" --headless --path . --script res://tests/test_program_fit.gd
suite reef_fine_pick "$G" --headless --path . --script res://tests/test_reef_fine_pick.gd
suite reef_big_near "$G" --headless --path . --script res://tests/test_reef_big_near.gd
suite reef_big_near_fault bash -c '"$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL BN2"' _ "$G" --headless --path . --script res://tests/test_reef_big_near.gd -- --fault
suite place_door "$G" --headless --path . --script res://tests/test_place_door.gd
suite calm_garden env GODOT="$G" OUT="${OUT:-/tmp}/calm_garden" tests/run_calm_garden.sh
suite perch env GODOT="$G" OUT="${OUT:-/tmp}/perch" tests/run_perch.sh
suite way_out python3 tests/test_way_out.py
suite way_out_fault bash -c "! python3 tests/test_way_out.py --fault under"
suite sub_garden "$G" --headless --fixed-fps 60 --path . --script res://tests/test_sub_garden.gd
suite reef_mirror_copy $XVFB "$G" --path . --rendering-driver vulkan --windowed --resolution 64x64 --script res://tests/test_reef_mirror_copy.gd
suite reef_behind_0 $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_reef_behind.gd -- --part=0/2
suite reef_behind_1 $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_reef_behind.gd -- --part=1/2
suite reef_aside_0 $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_reef_aside.gd -- --part=0/2
suite reef_aside_1 $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_reef_aside.gd -- --part=1/2
suite reef_aside_fault bash -c "! $XVFB $G --path . --rendering-driver vulkan --script res://tests/test_reef_aside.gd -- --fault '--only=up, domes'"
suite sand_tiles $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_sand_tiles.gd
suite sand_tiles_fault bash -c "! $XVFB $G --path . --rendering-driver vulkan --script res://tests/test_sand_tiles.gd -- --fault"
# corals are not shaded by their own light copies (Gary 26 Dec: dark slits on a pink thicket), and the check catches the way it was
# a shader hands over at most 31 values on an Apple chip, 32 here (27 Dec: the corals' had 32, the garden crashed on the Mac alone)
# what is kept on disk between two starts is what was made (27 Dec: the garden loads in a third of the time)
suite kept $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_kept.gd
suite place_numbers "$G" --headless --path . --script res://tests/test_place_numbers.gd
suite place_sand $XVFB "$G" --path . --rendering-driver vulkan --windowed --resolution 640x360 --script res://tests/test_place_sand.gd
suite place_sand_canyons $XVFB "$G" --path . --rendering-driver vulkan --windowed --resolution 640x360 --script res://tests/test_place_sand.gd -- --canyons
suite place_sand_fault bash -c "! $XVFB $G --path . --rendering-driver vulkan --windowed --resolution 640x360 --script res://tests/test_place_sand.gd -- --fault"
# every speed-up reaches a place built from a record (28 Dec: the garden's sand had missed the bake and the small programs for a month), and the check sees it when one does not
suite place_speed env AO_FINE_SCREEN=1 $XVFB "$G" --path . --rendering-driver vulkan --windowed --resolution 320x180 --script res://tests/test_place_speed.gd
suite place_speed_fault bash -c "! AO_FINE_SCREEN=1 AO_PLACE_SAND=0 $XVFB $G --path . --rendering-driver vulkan --windowed --resolution 320x180 --script res://tests/test_place_speed.gd"
# what stands still is not drawn as moving (28 Dec: every coral was, for a sea fan's swaying that was switched off), and the check sees it when it is
suite still_programs "$G" --headless --path . --script res://tests/test_still_programs.gd
suite still_programs_fault bash -c "! $G --headless --path . --script res://tests/test_still_programs.gd -- --fault"
suite quit_clean env GODOT="$G" bash tests/run_quit_clean.sh      # 29 Dec: Godot 4.7 hang at quit while background shader work waits (QuitClean, PR 994)
suite reef_blink "$G" --headless --path . --script res://tests/test_reef_blink.gd      # 29 Dec: no coral blinks when the lens or eye changes
suite corner_order "$G" --headless --path . --script res://tests/test_corner_order.gd
suite corner_order_fault bash -c "! $G --headless --path . --script res://tests/test_corner_order.gd -- --fault"
suite shell_start env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_shell_start.gd
suite shell_start_fault bash -c "! GALLIVM_PERF=no_aos_sampling $XVFB $G --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_shell_start.gd -- --fault"
suite coral_far $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_coral_far.gd
suite coral_far_fault bash -c '"$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL CF1"' _ $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_coral_far.gd -- --fault
# a close fish wears the maps made for it, not the school's under the same name (28 Dec: the inside of an open mouth came out black)
suite near_maps "$G" --headless --path . --script res://tests/test_near_maps.gd
# what lies behind a close fish's clear fin shows through it, near the surface and behind glass too
suite fins_through $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_fins_through.gd
# the crust of a coral on a rock lies at the foot of the coral that stands there (28 Dec: whoever grows a tree anew makes the crust's picture anew)
suite crust "$G" --headless --path . --script res://tests/test_crust.gd
suite shader_slots $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_shader_slots.gd
suite film_room $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_film_room.gd
# no picture fills the hand-over buffer of Godot's Mac renderer (27 Dec: the garden's first one did, and the game died there, on a Mac alone)
suite handover env GODOT="$G" OUT="${OUT:-/tmp}/handover" tools/perf_runner/handover_count/run.sh
suite reef_cast $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_reef_cast.gd
suite reef_cast_fault bash -c "! $XVFB $G --path . --rendering-driver vulkan --script res://tests/test_reef_cast.gd -- --fault --levels=0,2 --only=kf_thicket_f3"
suite sea_view env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sea_view.gd
suite thin_far env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_thin_far.gd      # 25 Dec: a fin's two faces far from the origin
suite sea_shafts env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_sea_shafts.gd
suite god_rays env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_god_rays.gd
suite sway_clock env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_sway_clock.gd
suite far_sea env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_far_sea.gd
suite far_sea_fault bash -c "! GALLIVM_PERF=no_aos_sampling $XVFB $G --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_far_sea.gd -- --fault"
suite storm_dress env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_storm_dress.gd
suite hull_wave env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 20 --script res://tests/test_hull_wave.gd
suite wake_water env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 20 --script res://tests/test_wake_water.gd
suite smooth_steps env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_smooth_steps.gd
suite eye_shade env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_eye_shade.gd
suite place_light env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_place_light.gd
suite water_fresh env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_water_fresh.gd
suite light_fresh env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_light_fresh.gd
suite lens env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_lens.gd
suite eye_level env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_eye_level.gd
suite deep_net $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_deep_net.gd
suite deep_net_fault bash -c '"$@" 2>&1 | tee /dev/stderr | grep -q "^FAIL D2"' _ $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_deep_net.gd -- --fault
suite net_cells $XVFB "$G" --path . --rendering-driver vulkan --script res://tests/test_net_cells.gd
suite soft_dye env GALLIVM_PERF=no_aos_sampling $XVFB "$G" --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_soft_dye.gd
suite lagoon_light python3 tools/lagoon_light_check.py
suite cortao env OUT="$OUT" bash tests/run_cortao.sh
suite cave_noon env OUT="$OUT/cave_noon" GAME=1 bash tests/run_cave_noon.sh      # the First Cave toward noon, 12 checks (~8 min with the game visits)
suite look_check env OUT="$OUT/look" bash tests/run_look_check.sh
suite drawn env OUT="$OUT" bash tests/run_drawn.sh
suite soak env OUT="$OUT" bash tests/run_soak.sh
suite aquarium env OUT="$OUT" bash tests/run_aquarium.sh 1800
suite lagoon_reef env GODOT="$G" bash tests/run_lagoon_reef.sh
suite made_vs_drawn env OUT="$OUT" bash tests/run_made_vs_drawn.sh
suite sandboxes python3 sandboxes/sandbox_check.py
# every wall and stone tile a place's record names is in the lock (28 Dec: a merge dropped the First Cave's stone), and the check sees it when one is not
suite place_files python3 tests/place_files.py
suite place_files_fault bash -c "! python3 tests/place_files.py --fault"
# No silent asset fallbacks (test thread, 20 Dec; girl thread PR 388 found the drawn run judging the stand-in body when
# girl_body.glb was missing). A suite can pass while drawing a stand-in, so the night fails when (a) fetch_assets could not
# supply every locked file, or (b) any suite's log shows a referenced asset failing to load or the game's own "missing"
# warnings (TestLevel folder, body_model, SeaSpray, creature_school_mesh, world_textures). 20 Dec night: reef cells named 3
# meshes the lock never had; fetch_assets said 0 missing, only the logs showed it. Planted faults and stand-in tests don't
# print these lines (checked on the 20 Dec logs).
ASSET_RE='Failed loading resource: res://assets/|Error opening file .res://assets/[^ ]*[.](png|jpg)|TestLevel: asset folder missing|body_model: .* missing|SeaSpray: .* missing|creature_school_mesh: .* which is missing|WARNING: missing '
miss=$(grep -rhoE "($ASSET_RE)[^ ;)]*" "$OUT" --include='*.txt' --include='*.log' 2>/dev/null | sed -E 's/_l[0-9]+\.res/_l*.res/' | sort | uniq -c | sort -rn)
if [ "$ASSETS_OK" = 0 ] || [ -n "$miss" ]; then
  rc=1; lines+=("FAIL assets_used: $([ "$ASSETS_OK" = 0 ] && echo "fetch_assets: $(tail -1 "$OUT/assets.txt") ")$(echo "$miss" | head -3 | sed -E 's/^ *([0-9]+) /\1x /' | tr '\n' ' ' | cut -c1-300)")
  { echo "$miss"; } > "$OUT/assets_used.txt"
else lines+=("PASS assets_used (no missing-asset lines in any suite log)"); fi
# (c) a test names an asset that is not on disk after fetch_assets (23 Dec night: test_reef_fine_pick named lib_garden3, which
# the lock no longer had; the test errored every frame and hung run_all for 3 h). Only tests some tests/*.sh runs; literal paths only.
tmiss=$(python3 - <<'PY'
import glob, os, re
run = " ".join(open(f, errors="ignore").read() for f in glob.glob("tests/*.sh"))
out = []
for t in sorted(glob.glob("tests/*.gd")):
    if os.path.basename(t) not in run: continue
    for p in sorted(set(re.findall(r'"res://(assets/[^"%]*)"', open(t, errors="ignore").read()))):
        if not os.path.exists(p.rstrip("/")): out.append(f"{os.path.basename(t)} names res://{p}")
print("\n".join(out))
PY
)
if [ -n "$tmiss" ]; then rc=1; lines+=("FAIL test_assets: $(echo "$tmiss" | head -3 | tr '\n' ' ' | cut -c1-300)"); echo "$tmiss" > "$OUT/test_assets.txt"
else lines+=("PASS test_assets (every asset a test names is on disk)"); fi
echo "== NIGHTLY $(git rev-parse --short HEAD) $(git log -1 --format=%s | cut -c1-70)"
for l in "${lines[@]}"; do echo "$l"; done
grep -h "^REPORT" "$OUT"/run_all/*.txt "$OUT"/run_all.txt 2>/dev/null | sort -u | head -5
echo "NIGHTLY $([ $rc = 0 ] && echo GREEN || echo RED)  logs: $OUT"
exit $rc
