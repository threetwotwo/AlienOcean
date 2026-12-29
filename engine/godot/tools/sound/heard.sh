#!/bin/bash
# The whole judgement of a track: heard.sh in.track outdir [home|phone] ["breath gulp limbs jets splash life waves"]: the mix, each kind of sound alone and all but it, then both checks. About 25 s.
set -u; : "${GODOT:?set GODOT to the Godot binary}"
H=$(cd "$(dirname "$0")" && pwd); T=$(realpath "$1"); O=$2; TARGET=${3:-home}; K=${4:-"breath gulp limbs jets splash"}; mkdir -p "$O"; O=$(realpath "$O"); [ "$TARGET" = phone ] && export AO_SOUND_LEVEL=phone
declare -A G=([breath]="breath in,breath out" [gulp]="gulp" [limbs]="stroke,kick,burst away" [jets]="jet water,jet motor,jets light,jets rest" [splash]="goes in,comes out" [life]="fish passes,school turns" [waves]="wave over" [atlas]="atlas motor,atlas rotors,atlas fans,atlas turns,atlas pushes,atlas passes" [words]="atlas says found,atlas says look,atlas says careful,atlas says joy,atlas says here,atlas says mine,atlas says hm,atlas says you,atlas says sings,atlas says calls,atlas says settles,atlas says off")
declare -A N=([breath]="breath in+breath out<1.2" [gulp]="gulp~0.9<3.5" [limbs]="stroke<3.6" [jets]="jets light" [splash]="goes in+comes out" [life]="fish passes+school turns~0.3" [waves]="wave over" [atlas]="atlas passes+atlas pushes" [words]="atlas says found+atlas says look+atlas says careful+atlas says joy+atlas says here+atlas says mine+atlas says hm+atlas says you+atlas says sings+atlas says calls+atlas says settles+atlas says off")
J="$O/jobs"; : > "$J"; echo "EVENTS=$O/said.json $H/play_track.sh $T $O/mix.wav" >> "$J"
for k in $K; do echo "ONLY='${G[$k]}' $H/play_track.sh $T $O/$k.wav >/dev/null" >> "$J"; echo "WITHOUT='${G[$k]}' $H/play_track.sh $T $O/no_$k.wav >/dev/null" >> "$J"; done
xargs -P "${JOBS:-4}" -I{} bash -c "{}" < <(sed "s/'/\\\\'/g" "$J"); a=(); for k in $K; do a+=("${N[$k]}=$O/$k.wav,$O/no_$k.wav"); done
python3 -I "$H/mix_check.py" "$O/mix.wav" --target "$TARGET"; r=$?; python3 -I "$H/heard_check.py" "$O/said.json" "${a[@]}" && exit $r || exit 1
