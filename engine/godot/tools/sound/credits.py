"""Credits 1.0.0 (29 Dec 2026): core/m41_sound/CREDITS.md from sources.json and cuts.json, and a check that every recording that is cut has its maker and a licence we may use
(CC0, CC BY, a work of the US government). A new recording: add it to sources.json first.
   python3 -I tools/sound/credits.py            writes      --check   only says whether it is as it should be"""
import json, os, re, sys, collections
H = os.path.dirname(os.path.abspath(__file__)); S = json.load(open(H + '/sources.json')); C = open(H + '/cuts.json').read(); OUT = H + '/../../core/m41_sound/CREDITS.md'
used = sorted({x.split('@')[0] for x in re.findall(r'"((?:fs|noaa|reef|src|ue)/[^"]+)"', C)}); bad = [u for u in used if u not in S or S[u]['licence'] not in ('CC0', 'CC BY 3.0', 'CC BY 4.0', 'US government work')]
if bad: print('CREDITS no maker or no licence we may use:', bad); sys.exit(1)
by = collections.defaultdict(list)
for u in used: by[(S[u]['licence'], S[u]['by'])].append(S[u])
T = ['# Whose recordings the game is made of', '', 'Written by tools/sound/credits.py. The names under CC BY have to stand in the game\'s own credits. Freesound clips came through FSD50K (Fonseca et al., CC BY 4.0, doi.org/10.5281/zenodo.4060432).', 'All were cut into small pieces, filtered and set to one loudness.', '']
for lic in ('CC BY 4.0', 'CC BY 3.0', 'US government work', 'CC0'):
    T += ['## ' + lic, '']
    for (l, who), L in sorted(by.items(), key=lambda q: q[0][1].lower()):
        if l != lic: continue
        pages = sorted({q['page'] for q in L}); T.append(f"- **{who}**: " + (', '.join(f'"{q["title"]}" ({q["page"]})' for q in L) if len(pages) == len(L) and len(L) < 8 else f"{len(L)} recordings ({', '.join(p.replace('freesound.org/s/', 'freesound ') for p in pages)})"))
    if lic == 'US government work' and any(u.startswith('noaa/') for u in used): T.append('NOAA asks to be cited so: "NOAA Office of National Marine Sanctuaries and U.S Navy. 2021. SanctSound Raw Passive Acoustic Data. NOAA National Centers for Environmental Information. https://doi.org/10.25921/saca-sp25"')
    T.append('')
t = '\n'.join(T); ok = os.path.exists(OUT) and open(OUT).read() == t
if '--check' in sys.argv: print('CREDITS', 'ok' if ok else 'CREDITS.md is old: run tools/sound/credits.py', len(used), 'recordings'); sys.exit(0 if ok else 1)
open(OUT, 'w').write(t); print('CREDITS', len(used), 'recordings,', len(by), 'makers')
