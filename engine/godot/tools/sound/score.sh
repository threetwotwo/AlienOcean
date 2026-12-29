#!/bin/bash
# The score of a track, for the sound manifesto: score.sh in.track outdir [home|phone]: every kind of sound alone (as in heard.sh, and the sea, the water past her, the air), and outdir/score.json, how loud each is, ten times a second
set -eu; : "${GODOT:?set GODOT to the Godot binary}"; H=$(cd "$(dirname "$0")" && pwd); T=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); [ "${3:-phone}" = phone ] && export AO_SOUND_LEVEL=phone
L="sea|reef body,reef crackle,night crackle,snaps,waves overhead
flow|water past her: low,water past her: mid,water past her: high
breath|breath in,breath out,gulp,bubble,plip
limbs|stroke,kick,burst away
jets|jet water,jet motor,jet rotor,jets light,jets rest
fish|fish passes,school turns,fish beats
atlas|atlas motor,atlas rotors,atlas fans,atlas turns,atlas pushes,atlas passes
words|WORDS
splash|goes in,comes out
air|sea from above,lapping,wind,wave laps,wave over
camera|camera up,camera down,clip done"
W=$(python3 -I -c "import json,sys; print(','.join(k for k in json.load(open(sys.argv[1]))['cues'] if k.startswith('atlas ') and k.split()[1] in ('says','reads','draws')))" "$H/../../core/m41_sound/recipes.json"); L=${L/WORDS/$W}
one() { ONLY="${1#*|}" "$H/play_track.sh" "$T" "$O/${1%%|*}.wav" > /dev/null; }; export -f one; export H T O
( echo "$L"; ) | tr '\n' '\0' | xargs -0 -P 3 -I{} bash -c 'one "{}"'
"$H/play_track.sh" "$T" "$O/mix.wav"
python3 -I - "$O" <<'P'
import sys, json, numpy as np, soundfile as sf
O = sys.argv[1]; out = {}
for k in 'sea flow breath limbs jets fish atlas words splash air camera mix'.split():
    x, sr = sf.read(f'{O}/{k}.wav'); x = x if x.ndim == 1 else np.sqrt((x ** 2).mean(1)); n = sr // 10; e = [round(float(10 * np.log10((x[i:i + n] ** 2).mean() + 1e-9)), 1) for i in range(0, len(x) - n, n)]; out[k] = e
json.dump(out, open(O + '/score.json', 'w')); print('SCORE', {k: (len(v), max(v)) for k, v in out.items()})
P
