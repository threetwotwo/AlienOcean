# forms.sh PYTHON: the big forms worked out side by side, four at once (about half a minute at the fine STEP=.007), and kept in the temp folder for build.py
cd "$(dirname "$0")"; export STEP=${STEP:-.007} OPENBLAS_NUM_THREADS=1
for f in chassis cover_top "cover_low cowl fan" "cover_rib cover_lid lampshell tail_root boot"; do "${1:-python}" -c "
import sys; sys.path.insert(0,'.'); import chassis as ch
[ch.build(n) for n in '$f'.split()]" & done; wait
