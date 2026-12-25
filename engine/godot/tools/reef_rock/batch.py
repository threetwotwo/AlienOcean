#!/usr/bin/env python3
"""batch.py 0.3.0 (reef rock, 23 Dec 2026): grows every head of a list, from its place in the layout to the finished piece.
The list (heads_lagoon.json) holds one row per place: item (its number in the layout), piece (new versioned name), seed, and what it needs on
screen: tris, res (map size), cell (m). A row with "rec" uses that hand-made record instead of compose.py.
A row with "stone" is not grown: that .glb of another maker (in <pieces folder>) keeps its shape and place and gets the finish (stones_garden.json).
A row with "grow": [records, stone] first grows that stone with stone_grow.py (stones_garden2.json), then the same.
A row with "drop" is a piece the new heads make needless; one with "rename" is a coral that goes in under a new name on the same place.
usage: batch.py <list.json> <layout.json> <pieces folder> <work dir> [--only 23,26]
       batch.py <list.json> <layout.json> - - --swap <new layout.json>     writes the layout with the new heads in place of the old
The seeds and forms in the list were picked with choose.py.
"""
import argparse, json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))


def run(*a, log):
    with open(log, 'a') as f: subprocess.run([sys.executable, *map(str, a)], stdout=f, stderr=f, check=False)


def swap(rows, layout, out):
    """The new heads were grown on their own place at their own size: ground at 0, scale 1, no skirt."""
    m = json.load(open(layout)); I = m['items']; new = {}
    for w in rows:
        it = I[w['item']]
        if w.get('drop'): I[w['item']] = None; continue
        if w.get('rename'): new[it['p']] = w['rename']; it['p'] = w['rename']; continue   # a coral of another maker's under its new name: place and size stay
        it.update(p=w['piece'], at=[*it['at'][:2], 0.0], s=1.0); it.pop('with', None); it['why'] = 'reef_rock 0.5: grown on this place (%s seed %d)' % (w.get('form') or 'record ' + w['rec'], w.get('seed', 1)) + '; was: ' + it.get('why', '')
    for f in m.get('schools', []): f.update(host=new[f['host']]) if f.get('host') in new else None
    m['items'] = [i for i in I if i]; json.dump(m, open(out, 'w'), indent=1); print(out, len(rows), 'heads,', len(m['items']), 'pieces')


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('list', 'layout', 'pieces', 'work')]; ap.add_argument('--only', default=''); ap.add_argument('--swap'); ap.add_argument('--stage', choices=['grow', 'finish', 'skin'], help='skin: only new maps, on the finished piece in the work dir and its kept field; shape, charts and corals stay. grow: stop at the grown field and keep it; finish: mesh, coat and check a field already grown (a new coat costs a minute, not a new rock)'); a = ap.parse_args()
    if a.swap: return swap(json.load(open(a.list)), a.layout, a.swap)
    items = json.load(open(a.layout))['items'] if a.layout != '-' else []; rows = json.load(open(a.list)); only = {int(q) for q in a.only.split(',') if q}; os.makedirs(a.work, exist_ok=True); P = lambda n: os.path.join(HERE, n)
    for w in rows:
        if w.get('drop') or w.get('rename') or only and w['item'] not in only: continue
        site = os.path.join(a.work, 'site_%d.json' % w['item'])
        if w.get('stone') or w.get('grow'):
            t = os.path.join(a.work, '%s_%d' % (w['piece'], w['seed'])); log = t + '.log'; glb = os.path.join(a.work, w['piece'] + '.glb'); a.stage or open(log, 'w').close(); src = t + '_grown.glb' if w.get('grow') else os.path.join(a.pieces, w['stone'])
            if w.get('grow') and not a.stage: run(P('stone_grow.py'), P(w['grow'][0]), w['grow'][1], src, *(['--cell', w['grow_cell']] if w.get('grow_cell') else []), log=log)
            a.stage or run(P('stone_in.py'), src, t + '.npz', t + '.json', '--cell', w['cell'], '--seed', w['seed'], log=log)
            if w.get('rec_keys') and not a.stage: r = json.load(open(t + '.json')); r.update(w['rec_keys']); json.dump(r, open(t + '.json', 'w'))   # what the finisher should know of this stone (`broad`, `cover`)
            if w.get('living'): run(P('cover.py'), os.path.join(HERE, '../..', w['living']), os.path.join(HERE, '../..'), w['piece'], t + '.json', w.get('was', ''), log=log)   # the place it stands in: its corals lead the colours of the living cover
            run(P('finish_head.py'), t + '.npz', t + '.json', w['piece'], a.work, '--res', w['res'], *(['--on', glb] if a.stage == 'skin' else ['--tris', w['tris']]), log=log); print(w['item'], w['piece'], open(log).read().splitlines()[-1], flush=True); continue
        if not w.get('rec') and not os.path.exists(site): run(P('site.py'), a.layout, a.pieces, w['item'], '--name', w['piece'], '--out', site, log=os.path.join(a.work, 'site.log'))
        seed = w.get('seed', 1)
        t = os.path.join(a.work, '%s_%d' % (w['piece'], seed)); rec = t + '.json'; log = t + '.log'; open(log, 'a' if a.stage in ('finish', 'skin') else 'w').close()
        if w.get('rec'): rec = os.path.join(HERE, w['rec'])
        elif a.stage not in ('finish', 'skin'): run(P('compose.py'), site, seed, '--rot', items[w['item']].get('rot', 0), *(['--form', w['form']] if w.get('form') else []), '--out', rec, log=log)
        if a.stage not in ('finish', 'skin'): run(P('grow_head.py'), rec, t + '.npz', '--cell', w['cell'], '--seed', seed, log=log)
        if a.stage == 'grow': print(w['item'], w['piece'], 'grown', flush=True); continue
        glb = os.path.join(a.work, w['piece'] + '.glb')
        if a.stage == 'skin': run(P('finish_head.py'), t + '.npz', rec, w['piece'], a.work, '--res', w['res'], '--on', glb, log=log); print(w['item'], w['piece'], open(log).read().splitlines()[-1], flush=True); continue
        if os.path.exists(glb): os.remove(glb)   # a run that fails must not be checked on the last one's piece
        run(P('finish_head.py'), t + '.npz', rec, w['piece'], a.work, '--tris', w['tris'], '--res', w['res'], log=log)
        run(P('check_head.py'), glb, rec, '--max-tris', max(30000, w['tris']), log=log); a.stage or os.remove(t + '.npz')
        L = open(log).read().splitlines(); bad = [q for q in L if ' FAIL ' in q]; print(w['item'], w['piece'], 'seed', seed, 'ALL PASS' if 'ALL PASS' in L else '; '.join(' '.join(q.split()) for q in bad)[:260] or 'no result: ' + log, flush=True)


if __name__ == '__main__': main()
