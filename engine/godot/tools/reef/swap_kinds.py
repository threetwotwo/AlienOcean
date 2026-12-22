#!/usr/bin/env python3
"""Swap rebaked kinds into an installed reef library (reef life thread, 12 Dec).
swap_kinds.py <base lib dir> <rebake dir> <out lib dir> <kind>[,<kind>...]
rebake dir holds bake_kinds output (GLBs + library.json) and measured shard dirs _s*/library.json (measure_tiers chains).
Out = base minus those kinds' meshes/classes/GLBs, plus the rebake's (chains from the shards); reef.tres copied from base."""
import json, sys, os, glob, shutil
base, reb, out, kinds = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].split(',')
B = json.load(open(os.path.join(base, 'library.json'))); R = json.load(open(os.path.join(reb, 'library.json')))
for s in sorted(glob.glob(os.path.join(reb, '_s*', 'library.json'))):
    S = json.load(open(s))
    for k, m in S['meshes'].items():
        if 'chain' in m: R['meshes'][k] = m
miss = [k for k in R['meshes'] if 'chain' not in R['meshes'][k]]
if miss: sys.exit('unmeasured: %d e.g. %s' % (len(miss), miss[:3]))
os.makedirs(out, exist_ok=True)
gone = [k for k, m in B['meshes'].items() if m['kind'] in kinds]
for k in gone: del B['meshes'][k]
for c in [c for c in B['classes'] if any(c.startswith(kd + '_t') for kd in kinds)]: del B['classes'][c]
B['meshes'].update(R['meshes']); B['classes'].update(R['classes'])
B['maker_version'] = R.get('maker_version', B.get('maker_version'))
for f in glob.glob(os.path.join(base, '*.glb')):
    stem = os.path.basename(f).rsplit('_c', 1)[0]
    if stem in B['meshes'] and stem not in R['meshes']: shutil.copy(f, out)
for f in glob.glob(os.path.join(reb, '*.glb')) + glob.glob(os.path.join(reb, '_s*', '*.glb')): shutil.copy(f, out)
shutil.copy(os.path.join(base, 'reef.tres'), out)
json.dump(B, open(os.path.join(out, 'library.json'), 'w'))
print('swapped', kinds, 'removed', len(gone), 'added', len(R['meshes']), 'total', len(B['meshes']))
