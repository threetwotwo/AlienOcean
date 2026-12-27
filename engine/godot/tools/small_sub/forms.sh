# forms.sh PYTHON: the big forms worked out side by side, three at once (about 7 minutes at the fine STEP=.007, 1.5 at .014), and kept in the temp folder for build.py
cd "$(dirname "$0")"; export OPENBLAS_NUM_THREADS=1
for f in chassis cover_top "cover_low cover_rib"; do "${1:-python}" -c "
import sys; sys.path.insert(0,'.'); import chassis as ch
[ch.build(n) for n in '$f'.split()]" & done; wait
