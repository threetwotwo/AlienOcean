#!/bin/bash
# What one material's programs weigh on an M1 Pro, in about 15 seconds, without a Mac (README.md).
# Usage: GODOT=... tools/m1_weight/weigh.sh NAME res://path/some.gdshader [CODEFILE=other_text.gdshader] [DEFS="#define A|#define B"] [REPL="old=>new;;old=>new"]
#   NUMBERS="sky_mood_on=1"  settings the game writes into its programs, other than at rest (a sky mood on)
#   SHADOW=0  the sun throws no shadow of Godot's (adapters/godot/kept_shade.gd); CODEFILE  this text instead of the shader's own; DEFS  lines put after shader_type; REPL  replaced in the text and in every include; WAIT  ms without a new program (4000)
cd "$(dirname "$0")/../.."; . tools/m1_weight/env.sh
n=${1:?a name}; export SH=${2:?res://... .gdshader}; shift 2; for a in "$@"; do export "$a"; done
export AGX_MESA_DEBUG=shaderdb XDG_DATA_HOME=$M1_DIR/xdg_$n; unset AGX_STUB_FS; L=$M1_DIR/$n.log
timeout ${T:-110} xvfb-run -a env LD_PRELOAD=$AGX_SHIM "$GODOT" --path . --rendering-driver vulkan --windowed --resolution 256x144 --script res://tools/m1_weight/weigh.gd > "$L" 2>&1
grep -A3 "SHADER ERROR\|SCRIPT ERROR\|Parse Error" "$L" | head -5
python3 tools/m1_weight/show.py "$n" "$L"
